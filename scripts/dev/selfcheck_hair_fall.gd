extends RefCounted
## 物を置いた後の屋敷に毛を上から降らせた配分 (HairFall) と、物の毛の面 (MansionBuilder.object_local_faces) の検証 (issue #133)。

## 屋敷のレイアウトの生成
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 屋敷レイアウト型スクリプト
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 降らせた毛を各面が受け止める割合の計算
const HairFall := preload("res://scripts/mansion/hair_fall.gd")
## 物の毛の面の決まり
const ObjectFaceRules := preload("res://scripts/mansion/object_face_rules.gd")
## 屋敷の調整値
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")
## 保存データ
const SaveDataScript := preload("res://scripts/data/save_data.gd")
## 保存データの読み書き
const SaveStorageScript := preload("res://scripts/state/save_storage.gd")
## ゲームの状態 (保存データを読んで屋敷を作る)
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 前の面の持ち方の保存データを置く検証用の保存先
const TEST_SAVE_PATH: String = "user://selfcheck_hair_fall_save_data.json"


## 降らせた毛の配分と物の面の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	_check_box_fall(checker)
	_check_default_layout(checker, MansionBuilderScript.build_layout(null))
	_check_same_seed_same_hairs(checker)
	_check_default_face_counts(checker)
	_check_old_save_without_faces(checker)


## 4 m 四方の床に 1 m 四方・高さ 0.5 m の箱 1 つを置き、上から降らせると、床は箱の真下を除いた 15 m2 分、箱の天面は
## 1 m2 分を受け止め、部屋の重みの合計を面積の比で分けるか。箱の下に入る床の点は床に当たらず箱に当たるか
static func _check_box_fall(checker: SceneTree) -> void:
	var layout := MansionLayout.new()
	var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
	room.room_id = &"r"
	room.size = Vector3(4.0, 3.0, 4.0)
	layout.rooms.append(room)
	var floor_surface: MansionLayout.SurfaceDef = MansionLayoutScript.SurfaceDef.new()
	floor_surface.surface_id = &"r_floor"
	floor_surface.room_id = &"r"
	floor_surface.surface_type = MansionLayoutScript.SURFACE_FLOOR
	floor_surface.extents = Vector2(4.0, 4.0)
	layout.surfaces.append(floor_surface)
	var box: MansionLayout.ObjectDef = MansionLayoutScript.ObjectDef.new()
	box.object_id = &"box"
	box.room_id = &"r"
	box.size = Vector3(1.0, 0.5, 1.0)
	layout.objects.append(box)
	var top: MansionLayout.SurfaceDef = MansionLayoutScript.SurfaceDef.new()
	top.surface_id = &"box_top"
	top.room_id = &"r"
	top.surface_type = MansionLayoutScript.SURFACE_FURNITURE
	top.center = Vector3(0.0, 0.5, 0.0)
	top.extents = Vector2(1.0, 1.0)
	layout.surfaces.append(top)
	var side: MansionLayout.SurfaceDef = MansionLayoutScript.SurfaceDef.new()
	side.surface_id = &"box_side"
	side.room_id = &"r"
	side.surface_type = MansionLayoutScript.SURFACE_FURNITURE
	side.center = Vector3(0.0, 0.25, 0.5)
	side.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	side.extents = Vector2(1.0, 0.5)
	layout.surfaces.append(side)
	var blockers: Array[Dictionary] = HairFall.fall_blockers(layout)
	var floor_area: float = HairFall.catch_area(blockers, floor_surface, null)
	var top_area: float = HairFall.catch_area(blockers, top, box)
	var side_area: float = HairFall.catch_area(blockers, side, box)
	checker._check(
		is_equal_approx(floor_area, 15.0) and is_equal_approx(top_area, 1.0)
		and is_equal_approx(side_area, 0.5 * HairFall.VERTICAL_FACE_DENSITY_RATIO),
		"床は箱の真下を除く 15 m2、箱の天面は 1 m2、縦の面は面積に比率を掛けた分を受け止める (%.3f / %.3f / %.3f)"
		% [floor_area, top_area, side_area],
	)
	HairFall.assign_weights(
		layout, {&"r": 10.0}, {&"r_floor": 1.0, &"box_top": 1.0, &"box_side": 1.0},
		{&"box_top": box, &"box_side": box},
	)
	var total: float = floor_surface.hair_weight + top.hair_weight + side.hair_weight
	checker._check(
		is_equal_approx(total, 10.0)
		and is_equal_approx(floor_surface.hair_weight / top.hair_weight, 15.0),
		"部屋の重みの合計 10 を保ち、床と箱の天面に受け止める広さの比 15:1 で分ける (%.3f : %.3f)"
		% [floor_surface.hair_weight, top.hair_weight],
	)


