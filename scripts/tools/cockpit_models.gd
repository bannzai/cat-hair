extends RefCounted
## 乗り物 4 種 (業務用の吸引車・回収船・道路清掃車・ヘリで吊る巨大な粘着ローラー) の運転席の見た目を組み立てる。
## 絵柄は documents/ART_STYLE.md。実在の車や機械の意匠に似せない (DIRECTION.md「デザインの方向」)。状態は持たない。
## 形は designs/machines/ の設計から作った glb (ADR 0005)。カメラの原点を運転席の目、-Z を前とする

## 運転席を持つ乗り物の識別子
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 設計の glb の置き場
const BigToolModelsScript := preload("res://scripts/tools/big_tool_models.gd")

## 乗り物の識別子 -> 運転席の設計の名前
const DESIGNS: Dictionary = {
	ToolCatalogScript.TOOL_SUCTION_TRUCK: "seatsuctiontruck",
	ToolCatalogScript.TOOL_BOAT: "seatboat",
	ToolCatalogScript.TOOL_SWEEPER: "seatsweeper",
	ToolCatalogScript.TOOL_SKY_ROLLER: "seatskyroller",
}


## 4 種の運転席を、乗り物の識別子を名前にした子として持つノードを組み立てる。カメラの子にし、乗っている物だけを見せる
static func build_cockpits() -> Node3D:
	var cockpits: Node3D = Node3D.new()
	cockpits.name = "Cockpit"
	var materials: Dictionary = _materials()
	for tool_id: StringName in DESIGNS:
		var builder: ModelBuilder = ModelBuilder.new()
		builder.design(BigToolModelsScript.DESIGN_PATH % DESIGNS[tool_id], materials)
		var cockpit: MeshInstance3D = builder.build(tool_id)
		# 運転席はカメラに付いて動くため、部屋の毛に影を落とさない
		cockpit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cockpits.add_child(cockpit)
	return cockpits


## 部品の名前 -> 材質の表。木の部品は回収船だけにある
static func _materials() -> Dictionary:
	return {
		&"berry": _paint(&"berry"),
		&"blue": _paint(&"blue_wall"),
		&"brass": ModelMaterials.brass(),
		&"bristle": _paint(&"ginger_fur"),
		&"clothcoral": ModelMaterials.fabric(&"coral", ModelMaterials.WEAVE_CARPET),
		&"clothcream": ModelMaterials.fabric(&"cream", ModelMaterials.WEAVE_CARPET),
		&"coral": _paint(&"coral"),
		&"cream": _paint(&"cream"),
		&"ginger": _paint(&"ginger_fur"),
		&"honey": ModelMaterials.wood(&"honey_wood"),
		&"lamp": ModelMaterials.glow(ModelMaterials.PALETTE[&"ginger_fur"], 0.7),
		&"leaf": _paint(&"leaf"),
		&"mustard": _paint(&"mustard"),
		&"navy": _paint(&"navy"),
		&"rose": _paint(&"rose"),
		&"rubber": _paint(&"rubber"),
		&"teal": _paint(&"teal"),
		&"walnut": ModelMaterials.wood(&"walnut"),
	}


## 塗装した部品の材質。0.5 は部屋の壁 (0.8) より照りがあり、塗った玩具と分かる粗さ
static func _paint(color_name: StringName) -> Material:
	return ModelMaterials.paint(ModelMaterials.PALETTE[color_name], 0.5)
