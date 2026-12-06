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


## 降らせた毛の配分と物の面の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	_check_box_fall(checker)
	_check_default_layout(checker, MansionBuilderScript.build_layout(null))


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


## layout の room_id の部屋
static func _room(layout: MansionLayout, room_id: StringName) -> MansionLayout.RoomDef:
	for room: MansionLayout.RoomDef in layout.rooms:
		if room.room_id == room_id:
			return room
	return null
