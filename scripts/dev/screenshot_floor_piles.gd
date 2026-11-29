extends RefCounted
## 入室時の屋敷と、1 つの塊から毛を取っていく様子を同じ横からの画角で撮る。

## 家具に遮られないカメラ位置を探す。
const ViewPoint := preload("res://scripts/dev/view_point.gd")
## 掃除ロボットによる色別の回収。
const Pick := preload("res://scripts/dev/floor_pile_pick.gd")
## 隣の塊とは床が見える隙間があり、100 本取ると大きさを比べられる塊を撮る。
const PICK_COUNT: int = 100
## 最大半径 20 cm の塊を、根元の重心のずれを含めて囲む。
const PILE_RADIUS_M: float = 0.28
## 撮影する塊の外周からさらに 10 cm は別の毛がないことを確かめる。
const CLEAR_RADIUS_M: float = 0.38


## 入室時のカメラは前の版と同じ。個々の毛の高さが分かるよう、比較の間だけ床近くにカメラを置く。
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	main.pluck_popup_label.hide()
	var layout: MansionLayout = main.get_game_state().current_layout
	var player: FirstPersonPlayer = main.player
	for room: MansionLayout.RoomDef in layout.rooms.slice(0, 2):
		player.set_spawn(room.center + layout.spawn_position, layout.spawn_yaw)
		await tree.physics_frame
		player.look_at_point(room.center + Vector3(0, 0.35, -0.9))
		if not await snapshot.call("tmp/screenshot-pile-enter-%s.png" % room.room_id):
			return false
	player.set_spawn(Vector3(-0.35, 0, -0.6), 0.0)
	await tree.physics_frame
	player.look_at_point(Vector3(-2.25, 0.25, -1.65))
	if not await snapshot.call("tmp/screenshot-pile-sofa.png"):
		return false
	var field: Node3D = main.mansion_world.get_hair_field()
	var ids := _isolated_pile(field)
	if ids.is_empty():
		push_error("手で 100 本取って比較できる独立した毛の塊が見つからない")
		return false
	var center := _center(field, ids)
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.global_position = _side_camera(layout, field, center)
	camera.look_at(center)
	camera.make_current()
	var ok: bool = await _capture_removal(main, field, center, ids, snapshot)
	camera.free()
	player.get_camera().make_current()
	return ok


## 隣の塊も同じ方向に見える場所から見上げ、家具が背景を塞ぐ時は別の方向を試す。
static func _side_camera(layout: MansionLayout, field: Node3D, center: Vector3) -> Vector3:
	var room: MansionLayout.RoomDef = layout.rooms[0]
	var preferred: Vector3 = center - room.center
	var nearest: float = INF
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		var id: int = field.get_hair_id_at_slot(0, slot)
		var other: Vector3 = field.get_hair_transform(id).origin
		var distance: float = center.distance_to(other)
		if distance <= CLEAR_RADIUS_M or distance >= nearest:
			continue
		if ViewPoint._is_line_clear(layout, room.room_id, center, other):
			var direction: Vector3 = (center - other).slide(Vector3.UP).normalized()
			if ViewPoint._is_line_clear(layout, room.room_id, center + direction * 0.4, center):
				preferred = direction
				nearest = distance
	return ViewPoint.clear_spot(layout, room, center, 0.4, preferred) + Vector3.UP * 0.14


## 床に置いた根元の座標から、床板を挟んでほかの塊から離れている小ぶりな塊を選ぶ。
static func _isolated_pile(field: Node3D) -> PackedInt32Array:
	var count: int = field.get_surface_visible_instance_count(0)
	var visited: Dictionary[int, bool] = {}
	var best := PackedInt32Array()
	for slot: int in range(count):
		var id: int = field.get_hair_id_at_slot(0, slot)
		if visited.has(id):
			continue
		var point: Vector3 = field.get_hair_transform(id).origin
		var near: PackedInt32Array = field.find_hairs_near(0, point, PILE_RADIUS_M, count)
		var center := _center(field, near)
		var pile: PackedInt32Array = field.find_hairs_near(0, center, PILE_RADIUS_M, count)
		for member: int in pile:
			visited[member] = true
		if pile.size() <= PICK_COUNT or (not best.is_empty() and pile.size() >= best.size()):
			continue
		if field.find_hairs_near(0, center, CLEAR_RADIUS_M, count).size() == pile.size():
			best = pile
	return best


## 選んだ毛の実座標の重心。
static func _center(field: Node3D, ids: PackedInt32Array) -> Vector3:
	var sum := Vector3.ZERO
	for id: int in ids:
		sum += field.get_hair_transform(id).origin
	return sum / ids.size()


## 塊の一番上にある実際の毛から手で取り、残った全色を同じ回収位置の掃除ロボットに渡す。
static func _capture_removal(
	main: Node3D, field: Node3D, center: Vector3, ids: PackedInt32Array, snapshot: Callable
) -> bool:
	if not await snapshot.call("tmp/screenshot-pile-side.png"):
		return false
	var top_first: Array = Array(ids)
	top_first.sort_custom(func(a: int, b: int) -> bool:
		return field.get_hair_transform(a).origin.y > field.get_hair_transform(b).origin.y)
	var initial: int = field.get_surface_visible_instance_count(0)
	var total: int = main.get_game_state().get_total_remaining_hairs()
	for i: int in range(PICK_COUNT):
		var hair: int = top_first[i]
		var root: Vector3 = field.get_hair_transform(hair).origin
		if main.hand.pluck_at({"surface_index": 0, "point": root}) != 1 or field.has_hair(hair):
			push_error("床の塊の上にある毛を手で取れない")
			return false
		if i + 1 in [1, PICK_COUNT]:
			if (field.get_surface_visible_instance_count(0) != initial - i - 1
					or main.get_game_state().get_total_remaining_hairs() != total - i - 1):
				return false
			if not await snapshot.call("tmp/screenshot-pile-pick-%d.png" % (i + 1)):
				return false
	var counts: Dictionary[StringName, int] = {}
	for id: int in ids:
		if field.has_hair(id):
			var color: StringName = main.mansion_world.get_hair_color_id(id)
			counts[color] = counts.get(color, 0) + 1
	Pick.robot_pick_colors(main, 0, center, counts)
	if (field.get_surface_visible_instance_count(0) != initial - ids.size()
			or main.get_game_state().get_total_remaining_hairs() != total - ids.size()):
		return false
	for id: int in ids:
		if field.has_hair(id):
			return false
	main.pluck_popup_label.hide()
	print("玄関の塊 %d 本。手で 1 本、計 100 本、掃除ロボットで残り全数を回収" % ids.size())
	return await snapshot.call("tmp/screenshot-pile-cleared.png")
