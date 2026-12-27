extends RefCounted
## 床の毛の層 (FloorFur) を手で掘る検証 (issue #136)。描いている毛を取ると、真下に埋もれていた毛が取った所の
## すぐ脇に現れ、その位置と大きさは層の列と深さから決まり、同じ列で取り続けるとその列の高さだけが 1 本分ずつ
## 下がって、積もっていた本数を取り切った時に床が見えるか。変える前の保存データからも同じに作れるか。

## 毛を 1 本ずつ持って描くノードのスクリプト
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 層に取った分をすべて反映させる手順
const PilePick := preload("res://scripts/dev/floor_pile_pick.gd")
## 状態管理 autoload スクリプト
const GameStateScript := preload("res://scripts/state/game_state.gd")
## JSON 保存ストレージスクリプト (一時セーブファイルの後片付けに使う)
const SaveStorageScript := preload("res://scripts/state/save_storage.gd")
## 開発者向け調整値データ型スクリプト (毛の本数の上限)
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")
## 検証に使う一時セーブファイルパス
const TEST_SAVE_PATH: String = "user://selfcheck_floor_dig_save_data.json"
## 層を作る床の幅と奥行き (m)。中ほどから 1 m 離れた所も床の中に入る広さ
const FLOOR_SIZE := Vector2(3.0, 3.0)
## 1 本ずつ描く本数の上限。描いている毛の 1 m2 あたりの本数を、既定の屋敷の上限 (30 万本) を 1,000 万本の屋敷の床に
## 配った時と同じくらいにする
const DRAW_BUDGET: int = 300
## 床の毛の本数。層が最も厚くなる本数 (FloorFur.FULL_DENSITY) の 2 倍で、列ごとの本数が 1,000 万本の屋敷と同じ桁になる
const FLOOR_COUNT: int = int(FLOOR_SIZE.x * FLOOR_SIZE.y * FloorFur.FULL_DENSITY * 2.0)
## 配置の乱数の種 (同じ種で 2 回作って比べる)
const SEED: int = 136
## 現れた毛を数える取り方の回数
const REVEAL_PICKS: int = 200
## 現れた毛と取った毛の水平の距離の上限 (m。issue #136 の完了条件)
const REVEAL_LIMIT_M: float = 0.05
## 部屋全体の道具と同じく 1 フレームに離れた所から取る毛の本数 (issue #243 で画面が止まった時の本数)
const ROOM_TOOL_PICKS: int = 400
## その時に 1 本ずつ描く本数。既定の本数の玄関ホールの床 (1 m2 に約 1,200 本) と同じ密度にする
const ROOM_TOOL_DRAWN: int = int(FLOOR_SIZE.x * FLOOR_SIZE.y * 1200.0)
## その時に 1 フレームで層へ反映する所と、置き直す毛の数の上限。GPU のある Mac で 1 か所 0.2 ms・1 本 9 μs かかり、合わせて
## 1 フレーム (17 ms) の内に収まる数。FloorFur の 1 フレームの量を大きくし過ぎたことを見つけるため、FloorFur の定数から計算しない
const ROOM_TOOL_MAX_CUTS: int = 20
const ROOM_TOOL_MAX_MOVED: int = 1200

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 床を掘る検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_floor_dig.gd").new()
	suite._checker = checker
	suite._check_reveal_next_to_pluck()
	suite._check_reveal_depends_on_column_and_depth()
	suite._check_reveal_keeps_distance_at_edge()
	suite._check_reveal_skips_column_emptied_by_pluck()
	suite._check_dig_column_to_floor()
	suite._check_small_changes_wait_for_redraw()
	await suite._check_room_tool_spreads_over_frames()
	suite._check_old_save_digs()


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 種 seed_value で、層のある FLOOR_SIZE の床に FLOOR_COUNT 本を置く。initial_count を渡すと、最初の本数がそれで、
## 今の本数が FLOOR_COUNT の床 (保存データから再開した床) にする
static func _make_floor(
	seed_value: int = SEED, initial_count: int = -1, drawn: int = DRAW_BUDGET
) -> Node3D:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = drawn
	var exclusions: Array[Dictionary] = []
	field.add_oriented_surface("floor", Transform3D.IDENTITY, FLOOR_SIZE, 1.0, exclusions, true)
	var rows: Array[PackedInt32Array] = [PackedInt32Array([FLOOR_COUNT, 0, 0])]
	field.populate_with_group_counts(
		rows, seed_value,
		PackedInt32Array([initial_count]) if initial_count > 0 else PackedInt32Array()
	)
	return field


