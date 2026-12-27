extends RefCounted
## 既定の屋敷の残数と床の毛の層、全部の毛を 1 本ずつ描ける本数の屋敷、開発者設定の上限の本数の屋敷の検証。

## 一度につまめる本数の強化。
const HandRulesScript := preload("res://scripts/hand/hand_rules.gd")
## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## Q で道具を持ち替える手順
const IntegrationHeldToolsScript := preload("res://scripts/dev/integration_held_tools.gd")
## 毛の描画・管理 (描く本数の上限の既定値)
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 掃除ロボットの色別の回収処理を再生する。
const PilePick := preload("res://scripts/dev/floor_pile_pick.gd")
## 全部の毛を 1 本ずつ描く屋敷の本数。前の既定の本数 (issue #97) で、保存データから続ける屋敷に残る
const LOOSE_HAIR_COUNT: int = 99999
## 道具を床にかける時の、粘着ローラーの半径の中に要る毛の本数 (取れる毛が出るだけの本数)
const MIN_HAIRS_IN_RANGE: int = 2
## 取りこぼしの抽選の乱数のシード (結果を固定する)
const TOOL_RNG_SEED: int = 20261127
## 塊を調べる床の区画の幅 (m)。20 cm では、通り道 (FloorDrift.PATH_LEVEL 0.5 倍) の区画の見込みが 7 本ほどで、塊の無い床
## でも偶然の多い区画が平均の 2.5 倍を超えた (issue #140。CI run 47710674492 で、最多の区画の中の 21 本が区画の中に散らばって
## いることを確かめた)。40 cm にして区画あたりの本数を 4 倍にし、偶然の揺れを小さくする
const PILE_CELL_M: float = 0.4
## 道具を買う時に持たせるお金 (粘着ローラーの値段より多い額)
const TEST_MONEY: int = 1000
## 脚の間が開いた物の下を狙う時に、物の縁から立つ所までの水平の距離 (m)。天板の下を見通せ、手の届く距離に収まる長さ
const OPEN_UNDER_STAND_M: float = 1.0

## 層の減り方を測る時の、部屋の毛を最初の本数から取った割合 (%)。80 は住人がご機嫌になる頃 (issue #237)
const THINNING_PERCENTS: PackedInt32Array = [0, 25, 50, 75, 80, 90]
## 住人がご機嫌になる頃 (80% を取った時) に、層の覆う割合から見積もった床板の見える広さの下限。過半が見えていれば、
## 手付かずの部屋 (0) と一目で見分けられる
const MIN_BARE_AT_HAPPY: float = 0.5
## 部屋全体の道具を使った後、1 フレームに床の毛の層へ反映する時間の上限 (ms)。GPU のある Mac で、1 度にまとめて反映した時は
## 382 ms、分けた後は最長 13 ms だった (issue #243)。遅い CI のランナーでも通るよう、分けた後の最長より大きく取る
const MAX_LAYER_FRAME_MS: float = 100.0
## 部屋全体の道具を使った後、1 フレームに画面から消す毛の本数の上限。1 本に平均約 14 μs かかるため、平均で 1 フレーム (17 ms) の
## 半分に収まる本数。1 度にまとめて消した時は 14,762 本で 202 ms だった (issue #246)
const MAX_REMOVED_PER_FRAME: int = 600

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null


## 既定の毛の本数の屋敷の検証をすべて実行する (main は既定の調整値で新しく始めたメインシーン)。
## 終わったら手に持ち替え、持たせたお金を 0 に戻す
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_default_count.gd").new()
	suite._checker = checker
	main.hand.allow_uncaptured_pluck = true
	main.tools.allow_uncaptured_use = true
	main.tools.set_rng_seed(TOOL_RNG_SEED)
	await checker.process_frame
	suite._verify_default_counts(main, game_state)
	await suite._verify_one_hair_drop(main)
	suite._verify_layer_thins(main, game_state)
	await suite._rebuild(game_state, MansionTuning.MAX_HAIR_COUNT)
	suite._verify_room_tool_frame_time(main, game_state.current_layout.rooms[0].room_id)
	await suite._rebuild(game_state, LOOSE_HAIR_COUNT)
	suite._verify_loose_counts(main, game_state)
	suite._verify_individual_piles(main)
	await suite._verify_individual_pluck(main, game_state)
	await suite._verify_fabric_tap(main)
	await suite._verify_roller_sweep(main, game_state)
	await suite._verify_grab_upgrade(main, game_state)
	suite._verify_empty_mansion(main, game_state)
	await suite._rebuild(game_state, MansionTuning.MAX_HAIR_COUNT)
	suite._verify_floor_piles(main, game_state.current_layout)
	await suite._verify_sheet_on_layer(main, game_state.current_layout.rooms[1])
	await suite._verify_layer_pluck(main, game_state)
	await suite._verify_bulk_pick(main, game_state)
	await suite._verify_aim_under_open_objects(main, game_state.current_layout)
	main.hand.allow_uncaptured_pluck = false
	main.tools.allow_uncaptured_use = false
	Input.action_release(HandController.ACTION_PLUCK)
	await IntegrationHeldToolsScript.select_with_q(checker, main, ToolCatalogScript.TOOL_HAND)
	game_state.save_data.building_progress.money = 0
	await checker.process_frame


## 部屋 room に出した粘着シートが、床の毛の層に埋もれず、頂点の間も含めて層の面より上にあるか
func _verify_sheet_on_layer(main: Node3D, room: MansionLayout.RoomDef) -> void:
	main.tools._show_sheet_trace(room)
	await _checker.process_frame
	await _checker.process_frame
	var film: MeshInstance3D = main.tools.get_trace().get_node("Film")
	var field: Node3D = main.mansion_world.get_hair_field()
	var lowest_gap: float = INF
	var highest_layer: float = 0.0
	var surface: TriangleMesh = film.mesh.generate_triangle_mesh()
	# 層の格子 (FloorFur.SPACING) の半分の間隔で、シートの頂点の間と層の頂点の近くも調べる
	var step: float = FloorFur.SPACING * 0.5
	# 光線が三角形の境目の真上を通って外れないよう、格子の線から半端な割合だけずらす
	var shift: float = 0.37
	for column: int in range(floori(room.size.x / step)):
		for row: int in range(floori(room.size.z / step)):
			var above: Vector3 = Vector3(
				(column + shift) * step - room.size.x * 0.5,
				room.size.y,
				(row + shift) * step - room.size.z * 0.5
			)
			var point: Vector3 = (
				film.global_transform
				* (surface.intersect_ray(above, Vector3.DOWN)["position"] as Vector3)
			)
			var layer: float = field.floor_height_at(point)
			lowest_gap = minf(lowest_gap, point.y - layer)
			highest_layer = maxf(highest_layer, layer)
	_check(
		highest_layer > 0.0 and lowest_gap > 0.0,
		"粘着シートが床の毛の層 (最高 %.3f m) の上に乗る (層との隙間の最小 %.3f m)" % [highest_layer, lowest_gap],
	)


