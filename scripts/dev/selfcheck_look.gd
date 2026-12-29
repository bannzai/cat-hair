extends RefCounted
## 見た目の試作 (issue #19) の部屋・画面の表示の検証スイート (scripts/dev/selfcheck.gd から呼ぶ)。

## 見た目の試作の部屋のスクリプト
const LookPrototypeRoomScript := preload("res://scripts/look/look_prototype_room.gd")
## 見た目の試作の画面の表示のスクリプト
const LookPrototypeHudScript := preload("res://scripts/look/look_prototype_hud.gd")
## 開発者向け調整値データ型スクリプト
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")
## 屋敷レイアウト型スクリプト
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 屋敷ビルダーロジックスクリプト
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 一人称プレイヤーのスクリプト (tree の外のプレイヤーを作る)
const FirstPersonPlayerScript := preload("res://scripts/player/first_person_player.gd")
## 3D 屋敷構築ノードスクリプト
const MansionWorldScript := preload("res://scripts/mansion/mansion_world.gd")
## 手に持って使う道具の定義 (道具の id と並び)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 見た目の試作の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_look.gd").new()
	suite._checker = checker
	suite._check_room_predicates()
	suite._check_prototype_environment()
	suite._check_mansion_decor()
	suite._check_apply_to_all_rooms()
	suite._check_automation_props()
	suite._check_apply_edges()
	suite._check_window_view()
	suite._check_textured_material()
	suite._check_hud_samples()


## 部屋の範囲・窓を付ける壁の判定の境界を検証する
func _check_room_predicates() -> void:
	var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
	room.center = Vector3(10.0, 0.0, -4.0)
	room.size = Vector3(6.0, 3.2, 4.0)
	_check(
		LookPrototypeRoomScript.is_inside_room(room, Vector3(10.0, 1.5, -4.0))
		and LookPrototypeRoomScript.is_inside_room(room, Vector3(13.0, 0.0, -2.0))
		and not LookPrototypeRoomScript.is_inside_room(room, Vector3(13.01, 0.0, -4.0))
		and not LookPrototypeRoomScript.is_inside_room(room, Vector3(10.0, 0.0, -6.01)),
		"部屋の範囲の判定は壁の線上を内、1 cm 外を外とする",
	)
	# 期待値の配列リテラルと == で比べるため、型付きでない Array にする
	var sides: Array = []
	room.open_west = false
	sides.append(LookPrototypeRoomScript.window_wall_side(room))
	room.open_west = true
	sides.append(LookPrototypeRoomScript.window_wall_side(room))
	room.open_south = true
	sides.append(LookPrototypeRoomScript.window_wall_side(room))
	room.open_east = true
	sides.append(LookPrototypeRoomScript.window_wall_side(room))
	room.open_north = true
	sides.append(LookPrototypeRoomScript.window_wall_side(room))
	_check(
		sides == [&"west", &"south", &"east", &"north", &""],
		"窓はドアの無い壁に西・南・東・北の順で付き、4 面ともドアなら付かない: %s" % [sides],
	)


## 試作の部屋の環境が既定の環境を変えずに、影と陰の出る値を持つことを検証する
func _check_prototype_environment() -> void:
	var base: Environment = Environment.new()
	base.ambient_light_energy = 0.78
	var prototype: Environment = LookPrototypeRoomScript.build_prototype_environment(base)
	_check(
		prototype != base
		and is_equal_approx(base.ambient_light_energy, 0.78)
		and not base.ssao_enabled
		and is_equal_approx(
			prototype.ambient_light_energy, LookPrototypeRoomScript.PROTOTYPE_AMBIENT_ENERGY
		)
		and prototype.ssao_enabled
		and prototype.tonemap_mode == Environment.TONE_MAPPER_ACES
		and prototype.tonemap_white > prototype.tonemap_exposure,
		"試作の環境は既定の環境の写しで、環境光を下げ、家具の陰と ACES の色調を持つ",
	)
	_check(
		LookPrototypeRoomScript.build_prototype_environment(null) != null,
		"既定の環境が無い時も試作の環境を作れる",
	)


