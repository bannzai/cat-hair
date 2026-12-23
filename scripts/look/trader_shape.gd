class_name TraderShape
extends RefCounted
## 裏口に立つ買取業者 (猫耳のフードとケープの人物) の形。足元が原点で、-Z が顔の向き。目は作らず、フードの折り返しの陰にする。

## フードの中心と半径 (m)。上端が背の高さ (MansionWorld.TRADER_HEIGHT_M) になる。頭を大きくした 3 頭身ほどの比率
const HOOD_CENTER: Vector3 = Vector3(0.0, 1.36, 0.0)
const HOOD_RADII_M: Vector3 = Vector3(0.24, 0.24, 0.205)
## 顔 (口元) の中心と半径 (m)
const FACE_CENTER: Vector3 = Vector3(0.0, 1.285, -0.125)
const FACE_RADII_M: Vector3 = Vector3(0.115, 0.085, 0.120)
## 口の中央の高さ (m)
const MOUTH_Y_M: float = 1.262
## 目があるはずの位置 (片側)。目は作らず、どこから見てもフードに隠れることの検証に使う
const HIDDEN_EYE: Vector3 = Vector3(0.055, 1.385, -0.18)
## 服の前後の幅の、左右の幅に対する比率。南の壁の前に立てるよう薄くする
const BODY_DEPTH_RATIO: float = 0.72


## 買取業者の体 (子は Outfit・Face・Hood・HoodEars) を、名前 Body で作る
static func build() -> Node3D:
	var body: Node3D = Node3D.new()
	body.name = "Body"
	body.add_child(_build_outfit())
	body.add_child(_build_face())
	body.add_child(_build_hood())
	body.add_child(_build_ears())
	# 南の壁までの隙間 (約 8 cm) に背中が収まるよう、前後を薄くして前へ寄せる
	body.scale.z = 0.9
	body.position.z = -0.06
	return body


## 靴・外套・ケープ・手袋・毛を入れる鞄
static func _build_outfit() -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var coat: Material = ModelMaterials.fabric(&"navy", ModelMaterials.WEAVE_WOOL)
	var cape: Material = ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_WOOL)
	var trim: Material = ModelMaterials.fabric(&"mustard", ModelMaterials.WEAVE_KNIT)
	var leather: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"walnut"], 0.6)
	var bag: Material = ModelMaterials.fabric(&"berry", ModelMaterials.WEAVE_WOOL)
	var flat: Basis = Basis.from_scale(Vector3(1.0, 1.0, BODY_DEPTH_RATIO))
	builder.lathe(coat, Vector3.ZERO, [
		Vector2(0.15, 0.255), Vector2(0.17, 0.278), Vector2(0.21, 0.280), Vector2(0.40, 0.262),
		Vector2(0.65, 0.232), Vector2(0.90, 0.205), Vector2(1.10, 0.170),
	] as Array[Vector2], flat)
	builder.lathe(cape, Vector3.ZERO, [
		Vector2(0.80, 0.295), Vector2(0.81, 0.318), Vector2(0.84, 0.322), Vector2(0.92, 0.305),
		Vector2(1.02, 0.262), Vector2(1.11, 0.205), Vector2(1.18, 0.150),
	] as Array[Vector2], flat)
	# 裾の縁取り
	for hem: Vector2 in [Vector2(0.185, 0.286), Vector2(0.825, 0.326)]:
		builder.lathe(trim, Vector3.UP * hem.x, [
			Vector2(-0.018, hem.y - 0.012), Vector2(-0.010, hem.y), Vector2(0.010, hem.y),
			Vector2(0.018, hem.y - 0.012),
		] as Array[Vector2], flat)
	for side: float in [-1.0, 1.0]:
		builder.ball(leather, Vector3(side * 0.105, 0.065, -0.035), Vector3(0.088, 0.065, 0.130))
		builder.lathe(leather, Vector3(side * 0.105, 0.0, 0.01), [
			Vector2(0.05, 0.070), Vector2(0.20, 0.072),
		] as Array[Vector2])
		builder.tube(coat, [
			Vector3(side * 0.200, 0.98, -0.01), Vector3(side * 0.238, 0.82, -0.03),
			Vector3(side * 0.268, 0.68, -0.07),
		] as Array[Vector3], 0.062)
		builder.ball(trim, Vector3(side * 0.270, 0.665, -0.074), Vector3(0.068, 0.022, 0.068))
		builder.ball(leather, Vector3(side * 0.272, 0.615, -0.085), Vector3(0.056, 0.064, 0.058))
	# 首元の鈴
	builder.ball(ModelMaterials.brass(), Vector3(0.0, 1.075, -0.185), Vector3.ONE * 0.034, 14)
	# 腰の鞄と、口からのぞく買い取った毛
	builder.box(bag, Vector3(0.125, 0.56, -0.195), Vector3(0.20, 0.17, 0.09), 0.035)
	builder.box(bag, Vector3(0.125, 0.615, -0.205), Vector3(0.21, 0.08, 0.10), 0.03)
	builder.ball(ModelMaterials.brass(), Vector3(0.125, 0.585, -0.257), Vector3(0.018, 0.018, 0.012))
	builder.tube(leather, [
		Vector3(0.200, 0.63, -0.17), Vector3(0.215, 0.74, -0.17), Vector3(0.210, 0.86, -0.15),
	] as Array[Vector3], 0.013)
	for tuft: Array in [
		[&"white_fur", Vector3(0.085, 0.665, -0.19)], [&"ginger_fur", Vector3(0.130, 0.672, -0.19)],
		[&"gray_fur", Vector3(0.170, 0.662, -0.19)],
	]:
		builder.ball(
			ModelMaterials.fabric(tuft[0], ModelMaterials.WEAVE_CARPET), tuft[1],
			Vector3(0.036, 0.032, 0.032)
		)
	return builder.build("Outfit")


