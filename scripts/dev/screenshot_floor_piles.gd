extends RefCounted
## 床に積もった毛を撮る: 部屋に入った時の見渡し・ソファの前・扉の開口・床置きのスーツ掛けの台 (issue #133)、
## 机の下を横から・ソファを上から (issue #140)。
## 全部の毛を 1 本ずつ描く本数と、描く上限を超える本数 (層の面) の両方で同じ画角を撮る。owner が
## https://github.com/bannzai/cat-hair/issues/133 に貼った 3 枚 (下に物の無い盛り上がり・扉の開口・スーツ掛けの台) と並べて見比べる。
## 上限を超える本数では、わざと置いた毛の山 (issue #146) も撮る。

## 家具に遮られないカメラ位置を探す。
const ViewPoint := preload("res://scripts/dev/view_point.gd")
## 全部の毛を 1 本ずつ描く屋敷の本数 (LOOSE_HAIR_COUNT) を使う
const IntegrationDefaultCountScript := preload("res://scripts/dev/integration_default_count.gd")
## 描く上限を超える屋敷の毛の本数 (開発者設定で選べる上限に近い本数。owner が遊んだ画面と同じ層の面になる)
const LAYER_HAIR_COUNT: int = 9999999
## 扉の開口・スーツ掛けを撮る時に立つ距離 (m)。開口の両側の床と、スーツ掛けの台から上着までが 1 枚に入る距離
const VIEW_DISTANCE_M: float = 1.4
## 机の下を横から撮る時に、机の中心から立つ所までの水平の距離 (m)。天板の下の奥の床と、机の脇の床が 1 枚に入る距離
const TABLE_VIEW_DISTANCE_M: float = 1.7
## ソファの座面を上から撮る時に、ソファの中心から立つ所までの水平の距離 (m)。座面を見下ろし、まわりの床も入る距離
const SOFA_TOP_VIEW_DISTANCE_M: float = 1.0
## 部屋の隅を撮る時に隅から離れる水平の距離 (m)。隅で交わる 2 枚の壁の際が 1 m ほどずつ入る距離
const CORNER_VIEW_DISTANCE_M: float = 2.0


## 全部の毛を 1 本ずつ描く本数の屋敷で撮った後に、描く上限を超える本数で作り直して同じ画角を撮り、既定の本数に戻す。撮れたら true
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	main.pluck_popup_label.hide()
	var game_state: Node = main.get_game_state()
	var tuning := MansionTuning.new()
	tuning.hair_count = IntegrationDefaultCountScript.LOOSE_HAIR_COUNT
	game_state.apply_tuning_and_rebuild(tuning, false)
	await tree.process_frame
	if not await _capture_views(tree, main, snapshot, ""):
		return false
	tuning.hair_count = LAYER_HAIR_COUNT
	game_state.apply_tuning_and_rebuild(tuning, false)
	await tree.process_frame
	var ok: bool = await _capture_views(tree, main, snapshot, "-layer")
	if ok:
		ok = await preload("res://scripts/dev/screenshot_floor_mounds.gd").capture(tree, main, snapshot)
	if ok:
		ok = await preload("res://scripts/dev/screenshot_floor_dig.gd").capture(tree, main, snapshot)
	game_state.apply_tuning_and_rebuild(MansionTuning.new(), false)
	await tree.process_frame
	if ok:
		ok = await preload("res://scripts/dev/screenshot_floor_thinning.gd").capture(tree, main, snapshot)
	game_state.apply_tuning_and_rebuild(MansionTuning.new(), false)
	await tree.process_frame
	return ok


