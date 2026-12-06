extends RefCounted
## 描く上限を超える本数の屋敷で、床の毛の層の 1 か所を手で取るのと同じ取り方 (描いている毛を 1 本ずつ取る) で床が
## 見えるまで掘り、掘った穴とまわりの層を撮る (issue #136)。

## 家具に遮られないカメラ位置を探す。
const ViewPoint := preload("res://scripts/dev/view_point.gd")
## 掘る所 (高さは今の穴の底) から取る毛を探す半径 (m)。穴の縁の毛は穴の底より層の厚み (最大 8 cm) と吹きだまりの分だけ
## 高い所にあるため、縁の毛まで届く距離にする。近い毛から取るため、穴は掘る所を中心に広がる
const DIG_RADIUS_M: float = 0.3
## 床が見えたかを確かめる、掘る所からの距離 (m)。格子の 1 列分の間隔
const OPEN_CHECK_M: float = 0.1
## 取る本数の上限。1,000 万本の屋敷の床の数列分に積もった本数より十分に多い
const MAX_PICKS: int = 40000
## 層の高さを描き直すまでに取る本数 (高さは次の描画でまとめて下がる)
const PICKS_PER_FRAME: int = 200
## 掘った穴を見る距離 (m)
const VIEW_DISTANCE_M: float = 1.2


## 最初の部屋の床で、部屋の中ほどにいちばん近い描いている毛の所を掘り、穴を見下ろして撮る。撮れたら true
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	var layout: MansionLayout = main.get_game_state().current_layout
	var hall: MansionLayout.RoomDef = layout.rooms[0]
	var field: Node3D = main.mansion_world.get_hair_field()
	var floor_def: MansionLayout.SurfaceDef = main.mansion_world.get_surface_def(0)
	var layer: FloorFur = field.get_node("HairSurface_%s" % floor_def.surface_id).get_child(0)
	var start: PackedInt32Array = field.find_hairs_near(0, hall.center, 2.0, 1)
	if start.is_empty():
		push_error("最初の部屋の床に描いている毛が無い")
		return false
	var point: Vector3 = field.get_hair_transform(start[0]).origin
	var picks: int = 0
	var found: bool = true
	while found and picks < MAX_PICKS and not _is_open(layer, point):
		for _i: int in range(PICKS_PER_FRAME):
			var target := Vector3(point.x, layer.height_at(point), point.z)
			var ids: PackedInt32Array = field.find_hairs_near(0, target, DIG_RADIUS_M, 1)
			found = not ids.is_empty()
			if not found:
				break
			field.remove_hair(ids[0])
			picks += 1
		await tree.process_frame
	print("床を掘った本数 %d (床が見えた: %s)" % [picks, str(_is_open(layer, point))])
	if not _is_open(layer, point):
		push_error("床を %d 本取っても、掘った所の床が見えない" % picks)
		return false
	var player: FirstPersonPlayer = main.player
	var toward: Vector3 = (hall.center - point).slide(Vector3.UP)
	var direction: Vector3 = toward.normalized() if toward.length() > 0.01 else Vector3.BACK
	player.set_spawn(ViewPoint.clear_spot(layout, hall, point, VIEW_DISTANCE_M, direction), 0.0)
	await tree.physics_frame
	player.look_at_point(point)
	return await snapshot.call("tmp/screenshot-pile-dig-layer.png")


## point と、そこから前後左右に OPEN_CHECK_M 離れた所の層の高さがすべて 0 (床が見えている) か
static func _is_open(layer: FloorFur, point: Vector3) -> bool:
	for offset: Vector3 in [
		Vector3.ZERO, Vector3.RIGHT * OPEN_CHECK_M, Vector3.LEFT * OPEN_CHECK_M,
		Vector3.FORWARD * OPEN_CHECK_M, Vector3.BACK * OPEN_CHECK_M,
	]:
		if layer.height_at(point + offset) > 0.0:
			return false
	return true