## 全部の部屋に材質・影・窓を重ね、作り直しても重ねた物が 1 組のままで、屋敷の毛を増やさないことを検証する
func _check_apply_to_all_rooms() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 2
	tuning.object_count = 6
	tuning.hair_count = 4000
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	var world: MansionWorld = MansionWorldScript.new()
	world.rebuild(layout, MansionBuilderScript.build_initial_progress(layout, tuning))
	var look_room: LookPrototypeRoom = LookPrototypeRoomScript.new()
	var world_hairs_before: int = world.get_hair_field().get_remaining_count()
	# 家具 (Model) の下に、材質の表にある名前 (StandBase) のメッシュを置き、モデルの中を飛ばしているかを確かめる
	var probe_in_model: MeshInstance3D = MeshInstance3D.new()
	probe_in_model.name = "StandBase"
	probe_in_model.mesh = BoxMesh.new()
	for obj: MansionLayout.ObjectDef in layout.objects:
		var probe_parent: Node = world.get_node_or_null(
			"ObjectsRoot/%s/Model" % String(obj.object_id)
		)
		if probe_parent != null:
			probe_parent.add_child(probe_in_model)
			break
	look_room.apply(layout, world)
	look_room.apply(layout, world)
	_check(
		probe_in_model.get_parent() != null,
		"材質の検証のため、家具の下にメッシュを置けた",
	)
	_check(
		LookPrototypeRoomScript.NODE_MATERIAL_KINDS.has(String(probe_in_model.name)),
		"材質の検証に使うメッシュの名前が、材質の表にある",
	)
	_check(
		probe_in_model.material_override == null,
		"家具 (Model) の下は、材質の表にある名前のメッシュでも試作の材質を上書きしない",
	)
	if probe_in_model.get_parent() == null:
		probe_in_model.free()
	# 布の素材: 色むらの絵と凹凸の写真を貼り、3 方向から投影し、写真の実寸 (カーペット 0.6 m・ニットとスーツ 0.27 m) で繰り返す
	var photo_ok: bool = true
	for pair: Array in [[&"carpet", 0.6], [&"knit", 0.27], [&"suit", 0.27]]:
		var fabric: StandardMaterial3D = look_room.get_material_for_kind(pair[0]) as StandardMaterial3D
		if (
			fabric == null
			or fabric.albedo_texture == null
			or fabric.normal_texture == null
			or not fabric.normal_enabled
			or not fabric.uv1_triplanar
			or not fabric.uv1_scale.is_equal_approx(Vector3.ONE / float(pair[1]))
		):
			photo_ok = false
	_check(photo_ok, "カーペット・ニット・スーツは、織り目の凹凸の写真を写真の実寸で 3 方向から貼る")

	var first_room_id: StringName = layout.rooms[0].room_id
	var floors_ok: bool = true
	for room: MansionLayout.RoomDef in layout.rooms:
		if (
			_floor_mesh(world, room.room_id).material_override
			!= look_room.get_material_for_kind(&"floor")
		):
			floors_ok = false
	_check(
		look_room.get_robot_room_id() == first_room_id and floors_ok,
		"試作の床の材質は全部の部屋の床に付く",
	)
	# 置いた物: 基本の形で描く物 (カーペット・ニット・スーツ) のメッシュには試作の材質が付き、家具 (Model) の中の
	# メッシュはモデルの材質のまま
	var prototype_materials: Array = []
	for kind: StringName in LookPrototypeRoomScript.NODE_MATERIAL_KINDS.values():
		prototype_materials.append(look_room.get_material_for_kind(kind))
	var overridden_rooms: Dictionary = {}
	var model_meshes: int = 0
	var model_overridden: int = 0
	for obj: MansionLayout.ObjectDef in layout.objects:
		var object_node: Node = world.get_node("ObjectsRoot/%s" % String(obj.object_id))
		for mesh: MeshInstance3D in _meshes_under(object_node):
			if prototype_materials.has(mesh.material_override):
				overridden_rooms[obj.room_id] = true
		var model: Node = object_node.get_node_or_null("Model")
		if model != null:
			for mesh: MeshInstance3D in _meshes_under(model):
				model_meshes += 1
				if mesh.material_override != null:
					model_overridden += 1
	# 試作の材質を付ける部品 (カーペット・ニット・スーツ) を持つ物がある部屋は、どの部屋も上書きされている
	var expected_rooms: Dictionary = {}
	for obj: MansionLayout.ObjectDef in layout.objects:
		if [
			MansionLayoutScript.OBJECT_CARPET,
			MansionLayoutScript.OBJECT_KNIT_CHAIR,
			MansionLayoutScript.OBJECT_SUIT_RACK,
		].has(obj.object_kind):
			expected_rooms[obj.room_id] = true
	_check(
		expected_rooms.size() >= 2
		and overridden_rooms.keys().size() == expected_rooms.size()
		and overridden_rooms.has_all(expected_rooms.keys())
		and model_meshes > 0 and model_overridden == 0,
		(
			"試作の材質は、基本の形の物を置いた全部の部屋 (%d / %d 部屋) に付き、家具のメッシュ %d 個は"
			+ "材質を上書きしない (上書き %d)"
		) % [overridden_rooms.size(), expected_rooms.size(), model_meshes, model_overridden],
	)
	_check_added_parts()
	_check(
		look_room.get_material_for_kind(&"unknown_kind") == null,
		"NODE_MATERIAL_KINDS に無い種類の材質は null を返す",
	)
	_check(
		(world.get_node("LightsRoot/RoomLight_0") as OmniLight3D).shadow_enabled
		and (world.get_node("LightsRoot/RoomLight_1") as OmniLight3D).shadow_enabled,
		"影は全部の部屋の灯りに付く",
	)
	var windows_ok: bool = true
	for room: MansionLayout.RoomDef in layout.rooms:
		if (
			not LookPrototypeRoomScript.window_wall_side(room).is_empty()
			and (
				look_room.get_window_node(room.room_id) == null
				or look_room.get_daylight(room.room_id) == null
			)
		):
			windows_ok = false
	_check(windows_ok, "ドアの無い壁がある部屋には、どの部屋にも窓と窓の光が付く")

	# 毛は屋敷 (MansionWorld) が描く物だけで、試作は毛を足しも消しもしない (手で毛を取る操作 #9 が数える毛と同じにするため)
	_check(
		world_hairs_before > 0
		and world.get_hair_field().get_remaining_count() == world_hairs_before
		and look_room.find_children("*", "MultiMeshInstance3D", true, false).is_empty(),
		"試作は屋敷の毛の本数を変えず、自分の毛を描かない (%d 本)" % world_hairs_before,
	)
	_check(
		look_room.get_child_count() == 1,
		"2 回重ねても重ねた物 (窓・光) は 1 組だけ残る (子 %d)" % look_room.get_child_count(),
	)

	look_room.apply(null, world)
	_check(
		look_room.get_robot_room_id() == &"" and look_room.get_child_count() == 0,
		"レイアウトが無い時は何も重ねない",
	)
	look_room.free()
	world.free()


