extends RefCounted
## 既定の毛の本数 (9,999,999 本) で新しく始めた屋敷の入力統合テスト (scripts/dev/integration.gd から呼ぶ)。
## 1 本ずつ描く毛は描く本数の上限 (HairField.DEFAULT_DRAW_BUDGET) までで、残りは埋もれた毛として数だけ持つ。
## その屋敷で手で 1 本抜くと残り本数が 9,999,998 本になり、描いている毛の本数は埋もれた毛から描き足されて変わらないこと、
## 粘着ローラーを床にかけると取れた本数だけ残り本数が減ることを確かめる (issue #65)。

## 一度につまめる本数の強化。
const HandRulesScript := preload("res://scripts/hand/hand_rules.gd")
## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 毛の描画・管理 (描く本数の上限の既定値)
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 道具を床にかける時の、粘着ローラーの半径の中に要る毛の本数 (取れる毛が出るだけの本数)
const MIN_HAIRS_IN_RANGE: int = 2
## 取りこぼしの抽選の乱数のシード (結果を固定する)
const TOOL_RNG_SEED: int = 20261127
## 道具を買う時に持たせるお金 (粘着ローラーの値段より多い額)
const TEST_MONEY: int = 1000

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
	suite._verify_fresh_counts(main, game_state)
	suite._verify_floor_piles(main, game_state.current_layout)
	await suite._verify_hand_pluck(main, game_state)
	await suite._verify_fabric_tap(main)
	await suite._verify_roller_sweep(main, game_state)
	await suite._verify_grab_upgrade(main, game_state)
	main.hand.allow_uncaptured_pluck = false
	main.tools.allow_uncaptured_use = false
	Input.action_release(HandController.ACTION_PLUCK)
	await checker._press_physical_key(ToolController.SELECT_KEYS[0])
	game_state.save_data.building_progress.money = 0
	await checker.process_frame


## 検証結果を integration 本体へ記録する
func _check(cond: bool, label: String) -> void:
	_checker._check(cond, label)


## 新しく始めた屋敷の残り本数が 9,999,999 本で、描いている毛は描く本数の上限までか。
## 期待値は issue #65 の完了条件の本数 (9,999,999 と 9,999,998) を、実装の定数から取らずに書く
func _verify_fresh_counts(main: Node3D, game_state: Node) -> void:
	var hair_field: Node3D = main.mansion_world.get_hair_field()
	var drawn: int = HairFieldScript.count_drawn_hairs(hair_field)
	_check(
		game_state.get_total_remaining_hairs() == 9999999
		and hair_field.get_remaining_count() == 9999999
		and drawn > 0 and drawn <= HairFieldScript.DEFAULT_DRAW_BUDGET,
		"既定の調整値で始めた屋敷は残り 9,999,999 本で、描いている毛は上限 %d 本まで (残り %d 本・描いている %d 本)"
		% [HairFieldScript.DEFAULT_DRAW_BUDGET, game_state.get_total_remaining_hairs(), drawn],
	)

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


## 実際に部屋を囲む壁から測り、2 部屋の床の厚みと山の高さを検査する。
func _verify_floor_piles(main: Node3D, layout: MansionLayout) -> void:
	var field: Node3D = main.mansion_world.get_hair_field()
	for room: MansionLayout.RoomDef in layout.rooms.slice(0, 2):
		var wall_x: float = room.center.x - room.size.x * 0.5 + MansionWorld.WALL_THICKNESS_M
		var edge := Vector3(wall_x + 0.05, 2, room.center.z + 1.0)
		var hit: Dictionary = field.intersect_surfaces(edge, Vector3.DOWN, 2.1)
		_check(not hit.is_empty() and (hit["point"] as Vector3).y > 0
			and layout.surfaces[hit["surface_index"]].room_id == room.room_id
			and layout.surfaces[hit["surface_index"]].surface_type == MansionLayout.SURFACE_FLOOR,
			"%s の壁の内面から 5 cm の床に毛が積もる" % room.display_name)
		# 頂点そのものを測り、床から浮かせた個々の毛の根元の高さを山に加えない。
		var layer: FloorFur = field.get_node("HairSurface_%s_floor" % room.room_id).get_child(0)
		var vertices: PackedVector3Array = layer.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var peak := Vector3.ZERO
		for vertex: Vector3 in vertices:
			if vertex.y > peak.y:
				peak = vertex
		var feet: Vector3 = main.automation._on_floor_fur(Vector3(peak.x, 0, peak.z))
		_check(is_equal_approx(feet.y, peak.y + layer.position.y),
			"%s の山頂を通る猫と掃除ロボットの足元が山肌と一致する" % room.display_name)
		var second: float = 0.0
		for vertex: Vector3 in vertices:
			if Vector2(vertex.x - peak.x, vertex.z - peak.z).length() >= 1.5:
				second = maxf(second, vertex.y + layer.position.y)
		_check(peak.y + layer.position.y >= 0.4 and second >= 0.4,
			"%s の床に 1.5 m 以上離れて高さ 0.4 m 以上の山がある (%.2f / %.2f m)"
			% [room.display_name, peak.y + layer.position.y, second])


