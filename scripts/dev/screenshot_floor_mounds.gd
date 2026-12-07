extends RefCounted
## 上限まで積もった床にわざと置いた毛の山 (FloorMounds。issue #146) を撮る。山のある部屋に入った所から部屋を見渡す
## 画面と、いちばん大きい山に近づいて見る画面。立つ所と見る所を print し、山を置く前の版で同じ画角を撮って並べられるようにする。

## 家具に遮られないカメラ位置を探す。
const ViewPoint := preload("res://scripts/dev/view_point.gd")
## 山に近づいて見る時に、山の頂から立つ所までの水平の距離 (m)。すそ野 (半径 1.2 m まで) の外から、山の全体と
## まわりの床が 1 枚に入る距離
const CLOSE_VIEW_DISTANCE_M: float = 2.4
## 部屋を見渡す時に、山の頂から立つ所までの水平の距離 (m)。部屋の 6 m の幅のうち、反対側の壁際から見る距離
const OVERVIEW_DISTANCE_M: float = 3.6


## 今の屋敷 (毛の本数は呼ぶ側が上限を超える本数にしておく) の山を撮る。山が無ければ失敗として false
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	var layout: MansionLayout = main.get_game_state().current_layout
	var field: Node3D = main.mansion_world.get_hair_field()
	var biggest: Dictionary = {}
	var biggest_room: MansionLayout.RoomDef = null
	for index: int in range(field._surfaces.size()):
		var drift: FloorDrift = (field._surfaces[index] as Dictionary).get("drift")
		if drift == null:
			continue
		var surface: MansionLayout.SurfaceDef = main.mansion_world.get_surface_def(index)
		for mound: Dictionary in drift.mounds():
			print("毛の山: 面 %s・頂 %s・すそ野の半径 %.2f m" % [surface.surface_id, mound["center"], mound["radius"]])
			if biggest.is_empty() or float(mound["radius"]) > float(biggest["radius"]):
				biggest = mound
				for room: MansionLayout.RoomDef in layout.rooms:
					if room.room_id == surface.room_id:
						biggest_room = room
	if biggest.is_empty() or biggest_room == null:
		push_error("上限を超える本数の屋敷に毛の山が無い")
		return false
	var center: Vector2 = biggest["center"]
	var peak := Vector3(center.x, 0.0, center.y)
	var toward_room: Vector3 = (biggest_room.center - peak).normalized()
	var player: FirstPersonPlayer = main.player
	var views: Array = [
		["overview", OVERVIEW_DISTANCE_M, 0.1], ["close", CLOSE_VIEW_DISTANCE_M, 0.3],
	]
	for view: Array in views:
		var spot: Vector3 = ViewPoint.clear_spot(layout, biggest_room, peak, view[1], toward_room)
		var look: Vector3 = peak + Vector3.UP * float(view[2])
		print("毛の山の撮影 %s: 立つ所 %s・見る所 %s" % [view[0], spot, look])
		player.set_spawn(spot, 0.0)
		await tree.physics_frame
		player.look_at_point(look)
		if not await snapshot.call("tmp/screenshot-mound-%s-layer.png" % view[0]):
			return false
	return true