## 部屋に入った時の見渡し・ソファの前・扉の開口・床置きのスーツ掛けを、名前の末尾 suffix を付けて撮る
static func _capture_views(
	tree: SceneTree, main: Node3D, snapshot: Callable, suffix: String
) -> bool:
	var layout: MansionLayout = main.get_game_state().current_layout
	var player: FirstPersonPlayer = main.player
	for room: MansionLayout.RoomDef in layout.rooms.slice(0, 2):
		player.set_spawn(room.center + layout.spawn_position, layout.spawn_yaw)
		await tree.physics_frame
		player.look_at_point(room.center + Vector3(0, 0.35, -0.9))
		if not await snapshot.call("tmp/screenshot-pile-enter-%s%s.png" % [room.room_id, suffix]):
			return false
	player.set_spawn(Vector3(-0.35, 0, -0.6), 0.0)
	await tree.physics_frame
	player.look_at_point(Vector3(-2.25, 0.25, -1.65))
	if not await snapshot.call("tmp/screenshot-pile-sofa%s.png" % suffix):
		return false
	# 壁際と部屋の隅に吹きだまる毛 (issue #135)。最初の部屋の北西の隅を、部屋の中ほどの側から見下ろす
	var hall: MansionLayout.RoomDef = layout.rooms[0]
	var inner: Vector2 = (
		Vector2(hall.size.x, hall.size.z) * 0.5 - Vector2.ONE * MansionWorld.WALL_THICKNESS_M
	)
	var corner: Vector3 = hall.center + Vector3(-inner.x, 0.0, -inner.y)
	player.set_spawn(ViewPoint.clear_spot(
		layout, hall, corner, CORNER_VIEW_DISTANCE_M, (hall.center - corner).normalized()
	), 0.0)
	await tree.physics_frame
	player.look_at_point(corner + Vector3.UP * 0.15)
	if not await snapshot.call("tmp/screenshot-pile-corner%s.png" % suffix):
		return false
	var doorway: MansionLayout.SurfaceDef = _first_doorway(layout)
	if doorway == null:
		push_error("扉の開口の床の面が無い")
		return false
	var room: MansionLayout.RoomDef = _room(layout, doorway.room_id)
	var inward: Vector3 = (room.center - doorway.center).slide(Vector3.UP).normalized()
	player.set_spawn(doorway.center + inward * VIEW_DISTANCE_M, 0.0)
	await tree.physics_frame
	player.look_at_point(doorway.center)
	if not await snapshot.call("tmp/screenshot-pile-doorway%s.png" % suffix):
		return false
	# 脚の間が開いた机の下を横から、ソファの座面を上から撮る (issue #140。owner が issue に貼った 2 枚と同じ向き)
	var table: MansionLayout.ObjectDef = _first_object(layout, MansionLayout.OBJECT_TABLE)
	var sofa: MansionLayout.ObjectDef = _first_object(layout, MansionLayout.OBJECT_SOFA)
	if table == null or sofa == null:
		push_error("机かソファが無い")
		return false
	var table_front: Vector3 = Basis(Vector3.UP, table.rotation_y) * Vector3.BACK
	player.set_spawn(ViewPoint.clear_spot(
		layout, _room(layout, table.room_id), table.position, TABLE_VIEW_DISTANCE_M, table_front
	), 0.0)
	await tree.physics_frame
	player.look_at_point(table.position + Vector3.UP * 0.2)
	if not await snapshot.call("tmp/screenshot-pile-table%s.png" % suffix):
		return false
	var sofa_front: Vector3 = Basis(Vector3.UP, sofa.rotation_y) * Vector3.BACK
	player.set_spawn(ViewPoint.clear_spot(
		layout, _room(layout, sofa.room_id), sofa.position, SOFA_TOP_VIEW_DISTANCE_M, sofa_front
	), 0.0)
	await tree.physics_frame
	player.look_at_point(sofa.position + Vector3.UP * 0.4)
	if not await snapshot.call("tmp/screenshot-pile-sofa-top%s.png" % suffix):
		return false
	var rack: MansionLayout.ObjectDef = _first_standing_rack(layout)
	if rack == null:
		push_error("床に置いたスーツ掛けが無い")
		return false
	var front: Vector3 = Basis(Vector3.UP, rack.rotation_y) * Vector3.BACK
	var spot: Vector3 = ViewPoint.clear_spot(
		layout, _room(layout, rack.room_id), rack.position, VIEW_DISTANCE_M, front
	)
	player.set_spawn(spot, 0.0)
	await tree.physics_frame
	player.look_at_point(rack.position + Vector3.UP * 0.3)
	return await snapshot.call("tmp/screenshot-pile-rack%s.png" % suffix)


## layout の最初の扉の開口の床の面 (無ければ null)
static func _first_doorway(layout: MansionLayout) -> MansionLayout.SurfaceDef:
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if String(surface.surface_id).ends_with(MansionBuilder.DOORWAY_SURFACE_SUFFIX):
			return surface
	return null


## layout の最初の種類 kind の物 (無ければ null)
static func _first_object(layout: MansionLayout, kind: StringName) -> MansionLayout.ObjectDef:
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.object_kind == kind:
			return obj
	return null


## layout の最初の床に置いたスーツ掛け (無ければ null)
static func _first_standing_rack(layout: MansionLayout) -> MansionLayout.ObjectDef:
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.object_kind == MansionLayout.OBJECT_SUIT_RACK and not obj.wall_mounted:
			return obj
	return null


## layout の room_id の部屋
static func _room(layout: MansionLayout, room_id: StringName) -> MansionLayout.RoomDef:
	for room: MansionLayout.RoomDef in layout.rooms:
		if room.room_id == room_id:
			return room
	return null
