class_name BuildingMotifs
extends RefCounted
## 建物の物・飾り・遠景に共通して使う猫にちなんだ形 (肉球・魚・猫の耳) を、ModelBuilder に足すコード。
## 形は designs/buildings の設計から作った glb (ADR 0005) を、使う所の大きさに伸び縮みさせる。

## 建物の設計の名前 -> glb のパス
const DESIGN_PATH: String = "res://assets/models/buildings/%s.glb"

## 局所の +Y を手前 (+Z) に向ける向き。壁や看板の前の面に、床に置く形をそのまま貼るために使う
const FRONT: Basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)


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


## 肉球の印。radius は大きな肉球の半径。底の中心 center から basis の +Y の向きに厚み thickness で足す
static func paw(
	builder: ModelBuilder,
	material: Material,
	center: Vector3,
	radius: float,
	thickness: float,
	basis: Basis = Basis.IDENTITY
) -> void:
	# 設計は大きな肉球の半径が 10 cm、厚みが 2 cm
	builder.design(
		DESIGN_PATH % "paw",
		{&"pad": material},
		Transform3D(basis, center).scaled_local(
			Vector3(radius / 0.1, thickness / 0.02, radius / 0.1)
		)
	)


## 頭を frame の +X に向けた魚。length は頭から尾の先まで、thickness は厚み
static func fish(
	builder: ModelBuilder, material: Material, frame: Transform3D, length: float, thickness: float
) -> void:
	# 設計は長さが 30 cm、厚みが 6 cm
	builder.design(
		DESIGN_PATH % "fish",
		{&"body": material},
		frame.scaled_local(Vector3(length / 0.3, length / 0.3, thickness / 0.06))
	)


## 左右一組の猫の耳。center は 2 つの耳の付け根の中央、gap は耳の中心どうしの間隔、
## size は耳 1 つの幅・高さ・奥行。耳のくぼみは basis の +Z を向く
static func ears(
	builder: ModelBuilder,
	material: Material,
	center: Vector3,
	gap: float,
	size: Vector3,
	basis: Basis = Basis.IDENTITY
) -> void:
	for side: float in [-1.0, 1.0]:
		# 設計は幅と高さが 10 cm、奥行が 5 cm
		builder.design(
			DESIGN_PATH % "ear",
			{&"shell": material},
			Transform3D(
				basis * Basis(Vector3.BACK, -side * 0.18), center + basis * Vector3(side * gap * 0.5, 0, 0)
			).scaled_local(Vector3(size.x / 0.1, size.y / 0.1, size.z / 0.05))
		)