## 掃除ロボットの置き物が 3 台並び、屋敷の毛のうち走った帯の床とカーペットの毛だけが消えることを検証する
func _check_automation_props() -> void:
	var look_room: LookPrototypeRoom = LookPrototypeRoomScript.new()
	_check(look_room.show_automation_props(null) == 0, "部屋を重ねる前は掃除ロボットを置かない")
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 1
	tuning.object_count = 4
	tuning.hair_count = 20000
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	var world: MansionWorld = MansionWorldScript.new()
	world.rebuild(layout, MansionBuilderScript.build_initial_progress(layout, tuning))
	look_room.apply(layout, world)
	var hair_field: Node3D = world.get_hair_field()
	# 塊の位置に依存せず、走行区間の左右の境界を挟む根元を用意する。
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for x: float in [-2.75, -2.45, 1.2]:
		preload("res://scripts/hair_field.gd").add_hair(
			hair_field, 0, Vector3(x, 0, 0), 0.0, 0, rng)
	# 消す前の全部の毛の ID と根元 (消すと同じ表面の毛の位置が入れ替わるため、ID で控える)
	var origins: Dictionary = {}
	for surface_index: int in range(hair_field.get_surface_count()):
		for slot: int in range(hair_field.get_surface_visible_instance_count(surface_index)):
			var slot_hair_id: int = hair_field.get_hair_id_at_slot(surface_index, slot)
			origins[slot_hair_id] = hair_field.get_hair_transform(slot_hair_id).origin
	var before: int = hair_field.get_remaining_count()
	var removed: int = look_room.show_automation_props(hair_field)
	# 帯の外の毛 (家具の上・どの帯の Z 幅にも入らない・走り始めより壁側) が 1 本も消えていないことを、
	# ROBOT_LANES と部屋の寸法から帯を求め直して確かめる
	var room: MansionLayout.RoomDef = layout.rooms[0]
	var lane_start_x: float = (
		room.center.x - room.size.x * 0.5 + LookPrototypeRoomScript.ROBOT_LANE_START_MARGIN_M
	)
	var kept_outside_lanes: bool = true
	var outside_lane_count: int = 0
	var cleared_inside_lanes: bool = true
	var inside_lane_count: int = 0
	# 帯の Z 幅に入る床の毛のうち、ロボットがまだ走っていない先 (ロボットの位置より +X) にあるもの。X の上限の境界の側
	var ahead_of_robot_count: int = 0
	# 帯の Z 幅に入る床の毛のうち、走り始めより壁側 (-X) にあるもの。X の下限の境界の側
	var behind_start_count: int = 0
	for hair_id: int in origins:
		var origin: Vector3 = origins[hair_id]
		var in_any_lane: bool = false
		for lane: Dictionary in LookPrototypeRoomScript.ROBOT_LANES:
			var robot_x: float = room.center.x + float(lane["end_x_ratio"]) * room.size.x
			if (
				origin.y <= LookPrototypeRoomScript.ROBOT_CLEAR_MAX_Y_M
				and (
					absf(origin.z - (room.center.z + float(lane["z_ratio"]) * room.size.z))
					<= LookPrototypeRoomScript.ROBOT_RADIUS_M
				)
			):
				if origin.x >= lane_start_x and origin.x <= robot_x:
					in_any_lane = true
				elif origin.x > robot_x:
					ahead_of_robot_count += 1
				else:
					behind_start_count += 1
		if not in_any_lane:
			outside_lane_count += 1
			kept_outside_lanes = kept_outside_lanes and hair_field.has_hair(hair_id)
		else:
			inside_lane_count += 1
			cleared_inside_lanes = cleared_inside_lanes and not hair_field.has_hair(hair_id)
	_check(
		inside_lane_count == removed and cleared_inside_lanes,
		"帯の中の床とカーペットの毛 %d 本は 1 本残らず消え、消えた本数 %d と同じ" % [inside_lane_count, removed],
	)
	_check(
		outside_lane_count > 0
		and ahead_of_robot_count > 0
		and behind_start_count > 0
		and kept_outside_lanes,
		(
			"帯の外の毛 %d 本 (家具の上・帯の Z 幅の外・走り始めより壁側の %d 本・ロボットより先の %d 本) は消えない"
			% [outside_lane_count, behind_start_count, ahead_of_robot_count]
		),
	)
	_check(
		removed > 0
		and hair_field.get_remaining_count() == before - removed
		and look_room.get_robot_count() == LookPrototypeRoomScript.ROBOT_LANES.size(),
		"掃除ロボットが %d 台並び、走った帯の毛 %d 本が屋敷の毛から消える"
		% [look_room.get_robot_count(), removed],
	)
	_check(
		look_room.show_automation_props(hair_field) == 0
		and look_room.get_robot_count() == LookPrototypeRoomScript.ROBOT_LANES.size(),
		"2 回置いても掃除ロボットは同じ台数で、消えた帯の毛は増えも減りもしない",
	)
	# 充電台は帯の走り始めの壁 (-X) の内側に、真ん中の帯の Z に置く
	var dock: Node3D = look_room.get_node_or_null("PrototypeContent/Robots/Dock") as Node3D
	_check(
		dock != null
		and dock.position.x < lane_start_x
		and dock.position.x > room.center.x - room.size.x * 0.5
		and is_equal_approx(
			dock.position.z,
			room.center.z + float(LookPrototypeRoomScript.ROBOT_LANES[1]["z_ratio"]) * room.size.z
		),
		"充電台は走り始めの壁際に、真ん中の帯の位置で置く (%s)"
		% [dock.position if dock != null else null],
	)
	look_room.free()
	world.free()