## 既定の屋敷で、物の毛の面がそろい、部屋の重みの合計を保ち、壁に向いた面・壁掛けの後ろ向きの面が無く、
## 扉の開口に床の面があり、床置きのスーツ掛けに台の上面があるか
static func _check_default_layout(checker: SceneTree, layout: MansionLayout) -> void:
	var budgets: Dictionary = MansionBuilderScript._room_budgets(layout)
	var sums: Dictionary = {}
	var faces_by_object: Dictionary = {}
	var wall_faces: int = 0
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		sums[surface.room_id] = float(sums.get(surface.room_id, 0.0)) + surface.hair_weight
		var room: MansionLayout.RoomDef = _room(layout, surface.room_id)
		if ObjectFaceRules.faces_wall(room, surface):
			wall_faces += 1
	for obj: MansionLayout.ObjectDef in layout.objects:
		var names: Array[String] = []
		var prefix: String = String(MansionBuilderScript.object_surface_id(obj.object_id))
		for surface: MansionLayout.SurfaceDef in layout.surfaces:
			if String(surface.surface_id).begins_with(prefix):
				names.append(String(surface.surface_id).trim_prefix(prefix))
		faces_by_object[obj] = names
	var kept: bool = true
	for room_id: StringName in budgets:
		kept = kept and is_equal_approx(float(sums.get(room_id, 0.0)), float(budgets[room_id]))
	checker._check(kept, "降らせた毛の配分は部屋ごとの重みの合計 (床と物の weight の和) を保つ")
	checker._check(wall_faces == 0, "壁に付いて見えない縦の面を毛の面に登録しない (%d 面)" % wall_faces)
	var sofa_ok: bool = false
	var base_ok: bool = false
	var wall_back_free: bool = true
	for obj: MansionLayout.ObjectDef in faces_by_object:
		var names: Array[String] = faces_by_object[obj]
		if obj.object_kind == MansionLayoutScript.OBJECT_SOFA:
			sofa_ok = sofa_ok or (names.has("_arm_right") and names.has("_arm_left") and names.has("_front"))
		if obj.object_kind == MansionLayoutScript.OBJECT_SUIT_RACK:
			if obj.wall_mounted:
				wall_back_free = wall_back_free and not names.has("_back") and not names.has("_base_top")
			else:
				base_ok = base_ok or names.has("_base_top")
	checker._check(sofa_ok, "ソファに座面のほか肘掛けの上と前の面にも毛の面がある")
	checker._check(base_ok, "床置きのスーツ掛けの台の上面に毛の面がある")
	checker._check(wall_back_free, "壁掛けの上着の背中と台には毛の面が無い")
	var doorways: int = 0
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if String(surface.surface_id).ends_with("_doorway"):
			doorways += 1
			checker._check(
				surface.surface_type == MansionLayoutScript.SURFACE_FLOOR and surface.hair_weight > 0.0,
				"扉の開口 %s は毛の積もる床の面" % surface.surface_id)
	checker._check(doorways >= layout.rooms.size() - 1,
		"隣り合う部屋の間の扉の開口ごとに床の面がある (%d 面・%d 部屋)" % [doorways, layout.rooms.size()])


## 同じ調整値から 2 回作った屋敷は、面の並びと面ごと・色ごとの本数が同じで、毛の合計が調整値の毛の本数と一致するか
static func _check_same_seed_same_hairs(checker: SceneTree) -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	var first: BuildingProgress = MansionBuilderScript.build_initial_progress(
		MansionBuilderScript.build_layout(tuning), tuning
	)
	var second: BuildingProgress = MansionBuilderScript.build_initial_progress(
		MansionBuilderScript.build_layout(tuning), tuning
	)
	var same: bool = first.surface_hairs.size() == second.surface_hairs.size()
	var total: int = 0
	for index: int in range(first.surface_hairs.size()):
		if not same:
			break
		var a: SurfaceHair = first.surface_hairs[index]
		var b: SurfaceHair = second.surface_hairs[index]
		same = a.surface_id == b.surface_id and a.to_dict() == b.to_dict()
		total += a.total_count()
	checker._check(same, "同じ調整値から作った屋敷は、面ごと・色ごとの毛の本数が同じ")
	checker._check(total == tuning.hair_count,
		"屋敷の毛の合計 %d 本が調整値の毛の本数 %d 本と一致する" % [total, tuning.hair_count])