## フードの奥の陰と、口元 (鼻・ほほ笑む口・頬)
static func _build_face() -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var skin: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"skin"])
	builder.ball(
		ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"], 0.95), Vector3(0.0, 1.335, -0.075),
		Vector3(0.180, 0.170, 0.145), 20
	)
	builder.ball(skin, FACE_CENTER, FACE_RADII_M, 20)
	builder.ball(
		ModelMaterials.paint((ModelMaterials.PALETTE[&"skin"] as Color).lerp(
			ModelMaterials.PALETTE[&"rose"], 0.45
		)), Vector3(0.0, 1.312, -0.250), Vector3(0.032, 0.027, 0.028), 14
	)
	var smile: Array[Vector3] = []
	for step: int in range(9):
		var t: float = float(step) / 4.0 - 1.0
		smile.append(_on_face(t * 0.055, MOUTH_Y_M + 0.020 * t * t, 0.001))
	builder.tube(ModelMaterials.paint(ModelMaterials.PALETTE[&"berry"]), smile, 0.0042)
	for side: float in [-1.0, 1.0]:
		builder.ball(
			ModelMaterials.paint(ModelMaterials.PALETTE[&"rose"]),
			_on_face(side * 0.078, 1.295, -0.004), Vector3(0.019, 0.013, 0.008)
		)
	return builder.build("Face")


## フードと、目元に陰を作る前の折り返し
static func _build_hood() -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var cloth: Material = ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_WOOL)
	builder.ball(cloth, HOOD_CENTER, HOOD_RADII_M, 24)
	builder.ball(cloth, Vector3(0.0, 1.425, -0.130), Vector3(0.168, 0.078, 0.130), 20)
	# 顔のまわりの縁取り。フードの面に沿って、顎の下から左右へ折り返しの中まで上げる
	var trim: Material = ModelMaterials.fabric(&"mustard", ModelMaterials.WEAVE_KNIT)
	for side: float in [-1.0, 1.0]:
		var rim: Array[Vector3] = []
		for step: int in range(21):
			var angle: float = deg_to_rad(lerpf(-90.0, 35.0, float(step) / 20.0))
			var x: float = side * 0.165 * cos(angle)
			var y: float = 1.335 + 0.155 * sin(angle)
			var inside: float = (
				1.0 - pow(x / HOOD_RADII_M.x, 2.0) - pow((y - HOOD_CENTER.y) / HOOD_RADII_M.y, 2.0)
			)
			rim.append(Vector3(x, y, -HOOD_RADII_M.z * sqrt(maxf(inside, 0.0)) - 0.004))
		builder.tube(trim, rim, 0.017)
		if side > 0.0:
			# 左右の縁取りが合わさる所を丸い留め具で隠す
			builder.ball(trim, rim[0], Vector3.ONE * 0.021, 12)
	return builder.build("Hood")


## フードに付いた猫の耳
static func _build_ears() -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	for side: float in [-1.0, 1.0]:
		var tilt: Basis = Basis(Vector3.BACK, deg_to_rad(-side * 20.0))
		for layer: Array in [[&"teal", 1.0, Vector3.ZERO], [&"rose", 0.66, Vector3(0.0, 0.012, -0.022)]]:
			var profile: Array[Vector2] = []
			for ring: Vector2 in [
				Vector2(-0.25, 0.95), Vector2(0.0, 1.0), Vector2(0.3, 0.80), Vector2(0.6, 0.52),
				Vector2(0.85, 0.25), Vector2(0.96, 0.12),
			]:
				profile.append(Vector2(ring.x * 0.165, ring.y * 0.082) * float(layer[1]))
			builder.lathe(
				ModelMaterials.fabric(layer[0], ModelMaterials.WEAVE_WOOL),
				Vector3(side * 0.140, 1.525, -0.01) + (layer[2] as Vector3), profile,
				tilt * Basis.from_scale(Vector3(1.0, 1.0, 0.5))
			)
	return builder.build("HoodEars")


## 口元の球の面から前へ lift (m) 浮かせた点
static func _on_face(x: float, y: float, lift: float) -> Vector3:
	return Vector3(x, y, FACE_CENTER.z - lift - FACE_RADII_M.z * sqrt(maxf(
		1.0 - pow(x / FACE_RADII_M.x, 2.0) - pow((y - FACE_CENTER.y) / FACE_RADII_M.y, 2.0), 0.0
	)))
