extends RefCounted
## 既定の屋敷の床を、入室・家具際・横から見た山・同じ所を掘った跡の順に撮る。


## 前後を比較できるよう立ち位置と見る方向を固定する。比較用の版でも同じ手順を使う。
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	# 直前の別シナリオで取った 1 本の通知を、新しい屋敷の撮影に残さない。
	main.pluck_popup_label.hide()
	var state: Node = main.get_game_state()
	var layout: MansionLayout = state.current_layout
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
	var point := Vector3(-1.55, 0.0, 1.35)
	player.set_spawn(Vector3(0.25, 0, 2.2), 0.0)
	await tree.physics_frame
	player.look_at_point(point + Vector3.UP * 0.4)
	if not await snapshot.call("tmp/screenshot-pile-side.png"):
		return false
	player.set_spawn(point + Vector3(0.4, 0, 0.52), 0.0)
	await tree.physics_frame
	player.look_at_point(point + Vector3.UP * 0.15)
	var world: MansionWorld = main.mansion_world
	var field: Node3D = world.get_hair_field()
	var floor_surface: MansionLayout.SurfaceDef = layout.surfaces[0]
	var initial: int = field.get_surface_remaining_count(0)
	var count: int = 0
	for goal: int in [0, 1, 100]:
		while count < goal:
			# 毎回同じ XZ で表面を測り直し、掘るにつれて狙う高さも下げる。
			var hit: Dictionary = field.intersect_surfaces(point + Vector3.UP * 2, Vector3.DOWN, 2.1)
			if hit.is_empty() or int(hit["surface_index"]) != 0:
				return false
			var ids: PackedInt32Array = field.find_hairs_near(0, hit["point"], 0.75, 1)
			if ids.is_empty():
				return false
			if not state.pluck_hair(floor_surface.surface_id, world.get_hair_color_id(ids[0]))["plucked"]:
				return false
			if not field.remove_hair(ids[0]):
				return false
			count += 1
			if count % 10 == 0:
				await tree.process_frame
		if not await snapshot.call("tmp/screenshot-pile-pick-%d.png" % goal):
			return false
	for percent: int in [10, 50]:
		var goal := floori(initial * percent / 100.0)
		if not preload("res://scripts/dev/floor_pile_pick.gd").robot_pick(main, 0, point, goal - count):
			return false
		count = goal
		if not await snapshot.call("tmp/screenshot-pile-robot-%d.png" % percent):
			return false
	return true