## 既定の調整値の屋敷で、物の見えて手が届く面 (登録した面のうち、降らせた毛を受け止める広さがある面) にはどれも
## 毛があり、物ごとに上を向いた面は縦の面より面積あたりの本数が多いか。面ごとの本数をログに出す (PR 本文の実測)
static func _check_default_face_counts(checker: SceneTree) -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	var progress: BuildingProgress = MansionBuilderScript.build_initial_progress(layout, tuning)
	var blockers: Array[Dictionary] = HairFall.fall_blockers(layout)
	var empty_faces: Array[String] = []
	var denser_up: bool = true
	for obj: MansionLayout.ObjectDef in layout.objects:
		var prefix: String = String(MansionBuilderScript.object_surface_id(obj.object_id))
		var up_density: float = INF
		var side_density: float = 0.0
		for surface: MansionLayout.SurfaceDef in layout.surfaces:
			if not String(surface.surface_id).begins_with(prefix):
				continue
			var count: int = progress.find_surface_hair(surface.surface_id).total_count()
			var area: float = surface.extents.x * surface.extents.y
			print("面 %s: %d 本 (%.2f m2)" % [surface.surface_id, count, area])
			var caught: float = HairFall.catch_area(blockers, surface, obj)
			if caught > 0.0 and count == 0:
				empty_faces.append(String(surface.surface_id))
			if ObjectFaceRules.is_upward_face(surface):
				# 上に別の物が載って遮られた所は数えず、受け止める広さあたりで比べる
				if caught > 0.0:
					up_density = minf(up_density, count / caught)
			else:
				side_density = maxf(side_density, count / area)
		denser_up = denser_up and (up_density == INF or up_density > side_density)
	checker._check(empty_faces.is_empty(),
		"既定の屋敷で物の見えて手が届く面はどれも毛が 0 本でない (0 本の面: %s)" % ", ".join(empty_faces))
	checker._check(denser_up, "既定の屋敷で物ごとに上を向いた面は縦の面より面積あたりの本数が多い")


## 物の面が主な面 1 つだった頃の保存データ (物ごとに主な面の毛だけを持ち、扉の開口の床の面も無い) を読むと、
## 所持金・道具・在庫・探し物・住人の機嫌・残っていた面の本数を保ったまま足りない面を足し、「続きから」を出すか。
## 終了時の自動保存の後に読み直しても同じか。掃除し終えた保存データには毛が増えないか (issue #151)
static func _check_old_save_without_faces(checker: SceneTree) -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	var old_save: SaveData = _make_old_save_without_faces(tuning, layout)
	var progress: BuildingProgress = old_save.building_progress
	checker._check(progress.surface_hairs.size() < layout.surfaces.size(),
		"前の面の持ち方の保存データの面の数が、今の屋敷の面の数より少ない (検証の前提)")
	progress.money = 4321
	var tool: OwnedTool = OwnedTool.new()
	tool.tool_id = &"lint_roller"
	tool.consumable_count = 7
	progress.owned_tools.append(tool)
	var stock: HairStock = HairStock.new()
	stock.hair_color = SurfaceHair.COLOR_WHITE
	stock.count = 12
	progress.hair_stocks.append(stock)
	progress.found_items[0].condition = FoundItemProgress.Condition.FOUND
	var resident: StringName = MansionBuilderScript.resident_id_for_room(layout.rooms[0].room_id)
	progress.resident_moods[resident] = 0.8
	# 部屋の床を半分掃除し、物の主な面には今の屋敷の最初の本数より多く残す (前は物の毛を 1 つの面で持っていたため)
	var old_floor: SurfaceHair = progress.surface_hairs[0]
	var floor_id: StringName = old_floor.surface_id
	for color: StringName in SurfaceHair.STANDARD_COLORS:
		old_floor.hair_counts[color] = old_floor.count_for_color(color) / 2
	var saved_floor: Dictionary = old_floor.hair_counts.duplicate()
	var object_face: SurfaceHair = null
	for entry: SurfaceHair in progress.surface_hairs:
		if String(entry.surface_id).begins_with("obj_"):
			object_face = entry
			break
	object_face.hair_counts[SurfaceHair.COLOR_WHITE] = 10000000
	var state: Node = _load_save(checker, old_save)
	if state == null:
		return
	_check_migrated(checker, state, "読み込んだ直後", floor_id, saved_floor, resident, object_face.surface_id)
	state.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	state.free()
	var reloaded: Node = GameStateScript.new()
	reloaded.initialize_from_storage(TEST_SAVE_PATH)
	_check_migrated(checker, reloaded, "終了時の自動保存の後に読み直した時", floor_id, saved_floor, resident,
		object_face.surface_id)
	reloaded.free()

	var cleaned_save: SaveData = _make_old_save_without_faces(tuning, layout)
	for entry: SurfaceHair in cleaned_save.building_progress.surface_hairs:
		entry.hair_counts.clear()
	var cleaned: Node = _load_save(checker, cleaned_save)
	if cleaned == null:
		return
	checker._check(cleaned.loaded_from_save and cleaned.get_total_remaining_hairs() == 0,
		"掃除し終えた前の面の持ち方の保存データを読むと、足した面にも毛が無い (残り %d 本)" % cleaned.get_total_remaining_hairs())
	cleaned.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 今の屋敷の最初の進行から、扉の開口の床の面と物の主な面でない面を除いた、前の面の持ち方の保存データを作る
