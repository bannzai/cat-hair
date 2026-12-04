extends RefCounted
## 毛の見た目の候補ごとに、部屋を見渡した画面と床の毛の塊に近づいた画面を撮る (issue #121)。
## 撮り終えたら切り替えていない時の見た目に戻す。

## 毛の見た目の候補と今選んでいる見た目
const HairLook := preload("res://scripts/hair_look.gd")
## 床の毛の塊を選び、横から見るカメラの位置を決める手順
const FloorPiles := preload("res://scripts/dev/screenshot_floor_piles.gd")


## 候補ごとに tmp/screenshot-look-<id>-room.png (部屋を見渡す) と tmp/screenshot-look-<id>-near.png
## (床の毛の塊を 40 cm 横から見る) を撮る。どちらも全部の候補で同じ位置と向きから撮る
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	main.pluck_popup_label.hide()
	var layout: MansionLayout = main.get_game_state().current_layout
	var player: FirstPersonPlayer = main.player
	var room: MansionLayout.RoomDef = layout.rooms[0]
	var field: Node3D = main.mansion_world.get_hair_field()
	var ids: PackedInt32Array = FloorPiles._isolated_pile(field)
	if ids.is_empty():
		push_error("見た目の候補を近くで撮る床の毛の塊が見つからない")
		return false
	var center: Vector3 = FloorPiles._center(field, ids)
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.global_position = FloorPiles._side_camera(layout, field, center)
	camera.look_at(center)
	var ok: bool = true
	for look_id: StringName in HairLook.LOOK_IDS:
		HairLook.select(tree, look_id)
		player.get_camera().make_current()
		player.set_spawn(room.center + layout.spawn_position, layout.spawn_yaw)
		await tree.physics_frame
		player.look_at_point(room.center + Vector3(0, 0.35, -0.9))
		ok = await snapshot.call("tmp/screenshot-look-%s-room.png" % look_id)
		if not ok:
			break
		camera.make_current()
		ok = await snapshot.call("tmp/screenshot-look-%s-near.png" % look_id)
		if not ok:
			break
	camera.free()
	player.get_camera().make_current()
	HairLook.select(tree, HairLook.DEFAULT_LOOK)
	return ok
