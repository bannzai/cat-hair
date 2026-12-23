class_name BuildingMotifs
extends RefCounted
## 建物の物・飾り・遠景に共通して使う猫にちなんだ形 (肉球・魚・猫の耳) を、ModelBuilder に足すコード。

## 局所の +Y を手前 (+Z) に向ける向き。壁や看板の前の面に、床に置く形をそのまま貼るために使う
const FRONT: Basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
## 肉球の指 3 本の位置 (大きな肉球の半径に対する比率。X は左右、Y は指先の向き)
const PAW_TOES: Array[Vector2] = [Vector2(-0.95, 0.85), Vector2(0.0, 1.35), Vector2(0.95, 0.85)]


## PALETTE の色 color_name の塗装の材質
static func paint(color_name: StringName, roughness_value: float = 0.8) -> StandardMaterial3D:
	return ModelMaterials.paint(ModelMaterials.PALETTE[color_name], roughness_value)


## 縁の丸い円板を、底の中心 center から basis の +Y の向きに厚み thickness で足す
static func disc(
	builder: ModelBuilder,
	material: Material,
	center: Vector3,
	radius: float,
	thickness: float,
	basis: Basis = Basis.IDENTITY
) -> void:
	var bevel: float = minf(thickness * 0.5, radius * 0.3)
	var profile: Array[Vector2] = [
		Vector2(0.0, radius),
		Vector2(thickness - bevel, radius),
		Vector2(thickness - bevel * 0.3, radius - bevel * 0.3),
		Vector2(thickness, radius - bevel),
	]
	builder.lathe(material, center, profile, basis)


## 肉球の印。radius は大きな肉球の半径
static func paw(
	builder: ModelBuilder,
	material: Material,
	center: Vector3,
	radius: float,
	thickness: float,
	basis: Basis = Basis.IDENTITY
) -> void:
	disc(builder, material, center, radius, thickness, basis)
	for toe: Vector2 in PAW_TOES:
		disc(
			builder,
			material,
			center + basis * Vector3(toe.x, 0.0, -toe.y) * radius,
			radius * 0.42,
			thickness,
			basis
		)


## 頭を frame の +X に向けた魚。length は頭から尾の先まで、thickness は厚み
static func fish(
	builder: ModelBuilder, material: Material, frame: Transform3D, length: float, thickness: float
) -> void:
	var body: Array[Vector2] = []
	for step: int in range(9):
		var angle: float = PI * (float(step) / 8.0 - 0.5)
		body.append(Vector2(sin(angle), cos(angle)))
	builder.lathe(
		material,
		frame * (Vector3.RIGHT * length * 0.13),
		body,
		frame.basis * Basis.from_scale(Vector3(length * 0.37, length * 0.2, thickness * 0.5))
	)
	var tail: Array[Vector2] = [
		Vector2(0.0, 0.05),
		Vector2(0.24, 0.17),
		Vector2(0.29, 0.14),
	]
	builder.lathe(
		material,
		frame * (Vector3.LEFT * length * 0.2),
		tail,
		(
			frame.basis
			* Basis(Vector3.UP * length, Vector3.LEFT * length, Vector3.BACK * thickness * 2.0)
		)
	)


## 左右一組の猫の耳。center は 2 つの耳の付け根の中央、gap は耳の中心どうしの間隔、
## size は耳 1 つの幅・高さ・奥行
static func ears(
	builder: ModelBuilder,
	material: Material,
	center: Vector3,
	gap: float,
	size: Vector3,
	basis: Basis = Basis.IDENTITY
) -> void:
	var profile: Array[Vector2] = [
		Vector2(0.0, 0.5),
		Vector2(0.3, 0.42),
		Vector2(0.65, 0.25),
		Vector2(0.9, 0.11),
		Vector2(1.0, 0.03),
	]
	for side: float in [-1.0, 1.0]:
		builder.lathe(
			material,
			center + basis * Vector3(side * gap * 0.5, 0.0, 0.0),
			profile,
			basis * Basis(Vector3.BACK, -side * 0.18) * Basis.from_scale(size)
		)


## 点を輪に並べた、軸が basis の +Y の輪 (浮き輪・ロープの一巻き)
static func ring(
	builder: ModelBuilder,
	material: Material,
	center: Vector3,
	radius: float,
	thickness: float,
	basis: Basis = Basis.IDENTITY
) -> void:
	var points: Array[Vector3] = []
	for step: int in range(25):
		var angle: float = TAU * float(step) / 24.0
		points.append(center + basis * (Vector3(cos(angle), 0.0, sin(angle)) * radius))
	builder.tube(material, points, thickness)
