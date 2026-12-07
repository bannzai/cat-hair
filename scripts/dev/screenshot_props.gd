extends RefCounted
## 猫・買取業者・掃除ロボットと、形を自作した物 (カーペット・スーツの上着とラック・ニットを掛けた椅子) を、
## 撮影用のカメラで寄って撮る (issue #147。形を作り直す前後を同じ構図で見比べるため)。
## 撮る画像は tmp/screenshot-prop-<名前>.png。

## 昼寝の形 (胴を下げる高さ) の単一情報源
const AutomationControllerScript := preload("res://scripts/automation/automation_controller.gd")
## 猫の胴の高さ (カメラの狙う所)
const CatRulesScript := preload("res://scripts/automation/cat_rules.gd")
## 物の種類の定数
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 寄って撮る物の種類と、撮る画像の名前
const PROP_KINDS: Array[StringName] = [
	MansionLayoutScript.OBJECT_CARPET,
	MansionLayoutScript.OBJECT_SUIT_RACK,
	MansionLayoutScript.OBJECT_KNIT_CHAIR,
]
## 猫から斜め前のカメラまでの距離 (m)。猫の体 (長さ約 0.5 m) と名札が画面に収まる距離
const CAT_CAMERA_DISTANCE_M: float = 0.75
## 買取業者の顔を撮るカメラの、顔からの距離 (m)。頭と肩が画面に収まる距離
const TRADER_FACE_DISTANCE_M: float = 0.55
## 買取業者の顔の高さ (背の高さに対する比率。目の高さの見当)
const TRADER_FACE_HEIGHT_RATIO: float = 0.93


## 寄った絵を全部撮る。snapshot は (main, path) を受けて画面を保存し、保存できたら true を返す。撮れたら空文字、
## 撮れない時は理由
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> String:
	var camera: Camera3D = Camera3D.new()
	main.add_child(camera)
	camera.make_current()
	main.player.hide()
	var error: String = await _capture_cats(tree, main, camera, snapshot)
	if error.is_empty():
		error = await _capture_trader(main, camera, snapshot)
	if error.is_empty():
		error = await _capture_robot(main, camera, snapshot)
	if error.is_empty():
		error = await _capture_objects(main, camera, snapshot)
	camera.free()
	main.player.show()
	main.player.get_camera().make_current()
	return error


## 猫 3 匹を斜め前から 1 枚ずつ撮り、1 匹目は昼寝の形 (胴を下げ、脚をたたむ) も撮る
static func _capture_cats(
	tree: SceneTree, main: Node3D, camera: Camera3D, snapshot: Callable
) -> String:
	var routes: Array[Dictionary] = main.get_game_state().automation.get_cat_routes()
	for route: Dictionary in routes:
		var cat: Node3D = main.automation.get_cat_node(route["cat_id"])
		if cat == null:
			return "猫 %s が屋敷にいない" % String(route["cat_id"])
		_aim_at_cat(camera, cat)
		if not await snapshot.call(main, "tmp/screenshot-prop-cat-%s.png" % String(route["cat_id"])):
			return "猫 %s を撮れない" % String(route["cat_id"])
	var first: Node3D = main.automation.get_cat_node(routes[0]["cat_id"])
	var body: Node3D = first.get_node("Body")
	var legs: Node3D = first.get_node("Legs")
	var body_y: float = body.position.y
	var legs_visible: bool = legs.visible
	body.position.y = -AutomationControllerScript.NAP_LOWER_M
	legs.visible = false
	await tree.process_frame
	_aim_at_cat(camera, first)
	var ok: bool = await snapshot.call(main, "tmp/screenshot-prop-cat-nap.png")
	body.position.y = body_y
	legs.visible = legs_visible
	return "" if ok else "昼寝の形の猫を撮れない"


## 猫の顔の向き (-Z) から右へ 40 度ずらした斜め前、猫の目より少し上にカメラを置き、胴を狙う
static func _aim_at_cat(camera: Camera3D, cat: Node3D) -> void:
	var center: Vector3 = cat.global_position + Vector3.UP * CatRulesScript.BODY_CENTER_HEIGHT_M
	var direction: Vector3 = (
		cat.global_basis * Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-40.0))
	).normalized()
	camera.global_position = center + direction * CAT_CAMERA_DISTANCE_M + Vector3.UP * 0.18
	camera.look_at(center)


## 買取業者の顔を正面の少し横から撮る
static func _capture_trader(main: Node3D, camera: Camera3D, snapshot: Callable) -> String:
	var trader: Vector3 = main.mansion_world.get_trader_position()
	var face: Vector3 = trader + Vector3.UP * MansionWorld.TRADER_HEIGHT_M * TRADER_FACE_HEIGHT_RATIO
	# 買取業者は部屋の中 (北。-Z) を向いて立つ
	camera.global_position = face + Vector3(0.18, 0.0, -TRADER_FACE_DISTANCE_M)
	camera.look_at(face)
	if not await snapshot.call(main, "tmp/screenshot-prop-trader-face.png"):
		return "買取業者の顔を撮れない"
	return ""


## 走っている掃除ロボットの 1 台目を斜め上から撮る
static func _capture_robot(main: Node3D, camera: Camera3D, snapshot: Callable) -> String:
	if main.automation.get_robot_node_count() == 0:
		return "掃除ロボットが屋敷にいない"
	var robot: Node3D = main.automation.get_robot_node(0)
	var target: Vector3 = robot.global_position + Vector3.UP * 0.05
	camera.global_position = target + Vector3(0.4, 0.32, 0.4)
	camera.look_at(target)
	if not await snapshot.call(main, "tmp/screenshot-prop-robot.png"):
		return "掃除ロボットを撮れない"
	return ""


## 種類ごとに最初の物を、物の前 (局所の +Z) から撮る。スーツのラックは壁に掛けた物と床に立てた物の両方を撮る
static func _capture_objects(main: Node3D, camera: Camera3D, snapshot: Callable) -> String:
	var layout: MansionLayout = main.get_game_state().current_layout
	for kind: StringName in PROP_KINDS:
		var taken: Dictionary = {}
		for obj: MansionLayout.ObjectDef in layout.objects:
			if obj.object_kind != kind or taken.has(obj.wall_mounted):
				continue
			taken[obj.wall_mounted] = true
			_aim_at_object(camera, obj)
			var suffix: String = "-wall" if obj.wall_mounted else ""
			var path: String = "tmp/screenshot-prop-%s%s.png" % [String(kind), suffix]
			if not await snapshot.call(main, path):
				return "%s を撮れない" % path
		if taken.is_empty():
			return "%s が屋敷に無い" % String(kind)
	return ""


## 物 obj の前の斜め上にカメラを置き、物の中心を狙う。敷物 (高さの低い物) は上から見下ろす
static func _aim_at_object(camera: Camera3D, obj: MansionLayout.ObjectDef) -> void:
	var basis: Basis = Basis(Vector3.UP, obj.rotation_y)
	var center: Vector3 = obj.position + Vector3.UP * obj.size.y * 0.5
	var reach: float = maxf(obj.size.x, obj.size.y) * 1.3 + 0.3
	var offset: Vector3 = Vector3(0.25, 0.35, 1.0).normalized() * reach
	if obj.size.y < 0.2:
		offset = Vector3(0.3, 1.1, 1.0).normalized() * reach
	camera.global_position = center + basis * offset
	camera.look_at(center)
