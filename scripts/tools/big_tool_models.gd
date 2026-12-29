extends RefCounted
## 大型の道具の見た目 (床一面の粘着シート・アンドロイド・毛の加工機・ダンプカー・リネン用の大型機械とワゴン) を組み立てる。
## 形は designs/machines/ の設計から作った glb (ADR 0005)。粘着シートは、部屋の大きさと毛の起伏から計算して張る。
## 絵柄は documents/ART_STYLE.md。実在の車や機械の意匠に似せない (DIRECTION.md「決めたこと」)。運転席は cockpit_models.gd。
## 機械の前は -Z、足元の中心が原点

## 大型の道具と運転席の設計の glb の置き場
const DESIGN_PATH: String = "res://assets/models/machines/%s.glb"

## 粘着シートの色 (薄い黄色の半透明。下の毛と、捕まった毛が透けて見える)
const SHEET_COLOR: Color = Color(1.0, 0.86, 0.45, 0.24)
## 粘着シートの縁の幅 (m)。部屋の入口に立って 3〜5 m 先の端が 1 画素より太く見える幅
const SHEET_EDGE_WIDTH_M: float = 0.08
## 粘着シート 1 枚の幅 (m)。この幅ごとに継ぎ目を入れ、ロール状のシートを並べて床を覆った見た目にする
const SHEET_STRIP_WIDTH_M: float = 1.2
## 粘着シートを毛の層と床から浮かせる高さ (m)。カーペットの上面から 2 mm 離し、重なる部分の縞を防ぐ
const SHEET_LIFT_M: float = 0.032
## 粘着シートを毛の山に沿わせる格子の間隔 (m)。毛の層の起伏がシートを突き抜けて見えない細かさ
const SHEET_GRID_M: float = 0.2
## シートのロールの半径と長さ (m)
const SHEET_ROLL_RADIUS_M: float = 0.11
const SHEET_ROLL_LENGTH_M: float = 0.6
## アンドロイドの背の高さ (m。住人と同じくらい)
const ANDROID_HEIGHT_M: float = 1.6
## 組み立てた形 (設計の名前 -> メッシュ)。アンドロイドが部屋を移るたびに機械を置き直すため、形は 1 回だけ作って使い回す
static var _meshes: Dictionary = {}


## 機械の形を先に全部組み立てておく (買った時に画面が止まらないよう、建物に入る時に呼ぶ)
static func prepare() -> void:
	for machine: Node3D in [
		build_laundry(true, true), build_processor(), build_dump_truck(), build_android()
	]:
		machine.free()
	_model("SheetRoll", "sheetroll").free()


## ホテルの買取業者のそばに置くドラム式洗濯機 (machine) と、畳んだリネンを載せたワゴン (wagon)
static func build_laundry(machine: bool, wagon: bool) -> Node3D:
	var laundry: Node3D = Node3D.new()
	laundry.name = "Laundry"
	if machine:
		laundry.add_child(_model("Washer", "washer"))
	if wagon:
		var cart: Node3D = Node3D.new()
		cart.name = "Wagon"
		cart.position.x = -1.2
		laundry.add_child(cart)
		cart.add_child(_model("Basket", "wagon"))
	return laundry


## アンドロイド (猫の耳の付いた頭・エプロン・手に持つはたき) を足元を原点にして組み立てる
static func build_android() -> Node3D:
	return _machine("Android", "android")


## 毛の加工機 1 台 (毛を入れる漏斗・毛玉の見える丸い窓・毛玉の出る受け皿) を足元を原点にして組み立てる
static func build_processor() -> Node3D:
	return _machine("HairProcessor", "processor")


## 毛を運ぶダンプカー (丸い運転台・毛を山盛りにした荷台・太い車輪) を足元を原点にして組み立てる
static func build_dump_truck() -> Node3D:
	return _machine("DumpTruck", "dumptruck")