## field の床の毛の層
static func _layer(field: Node3D) -> FloorFur:
	return field.get_child(0).get_child(0) as FloorFur


## field の描いている毛の ID の集合 (ID を鍵にした辞書)
static func _drawn_ids(field: Node3D) -> Dictionary:
	var ids: Dictionary = {}
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		ids[field.get_hair_id_at_slot(0, slot)] = true
	return ids


## field の描いている毛 hair_id を取り、代わりに描かれた毛の ID を返す (描かれなければ INVALID_SLOT)
static func _pluck_and_find_new(field: Node3D, hair_id: int) -> int:
	var before: Dictionary = _drawn_ids(field)
	field.remove_hair(hair_id)
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		var drawn: int = field.get_hair_id_at_slot(0, slot)
		if not before.has(drawn):
			return drawn
	return HairFieldScript.INVALID_SLOT


## 層のある床で描いている毛を取ると、毎回、取った根元から水平に 5 cm 以内に次の毛が現れ、描いている本数は変わらないか
func _check_reveal_next_to_pluck() -> void:
	var field: Node3D = _make_floor()
	var drawn: int = field.get_surface_visible_instance_count(0)
	var farthest: float = 0.0
	var revealed: int = 0
	for pick: int in range(REVEAL_PICKS):
		var hair_id: int = field.get_hair_id_at_slot(0, pick % drawn)
		var root: Vector3 = field.get_hair_transform(hair_id).origin
		var shown: int = _pluck_and_find_new(field, hair_id)
		if shown == HairFieldScript.INVALID_SLOT:
			continue
		revealed += 1
		var next_root: Vector3 = field.get_hair_transform(shown).origin
		farthest = maxf(farthest, Vector2(next_root.x - root.x, next_root.z - root.z).length())
	_check(
		revealed == REVEAL_PICKS and farthest <= REVEAL_LIMIT_M
		and field.get_surface_visible_instance_count(0) == drawn,
		"層のある床で描いている毛を %d 本取ると、毎回取った根元から水平に 5 cm 以内に次の毛が現れる (現れた %d 本・最も遠い %.4f m)"
		% [REVEAL_PICKS, revealed, farthest],
	)
	field.free()


## 真下の毛の位置と大きさは、層の列と深さで決まり、ほかの場所で先に取った順番に左右されないか。同じ列でもう 1 本取ると
## 違う毛 (次の深さ) が現れ、種を変えると違う毛になるか
func _check_reveal_depends_on_column_and_depth() -> void:
	var first: Node3D = _make_floor()
	var later: Node3D = _make_floor()
	var other_seed: Node3D = _make_floor(SEED + 1)
	var target: int = first.get_hair_id_at_slot(0, 0)
	var root: Vector3 = first.get_hair_transform(target).origin
	# 1 m 以上離れた列の毛を先に 20 本取ってから、同じ毛を取る (高さの下がりは次の描画までまとめるため、層の形は同じ)
	var taken_far: int = 0
	for slot: int in range(later.get_surface_visible_instance_count(0)):
		if taken_far >= 20:
			break
		var hair_id: int = later.get_hair_id_at_slot(0, slot)
		if hair_id != target and later.get_hair_transform(hair_id).origin.distance_to(root) > 1.0:
			later.remove_hair(hair_id)
			taken_far += 1
	var shown_first: Transform3D = first.get_hair_transform(_pluck_and_find_new(first, target))
	var shown_later: Transform3D = later.get_hair_transform(_pluck_and_find_new(later, target))
	_check(
		taken_far == 20 and shown_first.is_equal_approx(shown_later),
		"真下の毛の位置と向きと大きさは、ほかの列で先に 20 本取っても同じ (列と深さで決まる)",
	)
	var column: Vector2i = _layer(first).column_at(root)
	var same_rng: float = _layer(first).strand_rng(column, 0).randf()
	_check(
		is_equal_approx(same_rng, _layer(later).strand_rng(column, 0).randf())
		and not is_equal_approx(same_rng, _layer(first).strand_rng(column, 1).randf())
		and not is_equal_approx(same_rng, _layer(other_seed).strand_rng(column, 0).randf()),
		"真下の毛の乱数は、同じ種・列・深さで同じになり、深さか種が違うと変わる",
	)
	var other_shown: Transform3D = other_seed.get_hair_transform(
		_pluck_and_find_new(other_seed, other_seed.get_hair_id_at_slot(0, 0)))
	_check(not other_shown.is_equal_approx(shown_first), "種を変えると、取った後に現れる毛も変わる")
	first.free()
	later.free()
	other_seed.free()