## 脚の間が開いた物 (机・サイドボード) の真下の奥 (中心) の床を、物の縁から OPEN_UNDER_STAND_M 離れたどこかの脇に立って
## 照準で狙えるか (下に入れた毛を手で取り切れる。issue #140)。種類 (MansionBuilder.OPEN_UNDER_KINDS) ごとに最初の 1 つを調べる
func _verify_aim_under_open_objects(main: Node3D, layout: MansionLayout) -> void:
	var player: FirstPersonPlayer = main.get_node("Player")
	var field: Node3D = main.mansion_world.get_hair_field()
	var checked: Dictionary[StringName, bool] = {}
	for obj: MansionLayout.ObjectDef in layout.objects:
		if not MansionBuilder.OPEN_UNDER_KINDS.has(obj.object_kind) or checked.has(obj.object_kind):
			continue
		var under := Vector3(obj.position.x, field.floor_height_at(obj.position), obj.position.z)
		var aimed: bool = false
		for side: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
			var outward: Vector3 = Basis(Vector3.UP, obj.rotation_y) * side
			var half: float = absf(side.x) * obj.size.x * 0.5 + absf(side.z) * obj.size.z * 0.5
			player.set_spawn(obj.position + outward * (half + OPEN_UNDER_STAND_M), 0.0)
			await _checker.physics_frame
			await _checker.physics_frame
			player.look_at_point(under)
			await _checker.physics_frame
			var target: Dictionary = main.hand.aim_target()
			if (
				not target.is_empty()
				and layout.surfaces[target["surface_index"]].surface_type == MansionLayout.SURFACE_FLOOR
				and (target["point"] as Vector3).distance_to(under) < 0.1
			):
				aimed = true
				break
		_check(aimed, "%s の真下の奥の床を、脇に立って照準で狙える" % obj.object_id)
		checked[obj.object_kind] = true
	_check(checked.size() == MansionBuilder.OPEN_UNDER_KINDS.size(),
		"脚の間が開いた物の種類ごとに真下を狙えるかを調べた (%s)" % [checked.keys()])


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 毛の本数だけを hair_count に変えた屋敷に作り直す (保存はしない)
func _rebuild(game_state: Node, hair_count: int) -> void:
	var tuning := MansionTuning.new()
	tuning.hair_count = hair_count
	game_state.apply_tuning_and_rebuild(tuning, false)
	await _checker.process_frame


## 新しく始めた屋敷の残数と HUD が既定の 9,999,999 本で、部屋の床がどれも毛の層で覆われて見えるか (issue #201)
func _verify_default_counts(main: Node3D, game_state: Node) -> void:
	var field: Node3D = main.mansion_world.get_hair_field()
	_check(game_state.get_total_remaining_hairs() == 9999999
		and field.get_remaining_count() == 9999999
		and main.remaining_hair_label.text.contains("9,999,999"),
		"新しく始めた屋敷の残数と HUD が 9,999,999 本で一致する")
	for room: MansionLayout.RoomDef in game_state.current_layout.rooms:
		var layer: FloorFur = field.get_node("HairSurface_%s_floor" % room.room_id).get_child(0)
		_check(layer.is_visible_in_tree() and layer.get_aabb().size.y > 0.0,
			"%s の床が毛の層で覆われて見える" % room.display_name)


## 既定の本数の床で 1 本取った時に、層の体積がちょうど 1 本分だけ減り、どの頂点も 1 本分の体積を 1 つの列から引いた
## 高さより大きく下がらないか (1 本で面が大きく削れた issue #93 の不具合を繰り返さない)。手で取る時と道具で取る時を調べる
func _verify_one_hair_drop(main: Node3D) -> void:
	var field: Node3D = main.mansion_world.get_hair_field()
	var layer: FloorFur = field.get_node(
		"HairSurface_%s" % main.mansion_world.get_surface_def(0).surface_id).get_child(0)
	var remaining: int = field.get_surface_remaining_count(0)
	var point: Vector3 = field.get_hair_transform(field.get_hair_id_at_slot(0, 0)).origin
	for dig: bool in [true, false]:
		var before: PackedFloat64Array = layer._heights.duplicate()
		layer.change_count(point, 1, remaining - 1, field._buckets[0], dig)
		await _checker.process_frame
		var lost: float = 0.0
		var deepest: float = 0.0
		var limit: float = 0.0
		for i: int in range(before.size()):
			var drop: float = before[i] - layer._heights[i]
			lost += drop * layer._areas[i]
			if drop > deepest:
				deepest = drop
				limit = layer._volume_per_hair / layer._areas[i]
		print("1 本取った時の層の変化 (%s): 最大 %.7f m、体積 %.4f 本分" % [
			"手" if dig else "道具", deepest, lost / layer._volume_per_hair])
		_check(absf(lost / layer._volume_per_hair - 1.0) < 0.001 and deepest <= limit * 1.001,
			"1 本取ると層が 1 本分の体積だけ減り、下がる高さは最大 %.7f m (1 本分は %.7f m)" % [deepest, limit])
		layer.change_count(point, -1, remaining, field._buckets[0])
		await _checker.process_frame