## 窓ガラスは外の景色の絵 (空・木立・芝生) を部屋の内側へ向けて光らせ、空が白く飛ばず、空と木立の明暗の差が残ることを検証する
func _check_window_view() -> void:
	var look_room: LookPrototypeRoom = LookPrototypeRoomScript.new()
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 1
	tuning.object_count = 4
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	# 西の壁にドアが無い部屋にして、窓を必ず付ける
	layout.rooms[0].open_west = false
	look_room.apply(layout, null)
	var window: Node3D = look_room.get_window_node()
	var glass: MeshInstance3D = (
		window.get_node_or_null("Glass") as MeshInstance3D if window != null else null
	)
	var glass_material: StandardMaterial3D = (
		glass.material_override as StandardMaterial3D if glass != null else null
	)
	_check(
		glass_material != null
		and glass_material.emission_enabled
		and glass_material.emission_texture != null
		and glass_material.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY
		and glass_material.albedo_color == Color.BLACK
		and glass.mesh is QuadMesh
		and (glass.mesh as QuadMesh).size.is_equal_approx(LookPrototypeRoomScript.WINDOW_SIZE_M),
		"窓ガラスは窓の大きさの板 1 枚に外の景色の絵を貼って光らせ、部屋の灯りを照り返さない",
	)
	# QuadMesh の表は局所の +Z。窓の局所の +Z は部屋の外のため、ガラスの表はその逆 (部屋の内側) を向く
	if glass != null:
		var glass_front: Vector3 = (window.basis * glass.basis).z
		_check(
			glass_front.dot(window.basis.z) < -0.99,
			"窓ガラスの絵の表は部屋の内側を向く (%s)" % glass_front,
		)
	look_room.free()

	if glass_material == null or glass_material.emission_texture == null:
		return
	var gain: float = (
		glass_material.emission_energy_multiplier * LookPrototypeRoomScript.PROTOTYPE_EXPOSURE
	)
	var pictures: Dictionary = {}
	for index: int in range(WindowViews.SCENES.size()):
		var view: Image = WindowViews.make_view(index)
		pictures[hash(view.get_data())] = true
		var brightest: float = 0.0
		for y: int in range(view.get_height()):
			for x: int in range(view.get_width()):
				var linear: Color = view.get_pixel(x, y).srgb_to_linear()
				brightest = maxf(brightest, maxf(linear.r, maxf(linear.g, linear.b)) * gain)
		_check(
			brightest > 0.0 and brightest < 1.0,
			"窓の外の景色 %d のいちばん明るい所も、光らせる強さと露出を掛けて 1 未満で、ACES の色調で白く飛ばない (%.2f)"
			% [index, brightest],
		)
		# 空は地平のすぐ上 (上から 45%) の行、地面は手前の丘 (上から 85%) の行の明るさの平均で比べる
		var sky: float = _row_luminance(view, int(view.get_height() * 0.45))
		var ground: float = _row_luminance(view, int(view.get_height() * 0.85))
		_check(
			sky > ground * 1.3,
			"窓の外の景色 %d は、空が地面より明るい (空 %.2f・地面 %.2f)" % [index, sky, ground],
		)
	_check(pictures.size() == 6, "屋敷の 4 つとホテルの 2 つの窓の外の景色は、どれも違う")


## 画像 image の y 行目の、線形の明るさの平均
static func _row_luminance(image: Image, y: int) -> float:
	var total: float = 0.0
	for x: int in range(image.get_width()):
		total += image.get_pixel(x, y).srgb_to_linear().get_luminance()
	return total / float(image.get_width())