## 床の端と隅で取っても、真下の毛は取った根元から水平に REVEAL_MIN_M 以上離れた所に出るか (置き場が無い時は出さず、
## 呼ぶ側が表面のどこかに出す)。範囲に収める丸めで根元に近づいた候補を使わないか
func _check_reveal_keeps_distance_at_edge() -> void:
	var field: Node3D = _make_floor()
	var layer: FloorFur = _layer(field)
	var spec: Dictionary = field._surfaces[0]
	var half: Vector2 = FLOOR_SIZE * 0.5
	var too_close: int = 0
	var tried: int = 0
	var roots: Array[Vector3] = [
		Vector3(half.x, 0.0, 0.0), Vector3(half.x, 0.0, half.y), Vector3(-half.x, 0.0, -half.y)
	]
	for root: Vector3 in roots:
		for depth: int in range(50):
			var placed: Transform3D = layer.reveal(
				spec, root, Basis.IDENTITY, 0.0, layer.strand_rng(layer.column_at(root), depth))
			var moved: float = Vector2(placed.origin.x - root.x, placed.origin.z - root.z).length()
			tried += 1
			if placed.origin.is_finite() and moved < FloorFur.REVEAL_MIN_M - 0.0001:
				too_close += 1
	_check(too_close == 0,
		"床の端と隅で取っても、真下の毛は根元から %.3f m 以上離れる (%d 回中 %d 回近すぎた)"
		% [FloorFur.REVEAL_MIN_M, tried, too_close])
	field.free()


## 取った列に 1 本分しか残っていない (今取った 1 本で空になる) 時、真下の毛をその列の上に出さず、隣の列に出せる候補は
## 出すか。高さは次の描画
## まで下がらないため、引いた後の残りで確かめているか
func _check_reveal_skips_column_emptied_by_pluck() -> void:
	var field: Node3D = _make_floor()
	var layer: FloorFur = _layer(field)
	var spec: Dictionary = field._surfaces[0]
	var column: Vector2i = layer.column_at(Vector3(0.3, 0.0, -0.2))
	var step: Vector2 = layer._bounds.size / Vector2(layer._grid - Vector2i.ONE)
	var corner: Vector2 = layer._bounds.position + Vector2(column) * step
	# 頂点から 4 cm ずらした所で取り、出す候補の一部が隣の列に入るようにする
	var root := Vector3(corner.x + 0.04, 0.0, corner.y)
	var index: int = column.y * layer._grid.x + column.x
	layer._heights[index] = layer._volume_per_hair / layer._areas[index]
	var landed_on_empty: int = 0
	var placed_away: int = 0
	for depth: int in range(50):
		var placed: Transform3D = layer.reveal(
			spec, root, Basis.IDENTITY, 0.0, layer.strand_rng(column, depth))
		if placed.origin.is_finite():
			placed_away += 1
			if layer.column_at(placed.origin) == column:
				landed_on_empty += 1
	_check(placed_away > 0 and landed_on_empty == 0,
		"今取った 1 本で空になる列の上には真下の毛を出さない (脇に出した %d 回中 %d 回がその列だった)"
		% [placed_away, landed_on_empty])
	field.free()


