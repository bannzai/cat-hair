class_name TraderShape
extends RefCounted
## 裏口に立つ買取業者 (猫耳のフードとケープの人物) の形。足元が原点で、-Z が顔の向き。目は作らず、フードの折り返しの陰にする。
## 形は designs/trader/ の設計から作った glb (ADR 0005)

## 設計の glb の置き場
const DESIGN_PATH: String = "res://assets/models/trader/%s.glb"

## 設計した顔 (口元) の球の中心と半径 (m)
const FACE_CENTER: Vector3 = Vector3(0.0, 1.285, -0.125)
const FACE_RADII_M: Vector3 = Vector3(0.115, 0.085, 0.120)
## 口の中央の高さ (m)
const MOUTH_Y_M: float = 1.262
## 目があるはずの位置 (片側)。フードの奥の陰の面のすぐ前で、折り返しだけが遮る。目は作らず、フードに隠れることの検証に使う
const HIDDEN_EYE: Vector3 = Vector3(0.055, 1.385, -0.207)


## 買取業者の体 (子は Outfit・Face・Hood・HoodEars) を、名前 Body で作る
static func build() -> Node3D:
	var body: Node3D = Node3D.new()
	body.name = "Body"
	var materials: Dictionary = _materials()
	for part: Array in [
		["Outfit", "traderbody"], ["Face", "traderface"], ["Hood", "traderhood"],
		["HoodEars", "traderears"],
	]:
		var builder: ModelBuilder = ModelBuilder.new()
		builder.design(DESIGN_PATH % part[1], materials)
		body.add_child(builder.build(part[0]))
	# 前後を薄くして前へ寄せる。立つ所は壁に近く、ケープの背中は約 7 cm 南の壁の中に入る (壁の裏へは抜けない)
	body.scale.z = 0.9
	body.position.z = -0.06
	return body


## 設計の部品の名前 -> 材質の表
static func _materials() -> Dictionary:
	var skin: Color = ModelMaterials.PALETTE[&"skin"]
	var rose: Color = ModelMaterials.PALETTE[&"rose"]
	return {
		&"bag": ModelMaterials.fabric(&"berry", ModelMaterials.WEAVE_WOOL),
		&"brass": ModelMaterials.brass(),
		&"cape": ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_WOOL),
		&"cheek": ModelMaterials.paint(rose),
		&"coat": ModelMaterials.fabric(&"navy", ModelMaterials.WEAVE_WOOL),
		&"furginger": ModelMaterials.fabric(&"ginger_fur", ModelMaterials.WEAVE_CARPET),
		&"furgray": ModelMaterials.fabric(&"gray_fur", ModelMaterials.WEAVE_CARPET),
		&"furwhite": ModelMaterials.fabric(&"white_fur", ModelMaterials.WEAVE_CARPET),
		&"knit": ModelMaterials.fabric(&"mustard", ModelMaterials.WEAVE_KNIT),
		&"leather": ModelMaterials.paint(ModelMaterials.PALETTE[&"walnut"], 0.6),
		&"lining": ModelMaterials.fabric(&"rose", ModelMaterials.WEAVE_WOOL),
		&"nose": ModelMaterials.paint(skin.lerp(rose, 0.45)),
		&"shade": ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"], 0.95),
		&"skin": ModelMaterials.paint(skin),
		&"smile": ModelMaterials.paint(ModelMaterials.PALETTE[&"berry"]),
	}


## 口元の球の面から前へ lift (m) 浮かせた点
static func _on_face(x: float, y: float, lift: float) -> Vector3:
	return Vector3(x, y, FACE_CENTER.z - lift - FACE_RADII_M.z * sqrt(maxf(
		1.0 - pow(x / FACE_RADII_M.x, 2.0) - pow((y - FACE_CENTER.y) / FACE_RADII_M.y, 2.0), 0.0
	)))