## 屋敷の 4 つの部屋のそれぞれに、天井の灯り・主役の物・壁の飾りがあり、飾りが壁から 25 cm より内側 (歩く範囲) の
## 頭より低い所へ張り出さず、部屋ごとに壁の色が違い、ホテルには付かないことを検証する
func _check_mansion_decor() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.hair_count = 1000
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	var world: MansionWorld = MansionWorldScript.new()
	world.rebuild(layout, MansionBuilderScript.build_initial_progress(layout, tuning))
	var look_room: LookPrototypeRoom = LookPrototypeRoomScript.new()
	look_room.apply(layout, world)
	var wall_colors: Dictionary = {}
	var feature_shapes: Dictionary = {}
	var lamp_shapes: Dictionary = {}
	var window_pictures: Dictionary = {}
	_check(
		look_room.find_children("WallLamp", "MeshInstance3D", true, false).size() == 1,
		"入った時に正面に見える最初の部屋の壁だけに、壁の灯りが付く",
	)
	for room: MansionLayout.RoomDef in layout.rooms:
		var content: Node = look_room.get_node("PrototypeContent/%s" % String(room.room_id))
		var features: int = 0
		for feature: Node in content.find_children("Feature", "MeshInstance3D", true, false):
			features += 1
			feature_shapes[(feature as MeshInstance3D).get_aabb().size.snappedf(0.001)] = true
		var ceiling_lamp: MeshInstance3D = content.get_node("CeilingLamp")
		lamp_shapes[ceiling_lamp.mesh.get_faces().size()] = true
		for glass: Node in content.find_children("Glass", "MeshInstance3D", true, false):
			var picture: StandardMaterial3D = (glass as MeshInstance3D).material_override
			window_pictures[picture.emission_texture] = true
		var small: int = (
			content.find_children("CatPortrait*", "MeshInstance3D", true, false).size()
			+ content.find_children("PlantShelf*", "MeshInstance3D", true, false).size()
		)
		var deepest: float = 0.0
		for side: StringName in MansionDecor.INWARD:
			for mesh: Node in content.get_node("Wall_%s" % side).get_children():
				deepest = maxf(deepest, (mesh as MeshInstance3D).get_aabb().end.z)
		_check(
			features == 1 and small >= 1 and deepest <= 0.25,
			"%s に、主役の物 1 つ・壁の飾りがあり、壁から 25 cm 以内に収まる (主役 %d・飾り %d・%.2f m)"
			% [room.display_name, features, small, deepest],
		)
		var room_node: Node = world.get_node("RoomsRoot/%s" % String(room.room_id))
		_check(
			not (room_node.get_node("CeilingLamp") as Node3D).visible,
			"%s の仮の天井の灯りの箱を隠す" % room.display_name,
		)
		for wall_panel: Node in room_node.find_children("Panel", "StaticBody3D", true, false):
			for mesh: Node in wall_panel.get_children():
				if mesh is MeshInstance3D:
					var paint: StandardMaterial3D = (mesh as MeshInstance3D).material_override
					wall_colors[paint.albedo_color] = true
	_check(
		(
			wall_colors.size() == 4
			and feature_shapes.size() == 4
			and lamp_shapes.size() == 4
			and window_pictures.size() == 4
		),
		"4 つの部屋の壁の色・主役の物・天井の灯り・窓の外の景色は、どれも違う (%d・%d・%d・%d 種)"
		% [wall_colors.size(), feature_shapes.size(), lamp_shapes.size(), window_pictures.size()],
	)
	_check_hotel_decor(look_room, world, tuning, wall_colors)
	look_room.free()
	world.free()


## ホテルの客室にも、屋敷のどの部屋とも違う壁の色・主役の物・天井の灯り・部屋番号が付き、飾りが壁から 25 cm 以内に収まるか
func _check_hotel_decor(
	look_room: LookPrototypeRoom,
	world: MansionWorld,
	tuning: MansionTuning,
	mansion_colors: Dictionary,
) -> void:
	var hotel: MansionLayout = MansionBuilderScript.build_layout(tuning, &"hotel")
	world.rebuild(hotel, MansionBuilderScript.build_initial_progress(hotel, tuning))
	look_room.apply(hotel, world)
	var colors: Dictionary = {}
	for room: MansionLayout.RoomDef in hotel.rooms:
		var content: Node = look_room.get_node("PrototypeContent/%s" % String(room.room_id))
		var room_node: Node = world.get_node("RoomsRoot/%s" % String(room.room_id))
		var deepest: float = 0.0
		for side: StringName in MansionDecor.INWARD:
			for mesh: Node in content.get_node("Wall_%s" % side).get_children():
				deepest = maxf(deepest, (mesh as MeshInstance3D).get_aabb().end.z)
		_check(
			(
				content.find_children("Feature", "MeshInstance3D", true, false).size() == 1
				and content.has_node("CeilingLamp")
				and room_node.find_children("RoomPlate", "MeshInstance3D", true, false).size() == 1
				and deepest <= 0.25
			),
			"ホテルの %s に主役の物・灯り・部屋番号があり、壁から 25 cm 以内に収まる (%.2f m)"
			% [room.display_name, deepest],
		)
		for panel: Node in room_node.find_children("*Panel", "StaticBody3D", true, false):
			for mesh: Node in panel.get_children():
				if mesh is MeshInstance3D:
					colors[((mesh as MeshInstance3D).material_override as StandardMaterial3D).albedo_color] = true
	var shared: int = 0
	for color: Color in colors:
		if mansion_colors.has(color):
			shared += 1
	_check(
		colors.size() == mini(hotel.rooms.size(), HotelDecor.themes.size()) and shared == 0,
		"ホテルの客室の壁は %d 色で、屋敷の壁の色を使わない" % colors.size(),
	)


