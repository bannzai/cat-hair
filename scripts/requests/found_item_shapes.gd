class_name FoundItemShapes
extends RefCounted
## 探し物 (懐中時計・絹のスカーフ・イヤホン・毛糸の手袋) の形。designs/tools/ の設計から作った glb で、見て何の物か
## 分かる部位 (文字盤と鎖・房・耳に入れる先と線・指と袖口) まで作る (documents/STAGE_MAKING_NOTES.md「何の物か見て
## 分からない物を置いた」「仮の形が写実の部屋に残っている」)。
## 座標は物の局所 (置く面に触れる所が原点・+Y が面の外向き)。大きさは実物より 2〜3 割大きくし、立った目の高さから
## 毛の上の物を見分けられるようにする

## 探し物の設計の glb の置き場
const DESIGN_PATH: String = "res://assets/models/tools/%s.glb"
## 懐中時計の金の色。敷物の赤と床の茶色の上で見分けられ、彩度を上げすぎて玩具に見えない、くすんだ金
const GOLD_COLOR: Color = Color(0.83, 0.64, 0.27)
## 懐中時計の文字盤の色。針と目盛りがはっきり読める、古い陶の文字盤の黄みのある白
const DIAL_COLOR: Color = Color(0.95, 0.93, 0.86)
## 懐中時計の針と目盛りの色。文字盤との明暗の差を最も大きくする、ほぼ黒
const DIAL_MARK_COLOR: Color = Color(0.1, 0.09, 0.09)
## 絹のスカーフの地の色。白いソファと、白・黒・茶の猫の毛のどれとも色味が違う深い赤
const SCARF_COLOR: Color = Color(0.62, 0.1, 0.18)
## 絹のスカーフの両端の帯と房の色 (地と違う色にして、布の端だと分かるようにする)
const SCARF_TRIM_COLOR: Color = Color(0.93, 0.85, 0.66)
## イヤホンの色。木の机の上で目立ち、線と先の形からイヤホンと分かる、よくある白
const EARPHONE_COLOR: Color = Color(0.93, 0.93, 0.95)
## イヤホンの耳に入れる先と、差し込む先の色。白い本体と見分けて部位が分かるようにする、ゴムの黒
const EARPHONE_TIP_COLOR: Color = Color(0.16, 0.16, 0.18)
## 毛糸の手袋の地の色。埋まる黒い上着の上で沈まず、ほかの探し物と色が重ならない青
const GLOVE_COLOR: Color = Color(0.17, 0.38, 0.62)
## 毛糸の手袋の袖口の色。地の青と明るさを離し、指の部分と袖口の境を見分けられるようにする、生成りの白
const GLOVE_CUFF_COLOR: Color = Color(0.9, 0.87, 0.78)

## 探し物の種類の id -> 作ったメッシュ (同じ種類の探し物が何個も置かれるため、1 回だけ作って使い回す)
static var _cache: Dictionary = {}


## 種類 kind_id (RequestRules.ITEM_KINDS の id) の探し物のメッシュ
static func mesh(kind_id: StringName) -> ArrayMesh:
	if not _cache.has(kind_id):
		_cache[kind_id] = (Callable(FoundItemShapes, String(kind_id)) as Callable).call()
	return _cache[kind_id]


## 懐中時計: 縁の丸い円盤の本体、白い文字盤と目盛りと針、竜頭と輪、輪から伸びる鎖
static func pocket_watch() -> ArrayMesh:
	# 金属の艶。敷物の上で黒く沈まないよう、映り込みを半分強に抑える
	var gold: StandardMaterial3D = ModelMaterials.paint(GOLD_COLOR, 0.35).duplicate()
	gold.metallic = 0.55
	return _mesh(["pocketwatch", "watchchain"], {
		&"gold": gold, &"dial": ModelMaterials.paint(DIAL_COLOR, 0.35),
		&"ink": ModelMaterials.paint(DIAL_MARK_COLOR, 0.35),
	})


## 絹のスカーフ: 薄い帯がゆるく波打って S 字に落ちた形。両端に色の違う帯と房が付く
static func silk_scarf() -> ArrayMesh:
	# 絹の艶が出る粗さ (毛糸の 0.95 と金属の 0.35 の間)
	return _mesh(["scarf"], {
		&"silk": ModelMaterials.paint(SCARF_COLOR, 0.42),
		&"trim": ModelMaterials.paint(SCARF_TRIM_COLOR, 0.42),
	})


## イヤホン: 絡んだ白い線の両端に耳に入れる 2 つの先、反対の端に差し込む先
static func earphones() -> ArrayMesh:
	return _mesh(["earphones"], {
		&"white": ModelMaterials.paint(EARPHONE_COLOR, 0.4),
		&"tip": ModelMaterials.paint(EARPHONE_TIP_COLOR, 0.4),
		&"gold": ModelMaterials.paint(GOLD_COLOR, 0.4),
	})


## 毛糸の手袋: 平たい掌、4 本の指と親指、色の違う畝のある袖口。指先が -Z を向く
static func knit_glove() -> ArrayMesh:
	return _mesh(["knitglove"], {
		&"knit": ModelMaterials.paint(GLOVE_COLOR, 0.95),
		&"cream": ModelMaterials.paint(GLOVE_CUFF_COLOR, 0.95),
	})


## 設計 titles の形を、部品の名前 -> 材質の表 materials で 1 つのメッシュにする
static func _mesh(titles: Array[String], materials: Dictionary) -> ArrayMesh:
	var builder := ModelBuilder.new()
	for title: String in titles:
		builder.design(DESIGN_PATH % title, materials)
	var instance: MeshInstance3D = builder.build("Body")
	var mesh_built: ArrayMesh = instance.mesh
	instance.free()
	return mesh_built
