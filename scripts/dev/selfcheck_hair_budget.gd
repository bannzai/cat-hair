extends RefCounted
## 1 本ずつ描く毛の本数の上限 (HairField.draw_budget) と埋もれた毛の検証スイート (scripts/dev/selfcheck.gd から呼ぶ)。
## 上限を小さくして、描く本数が上限で頭打ちになり、残り本数は埋もれた毛を含めて 1 本ずつ数え、描いている毛を消すと
## 埋もれた毛から描き足し、部屋ごとにかける道具が埋もれた毛からも取ることを確かめる (issue #65)。

## 毛を 1 本ずつ持って描くノードのスクリプト
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 層に取った分をすべて反映させる手順
const PilePick := preload("res://scripts/dev/floor_pile_pick.gd")
## 猫の毛の見た目 (毛 1 本の長さ)
const HairLook := preload("res://scripts/hair_look.gd")
## JSON 保存ストレージスクリプト (一時セーブファイルの後片付けに使う)
const SaveStorageScript := preload("res://scripts/state/save_storage.gd")
## 状態管理 autoload スクリプト
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 3D 屋敷構築ノードスクリプト
const MansionWorldScript := preload("res://scripts/mansion/mansion_world.gd")
## 手に持って使う道具の定義 (部屋ごとにかける道具の id)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## selfcheck が使う一時セーブファイルパス (GameState の初期化だけに使い、保存はしない)
const TEST_SAVE_PATH: String = "user://selfcheck_hair_budget_save_data.json"
## 毛の描画ベンチマーク (測る本数ごとの描く本数の上限の決め方)
const HairbenchScript := preload("res://scripts/dev/hairbench.gd")
## 屋敷の 1 フレームの時間のベンチマーク (組み直した後の本数の前提の判定)
const ScenebenchScript := preload("res://scripts/dev/scenebench.gd")
## 面の毛の色の id (白) を使う
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")
## 検証で使う小さな描く本数の上限 (100 本の面で、描く毛と埋もれた毛の両方を 1 本ずつ追って数えられる本数)
const SMALL_BUDGET: int = 10
## 厚みの境界を検査する床面の幅と奥行き (m)。
const FUR_FLOOR_SIZE := Vector2(2.0, 2.0)
## この床で毛の層が最も厚くなる本数。
const SATURATED_COUNT := ceili(FUR_FLOOR_SIZE.x * FUR_FLOOR_SIZE.y * FloorFur.FULL_DENSITY)
## 屋敷を組む検証で使う描く本数の上限。既定の屋敷 (4 部屋・物 16 個の四方の面と扉の開口の床で百数十の面。issue #133) の
## 全部の面に数本ずつ配られて描く毛が残り、吸引車が 1 面で触れる本数 (max_hairs) より描いている毛が少ない面ができて
## 埋もれた毛の経路を通る本数
const WORLD_BUDGET: int = 250
## 埋もれた毛が描いている毛より少ない屋敷の毛の本数 (描く上限 WORLD_BUDGET より 50 本多い)
const FEW_BURIED_HAIR_COUNT: int = WORLD_BUDGET + 50

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 描く本数の上限と埋もれた毛の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_hair_budget.gd").new()
	suite._checker = checker
	suite._check_loose_pile_space()
	suite._check_loose_root_hit()
	suite._check_group_counts_over_budget()
	suite._check_nearest_after_swap()
	suite._check_remove_refills_until_buried_runs_out()
	suite._check_hairs_waiting_to_disappear()
	suite._check_floor_fur_after_cleaning()
	suite._check_picks_and_drops_in_one_frame()
	suite._check_floor_fur_density_limits()
	suite._check_plucked_spot_stays_clear()
	suite._check_refill_on_tiny_surface()
	suite._check_add_and_remove_buried()
	suite._check_populate_over_budget_and_unlimited()
	# 同じ残り 12 万本でも、保存版と開始時の本数で再開できるかが変わる。
	suite._check_mansion_save(1, 120000, false, 9999999)
	suite._check_mansion_save(1, 9999999, false, 9999999)
	suite._check_mansion_save(2, 9999999, false, 9999999)
	suite._check_mansion_save(3, 9999999, true, 120000)
	suite._check_mansion_save(1, 120001, true, 120000)
	suite._check_mansion_save(2, 120000, true, 120000)
	suite._check_previous_default_save_continues()
	suite._check_vacuum_pack_in_old_save()
	suite._check_budget_boundary()
	suite._check_every_surface_with_hairs_is_drawn()
	suite._check_hair_ids_are_reused()
	suite._check_surfaces_over_budget()
	suite._check_remove_buried_out_of_range()
	# 埋もれた毛が十分にある屋敷と、描いている毛より少ない屋敷 (描き足しで先に尽きやすい) の両方で確かめる
	suite._check_room_tool_takes_buried(6000)
	suite._check_room_tool_takes_buried(FEW_BURIED_HAIR_COUNT)
	suite._check_robot_pick_takes_buried()
	suite._check_drop_on_fully_drawn_surface()
	suite._check_bench_budget_rules()