## 部屋 room の床一面を覆う、半透明の粘着シートを、部屋の床の中心を原点にして組み立てる。
## height_at (ワールド座標の位置 -> 床からの高さ) は、シートの格子の頂点を置く高さ。頂点の間の毛の層が突き抜けないよう、
## その頂点に接する四角 (縦横 SHEET_GRID_M 以内) でいちばん高い所を渡す。
## 四辺の縁、SHEET_STRIP_WIDTH_M ごとの継ぎ目、南東の角に残したロールを子に持ち、床との境とシートの重なりが見える
static func build_floor_sheet(room: MansionLayout.RoomDef, height_at: Callable) -> MeshInstance3D:
	var half: Vector2 = Vector2(room.size.x, room.size.z) * 0.5
	var floor_area: Rect2 = Rect2(-half, half * 2.0)
	var surface: Callable = func(point: Vector2) -> Vector3:
		var world: Vector3 = room.center + Vector3(point.x, 0.0, point.y)
		return Vector3(point.x, float(height_at.call(world)), point.y)
	var film: StandardMaterial3D = StandardMaterial3D.new()
	film.albedo_color = SHEET_COLOR
	# 粗さ 0.45 は、窓の光を照り返してシート全体が白い一枚に見えず、半透明の下の毛の色が残る値
	film.roughness = 0.45
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.cull_mode = BaseMaterial3D.CULL_DISABLED
	var points: PackedVector3Array = _drape_points(floor_area, surface)
	var sheet: MeshInstance3D = _draped("Film", floor_area, points, film)
	sheet.position.y = SHEET_LIFT_M
	var on_film: Callable = _on_drape.bind(floor_area, points)
	var tape: Material = _paint(&"mustard")
	var width: float = SHEET_EDGE_WIDTH_M
	var strips: Dictionary = {
		"EdgeNorth": Rect2(-half.x, -half.y, room.size.x, width),
		"EdgeSouth": Rect2(-half.x, half.y - width, room.size.x, width),
		"EdgeWest": Rect2(-half.x, -half.y, width, room.size.z),
		"EdgeEast": Rect2(half.x - width, -half.y, width, room.size.z),
	}
	# 継ぎ目は縁の半分の幅の細い線にし、縁より目立たせない
	for index: int in range(maxi(0, ceili(room.size.x / SHEET_STRIP_WIDTH_M) - 1)):
		strips["Seam%d" % index] = Rect2(
			-half.x + SHEET_STRIP_WIDTH_M * float(index + 1) - width * 0.25,
			-half.y,
			width * 0.5,
			room.size.z
		)
	for strip_name: String in strips:
		var strip: MeshInstance3D = _draped(
			strip_name, strips[strip_name], _drape_points(strips[strip_name], on_film), tape
		)
		# シートの面と重なってちらつかないよう、わずかに上に置く
		strip.position.y = 0.006
		sheet.add_child(strip)
	# ロールは斜めに置き、端が壁へ入らないだけ角から離す
	var roll: MeshInstance3D = _model("SheetRoll", "sheetroll")
	var corner: Vector2 = half - Vector2.ONE * (SHEET_ROLL_LENGTH_M * 0.5 + 0.2)
	roll.position = on_film.call(corner) + Vector3.UP * SHEET_ROLL_RADIUS_M
	roll.rotation.y = PI * 0.25
	roll.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.add_child(roll)
	return sheet


## 上から見た範囲 rect を SHEET_GRID_M 以下の格子に分け、surface (XZ -> 位置) に置いた頂点。
## 北の行から順に、行の中は西から東へ並ぶ
static func _drape_points(rect: Rect2, surface: Callable) -> PackedVector3Array:
	var columns: int = ceili(rect.size.x / SHEET_GRID_M)
	var rows: int = ceili(rect.size.y / SHEET_GRID_M)
	var points: PackedVector3Array = PackedVector3Array()
	for row: int in range(rows + 1):
		for column: int in range(columns + 1):
			var ratio: Vector2 = Vector2(float(column) / float(columns), float(row) / float(rows))
			points.append(surface.call(rect.position + rect.size * ratio))
	return points


## 範囲 rect の格子の頂点 points (_drape_points) を張った面。
## 法線の計算が頂点を並べ替えるため、できたメッシュの頂点の並びは points と違う
static func _draped(
	node_name: String, rect: Rect2, points: PackedVector3Array, material: Material
) -> MeshInstance3D:
	var columns: int = ceili(rect.size.x / SHEET_GRID_M)
	var rows: int = ceili(rect.size.y / SHEET_GRID_M)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector3 in points:
		tool.add_vertex(point)
	for row: int in range(rows):
		for column: int in range(columns):
			var a: int = row * (columns + 1) + column
			var b: int = a + columns + 1
			for index: int in [a, a + 1, b, a + 1, b + 1, b]:
				tool.add_index(index)
	tool.generate_normals()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = tool.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## 範囲 rect の格子の頂点 vertices (_drape_points) を張った面の上の、上から見て point にある位置