## 1 つの列を手で取り続けると、その列に積もっていた本数 (高さ × 面積 ÷ 1 本分の体積) を取った時にちょうど高さが 0 に
## なり、その頂点は床板の下へ沈んで床が見え、1 m 離れた所の高さは変わらないか
func _check_dig_column_to_floor() -> void:
	var field: Node3D = _make_floor()
	var layer: FloorFur = _layer(field)
	var bucket: Dictionary = field._buckets[0]
	var column: Vector2i = layer.column_at(Vector3(0.3, 0.0, -0.2))
	# 列の頂点の真上で取る (頂点の間で取ると、高さを補間した点が隣の列の高さを含むため)
	var step: Vector2 = layer._bounds.size / Vector2(layer._grid - Vector2i.ONE)
	var corner: Vector2 = layer._bounds.position + Vector2(column) * step
	var point := Vector3(corner.x, 0.0, corner.y)
	var index: int = column.y * layer._grid.x + column.x
	var stacked: float = layer._heights[index] * layer._areas[index] / layer._volume_per_hair
	# 最後の 1 本の手前まで取る。積もった本数が整数とほぼ同じ時 (丸めで 0 とみなす残りの分だけ多い時を含む) も、残りが
	# 1 本分以下で 0 より大きくなる本数
	var full_count: int = ceili(stacked - FloorFur.EMPTY_EPSILON_HAIRS) - 1
	var far := Vector3(point.x - 1.0, 0.0, point.z)
	var far_before: float = layer.height_at(far)
	var remaining: int = field.get_surface_remaining_count(0)
	for _i: int in range(full_count):
		remaining -= 1
		layer.change_count(point, 1, remaining, bucket, true)
	PilePick.settle(layer)
	var left_before_last: float = layer._heights[index]
	print("列に積もった %.6f 本のうち %d 本取った後の残り %.6f 本" % [
		stacked, full_count, left_before_last * layer._areas[index] / layer._volume_per_hair])
	remaining -= 1
	layer.change_count(point, 1, remaining, bucket, true)
	PilePick.settle(layer)
	var vertices: PackedVector3Array = layer.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	print("最後の 1 本の後の列の高さ %.9f m・頂点の Y %.4f m・1 m 先の高さ %.9f → %.9f m" % [
		layer._heights[index], vertices[index].y, far_before, layer.height_at(far)])
	_check(
		full_count > 100 and left_before_last > 0.0
		and left_before_last * layer._areas[index] <= layer._volume_per_hair * 1.000001,
		"列に積もった %.1f 本のうち %d 本を取ると、1 本分以下の高さが残る" % [stacked, full_count],
	)
	_check(
		layer._heights[index] == 0.0 and is_equal_approx(vertices[index].y, -FloorFur.EMPTY_SINK_M),
		"列の最後の 1 本を取ると、列の高さが 0 になり、その頂点が床板の下へ沈む",
	)
	_check(is_equal_approx(layer.height_at(far), far_before), "列を取り切っても、1 m 先の層の高さは変わらない")
	# 掘り切った頂点と隣の頂点の間 (描いた三角形の辺の中点) で、毛の根元と照準の高さが描いた面と同じか
	var middle := Vector3(point.x + step.x * 0.5, 0.0, point.z)
	var drawn_middle: float = maxf(0.0, (vertices[index].y + vertices[index + 1].y) * 0.5)
	_check(
		is_equal_approx(layer.height_at(middle), drawn_middle)
		and layer.height_at(middle) < layer._heights[index + 1] * 0.5,
		"掘り切った頂点の脇の高さ (毛の根元・照準) は、床板の下へ沈めた描いた面と同じ (%.4f m・描いた面 %.4f m)"
		% [layer.height_at(middle), drawn_middle],
	)
	field.free()


