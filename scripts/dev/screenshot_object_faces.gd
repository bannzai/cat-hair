extends RefCounted
## 屋敷に置く物を 1 種類ずつ斜め上から撮り、背もたれ・肘掛け・側面の毛が物の表面に付いて見えるかを確かめる画面を撮る
## (ソファは背面から、壁に掛けた上着は正面からも撮る)。撮った PNG は tmp/screenshot-object-<名前>.png。

## 屋敷ビルダーロジックスクリプト (物の種類の一覧と面の id)
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 屋敷レイアウト型スクリプト
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 斜め上から撮る時のカメラの向き (物の局所座標。前 +Z の右上から見下ろす)
const DIAGONAL_VIEW_DIRECTION: Vector3 = Vector3(0.6, 0.75, 1.0)
## 壁に掛けた物を撮る時のカメラの向き (物の局所座標。前 +Z の正面から少し右上)。壁に寄りすぎず、上着の襟元と右の袖が
## 前身頃と一緒に写る向き
const WALL_VIEW_DIRECTION: Vector3 = Vector3(0.25, 0.1, 1.0)
## 背面から撮る時のカメラの向き (物の局所座標。後ろ -Z の少し右上から)
const BACK_VIEW_DIRECTION: Vector3 = Vector3(0.35, 0.55, -1.0)
## 物の大きさ (幅・高さ・奥行の大きい方) に掛けるカメラの距離の比率。物の全体が画面に収まり、毛の 1 本が見分けられる距離
const VIEW_DISTANCE_RATIO: float = 1.1
## カメラの距離に足す余白 (m)。小さい物 (足のせ台) でも近づきすぎない
const VIEW_DISTANCE_MARGIN_M: float = 0.45
## カメラを部屋の壁から離す距離 (m)。壁の厚みの半分 0.07 m より離し、壁の面を写さない
const CAMERA_WALL_MARGIN_M: float = 0.2


## 物の種類ごとの斜め上の画面・ソファの背面の画面・壁に掛けた上着の正面の画面を撮る。撮れたら true
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	main.pluck_popup_label.hide()
	var layout: MansionLayout = main.get_game_state().current_layout
	var camera: Camera3D = Camera3D.new()
	main.add_child(camera)
	camera.make_current()
	var ok: bool = true
	var shot_kinds: Dictionary = {}
	for obj: MansionLayout.ObjectDef in layout.objects:
		if not ok or shot_kinds.has(obj.object_kind) or obj.wall_mounted:
			continue
		shot_kinds[obj.object_kind] = true
		ok = await _shoot(tree, layout, camera, obj, DIAGONAL_VIEW_DIRECTION, snapshot,
			"tmp/screenshot-object-%s.png" % String(obj.object_kind))
	for obj: MansionLayout.ObjectDef in layout.objects:
		if not ok:
			break
		if obj.wall_mounted:
			ok = await _shoot(tree, layout, camera, obj, WALL_VIEW_DIRECTION, snapshot,
				"tmp/screenshot-object-wall-suit.png")
	var sofa_back: MansionLayout.ObjectDef = _object_with_face(
		layout, MansionLayoutScript.OBJECT_SOFA, &"back_rear"
	)
	if ok and sofa_back == null:
		push_error("背面の毛の面があるソファが屋敷に無い")
		ok = false
	if ok:
		ok = await _shoot(tree, layout, camera, sofa_back, BACK_VIEW_DIRECTION, snapshot,
			"tmp/screenshot-object-sofa-back.png")
	camera.free()
	main.player.get_camera().make_current()
	return ok


## 屋敷 layout の物 obj を、物の局所座標の向き view_direction から見た画面を path に撮る。撮れたら true
static func _shoot(
	tree: SceneTree,
	layout: MansionLayout,
	camera: Camera3D,
	obj: MansionLayout.ObjectDef,
	view_direction: Vector3,
	snapshot: Callable,
	path: String,
) -> bool:
	var room: MansionLayout.RoomDef = null
	for candidate: MansionLayout.RoomDef in layout.rooms:
		if candidate.room_id == obj.room_id:
			room = candidate
	var target: Vector3 = obj.position + Vector3(0.0, obj.size.y * 0.55, 0.0)
	var camera_position: Vector3 = (
		target + Basis(Vector3.UP, obj.rotation_y) * view_direction.normalized()
		* (maxf(obj.size.x, maxf(obj.size.y, obj.size.z)) * VIEW_DISTANCE_RATIO + VIEW_DISTANCE_MARGIN_M)
	)
	# 物の背面が壁の近くにある時も壁の外から撮らないよう、カメラを部屋の内側に収める
	var inner_half: Vector3 = room.size * 0.5 - Vector3.ONE * CAMERA_WALL_MARGIN_M
	camera.global_position = Vector3(
		clampf(camera_position.x, room.center.x - inner_half.x, room.center.x + inner_half.x),
		camera_position.y,
		clampf(camera_position.z, room.center.z - inner_half.z, room.center.z + inner_half.z),
	)
	camera.look_at(target)
	await tree.process_frame
	return await snapshot.call(path)


## 種類 object_kind の物のうち、面の名前 face_name の面が登録された最初の物 (無ければ null)
static func _object_with_face(
	layout: MansionLayout, object_kind: StringName, face_name: StringName
) -> MansionLayout.ObjectDef:
	for obj: MansionLayout.ObjectDef in layout.objects:
		if (
			obj.object_kind == object_kind
			and layout.find_surface(MansionBuilderScript.object_face_surface_id(obj.object_id, face_name))
			!= null
		):
			return obj
	return null