## 手で 1 本抜くと残り本数が 9,999,998 本になり、描いている毛の本数は変わらないか
func _verify_hand_pluck(main: Node3D, game_state: Node) -> void:
	var hair_field: Node3D = main.mansion_world.get_hair_field()
	var aimed: int = await HandAim.aim_at_floor_pile(_checker, main)
	if aimed < 0:
		_check(false, "既定の屋敷で床の毛の山に照準を合わせて 1 本抜ける")
		return
	var drawn_before: int = HairFieldScript.count_drawn_hairs(hair_field)
	var point: Vector3 = hair_field.get_hair_transform(aimed).origin
	var near_height: float = _floor_height(hair_field, point)
	var far_point: Vector3 = point + Vector3.RIGHT
	var far_height: float = _floor_height(hair_field, far_point)
	var neighbors: PackedInt32Array = hair_field.find_hairs_near(0, point, 0.1, 4)
	var witness: int = -1
	for neighbor: int in neighbors:
		if neighbor != aimed:
			witness = neighbor
			break
	var before_root := Vector3.ZERO
	var before_ground: float = 0.0
	if witness >= 0:
		before_root = hair_field.get_hair_transform(witness).origin
		before_ground = _floor_height(hair_field, before_root)
	await _checker._press_physical_key(KEY_E)
	await _checker.process_frame
	if witness >= 0:
		var root_after: Vector3 = hair_field.get_hair_transform(witness).origin
		var drop: float = before_ground - _floor_height(hair_field, before_root)
		_check(drop > 0.001 and absf(before_root.y - root_after.y - drop) < 0.001,
			"抜かなかった隣の毛も山肌と同じ距離だけ沈む")
	else:
		_check(false, "抜く毛の隣に山肌への追従を測れる毛がある")
	_check(near_height - _floor_height(hair_field, point) >
		far_height - _floor_height(hair_field, far_point) + 0.001,
		"取った毛の根元の層が 1 m 離れた所より先に下がる")
	_check(
		game_state.get_total_remaining_hairs() == 9999998
		and hair_field.get_remaining_count() == 9999998
		and not hair_field.has_hair(aimed)
		and HairFieldScript.count_drawn_hairs(hair_field) == drawn_before,
		"既定の本数の屋敷で手で 1 本抜くと残り 9,999,998 本になり、描いている毛は埋もれた毛から描き足されて %d 本のまま (実際: 残り %d 本・描いている %d 本)"
		% [
			drawn_before,
			game_state.get_total_remaining_hairs(),
			HairFieldScript.count_drawn_hairs(hair_field),
		],
	)
	var after_one: float = _floor_height(hair_field, point)
	var taken: int = 0
	for _i: int in range(29):
		var target := Vector3(point.x, _floor_height(hair_field, point), point.z)
		var ids: PackedInt32Array = hair_field.find_hairs_near(0, target, 0.25, 1)
		if ids.is_empty():
			break
		var root: Vector3 = hair_field.get_hair_transform(ids[0]).origin
		taken += main.hand.pluck_at({"surface_index": 0, "point": root})
	await _checker.process_frame
	await _checker.process_frame
	_check(taken == 29 and after_one - _floor_height(hair_field, point) > 0.01
		and absf(far_height - _floor_height(hair_field, far_point)) < 0.001,
		"同じ房で合計 30 本取ると最初の 1 本より 1 cm 以上沈み、離れた所の高さは保たれる")


## 上から照準を落とした交点の高さ。床の外では 0 を返す。
static func _floor_height(field: Node3D, p: Vector3) -> float:
	var hit: Dictionary = field.intersect_surfaces(Vector3(p.x, 2, p.z), Vector3.DOWN, 2.1)
	return 0.0 if hit.is_empty() else (hit["point"] as Vector3).y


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
	await _checker._press_physical_key(
		ToolController.SELECT_KEYS[ToolCatalogScript.selectable_tool_ids().find(roller)]
	)
	if (
		await HandAim.aim_at_floor_hairs(
			_checker, main, float(ToolCatalogScript.find_tool(roller)["radius_m"]), MIN_HAIRS_IN_RANGE
		)
		< 0
	):
		_check(false, "既定の本数の屋敷で粘着ローラーをかける床の毛を狙える")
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
	_check(
		removed > 0
		and total_before - game_state.get_total_remaining_hairs() == removed
		and field_before - hair_field.get_remaining_count() == removed
		and HairFieldScript.count_drawn_hairs(hair_field) == drawn_before,
		"既定の本数の屋敷で粘着ローラーを床にかけると、取れた %d 本だけ残り本数が減り、描いている毛は %d 本のまま (実際: 残り %d → %d 本)"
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
		and HairFieldScript.count_drawn_hairs(field) == drawn_before,
		"つまめる本数を 1 段強化すると 1 回の押下で 2 本取れる")
	game_state.set_hand_upgrade_level(HandRulesScript.UPGRADE_GRAB_COUNT, 0)
