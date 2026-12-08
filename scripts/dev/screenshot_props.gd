extends RefCounted
## 猫・買取業者・掃除ロボットと、形を自作した物 (カーペット・スーツの上着とラック・ニットを掛けた椅子) を、
## 撮影用のカメラで寄って撮る (issue #147。形を作り直す前後を同じ構図で見比べるため)。
## 撮る画像は tmp/screenshot-prop-<名前>.png (物は作り込んだ所へ寄った tmp/screenshot-prop-<名前>-close.png も)。

## 昼寝の形 (胴を下げる高さ) の単一情報源
const AutomationControllerScript := preload("res://scripts/automation/automation_controller.gd")
## 猫の胴の高さ (カメラの狙う所)
const CatRulesScript := preload("res://scripts/automation/cat_rules.gd")
## 物の種類の定数
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 上着とニットの毛の面の比率 (寄って撮る所)
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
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
## 買取業者を左右の斜め前から撮るカメラの、立つ位置からの水平距離 (m)。西の壁 (立つ位置から 0.8 m) の内側に
## カメラが収まり、話しかける距離 (main.TRADER_RANGE_M) の内側の距離
const TRADER_SIDE_DISTANCE_M: float = 1.0
## 買取業者を左右の斜め前から撮る向きの、正面からの角度 (度)
const TRADER_SIDE_ANGLE_DEG: float = 45.0
## 買取業者の全身を正面から撮るカメラの、立つ位置からの水平距離 (m)。部屋の中から近づく時に全身が目に入る距離
const TRADER_STAND_DISTANCE_M: float = 3.0
## 遊ぶ人の目の高さ (EYE_HEIGHT_M)。斜めと全身の絵は、遊ぶ人が立って見る高さから撮る
const FirstPersonPlayerScript := preload("res://scripts/player/first_person_player.gd")
## 物の作り込んだ所 (上着の前・ニットの縁・カーペットの房) を寄って撮るカメラの、狙う所からの距離 (m)。
## 毛が浮いていないか・埋まっていないかが見える大きさに写る距離
const CLOSE_UP_DISTANCE_M: float = 0.75


## 寄った絵を全部撮る。snapshot は (main, path) を受けて画面を保存し、保存できたら true を返す。撮れたら空文字、
## 撮れない時は理由
static func capture(main: Node3D, snapshot: Callable) -> String:
	var camera: Camera3D = Camera3D.new()
	main.add_child(camera)
	camera.make_current()
	main.player.hide()
	var error: String = await _capture_cats(main, camera, snapshot)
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
	main: Node3D, camera: Camera3D, snapshot: Callable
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
	# 撮影は屋敷の処理を止めてから撮るため、フレームを進めずに撮る (進めると猫の処理が立った形に戻す)
	body.position.y = -AutomationControllerScript.NAP_LOWER_M
	legs.visible = false
	_aim_at_cat(camera, first)
	var ok: bool = await snapshot.call(main, "tmp/screenshot-prop-cat-nap.png")
	body.position.y = body_y
	legs.visible = legs_visible
	return "" if ok else "昼寝の形の猫を撮れない"


## 猫の顔の向き (-Z) から右へ 40 度ずらした斜め前、猫の目より少し上にカメラを置き、胴を狙う
static func _aim_at_cat(camera: Camera3D, cat: Node3D) -> void:
	var center: Vector3 = cat.global_position + Vector3.UP * CatRulesScript.BODY_CENTER_HEIGHT_M
	camera.global_position = (
		center
		+ (cat.global_basis * Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-40.0))).normalized()
		* CAT_CAMERA_DISTANCE_M
		+ Vector3.UP * 0.18
	)
	camera.look_at(center)


## 買取業者の見た目 (帽子の見た目と、体ごと作り直した見た目。issue #157) ごとに、顔を正面の少し横から撮り、左右の
## 斜め前と、正面の離れた所からの全身を撮る。作り直した見た目の絵は名前に -remade を付ける。撮った後は帽子の見た目に戻す
static func _capture_trader(main: Node3D, camera: Camera3D, snapshot: Callable) -> String:
	for look: MansionWorld.TraderLook in [MansionWorld.TraderLook.HAT, MansionWorld.TraderLook.REMADE]:
		main.mansion_world.set_trader_look(look)
		var error: String = await _capture_trader_look(
			main, camera, snapshot, "-remade" if look == MansionWorld.TraderLook.REMADE else ""
		)
		if not error.is_empty():
			return error
	main.mansion_world.set_trader_look(MansionWorld.TraderLook.HAT)
	return ""