## 部屋の無いレイアウト・屋敷の無い時・プレイヤーの無い時・窓を付ける壁が無い時と 4 面の壁に付ける時の重ね方を検証する
func _check_apply_edges() -> void:
	var look_room: LookPrototypeRoom = LookPrototypeRoomScript.new()
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 1
	tuning.object_count = 4
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)

	var room: MansionLayout.RoomDef = layout.rooms[0]
	# 縦横の違う部屋にして、東西の壁は幅 (size.x)・南北の壁は奥行 (size.z) から位置を求めることを見分ける
	# (ビルダーの部屋は正方形のため、そのままでは取り違えても位置が同じになる)
	room.size = Vector3(room.size.x, room.size.y, room.size.x * 0.6)
	# 4 面それぞれで、ドアの無い壁がその面だけの時に、窓がその壁の内側の面 (壁の中心線から壁の厚み分内側)・
	# 床から WINDOW_CENTER_HEIGHT_M の高さに、部屋の内側を向いて (ローカルの +Z が部屋の外) 付くことを確かめる
	var half_x: float = room.size.x * 0.5 - MansionWorldScript.WALL_THICKNESS_M
	var half_z: float = room.size.z * 0.5 - MansionWorldScript.WALL_THICKNESS_M
	var expected_by_side: Dictionary = {
		&"west": [Vector3(-half_x, 0.0, 0.0), Vector3.LEFT],
		&"east": [Vector3(half_x, 0.0, 0.0), Vector3.RIGHT],
		&"south": [Vector3(0.0, 0.0, half_z), Vector3.BACK],
		&"north": [Vector3(0.0, 0.0, -half_z), Vector3.FORWARD],
	}
	for side: StringName in expected_by_side:
		room.open_west = side != &"west"
		room.open_south = side != &"south"
		room.open_east = side != &"east"
		room.open_north = side != &"north"
		look_room.apply(layout, null)
		var window: Node3D = look_room.get_window_node()
		var daylight: SpotLight3D = look_room.get_daylight()
		_check(
			window != null
			and window.position.is_equal_approx(
				room.center
				+ expected_by_side[side][0]
				+ Vector3(0.0, LookPrototypeRoomScript.WINDOW_CENTER_HEIGHT_M, 0.0)
			)
			and window.basis.z.is_equal_approx(expected_by_side[side][1]),
			"%s の壁だけにドアが無い時は、窓をその壁の内側の面に部屋の内側へ向けて付ける (%s)"
			% [side, window.position if window != null else null],
		)
		# 窓の光: 影を付け、部屋の内側 (窓の外向きの逆) かつ下を照らす (SpotLight3D は -Z を照らす)
		var light_direction: Vector3 = (
			-daylight.transform.basis.z if daylight != null else Vector3.ZERO
		)
		_check(
			daylight != null
			and daylight.shadow_enabled
			and light_direction.dot(-expected_by_side[side][1]) > 0.0
			and light_direction.y < 0.0,
			"%s の窓の光は影付きで、部屋の内側の下を照らす (%s)" % [side, light_direction],
		)

	# setup の前 (プレイヤーが無い) は、歩いていて部屋があっても試作の見た目を出さない
	look_room.set_playing(true)
	_check(not look_room.is_prototype_active(), "プレイヤーが無い時は試作の見た目を出さない")
	# プレイヤーが tree の外の時と、プレイヤーを解放した後は、試作の見た目を出さない
	var outside_player: FirstPersonPlayer = FirstPersonPlayerScript.new()
	var environment_node: WorldEnvironment = WorldEnvironment.new()
	look_room.setup(outside_player, environment_node)
	look_room.set_playing(true)
	var active_outside_tree: bool = look_room.is_prototype_active()
	outside_player.free()
	look_room.set_playing(true)
	_check(
		not active_outside_tree and not look_room.is_prototype_active(),
		"プレイヤーが tree の外の時と解放した後は試作の見た目を出さない",
	)
	look_room.set_playing(false)

	look_room.apply(layout, null)
	_check(
		look_room.get_robot_room_id() == room.room_id and look_room.get_window_node() != null,
		"屋敷 (MansionWorld) が無い時も、部屋の窓と光は重ねる",
	)
	_check(
		look_room.show_automation_props(null) == 0
		and look_room.get_robot_count() == LookPrototypeRoomScript.ROBOT_LANES.size(),
		"毛の無い時も掃除ロボットは置き、消える毛は 0 本",
	)

	room.open_west = true
	room.open_south = true
	room.open_east = true
	room.open_north = true
	look_room.apply(layout, null)
	_check(look_room.get_window_node() == null, "4 面ともドアの部屋には窓を付けない")

	look_room.apply(MansionLayoutScript.new(), null)
	_check(
		look_room.get_robot_room_id() == &"" and look_room.get_child_count() == 0,
		"部屋の無いレイアウトには何も重ねない",
	)
	look_room.free()
	# setup に渡した環境のノードは、試作の部屋が環境を差し替えなくなった (look_room を解放した) 後に解放する
	environment_node.free()


## 材質の凹凸は、高さの画像があり強さが正の時だけ付くことを検証する
func _check_textured_material() -> void:
	var height: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var with_both: StandardMaterial3D = LookPrototypeRoomScript._make_textured_material(
		Color.WHITE, 0.5, null, height, 1.0, 1.0
	)
	_check(
		with_both.normal_enabled
		and with_both.normal_texture != null
		and not LookPrototypeRoomScript._make_textured_material(
			Color.WHITE, 0.5, null, height, 0.0, 1.0
		).normal_enabled
		and not LookPrototypeRoomScript._make_textured_material(
			Color.WHITE, 0.5, null, null, 1.0, 1.0
		).normal_enabled
		and with_both.uv1_triplanar
		and with_both.uv1_scale.is_equal_approx(Vector3.ONE),
		"凹凸は高さの画像があり強さが正の時だけ付き、テクスチャは繰り返しの長さ 1 m で 3 方向から投影する",
	)