## 描く上限に収まる本数の床は、毛を塊にせず床から LooseHairPiles.LAYER_HEIGHT_M までの一様な層に重ねるか (issue #133)。
## 根元はどれも床の範囲に収まり、高さは層の厚みと毛を浮かせる高さ (毛の長さの半分) の和を超えない。床を 4 つに分けた
## どの区画にも 1/4 に近い本数がある
func _check_loose_pile_space() -> void:
	var field := HairFieldScript.new()
	field.draw_budget = 4000
	field.add_oriented_surface("floor", Transform3D.IDENTITY, FUR_FLOOR_SIZE, 1.0, [], true)
	field.populate_with_group_counts(
		_counts([PackedInt32Array([2000, 0, 0])]), HairFieldScript.DEFAULT_SEED
	)
	var quarters: PackedInt32Array = [0, 0, 0, 0]
	var inside: bool = true
	var top: float = 0.0
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		var root: Vector3 = field.get_hair_transform(field.get_hair_id_at_slot(0, slot)).origin
		inside = (
			inside and absf(root.x) <= FUR_FLOOR_SIZE.x * 0.5
			and absf(root.z) <= FUR_FLOOR_SIZE.y * 0.5
		)
		top = maxf(top, root.y)
		quarters[int(root.x > 0.0) + 2 * int(root.z > 0.0)] += 1
	var lift_limit: float = HairFieldScript.HairLook.HAIR_LENGTH_M * 0.5 + 0.002
	_check(inside and top <= LooseHairPiles.LAYER_HEIGHT_M + lift_limit,
		"描く上限に収まる床の毛は床の範囲に収まり、層の厚みより高く盛り上がらない (最高 %.3f m)" % top)
	var even: bool = true
	for count: int in quarters:
		even = even and absf(count - 500) < 100
	_check(even, "描く上限に収まる床の毛は塊にならず、床の 4 つの区画に同じくらいずつ重なる (%s)" % [quarters])
	_check(LooseHairPiles.LAYER_HEIGHT_M > MansionBuilder.SUIT_RACK_BASE_HEIGHT_M
		and FloorFur.LAYER_HEIGHT_M > MansionBuilder.SUIT_RACK_BASE_HEIGHT_M,
		"床の毛の層の厚み (1 本ずつ描く %.2f m・層の面 %.2f m) は床置きのスーツ掛けの台 (%.2f m) より厚い"
		% [
			LooseHairPiles.LAYER_HEIGHT_M, FloorFur.LAYER_HEIGHT_M,
			MansionBuilder.SUIT_RACK_BASE_HEIGHT_M,
		])
	field.free()
	var furniture := [{"inverse": Transform3D.IDENTITY, "half": Vector2.ONE}]
	_check(not LooseHairPiles.is_excluded(Vector3(1.1, 0, 0), furniture)
		and LooseHairPiles.is_excluded(Vector3(1.1, 0, 0), furniture, 0.2)
		and not LooseHairPiles.is_excluded(Vector3(1.21, 0, 0), furniture, 0.2),
		"家具から 10 cm の所は家具の範囲の外で、余白 20 cm を足すと 21 cm 離れた所から外になる")


## 高さ 12.5 cm の根元を真上から狙い、手がちょうど届く距離と照準の幅の内外を確かめる。
func _check_loose_root_hit() -> void:
	var root := Vector3(0, 0.125, 0)
	var eye := root + Vector3.UP
	var transforms: Array[Transform3D] = [Transform3D(Basis.IDENTITY, root)]
	var nearby := HairNearby.new()
	nearby.put(0, root)
	var bucket := {"transforms": transforms, "nearby": nearby}
	_check(LooseHairPiles.first_root(bucket, eye, Vector3.DOWN, 1.0, 0) == root
		and LooseHairPiles.first_root(bucket, eye, Vector3.DOWN, 0.999, 0) == Vector3.INF,
		"1 m 先の根元は到達距離 1 m で拾え、1 mm 届かなければ拾えない")
	_check(LooseHairPiles.first_root(bucket, eye + Vector3.RIGHT * 0.011,
		Vector3.DOWN, 1.1, 0) == root
		and LooseHairPiles.first_root(bucket, eye + Vector3.RIGHT * 0.013,
			Vector3.DOWN, 1.1, 0) == Vector3.INF,
		"根元から 11 mm の照準は当たり、13 mm の照準は外れる")


## 表面ごとの色の系統の本数の列を、populate_with_group_counts が受け取る型付きの配列にして返す
static func _counts(rows: Array) -> Array[PackedInt32Array]:
	var typed: Array[PackedInt32Array] = []
	typed.assign(rows)
	return typed


## 同じ種と描画枠で床の毛を置く。埋もれた本数だけを変えて、掃除の途中と再読み込みした時の形を比べる。
static func _make_floor_with_buried(
	buried: int, initial_buried: int = -1, floor_fur: bool = true
) -> Node3D:
	var field := HairFieldScript.new()
	field.draw_budget = 256
	field.add_oriented_surface("floor", Transform3D.IDENTITY, FUR_FLOOR_SIZE, 1.0, [], floor_fur)
	field.populate_with_group_counts(_counts([PackedInt32Array([field.draw_budget + buried, 0, 0])]),
		HairFieldScript.DEFAULT_SEED,
		PackedInt32Array([field.draw_budget + initial_buried])
		if initial_buried >= 0 else PackedInt32Array())
	return field


## 部屋全体にかける道具で半分掃除したとき、根元と照準が同じ残数のセーブから再開した形に一致するか。
func _check_floor_fur_after_cleaning() -> void:
	var field: Node3D = _make_floor_with_buried(SATURATED_COUNT)
	var removed := floori(SATURATED_COUNT * 0.5)
	var reloaded: Node3D = _make_floor_with_buried(SATURATED_COUNT - removed, SATURATED_COUNT)
	var before: Transform3D = field.get_hair_transform(field.get_hair_id_at_slot(0, 0))
	HairFieldScript.remove_buried_hairs(field, 0, HairFieldScript.HairColorGroup.WHITE, removed)
	PilePick.settle(field.get_child(0).get_child(0))
	_check(
		field.get_hair_transform(field.get_hair_id_at_slot(0, 0)).origin.y < before.origin.y
		and _same_floor_roots_and_hits(field, reloaded),
		"部屋全体から回収すると、毛の根元と傾きと照準が、同じ本数で再開した山に一致する",
	)
	field.free()
	reloaded.free()


## 同じ描画フレーム内で回収と猫の補充が交互に起き、初期本数に戻れば、山の体積も全て戻る。
func _check_picks_and_drops_in_one_frame() -> void:
	var field := _make_floor_with_buried(SATURATED_COUNT)
	var fur: FloorFur = field.get_child(0).get_child(0)
	var bucket: Dictionary = field._buckets[0]
	var initial: int = field.get_surface_remaining_count(0)
	var full: PackedVector3Array = fur.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var first_pick := Vector3(-0.6, 0, -0.6)
	fur.change_count(first_pick, 100, initial - 100, bucket)
	fur.change_count(Vector3(0.6, 0, 0.6), -100, initial, bucket)
	fur.change_count(Vector3(0.6, 0, -0.6), 100, initial - 100, bucket)
	fur.change_count(first_pick, -100, initial, bucket)
	PilePick.settle(fur)
	var restored: PackedVector3Array = fur.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var same: bool = true
	for i: int in range(full.size()):
		if not is_equal_approx(restored[i].y, full[i].y):
			same = false
	_check(same, "別々の房で回収と補充が交互に起きても、初期本数なら全頂点が元の高さに戻る")
	field.free()