## 今の見た目の買取業者を撮り、絵の名前の向きの後ろに suffix を付ける
static func _capture_trader_look(
	main: Node3D, camera: Camera3D, snapshot: Callable, suffix: String
) -> String:
	var face: Vector3 = (
		main.mansion_world.get_trader_position()
		+ Vector3.UP * MansionWorld.TRADER_HEIGHT_M * TRADER_FACE_HEIGHT_RATIO
	)
	# 買取業者は部屋の中 (北。-Z) を向いて立つ
	camera.global_position = face + Vector3(0.18, 0.0, -TRADER_FACE_DISTANCE_M)
	camera.look_at(face)
	if not await snapshot.call(main, "tmp/screenshot-prop-trader-face%s.png" % suffix):
		return "買取業者の顔を撮れない"
	var trader: Vector3 = main.mansion_world.get_trader_position()
	var eye: Vector3 = Vector3.UP * FirstPersonPlayerScript.EYE_HEIGHT_M
	# 左右の斜め前から、遊ぶ人の目の高さで顔を狙う (目元が帽子に隠れるかを向きを変えて見るため。issue #154)
	for side: String in ["left", "right"]:
		var angle: float = deg_to_rad(TRADER_SIDE_ANGLE_DEG) * (1.0 if side == "left" else -1.0)
		camera.global_position = (
			trader + eye + Vector3.FORWARD.rotated(Vector3.UP, angle) * TRADER_SIDE_DISTANCE_M
		)
		camera.look_at(face)
		if not await snapshot.call(main, "tmp/screenshot-prop-trader-%s%s.png" % [side, suffix]):
			return "買取業者を %s の斜め前から撮れない" % side
	# 正面の離れた所から、遊ぶ人の目の高さで全身を撮る
	camera.global_position = trader + eye + Vector3.FORWARD * TRADER_STAND_DISTANCE_M
	camera.look_at(trader + Vector3.UP * MansionWorld.TRADER_HEIGHT_M * 0.5)
	if not await snapshot.call(main, "tmp/screenshot-prop-trader-stand%s.png" % suffix):
		return "買取業者の全身を撮れない"
	return ""


## 走っている掃除ロボットの 1 台目を斜め上から撮る
static func _capture_robot(main: Node3D, camera: Camera3D, snapshot: Callable) -> String:
	if main.automation.get_robot_node_count() == 0:
		return "掃除ロボットが屋敷にいない"
	var target: Vector3 = main.automation.get_robot_node(0).global_position + Vector3.UP * 0.05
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
			_aim_close(camera, obj)
			var close_path: String = "tmp/screenshot-prop-%s%s-close.png" % [String(kind), suffix]
			if not await snapshot.call(main, close_path):
				return "%s を撮れない" % close_path
		if taken.is_empty():
			return "%s が屋敷に無い" % String(kind)
	return ""


## 物 obj の前の斜め上にカメラを置き、物の中心を狙う。敷物 (高さの低い物) は上から見下ろす
static func _aim_at_object(camera: Camera3D, obj: MansionLayout.ObjectDef) -> void:
	var center: Vector3 = obj.position + Vector3.UP * obj.size.y * 0.5
	var reach: float = maxf(obj.size.x, obj.size.y) * 1.3 + 0.3
	var offset: Vector3 = Vector3(0.25, 0.35, 1.0).normalized() * reach
	if obj.size.y < 0.2:
		offset = Vector3(0.3, 1.1, 1.0).normalized() * reach
	camera.global_position = center + Basis(Vector3.UP, obj.rotation_y) * offset
	camera.look_at(center)


## 物 obj の作り込んだ所へ寄せてカメラを置く。上着は前身頃の上半分 (襟・合わせ・ボタン・肩) を正面のやや上から、
## ニットは座面の前の縁 (角の丸み・房) を斜め上から、カーペットは房の付く短い辺を斜め上から撮る
static func _aim_close(camera: Camera3D, obj: MansionLayout.ObjectDef) -> void:
	var basis: Basis = Basis(Vector3.UP, obj.rotation_y)
	var target: Vector3 = Vector3.ZERO
	var direction: Vector3 = Vector3(0.0, 0.3, 1.0)
	if obj.object_kind == MansionLayoutScript.OBJECT_SUIT_RACK:
		target = (
			MansionBuilderScript.SUIT_JACKET_CENTER_RATIO * obj.size
			+ Vector3.UP * (MansionBuilderScript.SUIT_JACKET_SIZE_RATIO * obj.size).y * 0.25
		)
		direction = Vector3(0.15, 0.2, 1.0)
	elif obj.object_kind == MansionLayoutScript.OBJECT_KNIT_CHAIR:
		var throw_size: Vector3 = MansionBuilderScript.KNIT_THROW_SIZE_RATIO * obj.size
		target = (
			MansionBuilderScript.KNIT_THROW_CENTER_RATIO * obj.size
			+ Vector3(throw_size.x * 0.3, 0.0, throw_size.z * 0.3)
		)
		direction = Vector3(0.6, 0.9, 0.8)
	else:
		# 房は長い向きの両端 (短い辺) に付く
		var long_x: bool = obj.size.x >= obj.size.z
		var out: Vector3 = Vector3.RIGHT if long_x else Vector3.BACK
		var along: Vector3 = Vector3.BACK if long_x else Vector3.RIGHT
		target = out * maxf(obj.size.x, obj.size.z) * 0.5
		direction = out * 0.7 + Vector3.UP + along * 0.3
	camera.global_position = (
		obj.position + basis * (target + direction.normalized() * CLOSE_UP_DISTANCE_M)
	)
	camera.look_at(obj.position + basis * target)