## 掃除ロボットのように埋もれた毛を 1 本だけ取っても層を描き直さず、取り続けて高さの差が溜まると描き直し、描いた面と
## 実際の高さの差が REDRAW_STEP_M より小さいままか (issue #201)
func _check_small_changes_wait_for_redraw() -> void:
	var field: Node3D = _make_floor()
	var layer: FloorFur = _layer(field)
	var bucket: Dictionary = field._buckets[0]
	var point := Vector3(0.3, 0.0, -0.2)
	var column: Vector2i = layer.column_at(point)
	var index: int = column.y * layer._grid.x + column.x
	var built: Mesh = layer.mesh
	var before: float = layer._surface[index]
	HairFieldScript.remove_buried_hairs(field, 0, 0, 1, point)
	layer._apply_cuts()
	_check(layer.mesh == built and layer._heights[index] < before,
		"埋もれた毛を 1 本取っても、層の高さだけが減り描き直さない")
	var widest: float = 0.0
	for _i: int in range(300):
		HairFieldScript.remove_buried_hairs(field, 0, 0, 1, point)
		layer._apply_cuts()
		widest = maxf(widest, absf(layer._surface[index] - layer._heights[index]))
	_check(
		layer.mesh != built and layer._surface[index] < before and widest < FloorFur.REDRAW_STEP_M,
		"埋もれた毛を取り続けると層を描き直し、描いた面と実際の高さの差が %.2f mm より小さい (最大 %.3f mm)"
		% [FloorFur.REDRAW_STEP_M * 1000.0, widest * 1000.0])
	field.free()


## 部屋全体の道具のように 1 フレームに離れた所から多く取っても、層への反映と毛の置き直しを 1 フレームに決めた量までに
## 分け、残りは続くフレームで進み、終わると取った体積がすべて減り、毛が層の面に乗っているか (issue #243)
func _check_room_tool_spreads_over_frames() -> void:
	var field: Node3D = _make_floor(SEED, -1, ROOM_TOOL_DRAWN)
	_checker.root.add_child(field)
	var layer: FloorFur = _layer(field)
	var volume_before: float = _volume(layer)
	var lifts_before: Dictionary = _root_lifts(field, layer)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for _i: int in range(ROOM_TOOL_PICKS):
		field.remove_hair(field.get_hair_id_at_slot(0, rng.randi_range(0, ROOM_TOOL_DRAWN - 1)))
	var frames: int = 0
	var most_moved: int = 0
	var most_cuts: int = 0
	var cuts_before: int = layer._cuts[0].size()
	var heights: PackedFloat64Array = _root_heights(field)
	while not layer.is_settled() and frames < ROOM_TOOL_PICKS:
		await _checker.process_frame
		frames += 1
		var cuts_after: int = 0 if layer._cuts.is_empty() else layer._cuts[0].size()
		var now: PackedFloat64Array = _root_heights(field)
		var moved: int = 0
		for slot: int in range(now.size()):
			moved += int(now[slot] != heights[slot])
		most_moved = maxi(most_moved, moved)
		most_cuts = maxi(most_cuts, cuts_before - cuts_after)
		cuts_before = cuts_after
		heights = now
	_check(
		layer.is_settled() and most_cuts <= ROOM_TOOL_MAX_CUTS
		and most_moved > 0 and most_moved <= ROOM_TOOL_MAX_MOVED,
		"1 フレームに %d 本取っても、層への反映は 1 フレームに %d か所まで、毛の置き直しは %d 本までに分かれ、%d フレームで終わる (最多 %d か所・%d 本)"
		% [ROOM_TOOL_PICKS, ROOM_TOOL_MAX_CUTS, ROOM_TOOL_MAX_MOVED, frames, most_cuts, most_moved])
	print("1 フレームに %d 本取った後: %d フレームで反映・最多 %d か所・%d 本" % [
		ROOM_TOOL_PICKS, frames, most_cuts, most_moved])
	var lost: float = (volume_before - _volume(layer)) / layer._volume_per_hair
	var widest: float = 0.0
	for index: int in range(layer._heights.size()):
		widest = maxf(widest, absf(layer._surface[index] - layer._drawn_height(index)))
	# 毛ごとに違う、層の面から根元までの高さが、取る前と変わっていないか
	var lifts: Dictionary = _root_lifts(field, layer)
	var kept: int = 0
	var floating: int = 0
	for hair_id: int in lifts:
		if lifts_before.has(hair_id):
			kept += 1
			floating += int(absf(lifts[hair_id] - lifts_before[hair_id]) > 0.00001)
	_check(kept > ROOM_TOOL_DRAWN / 2 and floating == 0,
		"反映し終えると、取らずに残った毛 %d 本の根元が、取る前と同じく層の面に乗っている (ずれた %d 本)" % [kept, floating])
	_check(absf(lost - ROOM_TOOL_PICKS) < 0.01 and widest < FloorFur.REDRAW_STEP_M,
		"反映し終えると、取った %d 本分の体積が層から減り (%.3f 本分)、描いた面が層の高さにそろう"
		% [ROOM_TOOL_PICKS, lost])
	field.free()