## 最初の部屋の毛を取るほど床の層の体積が減り、床板の見える広さの見積もりが増え続けるか (issue #237)
func _verify_layer_thins(main: Node3D, game_state: Node) -> void:
	var room: MansionLayout.RoomDef = game_state.current_layout.rooms[0]
	var layer: FloorFur = main.mansion_world.get_hair_field().get_node(
		"HairSurface_%s_floor" % room.room_id).get_child(0)
	var full_volume: float = _mesh_volume(layer)
	var last_volume: float = INF
	var last_bare: float = -1.0
	for percent: int in THINNING_PERCENTS:
		PilePick.clean_room(main, room.room_id, 1.0 - percent / 100.0)
		PilePick.settle(layer)
		var volume: float = _mesh_volume(layer)
		var bare: float = _bare_share(layer)
		print("部屋の毛を %d%% 取った時の層: 平均の厚み %.4f m、体積 %.1f%%、床板の見える広さの見積もり %.1f%%" % [
			percent, volume / layer._bounds.get_area(), 100.0 * volume / full_volume, 100.0 * bare])
		_check(volume < last_volume and bare > last_bare,
			"部屋の毛を %d%% 取ると、前の段階より層の体積が減り床板の見える広さの見積もりが増える" % percent)
		if percent == 0:
			_check(bare == 0.0, "新しく始めた部屋の床は、床板が透けず毛の層で覆われている")
		if percent == 80:
			_check(bare >= MIN_BARE_AT_HAPPY,
				"住人がご機嫌になる頃には、床の過半で床板が見える見積もりになる (%.1f%%)" % (100.0 * bare))
		last_volume = volume
		last_bare = bare