## 層が床下に隠れる最少の本数と、層が最も厚くなる本数を超えた側で、毛の根元と照準の当たる高さを確かめる。
func _check_floor_fur_density_limits() -> void:
	var bare: Node3D = _make_floor_with_buried(0, -1, false)
	var one: Node3D = _make_floor_with_buried(1)
	var layer: FloorFur = one.get_child(0).get_child(0) as FloorFur
	_check(layer != null and not layer.visible and _same_floor_roots_and_hits(one, bare),
		"埋もれた毛が 1 本の層は床の下に隠れ、各根元と照準の交点は裸の床と一致する")
	one.free()
	bare.free()
	var full: Node3D = _make_floor_with_buried(SATURATED_COUNT)
	# 1 本だけ超えた場合と、厚みの丸め幅を十分に超えた場合の両方で飽和を確かめる。
	for buried: int in [SATURATED_COUNT + 1, SATURATED_COUNT * 2]:
		var extra: Node3D = _make_floor_with_buried(buried)
		_check(_same_floor_roots_and_hits(extra, full),
			"埋もれた毛が %d 本の床は、飽和する %d 本の床と各根元・照準の交点が一致する"
			% [buried, SATURATED_COUNT])
		extra.free()
	full.free()


## 同じ種の床どうしで、各毛の姿勢と、その真上から狙ったときの表面の交点が一致するか。
static func _same_floor_roots_and_hits(actual: Node3D, expected: Node3D) -> bool:
	var slots: int = expected.get_surface_visible_instance_count(0)
	if slots == 0 or actual.get_surface_visible_instance_count(0) != slots:
		return false
	for slot: int in range(slots):
		var hair_id: int = expected.get_hair_id_at_slot(0, slot)
		var pose: Transform3D = expected.get_hair_transform(hair_id)
		if not pose.is_equal_approx(actual.get_hair_transform(hair_id)):
			return false
		var eye: Vector3 = pose.origin + Vector3.UP
		var hit: Dictionary = actual.intersect_surfaces(eye, Vector3.DOWN, 2.0)
		var target: Dictionary = expected.intersect_surfaces(eye, Vector3.DOWN, 2.0)
		if hit.is_empty() or target.is_empty() or not hit["point"].is_equal_approx(target["point"]):
			return false
	return true


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 2 面 (毛の本数 0 の面を含む) の field を作り、白 30・黒 30・三毛 40 本を 1 面目に置く (上限 SMALL_BUDGET)
static func _make_field() -> Node3D:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = SMALL_BUDGET
	field.add_oriented_surface("floor", Transform3D.IDENTITY, Vector2(2.0, 2.0), 1.0)
	field.add_oriented_surface(
		"rug", Transform3D(Basis.IDENTITY, Vector3(5.0, 0.0, 0.0)), Vector2(1.0, 1.0), 1.0
	)
	var counts: Array[PackedInt32Array] = [PackedInt32Array([30, 30, 40]), PackedInt32Array([0, 0, 0])]
	field.populate_with_group_counts(counts, 3)
	return field


## 末尾の毛が空きスロットへ移り、埋もれた毛も描き足された後の探索を全件の距離順と照合する。
func _check_nearest_after_swap() -> void:
	var field := HairFieldScript.new()
	field.draw_budget = 48
	field.add_oriented_surface("floor", Transform3D.IDENTITY, Vector2(6, 6), 1.0)
	field.populate_with_group_counts(_counts([PackedInt32Array([40, 40, 40])]), 3)
	field.remove_hair(field.get_hair_id_at_slot(0, 0))
	var roots_match: bool = true
	var distant := Vector3(10, 0, 10)
	var sorted_white: Array[Vector2] = []
	var white: int = HairFieldScript.HairColorGroup.WHITE
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		var hair_id: int = field.get_hair_id_at_slot(0, slot)
		var root: Vector3 = field.get_hair_transform(hair_id).origin
		roots_match = roots_match and (
			field.find_hairs_near(0, root, 0.0, 1) == PackedInt32Array([hair_id])
		)
		if HairFieldScript.classify_hair_color(field.get_hair_color(hair_id)) == white:
			sorted_white.append(Vector2(root.distance_squared_to(distant), hair_id))
	_check(roots_match, "スロットの入れ替え後も、根元ではそこにある 1 本を返す")
	sorted_white.sort()
	for count: int in [1, 8, 9]:
		var expected := PackedInt32Array()
		for i: int in range(count):
			expected.append(int(sorted_white[i].y))
		_check(field.find_hairs_near(0, distant, INF, count, true, white)
			== expected, "近くに毛が無いときも白い毛 %d 本を距離順に返す" % count)
	field.free()
	_check_many_nearest_in_dense_surface()


## 毛の多い面で、距離の上限なしに掃除ロボットが 1 回に取るほどの本数を探しても、全件の距離順と同じ毛を返すか
func _check_many_nearest_in_dense_surface() -> void:
	var field := HairFieldScript.new()
	field.add_oriented_surface("floor", Transform3D.IDENTITY, Vector2(4, 4), 1.0)
	field.populate_with_group_counts(_counts([PackedInt32Array([2000, 100, 100])]), 3)
	var white: int = HairFieldScript.HairColorGroup.WHITE
	for point: Vector3 in [Vector3.ZERO, Vector3(1.9, 0.0, -1.9)]:
		var sorted_white: Array[Vector2] = []
		for slot: int in range(field.get_surface_visible_instance_count(0)):
			var hair_id: int = field.get_hair_id_at_slot(0, slot)
			if HairFieldScript.classify_hair_color(field.get_hair_color(hair_id)) == white:
				var root: Vector3 = field.get_hair_transform(hair_id).origin
				sorted_white.append(Vector2(root.distance_squared_to(point), hair_id))
		sorted_white.sort()
		# 近い所だけで足りる 9 本・200 本と、面全体を探す 1500 本
		for count: int in [9, 200, 1500]:
			var expected := PackedInt32Array()
			for i: int in range(count):
				expected.append(int(sorted_white[i].y))
			_check(
				field.find_hairs_near(0, point, INF, count, true, white) == expected,
				"毛の多い面で %s から白い毛 %d 本を距離順に返す" % [str(point), count],
			)
	field.free()


## 上限を超える本数を色の系統ごとに置くと、描くのは上限までで、残り本数と系統ごとの本数は置いた本数のままか
func _check_group_counts_over_budget() -> void:
	var field: Node3D = _make_field()
	var buried: PackedInt32Array = HairFieldScript.buried_group_counts(field, 0)
	_check(
		field.get_remaining_count() == 100
		and field.get_surface_remaining_count(0) == 100
		and field.get_surface_visible_instance_count(0) == SMALL_BUDGET
		and field.get_surface_visible_instance_count(1) == 0
		and buried[0] + buried[1] + buried[2] == 100 - SMALL_BUDGET
		and HairFieldScript.count_surface_groups(field, 0) == PackedInt32Array([30, 30, 40]),
		"上限 10 本で 100 本を置くと 10 本だけ描き、残り 100 本・系統ごとに白 30・黒 30・三毛 40 本のまま (描いている %d 本・埋もれた %s)"
		% [field.get_surface_visible_instance_count(0), str(buried)],
	)
	field.free()


