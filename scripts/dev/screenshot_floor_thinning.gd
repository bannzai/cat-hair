extends RefCounted
## 既定の本数の屋敷の 1 部屋で、毛を取るほど床の層が薄くなり床板が見えていく様子を、同じ位置から撮る (issue #237)。

## 部屋の毛を決めた割合まで取る手順
const PilePick := preload("res://scripts/dev/floor_pile_pick.gd")
## 撮る時の、最初の本数から取った割合 (%)。80 は住人がご機嫌になる頃
const TAKEN_PERCENTS: PackedInt32Array = [0, 25, 50, 75, 80, 90]
## 見下ろす角度 (rad)。部屋の中ほどの床と奥の壁際の床が画面の大半を占める角度
const LOOK_PITCH: float = -0.6


## 最初の部屋の入口から、取った割合ごとに tmp/screenshot-thinning-<割合>.png を撮る。撮れたら true
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	var layout: MansionLayout = main.get_game_state().current_layout
	var player: FirstPersonPlayer = main.player
	var layer: FloorFur = main.mansion_world.get_hair_field().get_node(
		"HairSurface_%s_floor" % layout.rooms[0].room_id).get_child(0)
	for percent: int in TAKEN_PERCENTS:
		PilePick.clean_room(main, layout.rooms[0].room_id, 1.0 - percent / 100.0)
		PilePick.settle(layer)
		player.set_spawn(layout.spawn_position, layout.spawn_yaw)
		await tree.physics_frame
		player.apply_look_delta(
			Vector2(0.0, (player.get_pitch() - LOOK_PITCH) / player.mouse_sensitivity))
		if not await snapshot.call("tmp/screenshot-thinning-%02d.png" % percent):
			return false
	return true