## 層 layer の体積 (m3)
static func _volume(layer: FloorFur) -> float:
	var volume: float = 0.0
	for index: int in range(layer._heights.size()):
		volume += layer._heights[index] * layer._areas[index]
	return volume


## 描いている毛の根元の高さをスロットの順に並べたもの
static func _root_heights(field: Node3D) -> PackedFloat64Array:
	var heights := PackedFloat64Array()
	for transform: Transform3D in field._buckets[0]["transforms"]:
		heights.append(transform.origin.y)
	return heights


## 描いている毛の ID ごとの、層の面から根元までの高さ (m)
static func _root_lifts(field: Node3D, layer: FloorFur) -> Dictionary:
	var lifts: Dictionary = {}
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		var hair_id: int = field.get_hair_id_at_slot(0, slot)
		var root: Vector3 = field.get_hair_transform(hair_id).origin
		lifts[hair_id] = root.y - layer.height_at(root)
	return lifts


## 変える前と同じ形の保存データ (面ごと・色ごとの本数だけで、掘った場所を持たない) を、1,000 万本の屋敷で読み込めるか。
## 読み込んだ本数から作り直した床 (最初の本数より少ない) でも、取った毛の脇に次の毛が現れるか
func _check_old_save_digs() -> void:
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)
	var previous: Node = GameStateScript.new()
	previous.initialize_from_storage(
		TEST_SAVE_PATH,
		PackedStringArray(["--hair-count=%d" % MansionTuningScript.MAX_HAIR_COUNT])
	)
	var saved: Dictionary = previous.save_data.to_dict()
	var total: int = previous.get_total_remaining_hairs()
	previous.free()
	var file: FileAccess = FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	_check(file != null and file.store_string(JSON.stringify(saved)), "1,000 万本の屋敷の保存データを書ける")
	if file == null:
		return
	file.close()
	var state: Node = GameStateScript.new()
	state.initialize_from_storage(TEST_SAVE_PATH)
	_check(
		state.loaded_from_save and total == MansionTuningScript.MAX_HAIR_COUNT
		and state.get_total_remaining_hairs() == total,
		"変える前と同じ形の 1,000 万本の屋敷の保存データを読み込める (残り %d 本)" % state.get_total_remaining_hairs(),
	)
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)
	var resumed: Node3D = _make_floor(SEED, FLOOR_COUNT * 2)
	var hair_id: int = resumed.get_hair_id_at_slot(0, 0)
	var root: Vector3 = resumed.get_hair_transform(hair_id).origin
	var shown: int = _pluck_and_find_new(resumed, hair_id)
	var next_root: Vector3 = resumed.get_hair_transform(shown).origin
	_check(
		_layer(resumed).visible and shown != HairFieldScript.INVALID_SLOT
		and Vector2(next_root.x - root.x, next_root.z - root.z).length() <= REVEAL_LIMIT_M,
		"保存した本数から作り直した床でも、取った毛の脇に次の毛が現れる",
	)
	resumed.free()