## 部屋全体の道具が取り、画面から消えるのを待っている毛が、残り本数・毛の照会・手や道具で取れる毛に含まれず、2 度取られず、
## 画面から消えた後も残り本数が変わらないか
func _check_hairs_waiting_to_disappear() -> void:
	var field: Node3D = _make_field()
	var ids := PackedInt32Array()
	var groups_left: PackedInt32Array = HairFieldScript.count_surface_groups(field, 0)
	for slot: int in range(3):
		ids.append(field.get_hair_id_at_slot(0, slot))
		groups_left[HairFieldScript.classify_hair_color(field.get_hair_color(ids[slot]))] -= 1
	field._removal_queue.add(ids, field._id_to_surface)
	field._removal_queue.add(ids, field._id_to_surface)
	var found: PackedInt32Array = field.find_hairs_near(0, Vector3.ZERO, INF, 100)
	var takeable: PackedInt32Array = HairRemovalQueue.drawn_hairs(field, 0)["hair_ids"]
	var hidden: bool = true
	for hair_id: int in ids:
		if field.has_hair(hair_id) or found.has(hair_id) or takeable.has(hair_id):
			hidden = false
	_check(
		hidden and not field.remove_hair(ids[0])
		and found.size() == SMALL_BUDGET - 3 and takeable.size() == SMALL_BUDGET - 3
		and field.get_surface_visible_instance_count(0) == SMALL_BUDGET
		and field.get_remaining_count() == 97
		and HairFieldScript.count_surface_groups(field, 0) == groups_left,
		"取った 3 本は画面に残っていても、残り 97 本・色ごとの本数・取れる毛に含まれず、もう一度取れない",
	)
	field._remove_queued_hairs()
	_check(
		field._removal_queue.is_empty()
		and field.get_surface_visible_instance_count(0) == SMALL_BUDGET
		and field.get_remaining_count() == 97
		and HairFieldScript.count_surface_groups(field, 0) == groups_left,
		"取った 3 本が画面から消えると埋もれた毛から 3 本描き足し、残りは 97 本のまま",
	)
	field.free()


## 描いている毛を 1 本消すたびに残り本数が 1 減り、埋もれた毛がある間は描いている本数が変わらず、
## 埋もれた毛が尽きると描いている本数が減っていき、最後は 0 本になるか
func _check_remove_refills_until_buried_runs_out() -> void:
	var field: Node3D = _make_field()
	var first_id: int = field.get_hair_id_at_slot(0, 0)
	_check(
		field.remove_hair(first_id)
		and not field.has_hair(first_id)
		and field.get_remaining_count() == 99
		and field.get_surface_visible_instance_count(0) == SMALL_BUDGET,
		"描いている毛を 1 本消すと残り 99 本になり、埋もれた毛から 1 本描き足して 10 本のまま",
	)
	var counts_match: bool = true
	var visible_kept: bool = true
	for removed: int in range(2, 101):
		field.remove_hair(field.get_hair_id_at_slot(0, 0))
		var left: int = 100 - removed
		var groups: PackedInt32Array = HairFieldScript.count_surface_groups(field, 0)
		if field.get_remaining_count() != left or groups[0] + groups[1] + groups[2] != left:
			counts_match = false
		if field.get_surface_visible_instance_count(0) != mini(SMALL_BUDGET, left):
			visible_kept = false
	_check(
		counts_match and visible_kept and field.get_remaining_count() == 0
		and field.get_surface_visible_instance_count(0) == 0,
		"1 本ずつ 100 本消すと残り本数は 1 本ずつ減り、描いている本数は埋もれた毛が尽きるまで 10 本のまま、最後は 0 本",
	)
	field.free()


## 1 本ずつつまんだ直後、描き足す毛の根元が抜いた場所を埋めないか
func _check_plucked_spot_stays_clear() -> void:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = 1
	field.add_oriented_surface("seat", Transform3D.IDENTITY, Vector2(0.15, 0.15), 1.0)
	field.populate(100)
	var clear: bool = true
	for _index: int in range(99):
		var id: int = field.get_hair_id_at_slot(0, 0)
		var root: Vector3 = field.get_hair_transform(id).origin
		field.remove_hair(id)
		if root.distance_to(
			field.get_hair_transform(field.get_hair_id_at_slot(0, 0)).origin
		) < HairLook.HAIR_LENGTH_M:
			clear = false
	_check(clear, "抜いた位置から毛 1 本の長さの範囲には、次の毛の根元を描き足さない")
	field.free()


## 抜いた位置から毛の長さだけ離れられない面でも、上限回数で探索を終え、残った毛を描く。
func _check_refill_on_tiny_surface() -> void:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = 1
	field.add_oriented_surface("seat", Transform3D.IDENTITY,
		Vector2.ONE * HairLook.HAIR_LENGTH_M * 0.01, 1.0)
	field.populate(2)
	field.remove_hair(field.get_hair_id_at_slot(0, 0))
	_check(field.get_surface_visible_instance_count(0) == 1
		and field.get_surface_remaining_count(0) == 1, "小さい面でも埋もれた最後の毛を 1 本描く")
	field.free()