static func _make_old_save_without_faces(tuning: MansionTuning, layout: MansionLayout) -> SaveData:
	var old_save: SaveData = SaveDataScript.new()
	old_save.tuning = tuning
	old_save.building_progress = MansionBuilderScript.build_initial_progress(layout, tuning)
	var old_surface_hairs: Array[SurfaceHair] = []
	for entry: SurfaceHair in old_save.building_progress.surface_hairs:
		var entry_id: String = String(entry.surface_id)
		if entry_id.ends_with(MansionBuilderScript.DOORWAY_SURFACE_SUFFIX):
			continue
		if entry_id.ends_with("_surface") or not entry_id.begins_with("obj_"):
			old_surface_hairs.append(entry)
	old_save.building_progress.surface_hairs = old_surface_hairs
	return old_save


## saved を検証用の保存先に書き、実際の起動経路で読み込んだ GameState を返す。書けない時は null
static func _load_save(checker: SceneTree, saved: SaveData) -> Node:
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)
	var written: Error = SaveStorageScript.save_to_path(saved, TEST_SAVE_PATH)
	checker._check(written == OK, "前の面の持ち方の保存データを書ける (%d)" % written)
	if written != OK:
		return null
	var state: Node = GameStateScript.new()
	state.initialize_from_storage(TEST_SAVE_PATH)
	return state


## 前の面の持ち方の保存データを読んだ state が、進行を保ったまま今の面の屋敷に移っているか
static func _check_migrated(
	checker: SceneTree, state: Node, when: String, floor_id: StringName, saved_floor: Dictionary,
	resident: StringName, object_face_id: StringName,
) -> void:
	var progress: BuildingProgress = state.save_data.building_progress
	var tool: OwnedTool = state.find_owned_tool(&"lint_roller")
	checker._check(
		state.loaded_from_save and state.get_money() == 4321
		and tool != null and tool.consumable_count == 7
		and progress.hair_stocks.size() == 1 and progress.hair_stocks[0].count == 12
		and progress.found_items[0].condition == FoundItemProgress.Condition.FOUND
		and is_equal_approx(float(progress.resident_moods[resident]), 0.8),
		"%s: 所持金・道具・在庫・探し物・住人の機嫌を保ち「続きから」を出す" % when,
	)
	var layout_ids: Dictionary = {}
	for surface: MansionLayout.SurfaceDef in state.current_layout.surfaces:
		layout_ids[surface.surface_id] = true
	var saved_ids: Dictionary = {}
	for entry: SurfaceHair in progress.surface_hairs:
		saved_ids[entry.surface_id] = true
	checker._check(
		progress.surface_hairs.size() == layout_ids.size() and saved_ids.size() == layout_ids.size()
		and layout_ids.keys().all(func(id: StringName) -> bool: return saved_ids.has(id)),
		"%s: 面の一覧が今の屋敷の面と重複なく一致する" % when,
	)
	var floor_kept: bool = true
	for color: StringName in SurfaceHair.STANDARD_COLORS:
		floor_kept = floor_kept and state.get_surface_hair_count(floor_id) > 0 and (
			progress.find_surface_hair(floor_id).count_for_color(color) == int(saved_floor.get(color, 0))
		)
	checker._check(floor_kept, "%s: 半分掃除した床の色ごとの残りを変えない" % when)
	var initial: BuildingProgress = MansionBuilderScript.build_initial_progress(
		state.current_layout, state.get_tuning()
	)
	checker._check(
		state.get_surface_hair_count(object_face_id)
		<= initial.find_surface_hair(object_face_id).total_count(),
		"%s: 物の主な面の残りは今の屋敷の最初の本数を超えない" % when,
	)
	var within_initial: bool = true
	for room: MansionLayout.RoomDef in state.current_layout.rooms:
		var remaining: int = 0
		var room_initial: int = 0
		for surface: MansionLayout.SurfaceDef in state.current_layout.surfaces:
			if surface.room_id == room.room_id:
				remaining += state.get_surface_hair_count(surface.surface_id)
				room_initial += initial.find_surface_hair(surface.surface_id).total_count()
		within_initial = within_initial and remaining <= room_initial
	checker._check(within_initial, "%s: どの部屋も残りが今の屋敷の最初の本数を超えない" % when)


## layout の room_id の部屋
static func _room(layout: MansionLayout, room_id: StringName) -> MansionLayout.RoomDef:
	for room: MansionLayout.RoomDef in layout.rooms:
		if room.room_id == room_id:
			return room
	return null