static func _on_drape(point: Vector2, rect: Rect2, vertices: PackedVector3Array) -> Vector3:
	var columns: int = ceili(rect.size.x / SHEET_GRID_M)
	var rows: int = ceili(rect.size.y / SHEET_GRID_M)
	var cell: Vector2 = (point - rect.position) / rect.size * Vector2(columns, rows)
	var corner: Vector2i = Vector2i(cell).clamp(Vector2i.ZERO, Vector2i(columns - 1, rows - 1))
	var part: Vector2 = cell - Vector2(corner)
	var a: int = corner.y * (columns + 1) + corner.x
	var b: int = a + columns + 1
	# _draped と同じ対角線 (a + 1 と b) で四角を 2 つの三角形に分ける
	if part.x + part.y <= 1.0:
		return (
			vertices[a]
			+ (vertices[a + 1] - vertices[a]) * part.x
			+ (vertices[b] - vertices[a]) * part.y
		)
	return (
		vertices[b + 1]
		+ (vertices[b] - vertices[b + 1]) * (1.0 - part.x)
		+ (vertices[a + 1] - vertices[b + 1]) * (1.0 - part.y)
	)


## 設計 title の、部品の名前 -> 材質の表
static func _materials(title: String) -> Dictionary:
	var glow_color: StringName = &"ginger_fur" if title == "washer" else &"lamp_glow"
	return {
		&"apron": ModelMaterials.fabric(&"coral", ModelMaterials.WEAVE_WOOL),
		&"brass": ModelMaterials.brass(),
		&"canvas": _cloth(&"mustard"),
		&"coral": _paint(&"coral"),
		&"cream": _paint(&"cream"),
		&"duster": _fur(&"mustard"),
		&"furginger": _fur(&"ginger_fur"),
		&"furgray": _fur(&"gray_fur"),
		&"furwhite": _fur(&"white_fur"),
		&"glass": _paint(&"blue_wall", 0.25),
		# アンドロイドの目は部屋の奥からも見えるよう、機械の灯りより明るい
		&"glow": ModelMaterials.glow(
			ModelMaterials.PALETTE[glow_color], 0.9 if title == "android" else 0.7
		),
		&"honey":
		(
			_paint(&"honey_wood")
			if title == "sheetroll"
			else ModelMaterials.wood(&"honey_wood", true)
		),
		&"linencream": _cloth(&"cream"),
		&"linenrose": _cloth(&"rose"),
		&"linenteal": _cloth(&"teal"),
		&"mustard": _paint(&"mustard"),
		&"navy": _paint(&"navy", 0.3),
		&"rose": _paint(&"rose"),
		&"rubber": _paint(&"rubber"),
		&"teal": _paint(&"teal"),
		&"walnut": _paint(&"walnut"),
	}


## 毛玉・毛の山・はたきの材質
static func _fur(color_name: StringName) -> Material:
	return ModelMaterials.fabric(color_name, ModelMaterials.WEAVE_KNIT)


## リネンとワゴンの布の材質
static func _cloth(color_name: StringName) -> Material:
	return ModelMaterials.fabric(color_name, ModelMaterials.WEAVE_CARPET)


## 塗装した部品の材質。0.5 は部屋の壁 (0.8) より照りがあり、塗った玩具と分かる粗さ
static func _paint(color_name: StringName, roughness_value: float = 0.5) -> Material:
	return ModelMaterials.paint(ModelMaterials.PALETTE[color_name], roughness_value)


## 設計 title の形を子 "Body" に持つ、名前 node_name の機械
static func _machine(node_name: String, title: String) -> Node3D:
	var machine: Node3D = Node3D.new()
	machine.name = node_name
	machine.add_child(_model("Body", title))
	return machine


## 設計 title の形を置く、名前 node_name のノード
static func _model(node_name: String, title: String) -> MeshInstance3D:
	if not _meshes.has(title):
		var builder: ModelBuilder = ModelBuilder.new()
		builder.design(DESIGN_PATH % title, _materials(title))
		var built: MeshInstance3D = builder.build(title)
		_meshes[title] = built.mesh
		built.free()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = _meshes[title]
	return instance