## 上限に達した面に猫が落とした毛は落とした所に描き、描いていた別の 1 本を埋もれた毛へ戻すか。毛の無い面には描くか。
## 埋もれた毛からは系統ごとに取れるか
func _check_add_and_remove_buried() -> void:
	var field: Node3D = _make_field()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var white_before: int = (
		HairFieldScript.count_surface_groups(field, 0)[HairFieldScript.HairColorGroup.WHITE]
	)
	var dropped_id: int = HairFieldScript.add_hair(
		field, 0, Vector3.ZERO, 0.1, HairFieldScript.HairColorGroup.WHITE, rng
	)
	var buried_after: PackedInt32Array = HairFieldScript.buried_group_counts(field, 0)
	_check(
		dropped_id >= 0 and field.has_hair(dropped_id)
		and field.get_hair_transform(dropped_id).origin.distance_to(Vector3.ZERO) < 0.2
		and field.get_remaining_count() == 101
		and field.get_surface_visible_instance_count(0) == SMALL_BUDGET
		and buried_after[0] + buried_after[1] + buried_after[2] == 100 - SMALL_BUDGET + 1
		and HairFieldScript.count_surface_groups(field, 0)[HairFieldScript.HairColorGroup.WHITE]
		== white_before + 1,
		"描く本数が上限の面に落とした白い毛は落とした所に描き、描いていた 1 本を埋もれた毛へ戻して 10 本のまま、残り 101 本・白が 1 本増える",
	)
	var drawn_id: int = HairFieldScript.add_hair(
		field, 1, Vector3(5.0, 0.0, 0.0), 0.1, HairFieldScript.HairColorGroup.BLACK, rng
	)
	_check(
		drawn_id >= 0 and field.has_hair(drawn_id)
		and field.get_surface_visible_instance_count(1) == 1 and field.get_remaining_count() == 102,
		"埋もれた毛の無い面に落とした毛は描く",
	)
	var calico_buried: int = HairFieldScript.buried_group_counts(field, 0)[
		HairFieldScript.HairColorGroup.CALICO
	]
	var removed: int = HairFieldScript.remove_buried_hairs(
		field, 0, HairFieldScript.HairColorGroup.CALICO, 1000
	)
	_check(
		removed == calico_buried and removed > 0
		and field.get_remaining_count() == 102 - removed
		and HairFieldScript.buried_group_counts(field, 0)[HairFieldScript.HairColorGroup.CALICO] == 0
		and HairFieldScript.remove_buried_hairs(field, 0, 99, 1) == 0
		and HairFieldScript.remove_buried_hairs(field, 9, 0, 1) == 0,
		"埋もれた三毛の毛を多めに取ると、ある本数 (%d 本) だけ取り、範囲外の系統・面からは取らない" % calico_buried,
	)
	field.free()


## 本数を表面の重みで分ける置き方でも描くのは上限までで、上限を外すと全部描くか
func _check_populate_over_budget_and_unlimited() -> void:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = SMALL_BUDGET
	field.add_oriented_surface("a", Transform3D.IDENTITY, Vector2(1.0, 1.0), 1.0)
	field.add_oriented_surface(
		"b", Transform3D(Basis.IDENTITY, Vector3(3.0, 0.0, 0.0)), Vector2(1.0, 1.0), 1.0
	)
	var placed: int = field.populate(100, 4)
	var groups_a: PackedInt32Array = HairFieldScript.count_surface_groups(field, 0)
	_check(
		placed == 100 and field.get_remaining_count() == 100
		and field.get_surface_visible_instance_count(0) == 5
		and field.get_surface_visible_instance_count(1) == 5
		and field.get_surface_remaining_count(0) == 50
		and groups_a[0] + groups_a[1] + groups_a[2] == 50,
		"上限 10 本で 100 本を 2 面に分けると、5 本ずつ描いて残りは 50 本ずつ",
	)
	field.draw_budget = 0
	field.populate(100, 4)
	_check(
		field.get_surface_visible_instance_count(0) == 50
		and HairFieldScript.buried_group_counts(field, 0) == PackedInt32Array([0, 0, 0]),
		"上限を外す (0) と全部描き、埋もれた毛は無い",
	)
	field.free()


## 総本数が上限ちょうどなら全部描き、上限 + 1 本なら上限まで描いて 1 本を埋もれた毛にするか
func _check_budget_boundary() -> void:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = SMALL_BUDGET
	field.add_oriented_surface("a", Transform3D.IDENTITY, Vector2(1.0, 1.0), 1.0)
	field.populate_with_group_counts(_counts([PackedInt32Array([SMALL_BUDGET, 0, 0])]), 6)
	var at_budget_buried: PackedInt32Array = HairFieldScript.buried_group_counts(field, 0)
	field.populate_with_group_counts(_counts([PackedInt32Array([SMALL_BUDGET + 1, 0, 0])]), 6)
	_check(
		at_budget_buried == PackedInt32Array([0, 0, 0])
		and field.get_surface_visible_instance_count(0) == SMALL_BUDGET
		and HairFieldScript.buried_group_counts(field, 0) == PackedInt32Array([1, 0, 0])
		and field.get_remaining_count() == SMALL_BUDGET + 1,
		"上限ちょうどの本数は全部描き、上限 + 1 本は上限まで描いて白 1 本を埋もれた毛にする",
	)
	field.free()


## 総本数が上限を超えても、毛のある面には 1 本以上の描く枠を配るか (比例だけで配ると本数の少ない面が 0 本になり、
## その面の毛を手でも狙った所にかける道具でも取れなくなる)。毛の無い面には配らず、配った本数は面の本数を超えないか
func _check_every_surface_with_hairs_is_drawn() -> void:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = SMALL_BUDGET
	field.add_oriented_surface("big", Transform3D.IDENTITY, Vector2(2.0, 2.0), 1.0)
	field.add_oriented_surface(
		"tiny", Transform3D(Basis.IDENTITY, Vector3(5.0, 0.0, 0.0)), Vector2(1.0, 1.0), 1.0
	)
	field.add_oriented_surface(
		"empty", Transform3D(Basis.IDENTITY, Vector3(9.0, 0.0, 0.0)), Vector2(1.0, 1.0), 1.0
	)
	field.populate_with_group_counts(
		_counts([
			PackedInt32Array([1000, 0, 0]), PackedInt32Array([0, 1, 0]), PackedInt32Array([0, 0, 0])
		]),
		8
	)
	_check(
		field.get_surface_visible_instance_count(1) == 1
		and field.get_surface_visible_instance_count(2) == 0
		and HairFieldScript.count_drawn_hairs(field) <= SMALL_BUDGET
		and field.get_surface_visible_instance_count(0) == SMALL_BUDGET - 1,
		"上限 10 本で 1,000 本の面と 1 本の面と 0 本の面に配ると、1 本の面に 1 本・0 本の面に 0 本・残り 9 本を大きい面に描く (%d / %d / %d)"
		% [
			field.get_surface_visible_instance_count(0),
			field.get_surface_visible_instance_count(1),
			field.get_surface_visible_instance_count(2),
		],
	)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	var dropped_id: int = HairFieldScript.add_hair(
		field, 2, Vector3(9.0, 0.0, 0.0), 0.1, HairFieldScript.HairColorGroup.WHITE, rng
	)
	_check(
		dropped_id >= 0 and field.has_hair(dropped_id)
		and field.get_surface_visible_instance_count(2) == 1
		and field.get_surface_remaining_count(2) == 1,
		"毛の無かった面に落とした毛は描き、その面の残りは 1 本",
	)
	field.free()