## 画面の表示 (所持金・道具の枠・案内) と、見た目の決まり (書体の太さ)・道具の絵を検証する
func _check_hud_samples() -> void:
	var look_hud: LookPrototypeHud = LookPrototypeHudScript.new()
	look_hud.set_money_digits("1,280")
	_check(
		look_hud.get_money_text() == "所持金 1,280 円" and look_hud.get_tool_slot_count() == 0
		and not (look_hud.get_node("GuideLabel") as Label).visible,
		"画面に所持金が出て、道具を渡す前は道具の枠が無く、毛を狙う前は操作案内を隠す",
	)
	# 手と粘着ローラーを持ち、粘着ローラーを手に持っている。持っていないピンセットの枠は薄く出る
	var hand: StringName = ToolCatalogScript.TOOL_HAND
	var roller: StringName = ToolCatalogScript.TOOL_LINT_ROLLER
	var tweezers: StringName = ToolCatalogScript.TOOL_TWEEZERS
	look_hud.set_tools([hand, tweezers, roller], [hand, roller], roller)
	var marked: Array = []
	var dimmed: Array = []
	var has_icon: Array = []
	for slot: Node in look_hud.get_tool_slot_row().get_children():
		var style: StyleBoxFlat = (slot as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		marked.append(style.border_width_left == 2 and style.border_color == UiTheme.ACCENT_COLOR)
		dimmed.append((slot.get_node("Layout") as Control).modulate.a < 1.0)
		has_icon.append((slot.get_node("Layout/ToolIcon") as TextureRect).texture != null)
	_check(
		look_hud.get_tool_slot_texts() == ["手", "ピンセット", "粘着ローラー"]
		and look_hud.get_selected_tool_slot_index() == 2
		and marked == [false, false, true] and dimmed == [false, true, false]
		and has_icon == [true, true, true],
		"道具の枠は渡した道具を名前と絵で並べ (持ち替えは Q と道具のメニューで、番号のキーは無い)、手に持っている枠だけに強い色の 2 px の線、"
		+ "持っていない枠だけを薄くする (文字: %s / 線: %s / 薄い: %s / 絵: %s)"
		% [look_hud.get_tool_slot_texts(), marked, dimmed, has_icon],
	)
	var guide: Label = look_hud.get_node("GuideLabel")
	var usage: String = ToolCatalogScript.usage(roller)
	look_hud.set_interaction_guide(false, false, usage)
	var usage_shown: bool = guide.visible and guide.text == usage
	look_hud.set_interaction_guide(true, true, usage)
	var talk_first: bool = guide.visible and guide.text == LookPrototypeHud.TALK_GUIDE_TEXT
	look_hud.set_interaction_guide(true, false, "")
	var pluck_shown: bool = guide.visible and guide.text == LookPrototypeHud.PLUCK_GUIDE_TEXT
	look_hud.set_interaction_guide(false, false, "")
	_check(
		usage_shown and talk_first and pluck_shown and not guide.visible,
		"案内は、道具を持っている間は使い方の 1 行、買取業者に話しかけられる時はその案内を先に、手で毛を狙う時は"
		+ "つまむ案内を出し、どれも無い時は隠す",
	)
	look_hud.set_tools([hand], [hand], roller)
	_check(
		look_hud.get_selected_tool_slot_index() == -1 and look_hud.get_tool_slot_count() == 1,
		"手に持っている道具が並びに無ければ、手に持っている枠は無い",
	)
	look_hud.set_selected_tool(roller, "粘着ローラー Lv1")
	_check(
		look_hud.get_tool_detail_label().text == "粘着ローラー Lv1"
		and look_hud.get_selected_tool_icon().texture == ToolIcons.icon(roller),
		"手に持っている道具の行に、その道具の絵と様子が出る",
	)
	look_hud.free()
	_check_tool_icons_and_fonts()
	_check_ui_colors()


## どの道具にも別々の絵があり、UI の書体は同梱フォントの太さ (wght) を本文 500・見出し 700 に固定しているか
func _check_tool_icons_and_fonts() -> void:
	var missing: Array[StringName] = []
	var seen: Dictionary = {}
	for tool_def: Dictionary in ToolCatalogScript.TOOLS:
		var texture: Texture2D = ToolIcons.icon(tool_def["id"])
		if texture == null or texture.get_width() != ToolIcons.RASTER_SIZE_PX:
			missing.append(tool_def["id"])
		seen[ToolIcons.SHAPES.get(tool_def["id"], "")] = true
	_check(
		missing.is_empty() and seen.size() == ToolCatalogScript.TOOLS.size(),
		"道具 %d 種のどれにも %d px 四方の別々の絵がある (絵が無い: %s)"
		% [ToolCatalogScript.TOOLS.size(), ToolIcons.RASTER_SIZE_PX, missing],
	)
	var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	var theme: Theme = UiTheme.build_theme()
	var body: FontVariation = theme.default_font as FontVariation
	var strong: FontVariation = theme.get_font("font", "Button") as FontVariation
	_check(
		body != null and strong != null
		and int(body.variation_opentype.get(wght, 0)) == 500
		and int(strong.variation_opentype.get(wght, 0)) == 700,
		"UI の既定の書体は太さ 500、押せる物の書体は太さ 700 (同梱フォントの既定の 100 の Thin では細く薄い) (実際: %s / %s)"
		% [body.variation_opentype if body else null, strong.variation_opentype if strong else null],
	)


## 画面の表示の面が明るい生成りで、面と文字の色の組がどれも読める明るさの差を持つこと。
## 遊んでいる間の面は 3D の絵を透かすので、後ろが真っ黒の時と真っ白の時の両方で確かめる
func _check_ui_colors() -> void:
	var hud_on_black: Color = Color.BLACK.blend(UiTheme.HUD_SURFACE_COLOR)
	var surfaces: Array[Color] = [
		UiTheme.SURFACE_COLOR, UiTheme.CARD_COLOR, hud_on_black,
		Color.WHITE.blend(UiTheme.HUD_SURFACE_COLOR),
	]
	var low: Array[String] = []
	for surface: Color in surfaces:
		if _relative_luminance(surface) < 0.6:
			low.append("面が暗い %s" % surface)
		for text_color: Color in [
			UiTheme.TEXT_COLOR, UiTheme.TEXT_MUTED_COLOR, UiTheme.TEXT_ERROR_COLOR, UiTheme.ACCENT_COLOR,
		]:
			_append_low_contrast(low, text_color, surface, 4.5)
	for button: Color in [
		UiTheme.BUTTON_COLOR, UiTheme.BUTTON_HOVER_COLOR, UiTheme.BUTTON_PRESSED_COLOR,
	]:
		_append_low_contrast(low, UiTheme.TEXT_COLOR, button, 4.5)
		# 道具のメニューで手に持っている道具の行の文字
		_append_low_contrast(low, UiTheme.ACCENT_PRESSED_COLOR, button, 4.5)
	for action: Color in [
		UiTheme.ACCENT_COLOR, UiTheme.ACCENT_HOVER_COLOR, UiTheme.ACCENT_PRESSED_COLOR,
	]:
		_append_low_contrast(low, UiTheme.TEXT_ON_ACCENT_COLOR, action, 4.5)
	_append_low_contrast(low, UiTheme.TEXT_DISABLED_COLOR, UiTheme.BUTTON_DISABLED_COLOR, 3.0)
	_append_low_contrast(low, UiTheme.FLOATING_TEXT_COLOR, UiTheme.FLOATING_OUTLINE_COLOR, 4.5)
	_check(low.is_empty(), "画面の表示の面が明るく、文字がどの面の上でも読める (足りない組: %s)" % [low])


## 文字の色 text_color と面の色 surface の明るさの比 (WCAG 2 のコントラスト比) が minimum 未満なら low に足す
static func _append_low_contrast(
	low: Array[String], text_color: Color, surface: Color, minimum: float
) -> void:
	var first: float = _relative_luminance(text_color) + 0.05
	var second: float = _relative_luminance(surface) + 0.05
	var ratio: float = maxf(first, second) / minf(first, second)
	if ratio < minimum:
		low.append("%s / %s = %.2f" % [text_color, surface, ratio])


## 色の相対輝度 (WCAG 2 の定義)
static func _relative_luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


## MansionWorld が作った部屋の床のメッシュ (衝突体の子) を返す
func _floor_mesh(world: MansionWorld, room_id: StringName) -> MeshInstance3D:
	for child: Node in world.get_node("RoomsRoot/%s/Floor" % String(room_id)).get_children():
		if child is MeshInstance3D:
			return child
	return null


## 見た目を重ねた後、この PR で足した部品 (スーツのラックのハンガーの横棒・左右の袖、椅子に掛けたニットの垂れた端) が
## あり、狙った材質が付き、袖がスーツの前身頃 (毛の面) の左右の外にあるか。物の種類は部屋と並びの番号で決まるため、
## 6 種類が 1 つずつ並ぶ 1 部屋・物 6 個の屋敷で確かめる
func _check_added_parts() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 1
	tuning.object_count = MansionBuilderScript.OBJECT_PRESETS.size()
	# 毛は部品の有無と材質に関わらないため、少ない本数にする
	tuning.hair_count = 1000
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	var world: MansionWorld = MansionWorldScript.new()
	world.rebuild(layout, MansionBuilderScript.build_initial_progress(layout, tuning))
	var look_room: LookPrototypeRoom = LookPrototypeRoomScript.new()
	look_room.apply(layout, world)
	var suit_ok: bool = false
	var knit_ok: bool = false
	for obj: MansionLayout.ObjectDef in layout.objects:
		var object_node: Node = world.get_node("ObjectsRoot/%s" % String(obj.object_id))
		if obj.object_kind == MansionLayoutScript.OBJECT_SUIT_RACK:
			var hanger: MeshInstance3D = object_node.get_node_or_null("Hanger") as MeshInstance3D
			var sleeves: Array[MeshInstance3D] = []
			for sleeve_name: String in ["SleeveLeft", "SleeveRight"]:
				var sleeve: MeshInstance3D = object_node.get_node_or_null(sleeve_name) as MeshInstance3D
				if sleeve != null:
					sleeves.append(sleeve)
			if hanger == null or sleeves.size() != 2:
				continue
			# 前身頃 (毛の面) の幅は MansionBuilder の面の決め方と同じ比率から求める
			var jacket_half_width: float = (
				MansionBuilderScript.SUIT_JACKET_SIZE_RATIO.x * obj.size.x * 0.5
			)
			suit_ok = hanger.material_override == look_room.get_material_for_kind(&"metal")
			for sleeve: MeshInstance3D in sleeves:
				if (
					sleeve.material_override != look_room.get_material_for_kind(&"suit")
					or absf(sleeve.mesh.get_aabb().get_center().x) - sleeve.mesh.get_aabb().size.x * 0.5
					< jacket_half_width - 0.001
				):
					suit_ok = false
		elif obj.object_kind == MansionLayoutScript.OBJECT_KNIT_CHAIR:
			var drape: MeshInstance3D = object_node.get_node_or_null("KnitDrape") as MeshInstance3D
			knit_ok = (
				drape != null and drape.material_override == look_room.get_material_for_kind(&"knit")
			)
	_check(
		suit_ok,
		"スーツのラックにハンガーの横棒 (金属) と左右の袖 (スーツの生地) があり、袖は前身頃の左右の外にある",
	)
	_check(knit_ok, "椅子に掛けたニットに、座面の前に垂れた端 (ニットの素材) がある")
	look_room.free()
	world.free()



## node の下の MeshInstance3D をすべて返す
func _meshes_under(node: Node) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for child: Node in node.get_children():
		if child is MeshInstance3D:
			meshes.append(child)
		meshes.append_array(_meshes_under(child))
	return meshes


## selfcheck の判定に結果を渡す
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)
