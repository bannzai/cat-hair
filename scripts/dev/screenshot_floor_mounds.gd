extends RefCounted
## 上限まで積もった床にわざと置いた毛の山 (FloorMounds。issue #146) を撮る。山のある部屋に入った所から部屋を見渡す
## 画面と、山に近づいて見る画面。立つ所と見る所を print し、山を置く前の版で同じ画角を撮って並べられるようにする。

## 山に近づいて見る時に、山の頂から立つ所までの水平の距離 (m)。すそ野 (半径 1.2 m まで) の外から、山の全体と
## まわりの床が 1 枚に入る距離
const CLOSE_VIEW_DISTANCE_M: float = 2.4
## 部屋を見渡す時に、山の頂から立つ所までの水平の距離 (m)。部屋の 6 m の幅のうち、反対側の壁際から見る距離
const OVERVIEW_DISTANCE_M: float = 3.6


## 立つ所から山の頂までの床の上で、物の置き場の端からこれだけ (m) 離れていない所があれば、物が山を隠すとみなす
const SIGHT_CLEARANCE_M: float = 0.3
## 立つ所を探す向きの数 (山のまわりを等分する)
const SIGHT_DIRECTIONS: int = 16
## 立つ所から山までの線を調べる点の数
const SIGHT_SAMPLES: int = 24


## 今の屋敷 (毛の本数は呼ぶ側が上限を超える本数にしておく) の山を撮る。見渡す距離から物に隠れずに見える山のうち、
## いちばん大きい山を選ぶ。山が無いか、どの山も隠れる時は失敗として false
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	var layout: MansionLayout = main.get_game_state().current_layout
	var field: Node3D = main.mansion_world.get_hair_field()
	var candidates: Array[Dictionary] = []
	for index: int in range(field._surfaces.size()):
		var drift: FloorDrift = (field._surfaces[index] as Dictionary).get("drift")
		if drift == null:
			continue
		var surface: MansionLayout.SurfaceDef = main.mansion_world.get_surface_def(index)
		var blockers: Array[Dictionary] = MansionWorld.surface_exclusions(layout, surface)
		for mound: Dictionary in drift.mounds():
			print("毛の山: 面 %s・頂 %s・すそ野の半径 %.2f m" % [surface.surface_id, mound["center"], mound["radius"]])
			candidates.append({"mound": mound, "room": surface.room_id, "blockers": blockers})
	candidates.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["mound"]["radius"]) > float(b["mound"]["radius"])
	)
	var player: FirstPersonPlayer = main.player
	for candidate: Dictionary in candidates:
		var room: MansionLayout.RoomDef = null
		for each: MansionLayout.RoomDef in layout.rooms:
			if each.room_id == candidate["room"]:
				room = each
		var center: Vector2 = candidate["mound"]["center"]
		var spots: Array[Vector3] = []
		for distance: float in [OVERVIEW_DISTANCE_M, CLOSE_VIEW_DISTANCE_M]:
			var spot: Variant = _open_spot(room, center, distance, candidate["blockers"])
			if spot == null:
				break
			spots.append(spot)
		if spots.size() < 2:
			continue
		var peak := Vector3(center.x, 0.0, center.y)
		var views: Array = [["overview", spots[0], 0.1], ["close", spots[1], 0.3]]
		for view: Array in views:
			var look: Vector3 = peak + Vector3.UP * float(view[2])
			print("毛の山の撮影 %s: 立つ所 %s・見る所 %s" % [view[0], view[1], look])
			player.set_spawn(view[1], 0.0)
			await tree.physics_frame
			player.look_at_point(look)
			if not await snapshot.call("tmp/screenshot-mound-%s-layer.png" % view[0]):
				return false
		return true
	push_error("上限を超える本数の屋敷に、物に隠れずに撮れる毛の山が無い")
	return false


## 山の頂 center から水平に distance 離れ、部屋 room の中で、頂までの床の上が物の置き場から SIGHT_CLEARANCE_M 以上
## 離れている立つ所。部屋の中心の側の向きから順に探し、無ければ null
static func _open_spot(
	room: MansionLayout.RoomDef, center: Vector2, distance: float, blockers: Array[Dictionary]
) -> Variant:
	var toward: Vector2 = Vector2(room.center.x, room.center.z) - center
	if toward.length() < 0.01:
		toward = Vector2.DOWN
	toward = toward.normalized()
	var half: Vector2 = Vector2(room.size.x, room.size.z) * 0.5 - Vector2.ONE * SIGHT_CLEARANCE_M
	for step: int in range(SIGHT_DIRECTIONS):
		var angle: float = TAU * float(step) / float(SIGHT_DIRECTIONS)
		var spot: Vector2 = center + toward.rotated(angle) * distance
		var local: Vector2 = spot - Vector2(room.center.x, room.center.z)
		if absf(local.x) > half.x or absf(local.y) > half.y:
			continue
		var clear: bool = true
		for sample: int in range(SIGHT_SAMPLES):
			var point: Vector2 = spot.lerp(center, float(sample) / float(SIGHT_SAMPLES - 1))
			for footprint: Dictionary in blockers:
				if FloorDrift._distance_to(point, footprint) < SIGHT_CLEARANCE_M:
					clear = false
		if clear:
			return Vector3(spot.x, 0.0, spot.y)
	return null