## 吸引車を部屋 room_id に 1 回かけた後、残り本数はすぐに減り、描いている毛は 1 フレームに MAX_REMOVED_PER_FRAME 本までずつ
## 画面から消え (issue #246)、床の毛の層への反映が 1 フレームに MAX_LAYER_FRAME_MS を超えて画面を止めないか (issue #243)
func _verify_room_tool_frame_time(main: Node3D, room_id: StringName) -> void:
	var field: Node3D = main.mansion_world.get_hair_field()
	var layer: FloorFur = field.get_node("HairSurface_%s_floor" % room_id).get_child(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = TOOL_RNG_SEED
	var plan: Dictionary = ToolController.plan_room_removal(
		main.mansion_world, room_id, ToolCatalogScript.TOOL_SUCTION_TRUCK, 0, rng)
	var picked: Array[Vector2i] = []
	for hair_id: int in plan["removed_ids"]:
		picked.append(HairFieldScript.hair_key(field, hair_id))
	var planned: int = 0
	for counts: Dictionary in (plan["counts_by_surface"] as Dictionary).values():
		for count: int in counts.values():
			planned += count
	var before: int = field.get_remaining_count()
	ToolController.apply_room_removal(main.mansion_world, plan)
	_check(before - field.get_remaining_count() == planned,
		"吸引車を 1 回かけると、毛が画面から消え終わるのを待たずに残り本数が取った %d 本だけ減る" % planned)
	var gone: int = _erased_count(field, picked)
	_check(gone <= MAX_REMOVED_PER_FRAME,
		"吸引車を 1 回かけたフレームに画面から消す毛は %d 本を超えない (%d 本中 %d 本)"
		% [MAX_REMOVED_PER_FRAME, picked.size(), gone])
	if gone > MAX_REMOVED_PER_FRAME:
		return
	var frames: int = 0
	var most_removed: int = 0
	var longest_removal_ms: float = 0.0
	var longest_ms: float = 0.0
	while gone < picked.size() or not layer.is_settled():
		var removal_started: int = Time.get_ticks_usec()
		field._remove_queued_hairs()
		longest_removal_ms = maxf(
			longest_removal_ms, (Time.get_ticks_usec() - removal_started) / 1000.0)
		var gone_now: int = _erased_count(field, picked)
		if gone_now == gone and gone < picked.size():
			break
		most_removed = maxi(most_removed, gone_now - gone)
		gone = gone_now
		var started: int = Time.get_ticks_usec()
		layer._apply_cuts()
		longest_ms = maxf(longest_ms, (Time.get_ticks_usec() - started) / 1000.0)
		frames += 1
	print("吸引車を 1 回かけた後: %d フレーム・1 フレームに最長で毛を消すのに %.1f ms・層の反映に %.1f ms"
		% [frames, longest_removal_ms, longest_ms])
	_check(gone == picked.size() and most_removed <= MAX_REMOVED_PER_FRAME
		and before - field.get_remaining_count() == planned,
		"取った毛 %d 本は 1 フレームに %d 本までずつ全部画面から消え、消え終わっても残り本数は変わらない (最多 %d 本・消えた毛 %d 本)"
		% [picked.size(), MAX_REMOVED_PER_FRAME, most_removed, gone])
	_check(frames > 0 and longest_ms <= MAX_LAYER_FRAME_MS,
		"吸引車を 1 回かけた後、層の反映は 1 フレームに %.0f ms を超えない (最長 %.1f ms)"
		% [MAX_LAYER_FRAME_MS, longest_ms])


## 毛の鍵 (HairField.hair_key) keys のうち、画面から消えた毛の本数。描き足した毛に使い直された ID も消えたと数える
static func _erased_count(field: Node3D, keys: Array[Vector2i]) -> int:
	var erased: int = 0
	for key: Vector2i in keys:
		if field._id_to_slot[key.x] < 0 or HairFieldScript.hair_key(field, key.x) != key:
			erased += 1
	return erased


## 毛の積もる床のうち、床板の見える広さの割合の見積もり (0〜1)。頂点の色の不透明度 (毛が床を覆う割合) を面積で平均する。
## 材質は絵の明るさも使って画素を抜くため、描いた画素を数えた割合とは一致しない
static func _bare_share(layer: FloorFur) -> float:
	var colors: PackedColorArray = layer.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var bare: float = 0.0
	var total: float = 0.0
	for i: int in range(colors.size()):
		if layer._full_heights[i] > 0.0:
			total += layer._areas[i]
			bare += (1.0 - colors[i].a) * layer._areas[i]
	return bare / total


## 残数・HUD・各面の描画本数は同じか。期待値は issue #97 の本数 (LOOSE_HAIR_COUNT)。
func _verify_loose_counts(main: Node3D, game_state: Node) -> void:
	var hair_field: Node3D = main.mansion_world.get_hair_field()
	var drawn: int = HairFieldScript.count_drawn_hairs(hair_field)
	_check(game_state.get_total_remaining_hairs() == 99999 and drawn == 99999
		and hair_field.get_remaining_count() == 99999
		and main.remaining_hair_label.text.contains("99,999"),
		"全部の毛を 1 本ずつ描く屋敷の残数・描画本数・HUD が 99,999 本で一致する (描画 %d 本)" % drawn)
	for layer: MeshInstance3D in hair_field.find_children("*", "MeshInstance3D", true, false):
		_check(not (layer is FloorFur and layer.is_visible_in_tree()), "床に山の面が見えない")

	var floor_surface: MansionLayout.SurfaceDef = game_state.current_layout.surfaces[0]
	var footprints: Array[Dictionary] = MansionWorld._object_footprints_in_room(
		game_state.current_layout, floor_surface)
	for obj: MansionLayout.ObjectDef in game_state.current_layout.objects:
		if obj.object_kind != MansionLayout.OBJECT_SUIT_RACK:
			continue
		var model: Node3D = main.mansion_world.get_node("ObjectsRoot/" + String(obj.object_id))
		_check(model.has_node("WallHook") == obj.wall_mounted
			and model.has_node("Base") != obj.wall_mounted and model.has_node("Pole") != obj.wall_mounted,
			"壁掛けの上着にはフック、床置きの上着には台と支柱がある")
		if obj.wall_mounted:
			var covers_floor: bool = false
			for footprint: Dictionary in footprints:
				var inverse: Transform3D = footprint["inverse"]
				if inverse.affine_inverse().origin.is_equal_approx(obj.position):
					covers_floor = true
			_check(not covers_floor, "壁掛けのスーツの真下には床の毛を置ける")


## 玄関ホールの床の毛が塊にならず、床から層に重なるか (issue #133)。根元はどれも床から、吹きだまりで厚くした層の上端と
## 毛を浮かせる高さの和より低い。PILE_CELL_M 四方ごとの本数を吹きだまりの倍率 (FloorDrift。issue #135。横に流した分を含めた
## 見込み _expected_shape) で割ったばらつきが、
## 塊のある床 (区画の本数が平均の数倍) より小さい
func _verify_individual_piles(main: Node3D) -> void:
	var field: Node3D = main.mansion_world.get_hair_field()
	var counts: Dictionary[Vector2i, int] = {}
	var highest := Vector3(0, -INF, 0)
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		var id: int = field.get_hair_id_at_slot(0, slot)
		var point: Vector3 = field.get_hair_transform(id).origin
		if point.y > highest.y:
			highest = point
		var cell := Vector2i((Vector2(point.x, point.z) / PILE_CELL_M).floor())
		counts[cell] = counts.get(cell, 0) + 1
	if highest.is_finite():
		var hit: Dictionary = field.intersect_surfaces(highest + Vector3.UP * 0.5, Vector3.DOWN, 0.6)
		_check(not hit.is_empty() and hit["surface_index"] == 0
			and (hit["point"] as Vector3).is_equal_approx(highest),
			"真上から一番高い毛を狙うと、その下に重なる毛より先に根元に当たる")
	var top: float = (
		LooseHairPiles.LAYER_HEIGHT_M * FloorDrift.LOOSE_SHAPE_MAX
		+ HairFieldScript.HairLook.HAIR_LENGTH_M * 0.5 + 0.002
	)
	_check(highest.y < top,
		"玄関ホールの床の毛の根元はどれも床から %.3f m 未満で、下に物の無い盛り上がりが無い (最高 %.3f m)"
		% [top, highest.y])
	var drift: FloorDrift = field._surfaces[0].get("drift")
	_check(drift != null, "玄関ホールの床に吹きだまりのむらがある")
	if drift == null:
		return
	var total: float = 0.0
	var densest: float = 0.0
	var densest_cell := Vector2i.ZERO
	for cell: Vector2i in counts:
		var area := Rect2(Vector2(cell) * PILE_CELL_M, Vector2.ONE * PILE_CELL_M)
		var even: float = counts[cell] / _expected_shape(drift, drift._bounds, area)
		total += even
		if even > densest:
			densest = even
			densest_cell = cell
	var mean: float = total / maxi(counts.size(), 1)
	_check(densest < mean * 2.5,
		"玄関ホールの床の 40 cm 四方の本数は吹きだまりの倍率どおりで塊が無い (倍率で割って最多 %.1f・平均 %.1f。"
		% [densest, mean] + "最多の区画 %s は %d 本・倍率 %.2f・区画の見込み %.2f)" % [
			densest_cell, counts.get(densest_cell, 0),
			drift.shape_at((Vector2(densest_cell) + Vector2.ONE * 0.5) * PILE_CELL_M),
			_expected_shape(
				drift, drift._bounds, Rect2(Vector2(densest_cell) * PILE_CELL_M, Vector2.ONE * PILE_CELL_M)
			),
		])


## 床 bounds の区画 cell (ワールド座標の XZ) の量の見込み。落ちた所に留まる割合は区画の中の 4 x 4 点の倍率の平均 (通り道や
## 人物の立つ所の縁のように、区画の中で倍率が急に変わる所を中心の 1 点で代表させないため)。横に流れる割合 (FloorDrift.scatter。
## issue #140) は、流れる距離の指数分布を 4 等分した各区間の中ほどの距離 × 8 方向から区画の中心へ流れ込むとみなし、その元の
## 倍率の平均から来る (元が床の外なら、外へ流れようとして留まった毛とみなして区画の平均を使う)
static func _expected_shape(drift: FloorDrift, bounds: Rect2, cell: Rect2) -> float:
	var here: float = 0.0
	for z: int in range(4):
		for x: int in range(4):
			here += drift.shape_at(cell.position + cell.size * (Vector2(x, z) + Vector2.ONE * 0.5) / 4.0)
	here /= 16.0
	var around: float = 0.0
	for quantile: int in range(4):
		var distance: float = minf(
			FloorDrift.SCATTER_MAX_M, -FloorDrift.SCATTER_MEAN_M * log(1.0 - (quantile + 0.5) / 4.0)
		)
		for step: int in range(8):
			var source: Vector2 = cell.get_center() + Vector2.RIGHT.rotated(TAU * step / 8.0) * distance
			around += drift.shape_at(source) if bounds.has_point(source) else here
	return lerpf(here, around / 32.0, FloorDrift.SCATTER_CHANCE)


## E で塊の上の毛を 1 本取った後、その他の全 ID の位置・向きと本数を照合する。
func _verify_individual_pluck(main: Node3D, game_state: Node) -> void:
	var field: Node3D = main.mansion_world.get_hair_field()
	var aimed: int = await HandAim.aim_at_floor_pile(_checker, main, 0.03)
	if aimed < 0:
		_check(false, "手の届く床の塊の上に照準が合う")
		return
	var target: Dictionary = main.hand.aim_target()
	_check(not target.is_empty() and (target["point"] as Vector3).y > 0.03,
		"照準が床板より高い所にある実際の毛に当たる")
	var survivors: Dictionary[int, Transform3D] = {}
	for surface: int in range(field.get_surface_count()):
		for slot: int in range(field.get_surface_visible_instance_count(surface)):
			var id: int = field.get_hair_id_at_slot(surface, slot)
			if id != aimed:
				survivors[id] = field.get_hair_transform(id)
	await _checker._press_physical_key(KEY_E)
	_check(not field.has_hair(aimed)
		and field.get_remaining_count() == 99998 and HairFieldScript.count_drawn_hairs(field) == 99998
		and game_state.get_total_remaining_hairs() == 99998
		and main.remaining_hair_label.text.contains("99,998"),
		"E で狙った毛が消え、描画本数と残数表示が 99,998 本になる")
	var unchanged: bool = true
	for id: int in survivors:
		if not field.has_hair(id) or field.get_hair_transform(id) != survivors[id]:
			unchanged = false
			break
	_check(unchanged, "つまんだ毛以外の全 ID が同じ場所と向きのまま残る")


## 全部の毛を 1 本ずつ描く屋敷を最後まで掃除すると、どの面にも描画中の毛が残らないか。
func _verify_empty_mansion(main: Node3D, state: Node) -> void:
	var field: Node3D = main.mansion_world.get_hair_field()
	for index: int in range(field.get_surface_count()):
		var count: int = field.get_surface_remaining_count(index)
		var center: Vector3 = main.mansion_world.get_surface_def(index).center
		_check(PilePick.robot_pick(main, index, center, count), "掃除ロボットが面の全色を取り切れる")
	_check(state.get_total_remaining_hairs() == 0 and HairFieldScript.count_drawn_hairs(field) == 0
		and field.get_remaining_count() == 0, "全部取り切ると屋敷の残数・描画本数が 0 になる")


## 実際に部屋を囲む壁から測り、2 部屋の床の層の厚みを検査する。層はわざと置いた毛の山 (issue #146) の外では壁際に
## 吹きだまっていちばん厚く (issue #135)、高い物の真下で 0 にし、床に置いた低い台を埋める (issue #133)
func _verify_floor_piles(main: Node3D, layout: MansionLayout) -> void:
	var field: Node3D = main.mansion_world.get_hair_field()
	var mounds: Array[Dictionary] = []
	for entry: Dictionary in field._surfaces:
		var drift: FloorDrift = entry.get("drift")
		if drift != null:
			mounds.append_array(drift.mounds())
	for room: MansionLayout.RoomDef in layout.rooms.slice(0, 2):
		var wall_x: float = room.center.x - room.size.x * 0.5 + MansionWorld.WALL_THICKNESS_M
		var edge := Vector3(wall_x + 0.05, 2, room.center.z + 1.0)
		var hit: Dictionary = field.intersect_surfaces(edge, Vector3.DOWN, 2.1)
		_check(not hit.is_empty() and (hit["point"] as Vector3).y > 0
			and layout.surfaces[hit["surface_index"]].room_id == room.room_id
			and layout.surfaces[hit["surface_index"]].surface_type == MansionLayout.SURFACE_FLOOR,
			"%s の壁の内面から 5 cm の床に毛が積もる" % room.display_name)
		# 頂点そのものを測り、床から浮かせた個々の毛の根元の高さを層に加えない。
		var layer: FloorFur = field.get_node("HairSurface_%s_floor" % room.room_id).get_child(0)
		var vertices: PackedVector3Array = layer.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var peak := Vector3.ZERO
		var thinnest: float = INF
		for vertex: Vector3 in vertices:
			if FloorMounds.rise_at(Vector2(vertex.x, vertex.z), mounds) > 0.0:
				continue
			if vertex.y > peak.y:
				peak = vertex
			if vertex.y > 0.0:
				thinnest = minf(thinnest, vertex.y)
		# 層の厚みは、物の無い所で吹きだまりの最大が通り道の最小の 2 倍以上ある (issue #135)。高い物の下の 0 は除く
		_check(peak.y >= thinnest * 2.0,
			"%s の床の層は一様でなく、いちばん厚い所 (%.3f m) が薄い所 (%.3f m) の 2 倍以上ある"
			% [room.display_name, peak.y, thinnest])
		var feet: Vector3 = main.automation._on_floor_fur(Vector3(peak.x, 0, peak.z))
		_check(is_equal_approx(feet.y, peak.y + layer.position.y),
			"%s の層の上を通る猫と掃除ロボットの足元が層の面と一致する" % room.display_name)
		var limit: float = FloorFur.LAYER_HEIGHT_M * (
			1.0 + FloorDrift.NOISE_GAIN + 2.0 * FloorDrift.WALL_GAIN + FloorDrift.OBJECT_GAIN
		)
		var inner: Vector2 = (
			Vector2(room.size.x, room.size.z) * 0.5 - Vector2.ONE * MansionWorld.WALL_THICKNESS_M
		)
		var offset: Vector2 = (Vector2(peak.x, peak.z) - Vector2(room.center.x, room.center.z)).abs()
		var from_wall: float = minf(inner.x - offset.x, inner.y - offset.y)
		_check(peak.y + layer.position.y <= limit + 0.0001 and peak.y > 0.0 and from_wall < 0.5,
			"%s の床の層は毛の山の外では壁際 (%.2f m) がいちばん厚く、%.2f m 以下 (最高 %.3f m)"
			% [room.display_name, from_wall, limit, peak.y + layer.position.y])
	_verify_layer_under_objects(main.mansion_world, field, layout)
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if String(surface.surface_id).ends_with(MansionBuilder.DOORWAY_SURFACE_SUFFIX):
			# 開口をまたぐ線 (2 部屋の床の面の間) の中ほどと、両端に近い所の層の高さ
			var across: Vector3 = (
				surface.basis.z if surface.extents.y < surface.extents.x else surface.basis.x
			)
			var covered: bool = true
			for t: float in [-0.45, 0.0, 0.45]:
				var span: float = minf(surface.extents.x, surface.extents.y)
				covered = covered and field.floor_height_at(surface.center + across * span * t) > 0.0
			_check(covered, "扉の開口 %s の床が毛の層で覆われ、床板の帯が無い" % surface.surface_id)
			# 開口と両側の部屋の床の層の高さがそろい、継ぎ目に段が無い (開口の外 0.3 m の所と比べる)
			var span_half: float = minf(surface.extents.x, surface.extents.y) * 0.5
			var middle: float = field.floor_height_at(surface.center)
			var flush: bool = true
			for side: float in [-1.0, 1.0]:
				var outside: Vector3 = surface.center + across * side * (span_half + 0.3)
				flush = flush and absf(field.floor_height_at(outside) - middle) < 0.005
			_check(flush, "扉の開口 %s と両側の部屋の床の層の高さがそろう" % surface.surface_id)
	var trader: Node3D = main.mansion_world.get_node("Trader")
	var feet: float = field.floor_height_at(trader.global_position)
	_check(feet > 0.0 and is_equal_approx(trader.global_position.y, feet),
		"買取業者は毛の層 (%.3f m) の上に立ち、毛に埋もれない (足元 %.3f m)" % [feet, trader.global_position.y])


## 床の層は、高い物 (ソファ等) の真下の中ほどで 0 になり、脚の間が開いた物 (机・サイドボード) の真下では 0 にならず、床に置いたスーツ掛けの台では
## 台より厚い層で台を埋めるか (毛が上から降り積もった形。issue #133)
func _verify_layer_under_objects(world: MansionWorld, field: Node3D, layout: MansionLayout) -> void:
	var tall_checked: bool = false
	var open_checked: bool = false
	var base_checked: bool = false
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.wall_mounted:
			continue
		var height: float = field.floor_height_at(obj.position)
		if MansionBuilder.OPEN_UNDER_KINDS.has(obj.object_kind):
			# 脚の間が開いた物 (机・サイドボード) の下には、奥ほど薄い層が積もる (issue #140)
			open_checked = true
			_check(height > 0.0, "%s の真下の床にも毛の層がある (%.3f m)" % [obj.object_id, height])
		elif MansionWorld.floor_height_of(obj) >= FloorFur.LAYER_HEIGHT_M and not tall_checked:
			tall_checked = true
			_check(is_zero_approx(height),
				"%s の真下の床には毛の層が無い (%.3f m)" % [obj.object_id, height])
		elif obj.object_kind == MansionLayout.OBJECT_SUIT_RACK and not base_checked:
			# 床置きのスーツ掛けの台 (柱の脇の台の上) の層の高さを、台の上面と比べる
			base_checked = true
			var on_base: Vector3 = obj.position + Basis(Vector3.UP, obj.rotation_y) * Vector3(
				obj.size.x * 0.4, 0.0, 0.0
			)
			var layer_on_base: float = field.floor_height_at(on_base)
			_check(layer_on_base > MansionBuilder.SUIT_RACK_BASE_HEIGHT_M,
				"%s の台 (%.2f m) は毛の層 (%.3f m) に埋もれ、台が毛の上に出ない"
				% [obj.object_id, MansionBuilder.SUIT_RACK_BASE_HEIGHT_M, layer_on_base])
	_check(tall_checked, "床に置いた高い物の真下を測れる")
	_check(open_checked, "床に置いた脚の間が開いた物の真下を測れる")
	_check(base_checked, "床に置いたスーツ掛けの台を測れる")
	_verify_hairs_over_carpet(world, field, layout)


## 層に埋もれた敷物の中ほどを真上から狙うと、照準は床の層の面に当たり、その近くに手でつまめる 1 本ずつの毛がある
## (敷物の上も層と同じく毛が積もり、上の毛を取れる。issue #133)
func _verify_hairs_over_carpet(world: MansionWorld, field: Node3D, layout: MansionLayout) -> void:
	var radius: float = HandRulesScript.grab_radius(MansionLayout.SURFACE_FLOOR, 0)
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.object_kind != MansionLayout.OBJECT_CARPET:
			continue
		var hit: Dictionary = field.intersect_surfaces(obj.position + Vector3.UP * 1.5, Vector3.DOWN, 2.0)
		var floor_hit: bool = (
			not hit.is_empty()
			and world.get_surface_def(hit["surface_index"]).surface_type == MansionLayout.SURFACE_FLOOR
		)
		var near: PackedInt32Array = (
			field.find_hairs_near(hit["surface_index"], hit["point"], radius, 1)
			if floor_hit else PackedInt32Array()
		)
		_check(floor_hit and not near.is_empty(),
			"層に埋もれた敷物 %s の上を狙うと床の層に当たり、%.2f m 以内に取れる毛がある (%d 本)"
			% [obj.object_id, radius, near.size()])
		return
	_check(false, "床に置いた敷物を測れる")


## 1,000 万本の屋敷で手で 1 本抜くと残り本数が 9,999,999 本になり、描いている毛の本数は変わらず、取った所から水平に
## 5 cm 以内に真下の毛が現れるか。同じ所から 100 本取ると、取った所の列だけが下がり、1 m 先の層の高さは変わらないか
## (issue #136)
func _verify_layer_pluck(main: Node3D, game_state: Node) -> void:
	var hair_field: Node3D = main.mansion_world.get_hair_field()
	var aimed: int = await HandAim.aim_at_floor_pile(_checker, main, FloorFur.LAYER_HEIGHT_M * 0.5)
	if aimed < 0:
		_check(false, "描画上限を超える屋敷で床の毛の層に照準を合わせて 1 本抜ける")
		return
	var drawn_before: int = HairFieldScript.count_drawn_hairs(hair_field)
	var point: Vector3 = hair_field.get_hair_transform(aimed).origin
	var floor_def: MansionLayout.SurfaceDef = main.mansion_world.get_surface_def(0)
	var layer: FloorFur = hair_field.get_node("HairSurface_%s" % floor_def.surface_id).get_child(0)
	var floor_count: int = hair_field.get_surface_remaining_count(0)
	var room_count: int = game_state.get_room_status(floor_def.room_id)["hair_count"]
	for room: MansionLayout.RoomDef in game_state.current_layout.rooms:
		_check(room_count >= int(game_state.get_room_status(room.room_id)["hair_count"]),
			"手で 100 本取る部屋は初期本数が最も多い")
	var near_height: float = layer.height_at(point)
	var far_point: Vector3 = point + Vector3.RIGHT
	var far_height: float = layer.height_at(far_point)
	var neighbors: PackedInt32Array = hair_field.find_hairs_near(0, point, 0.1, 16)
	var witness: int = -1
	var drawn_ids: Dictionary = {}
	for slot: int in range(hair_field.get_surface_visible_instance_count(0)):
		drawn_ids[hair_field.get_hair_id_at_slot(0, slot)] = true
	for neighbor: int in neighbors:
		# 取った毛と同じ列 (いちばん近い格子の頂点が同じ) の毛は、その頂点を含む三角形に乗り、列が下がると沈む
		var neighbor_root: Vector3 = hair_field.get_hair_transform(neighbor).origin
		if neighbor != aimed and layer.column_at(neighbor_root) == layer.column_at(point):
			witness = neighbor
			break
	var before_root := Vector3.ZERO
	var before_ground: float = 0.0
	if witness >= 0:
		before_root = hair_field.get_hair_transform(witness).origin
		before_ground = layer.height_at(before_root)
	await _checker._press_physical_key(KEY_E)
	var shown_root := Vector3.INF
	for slot: int in range(hair_field.get_surface_visible_instance_count(0)):
		var drawn: int = hair_field.get_hair_id_at_slot(0, slot)
		if not drawn_ids.has(drawn):
			shown_root = hair_field.get_hair_transform(drawn).origin
	_check(Vector2(shown_root.x - point.x, shown_root.z - point.z).length() <= 0.05,
		"1,000 万本の屋敷で床の毛を手で 1 本取ると、取った所から水平に 5 cm 以内に真下の毛が現れる (%s → %s)"
		% [point, shown_root])
	await _checker.process_frame
	if witness >= 0:
		var root_after: Vector3 = hair_field.get_hair_transform(witness).origin
		var drop: float = before_ground - layer.height_at(before_root)
		_check(drop > 0.0 and absf(before_root.y - root_after.y - drop) < 0.000001,
			"抜かなかった隣の毛も層の面と同じ距離だけ沈む")
	else:
		_check(false, "抜く毛の隣に層の面への追従を測れる毛がある")
	_check(near_height - layer.height_at(point) >
		far_height - layer.height_at(far_point),
		"取った毛の根元の層が 1 m 離れた所より先に下がる")
	_check(
		game_state.get_total_remaining_hairs() == MansionTuning.MAX_HAIR_COUNT - 1
		and hair_field.get_remaining_count() == MansionTuning.MAX_HAIR_COUNT - 1
		and not hair_field.has_hair(aimed)
		and HairFieldScript.count_drawn_hairs(hair_field) == drawn_before,
		"描画上限を超える屋敷で手で 1 本抜くと残り 9,999,999 本になり、描いている毛は埋もれた毛から描き足されて %d 本のまま (実際: 残り %d 本・描いている %d 本)"
		% [
			drawn_before,
			game_state.get_total_remaining_hairs(),
			HairFieldScript.count_drawn_hairs(hair_field),
		],
	)
	var taken: int = 0
	for _i: int in range(99):
		var target := Vector3(point.x, layer.height_at(point), point.z)
		var ids: PackedInt32Array = hair_field.find_hairs_near(0, target, 0.25, 1)
		if ids.is_empty():
			break
		var root: Vector3 = hair_field.get_hair_transform(ids[0]).origin
		taken += main.hand.pluck_at({"surface_index": 0, "point": root})
	await _checker.process_frame
	await _checker.process_frame
	var drop_100: float = near_height - layer.height_at(point)
	print("床の初期本数 %d、手で 100 本取った後の高低差 %.7f m" % [floor_count, drop_100])
	_check(taken == 99 and drop_100 > 0.0 and layer.height_at(far_point) == far_height,
		"同じ所から手で 100 本取ると取った所の層が下がり (%.5f m)、1 m 先の高さは変わらない" % drop_100)


## 壁掛けの上着とソファの毛は、根元に照準を合わせて 1 回押すと取れる。
func _verify_fabric_tap(main: Node3D) -> void:
	for kind: StringName in [MansionLayout.SURFACE_SUIT, MansionLayout.SURFACE_SOFA]:
		var hair: int = await HandAim.aim_at_first_room_hair(_checker, main, kind)
		var total: int = main.get_game_state().get_total_remaining_hairs()
		await _checker._press_physical_key(KEY_E)
		_check(hair >= 0 and not main.mansion_world.get_hair_field().has_hair(hair)
			and main.get_game_state().get_total_remaining_hairs() == total - 1,
			"%s の毛の根元を狙って押すと 1 本取れる" % kind)


## 粘着ローラーを買って床にかけると、取れた本数だけ残り本数が減るか
func _verify_roller_sweep(main: Node3D, game_state: Node) -> void:
	var roller: StringName = ToolCatalogScript.TOOL_LINT_ROLLER
	game_state.save_data.building_progress.money = TEST_MONEY
	main.open_tool_shop()
	await _checker.process_frame
	main.tool_shop_panel.get_tool_button(roller).pressed.emit()
	await _checker.process_frame
	main.close_tool_shop()
	await IntegrationHeldToolsScript.select_with_q(_checker, main, roller)
	if (
		await HandAim.aim_at_floor_hairs(
			_checker, main, float(ToolCatalogScript.find_tool(roller)["radius_m"]), MIN_HAIRS_IN_RANGE
		)
		< 0
	):
		_check(false, "99,999 本の屋敷で粘着ローラーをかける床の毛を狙える")
		return
	var hair_field: Node3D = main.mansion_world.get_hair_field()
	var total_before: int = game_state.get_total_remaining_hairs()
	var field_before: int = hair_field.get_remaining_count()
	var drawn_before: int = HairFieldScript.count_drawn_hairs(hair_field)
	var captured: Array[Dictionary] = []
	var on_used: Callable = func(result: Dictionary) -> void: captured.append(result)
	main.tools.tool_used.connect(on_used)
	await _checker.press_and_release_use()
	main.tools.tool_used.disconnect(on_used)
	var removed: int = int(captured[0]["removed"]) if not captured.is_empty() else 0
	# 届く半径の中の本数と 1 回に触れる上限を比べられるように、この屋敷 (LOOSE_HAIR_COUNT 本) での実測をログに残す
	print(
		"integration: 99,999 本の床で粘着ローラーを押した所の毛 %d 本 (1 回に触れる上限 %d 本)"
		% [
			int(captured[0]["in_range"]) if not captured.is_empty() else -1,
			int(ToolCatalogScript.find_tool(roller)["max_hairs"]),
		]
	)
	_check(
		removed > 0
		and total_before - game_state.get_total_remaining_hairs() == removed
		and field_before - hair_field.get_remaining_count() == removed
		and HairFieldScript.count_drawn_hairs(hair_field) == drawn_before - removed,
		"99,999 本の屋敷で粘着ローラーを床にかけると、取れた %d 本だけ残数と描画本数が減る (描画は元 %d 本、残り %d → %d 本)"
		% [removed, drawn_before, total_before, game_state.get_total_remaining_hairs()],
	)


## 一度につまめる本数を強化した時は、1 回押すと 2 本が取れる。
func _verify_grab_upgrade(main: Node3D, game_state: Node) -> void:
	game_state.set_hand_upgrade_level(HandRulesScript.UPGRADE_GRAB_COUNT, 1)
	main.tools.select_tool(ToolCatalogScript.TOOL_HAND)
	var radius: float = HandRulesScript.grab_radius(MansionLayout.SURFACE_FLOOR, 0)
	var aimed: int = await HandAim.aim_at_floor_hairs(_checker, main, radius, 2)
	var before: int = game_state.get_total_remaining_hairs()
	var field: Node3D = main.mansion_world.get_hair_field()
	var drawn_before: int = HairFieldScript.count_drawn_hairs(field)
	await _checker._press_physical_key(KEY_E)
	_check(aimed >= 0 and game_state.get_total_remaining_hairs() == before - 2
		and field.get_remaining_count() == before - 2
		and HairFieldScript.count_drawn_hairs(field) == drawn_before - 2,
		"つまめる本数を 1 段強化すると 1 回の押下で 2 本取れる")
	game_state.set_hand_upgrade_level(HandRulesScript.UPGRADE_GRAB_COUNT, 0)



## 床の層の一番高い所の近くから、掃除ロボットで半分、次に全部を取る。
func _verify_bulk_pick(main: Node3D, state: Node) -> void:
	var field: Node3D = main.mansion_world.get_hair_field()
	var surface: MansionLayout.SurfaceDef = main.mansion_world.get_surface_def(0)
	var layer: FloorFur = field.get_node("HairSurface_%s" % surface.surface_id).get_child(0)
	var vertices: PackedVector3Array = layer.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var peak := Vector3.ZERO
	for vertex: Vector3 in vertices:
		if layer.height_at(vertex) > layer.height_at(peak):
			peak = vertex
	var height_before_pick: float = layer.height_at(peak)
	var volume_before_pick: float = _mesh_volume(layer)
	var initial: int = state.automation.get_initial_surface_hairs(surface.surface_id)
	var left: int = field.get_surface_remaining_count(0)
	var half := floori(initial * 0.5)
	_check(PilePick.robot_pick(main, 0, peak, left - half), "ロボットが床の残りをちょうど半分にする")
	PilePick.settle(layer)
	var drop := height_before_pick - layer.height_at(peak)
	var volume_ratio := _mesh_volume(layer) / volume_before_pick
	print("ロボット回収後の高低差 %.5f m、残り体積の割合 %.7f" % [drop, volume_ratio])
	_check(drop > 0.0 and absf(volume_ratio - float(half) / left) < 0.0001,
		"半分取るとその所の層が下がり、層の体積が床の残り本数の割合に一致する (%.4f m 下がる)" % drop)
	_check(PilePick.robot_pick(main, 0, peak, half), "ロボットが床の最後の 1 本まで回収できる")
	await _checker.process_frame
	await _checker.process_frame
	var flat: bool = true
	for vertex: Vector3 in vertices:
		if layer.height_at(vertex) != 0.0:
			flat = false
	_check(flat and not layer.visible, "取り切った床ではどの三角形の高さも 0 になり層が消える")
	var trader: Node3D = main.mansion_world.get_node("Trader")
	_check(surface.room_id == main.get_game_state().current_layout.rooms[0].room_id
		and is_zero_approx(trader.global_position.y),
		"買取業者の立つ部屋の床の毛を取り切ると、買取業者は床に下りて宙に浮かない (足元 %.3f m)"
		% trader.global_position.y)


## 描画メッシュの三角形の底面積と平均高さから体積 (m³) を独立に測る。
static func _mesh_volume(layer: FloorFur) -> float:
	var arrays: Array = layer.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var volume: float = 0.0
	for i: int in range(0, indices.size(), 3):
		var a: Vector3 = vertices[indices[i]]
		var b: Vector3 = vertices[indices[i + 1]]
		var c: Vector3 = vertices[indices[i + 2]]
		var area: float = absf((b - a).cross(c - a).y) * 0.5
		volume += area * (maxf(a.y, 0) + maxf(b.y, 0) + maxf(c.y, 0)) / 3.0
	return volume