## 埋もれた毛から描き足し続けても、消した毛の ID を使い直して毛の ID が描く本数と ID_REUSE_DELAY の合計ほどで
## 頭打ちになるか。消した直後の ID は別の毛に付かないか。使い直し済みの列を詰めた後 (ID_REUSE_DELAY の 3 倍を消すと
## 20,001 本目で 1 回詰め、その後も約 1 万本を使い直す) も、描いている毛の ID が重ならず、ID から引いた表面と位置が
## 合うか。clear の後に置き直すと ID が 0 から振られるか
func _check_hair_ids_are_reused() -> void:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = SMALL_BUDGET
	field.add_oriented_surface("a", Transform3D.IDENTITY, Vector2(2.0, 2.0), 1.0)
	var removals: int = HairFieldScript.ID_REUSE_DELAY * 3
	field.populate_with_group_counts(_counts([PackedInt32Array([removals + SMALL_BUDGET, 0, 0])]), 5)
	var max_id: int = 0
	var fresh_id_kept_free: bool = true
	var ids_consistent: bool = true
	var removed_keys: Dictionary = {}
	var removed_ids: Dictionary = {}
	for _i: int in range(removals):
		var hair_id: int = field.get_hair_id_at_slot(0, 0)
		removed_keys[HairFieldScript.hair_key(field, hair_id)] = true
		removed_ids[hair_id] = true
		field.remove_hair(hair_id)
		if field.has_hair(hair_id):
			fresh_id_kept_free = false
		var seen: Dictionary = {}
		for slot: int in range(field.get_surface_visible_instance_count(0)):
			var drawn_id: int = field.get_hair_id_at_slot(0, slot)
			max_id = maxi(max_id, drawn_id)
			if seen.has(drawn_id) or not field.has_hair(drawn_id):
				ids_consistent = false
			seen[drawn_id] = true
	_check(
		fresh_id_kept_free and ids_consistent
		and max_id < SMALL_BUDGET + HairFieldScript.ID_REUSE_DELAY + 1
		and field.get_surface_visible_instance_count(0) == SMALL_BUDGET
		and field.get_remaining_count() == SMALL_BUDGET,
		"%d 本を 1 本ずつ消して描き足すと、消した直後の ID は別の毛に付かず、描いている毛の ID は重ならず、%d 未満に収まる (最大 %d)"
		% [removals, SMALL_BUDGET + HairFieldScript.ID_REUSE_DELAY + 1, max_id],
	)
	var reused_drawn: int = 0
	var same_key_as_removed: int = 0
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		var drawn_id: int = field.get_hair_id_at_slot(0, slot)
		if removed_ids.has(drawn_id):
			reused_drawn += 1
		if removed_keys.has(HairFieldScript.hair_key(field, drawn_id)):
			same_key_as_removed += 1
	_check(
		reused_drawn > 0 and same_key_as_removed == 0,
		"消した毛の ID を使い直して描いている毛 (%d 本) の hair_key は、どれも消した毛の鍵と違う (同じ鍵 %d 本。issue #173)"
		% [reused_drawn, same_key_as_removed],
	)
	field.populate_with_group_counts(_counts([PackedInt32Array([SMALL_BUDGET * 2, 0, 0])]), 5)
	var max_after_clear: int = 0
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		max_after_clear = maxi(max_after_clear, field.get_hair_id_at_slot(0, slot))
	_check(
		max_after_clear == SMALL_BUDGET - 1,
		"置き直すと毛の ID は 0 から振り直され、描いている %d 本の ID の最大は %d (実際 %d)"
		% [SMALL_BUDGET, SMALL_BUDGET - 1, max_after_clear],
	)
	field.free()


## 毛のある面の数が上限ちょうどの時と上限 + 1 の時も、各面に 1 本ずつ描き、残り本数はそのままか
## (上限 + 1 の時は描く本数が上限を 1 本超える)
func _check_surfaces_over_budget() -> void:
	for surface_count: int in [SMALL_BUDGET, SMALL_BUDGET + 1]:
		var field: Node3D = HairFieldScript.new()
		field.draw_budget = SMALL_BUDGET
		var rows: Array = []
		for index: int in range(surface_count):
			field.add_oriented_surface(
				"s%d" % index,
				Transform3D(Basis.IDENTITY, Vector3(float(index) * 3.0, 0.0, 0.0)),
				Vector2(1.0, 1.0),
				1.0,
			)
			rows.append(PackedInt32Array([5, 0, 0]))
		field.populate_with_group_counts(_counts(rows), 3)
		var each_drawn_once: bool = true
		for index: int in range(surface_count):
			if field.get_surface_visible_instance_count(index) != 1:
				each_drawn_once = false
		_check(
			each_drawn_once
			and HairFieldScript.count_drawn_hairs(field) == surface_count
			and field.get_remaining_count() == surface_count * 5,
			"上限 %d 本で毛 5 本の面が %d 面ある時、各面に 1 本ずつ描き (計 %d 本)、残りは %d 本のまま"
			% [SMALL_BUDGET, surface_count, HairFieldScript.count_drawn_hairs(field), surface_count * 5],
		)
		field.free()


## 全部の毛を描いている面 (埋もれた毛が無い) に落とした毛は、描いている毛を埋もれた毛へ戻さずに描き足すか
func _check_drop_on_fully_drawn_surface() -> void:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = SMALL_BUDGET
	field.add_oriented_surface("a", Transform3D.IDENTITY, Vector2(1.0, 1.0), 1.0)
	field.populate_with_group_counts(_counts([PackedInt32Array([0, SMALL_BUDGET, 0])]), 7)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	HairFieldScript.add_hair(field, 0, Vector3.ZERO, 0.1, HairFieldScript.HairColorGroup.WHITE, rng)
	_check(
		field.get_surface_visible_instance_count(0) == SMALL_BUDGET + 1
		and HairFieldScript.buried_group_counts(field, 0) == PackedInt32Array([0, 0, 0])
		and HairFieldScript.count_surface_groups(field, 0) == PackedInt32Array([1, SMALL_BUDGET, 0]),
		"埋もれた毛が無く描く枠ちょうどの面に落とした白い毛は描き足し、描いている毛は 11 本・埋もれた毛は 0 本",
	)
	field.free()


## 埋もれた毛を取る時、負や範囲外の面・系統からは取らないか
func _check_remove_buried_out_of_range() -> void:
	var field: Node3D = _make_field()
	_check(
		HairFieldScript.remove_buried_hairs(field, -1, 0, 1) == 0
		and HairFieldScript.remove_buried_hairs(field, 0, -1, 1) == 0
		and HairFieldScript.remove_buried_hairs(field, 0, HairFieldScript.HairColorGroup.size(), 1) == 0
		and HairFieldScript.remove_buried_hairs(field, 2, 0, 1) == 0
		and HairFieldScript.remove_buried_hairs(field, 0, 0, -5) == 0
		and field.get_remaining_count() == 100,
		"負の面・負の系統・範囲外の面と系統・負の本数では埋もれた毛を取らず、残りは 100 本のまま",
	)
	field.free()


## hair_count 本の屋敷の GameState を作る (お金は道具を買える額にする。保存はしない)
static func _make_budget_state(hair_count: int) -> Node:
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)
	var state: Node = GameStateScript.new()
	state.initialize_from_storage(
		TEST_SAVE_PATH, PackedStringArray(["--hair-count=%d" % hair_count])
	)
	state.save_data.building_progress.money = 100000
	return state


## 12 万本残った屋敷の保存版・開始時の本数を変えて保存し、実際の起動経路で状態を確かめる。
func _check_mansion_save(version: int, initial: int, resumes: bool, expected: int) -> void:
	var previous: Node = _make_budget_state(120000)
	var saved: Dictionary = previous.save_data.to_dict()
	saved["schema_version"] = version
	saved["tuning"]["hair_count"] = initial
	previous.free()
	var state: Node = _load_written_save(saved)
	if state == null:
		return
	_check(
		state.loaded_from_save == resumes and state.get_total_remaining_hairs() == expected
		and state.save_data.schema_version == SaveData.SCHEMA_VERSION,
		"版 %d・開始時 %d 本・残り 12 万本で起動後の再開可否 %s と残り %d 本" % [
			version, initial, resumes, expected,
		],
	)
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 前の既定の 99,999 本で始めた今の版の保存データを読み込むと、屋敷を作り直さず 99,999 本のまま続けられるか (issue #201)
func _check_previous_default_save_continues() -> void:
	var previous: Node = _make_budget_state(99999)
	var saved: Dictionary = previous.save_data.to_dict()
	previous.free()
	var state: Node = _load_written_save(saved)
	if state == null:
		return
	_check(
		int(saved["schema_version"]) == 4 and state.loaded_from_save
		and state.save_data.tuning.hair_count == 99999
		and state.get_total_remaining_hairs() == 99999 and state.get_money() == 100000,
		"版 4 の 99,999 本の屋敷を、開始時の本数・残り・所持金を変えずに続けられる (実際: 残り %d 本)"
		% state.get_total_remaining_hairs(),
	)
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 保存データの辞書 saved を TEST_SAVE_PATH に書き、実際の起動経路で読み込んだ GameState を返す。書けない時は null
func _load_written_save(saved: Dictionary) -> Node:
	var file: FileAccess = FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	_check(file != null, "保存ファイルを作れる")
	if file == null:
		return null
	_check(file.store_string(JSON.stringify(saved)), "保存データを書ける")
	file.close()
	var state: Node = GameStateScript.new()
	state.initialize_from_storage(TEST_SAVE_PATH)
	return state


## パックを足す前 (保存版 3) の保存データの掃除機は、消耗品の残りを 0 で保存していた。読み込むとパックの空きが
## 買った時の 25 回で始まり、そのまま吸えるか。粘着ローラーの紙・残りが 0 でない掃除機・今の版の一杯のパックは変えないか
func _check_vacuum_pack_in_old_save() -> void:
	var vacuum: StringName = ToolCatalogScript.TOOL_VACUUM
	var roller: StringName = ToolCatalogScript.TOOL_LINT_ROLLER
	var old_state: Node = _load_saved_tools(3, {vacuum: 0, roller: 0})
	var surface: SurfaceHair = null
	for candidate: SurfaceHair in old_state.save_data.building_progress.surface_hairs:
		if candidate.count_for_color(SurfaceHairScript.COLOR_WHITE) > 0:
			surface = candidate
			break
	_check(
		old_state.loaded_from_save
		and old_state.find_owned_tool(vacuum).consumable_count == 25
		and old_state.apply_tool_sweep(
			vacuum, {surface.surface_id: {SurfaceHairScript.COLOR_WHITE: 1}}
		) == 1
		and old_state.find_owned_tool(vacuum).consumable_count == 24,
		"保存版 3 で残り 0 の掃除機は、読み込むとパックの空きが 25 回で始まり、1 回吸うと毛が 1 本取れて 24 回になる",
	)
	_check(
		old_state.find_owned_tool(roller).consumable_count == 0,
		"保存版 3 で紙が 0 枚の粘着ローラーは、読み込んでも 0 枚のまま",
	)
	old_state.free()
	var partly_used: Node = _load_saved_tools(3, {vacuum: 7})
	_check(
		partly_used.loaded_from_save and partly_used.find_owned_tool(vacuum).consumable_count == 7,
		"保存版 3 で残り 7 回の掃除機 (パックを足した後に保存した物) は、読み込んでも 7 回のまま",
	)
	partly_used.free()
	var current: Node = _load_saved_tools(SaveData.SCHEMA_VERSION, {vacuum: 0})
	_check(
		current.loaded_from_save and current.find_owned_tool(vacuum).consumable_count == 0,
		"今の保存版で残り 0 (パックが一杯) の掃除機は、読み込んでも一杯のまま",
	)
	current.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 道具 (tool_id -> 消耗品の残り) を持った 6000 本の屋敷を保存版 version で保存し、実際の起動経路で読み込んだ GameState を返す
func _load_saved_tools(version: int, consumables_by_tool: Dictionary) -> Node:
	var previous: Node = _make_budget_state(6000)
	for tool_key: Variant in consumables_by_tool.keys():
		var owned: OwnedTool = OwnedTool.new()
		owned.tool_id = StringName(tool_key)
		owned.consumable_count = int(consumables_by_tool[tool_key])
		previous.save_data.building_progress.owned_tools.append(owned)
	var saved: Dictionary = previous.save_data.to_dict()
	saved["schema_version"] = version
	previous.free()
	return _load_written_save(saved)


## state の屋敷を、描く本数の上限 WORLD_BUDGET で組んだ MansionWorld を返す
static func _make_budget_world(state: Node) -> MansionWorld:
	var world: MansionWorld = MansionWorldScript.new()
	world.hair_draw_budget = WORLD_BUDGET
	world.rebuild(state.current_layout, state.save_data.building_progress)
	return world


## 面ごと・色ごとの残り本数が、全部の面で HairField と GameState で同じか
static func _surface_counts_match(state: Node, world: MansionWorld) -> bool:
	var hair_field: Node3D = world.get_hair_field()
	for surface_index: int in range(hair_field.get_surface_count()):
		var saved: SurfaceHair = state.save_data.building_progress.find_surface_hair(
			world.get_surface_def(surface_index).surface_id
		)
		var groups: PackedInt32Array = HairFieldScript.count_surface_groups(hair_field, surface_index)
		for group: int in range(groups.size()):
			if groups[group] != saved.count_for_color(SurfaceHairScript.STANDARD_COLORS[group]):
				return false
	return true


## 吸引車が埋もれた毛からも取る時、GameState と HairField の本数が面ごと・色ごとに合うか (hair_count 本の屋敷。FEW_BURIED_HAIR_COUNT 本では
## 埋もれた毛が描いている毛より少なく、描いている毛を先に消すと描き足しが計画した埋もれた毛を使い切る)
func _check_room_tool_takes_buried(hair_count: int) -> void:
	var state: Node = _make_budget_state(hair_count)
	var world: MansionWorld = _make_budget_world(state)
	var hair_field: Node3D = world.get_hair_field()
	var truck: StringName = ToolCatalogScript.TOOL_SUCTION_TRUCK
	state.save_data.building_progress.money = int(ToolCatalogScript.find_tool(truck)["price"])
	state.purchase(GameStateScript.PURCHASE_TOOL, truck)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	var drawn_before: int = HairFieldScript.count_drawn_hairs(hair_field)
	_check(
		drawn_before > 0 and drawn_before <= WORLD_BUDGET
		and hair_field.get_remaining_count() == hair_count,
		"描く本数の上限 %d 本で %d 本の屋敷を組むと、描くのは上限までで残りは %d 本 (描いている %d 本)"
		% [WORLD_BUDGET, hair_count, hair_count, drawn_before],
	)
	var plan: Dictionary = ToolController.plan_room_removal(
		world, state.current_layout.rooms[0].room_id, truck, 1, rng
	)
	var removed: int = state.apply_tool_sweep(truck, plan["counts_by_surface"])
	ToolController.apply_room_removal(world, plan)
	var visible_taken: int = (plan["removed_ids"] as PackedInt32Array).size()
	_check(
		removed > visible_taken and visible_taken > 0
		and hair_field.get_remaining_count() == state.get_total_remaining_hairs()
		and _surface_counts_match(state, world),
		"%d 本の屋敷で吸引車は描いている毛 (%d 本) より多い %d 本を取り、HairField の残り本数が面ごと・色ごとに GameState と同じ (%d / %d 本)"
		% [
			hair_count, visible_taken, removed,
			hair_field.get_remaining_count(), state.get_total_remaining_hairs(),
		],
	)
	world.free()
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 掃除ロボットが面の白い毛を全部 (描いている白と埋もれた白の合計) 取ると、白だけが 0 本になるか。埋もれた白をちょうど
## 使い切る本数なので、描いている毛を先に消すと描き足しが埋もれた白を先に使い、白が残る
func _check_robot_pick_takes_buried() -> void:
	var state: Node = _make_budget_state(6000)
	var world: MansionWorld = _make_budget_world(state)
	var hair_field: Node3D = world.get_hair_field()
	var white: int = HairFieldScript.HairColorGroup.WHITE
	var groups_before: PackedInt32Array = HairFieldScript.count_surface_groups(hair_field, 0)
	AutomationController.remove_picked_hairs(
		world, 0, SurfaceHairScript.COLOR_WHITE, groups_before[white], Vector3.ZERO
	)
	var groups_after: PackedInt32Array = HairFieldScript.count_surface_groups(hair_field, 0)
	_check(
		groups_before[white] > hair_field.get_surface_visible_instance_count(0)
		and groups_after[white] == 0
		and groups_after[HairFieldScript.HairColorGroup.BLACK]
		== groups_before[HairFieldScript.HairColorGroup.BLACK]
		and groups_after[HairFieldScript.HairColorGroup.CALICO]
		== groups_before[HairFieldScript.HairColorGroup.CALICO],
		"掃除ロボットが面の白 %d 本を全部取ると白は 0 本になり、黒・三毛は変わらない (取った後の白 %d 本)"
		% [groups_before[white], groups_after[white]],
	)
	world.free()
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## hairbench は 1,000,000 本までは全部描き 1,000,001 本からは既定の上限で描くか、scenebench の本数の前提の判定は
## 置いた本数が合い描いた本数が上限ちょうどまでの時だけ通るか。期待値の 1,000,000 本は issue #6 の要件の最大の本数
func _check_bench_budget_rules() -> void:
	_check(
		HairbenchScript.draw_budget_for(1000000) == 0
		and HairbenchScript.draw_budget_for(1000001) == HairFieldScript.DEFAULT_DRAW_BUDGET
		and HairbenchScript.draw_budget_for(10000000) == HairFieldScript.DEFAULT_DRAW_BUDGET,
		"hairbench は 1,000,000 本まで上限なし (0)、1,000,001 本と 10,000,000 本は既定の上限で描く",
	)
	_check(
		HairbenchScript.parse_counts("invalid", ScenebenchScript.DEFAULT_DRAW_BUDGETS)
		== ScenebenchScript.DEFAULT_DRAW_BUDGETS
		and HairbenchScript.parse_counts("", ScenebenchScript.DEFAULT_DRAW_BUDGETS)
		== ScenebenchScript.DEFAULT_DRAW_BUDGETS
		and HairbenchScript.parse_counts(" 5000 ", ScenebenchScript.DEFAULT_DRAW_BUDGETS)
		== [5000],
		"scenebench の上限の指定が無効・空なら scenebench の既定の上限を使い、正の数ならそれを使う",
	)
	_check(
		ScenebenchScript.is_budget_entry_ok(100, 100, 50, 50)
		and not ScenebenchScript.is_budget_entry_ok(100, 100, 51, 50)
		and not ScenebenchScript.is_budget_entry_ok(99, 100, 50, 50),
		"scenebench の本数の前提は、描いた本数が上限ちょうどなら通り、上限 + 1 本か置いた本数の不足なら通らない",
	)
