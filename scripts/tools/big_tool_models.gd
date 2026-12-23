extends RefCounted
## 大型の道具の見た目 (床一面の粘着シート・アンドロイド・毛の加工機・ダンプカー・リネン用の大型機械とワゴン) を組み立てる。
## 絵柄は documents/ART_STYLE.md。実在の車や機械の意匠に似せない (DIRECTION.md「決めたこと」)。運転席は cockpit_models.gd。
## 機械の前は -Z、足元の中心が原点。寸法は、撮影 (tmp/screenshot-*.png) で部屋の家具 (1 m 前後) と並べて決めた値で、
## ゲームの計算には使わない

## 粘着シートの色 (薄い黄色の半透明。下の毛と、捕まった毛が透けて見える)
const SHEET_COLOR: Color = Color(1.0, 0.86, 0.45, 0.24)
## 粘着シートの縁の幅 (m)。部屋の入口に立って 3〜5 m 先の端が 1 画素より太く見える幅
const SHEET_EDGE_WIDTH_M: float = 0.08
## 粘着シート 1 枚の幅 (m)。この幅ごとに継ぎ目を入れ、ロール状のシートを並べて床を覆った見た目にする
const SHEET_STRIP_WIDTH_M: float = 1.2
## 粘着シートを毛の層と床から浮かせる高さ (m)。カーペットの上面から 2 mm 離し、重なる部分の縞を防ぐ
const SHEET_LIFT_M: float = 0.032
## アンドロイドのエプロンの面を横に分ける数。幅 0.32 m を 4 cm ごとに曲げ、丸い胴が面の間から出ない細かさ
const APRON_SPANS: int = 8
## 粘着シートを毛の山に沿わせる格子の間隔 (m)。毛の層の起伏がシートを突き抜けて見えない細かさ
const SHEET_GRID_M: float = 0.2
## シートのロールの半径と長さ (m)
const SHEET_ROLL_RADIUS_M: float = 0.11
const SHEET_ROLL_LENGTH_M: float = 0.6
## アンドロイドの背の高さ (m。住人と同じくらい)
const ANDROID_HEIGHT_M: float = 1.6
## 毛の加工機の胴の大きさ (m。膝の高さほどの箱で、部屋の隅に並べても通り道をふさがない大きさ)
const PROCESSOR_SIZE_M: Vector3 = Vector3(0.5, 0.6, 0.5)
## 円盤と輪の厚みの向き (Y 軸) を、機械の前 (-Z) へ向ける向き
const FRONT: Basis = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
## 円盤の厚みの向き (Y 軸) を、横 (+X) へ向ける向き
const SIDEWAYS: Basis = Basis(Vector3.DOWN, Vector3.RIGHT, Vector3.BACK)

## 組み立てた形 (名前 -> メッシュ)。アンドロイドが部屋を移るたびに機械を置き直すため、形は 1 回だけ作って使い回す
static var _meshes: Dictionary = {}


## 機械の形を先に全部組み立てておく (買った時に画面が止まらないよう、建物に入る時に呼ぶ)
static func prepare() -> void:
	for machine: Node3D in [
		build_laundry(true, true), build_processor(), build_dump_truck(), build_android()
	]:
		machine.free()
	_model("SheetRoll", _build_sheet_roll).free()


## ホテルの買取業者のそばに置くドラム式洗濯機 (machine) と、畳んだリネンを載せたワゴン (wagon)
static func build_laundry(machine: bool, wagon: bool) -> Node3D:
	var laundry: Node3D = Node3D.new()
	laundry.name = "Laundry"
	if machine:
		laundry.add_child(_model("Washer", _build_washer))
	if wagon:
		var cart: Node3D = Node3D.new()
		cart.name = "Wagon"
		cart.position.x = -1.2
		laundry.add_child(cart)
		cart.add_child(_model("Basket", _build_wagon))
	return laundry


## アンドロイド (猫の耳の付いた頭・エプロン・手に持つはたき) を足元を原点にして組み立てる
static func build_android() -> Node3D:
	return _machine("Android", _build_android_body)


## 毛の加工機 1 台 (毛を入れる漏斗・毛玉の見える丸い窓・毛玉の出る受け皿) を足元を原点にして組み立てる
static func build_processor() -> Node3D:
	return _machine("HairProcessor", _build_processor_body)


## 毛を運ぶダンプカー (丸い運転台・毛を山盛りにした荷台・太い車輪) を足元を原点にして組み立てる
static func build_dump_truck() -> Node3D:
	return _machine("DumpTruck", _build_dump_truck_body)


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
	var roll: MeshInstance3D = _model("SheetRoll", _build_sheet_roll)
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


## 紙の芯に巻いた粘着シートの残り。芯の向きは X 軸、中心が原点
static func _build_sheet_roll(builder: ModelBuilder) -> void:
	builder.disc(
		_paint(&"mustard"), Vector3.ZERO, SHEET_ROLL_RADIUS_M, SHEET_ROLL_LENGTH_M, 0.02, SIDEWAYS
	)
	builder.disc(
		_paint(&"cream"),
		Vector3.ZERO,
		SHEET_ROLL_RADIUS_M * 0.72,
		SHEET_ROLL_LENGTH_M + 0.02,
		0.008,
		SIDEWAYS
	)
	builder.disc(
		_paint(&"honey_wood"),
		Vector3.ZERO,
		SHEET_ROLL_RADIUS_M * 0.42,
		SHEET_ROLL_LENGTH_M + 0.05,
		0.01,
		SIDEWAYS
	)


static func _build_washer(builder: ModelBuilder) -> void:
	var cream: Material = _paint(&"cream")
	var teal: Material = _paint(&"teal")
	var brass: Material = ModelMaterials.brass()
	builder.box(cream, Vector3(0.0, 0.71, 0.0), Vector3(1.2, 1.26, 0.78), 0.12)
	for x: float in [-0.44, 0.44]:
		for z: float in [-0.25, 0.25]:
			builder.disc(teal, Vector3(x, 0.05, z), 0.08, 0.1, 0.03)
	# 操作の面: 丸いつまみ・灯り・洗剤の引き出し
	builder.box(teal, Vector3(0.0, 1.2, -0.375), Vector3(1.06, 0.19, 0.07), 0.035)
	for index: int in range(2):
		var knob: Vector3 = Vector3(0.12 + 0.18 * float(index), 1.2, -0.425)
		builder.disc(brass, knob, 0.055, 0.05, 0.02, FRONT)
		builder.box(
			cream,
			knob + Vector3(0.0, 0.02, -0.027),
			Vector3(0.014, 0.045, 0.012),
			0.006,
			Basis.IDENTITY,
			1
		)
	for index: int in range(2):
		builder.ball(
			ModelMaterials.glow(ModelMaterials.PALETTE[&"ginger_fur"], 0.7),
			Vector3(0.43, 1.23 - 0.06 * float(index), -0.41),
			Vector3.ONE * 0.017
		)
	builder.box(
		cream, Vector3(-0.29, 1.2, -0.41), Vector3(0.36, 0.11, 0.04), 0.02, Basis.IDENTITY, 2
	)
	builder.ball(brass, Vector3(-0.29, 1.2, -0.435), Vector3(0.05, 0.016, 0.02))
	# 丸い扉: 真鍮の太い輪の中に、洗っているリネンが見える
	var door: Vector3 = Vector3(0.0, 0.6, -0.39)
	builder.disc(teal, door, 0.43, 0.06, 0.03, FRONT)
	builder.ring(brass, door + Vector3(0.0, 0.0, -0.035), 0.37, 0.05, FRONT)
	builder.disc(
		_paint(&"blue_wall", 0.25), door + Vector3(0.0, 0.0, -0.02), 0.34, 0.06, 0.02, FRONT
	)
	var linens: Array = [
		[&"cream", Vector3(-0.12, -0.13, 0.0), Vector3(0.17, 0.10, 0.045)],
		[&"rose", Vector3(0.12, -0.16, 0.0), Vector3(0.16, 0.09, 0.045)],
		[&"cream", Vector3(0.03, -0.05, 0.0), Vector3(0.14, 0.07, 0.04)],
	]
	for linen: Array in linens:
		builder.ball(
			ModelMaterials.fabric(linen[0], ModelMaterials.WEAVE_CARPET),
			door + Vector3(0.0, 0.0, -0.05) + (linen[1] as Vector3),
			linen[2]
		)
	builder.box(brass, door + Vector3(0.43, 0.0, -0.05), Vector3(0.06, 0.2, 0.06), 0.028)


static func _build_wagon(builder: ModelBuilder) -> void:
	var brass: Material = ModelMaterials.brass()
	var canvas: Material = ModelMaterials.fabric(&"mustard", ModelMaterials.WEAVE_CARPET)
	# 布の袋は、上へ広がる
	builder.box(
		canvas,
		Vector3(0.0, 0.46, 0.0),
		Vector3(0.84, 0.5, 0.58),
		0.1,
		Basis.IDENTITY,
		4,
		func(point: Vector3) -> Vector3:
			var spread: float = 0.92 + 0.16 * (point.y + 0.25)
			return Vector3(point.x * spread, point.y, point.z * spread)
	)
	var corners: Array[Vector3] = [
		Vector3(-0.42, 0.0, -0.28),
		Vector3(0.42, 0.0, -0.28),
		Vector3(0.42, 0.0, 0.28),
		Vector3(-0.42, 0.0, 0.28),
	]
	for index: int in range(4):
		var from: Vector3 = corners[index]
		var to: Vector3 = corners[(index + 1) % 4]
		builder.tube(
			brass, [from + Vector3.UP * 0.7, to + Vector3.UP * 0.7] as Array[Vector3], 0.026
		)
		builder.tube(
			brass, [from + Vector3.UP * 0.19, to + Vector3.UP * 0.19] as Array[Vector3], 0.022
		)
		builder.tube(
			brass, [from + Vector3.UP * 0.15, from + Vector3.UP * 0.7] as Array[Vector3], 0.022
		)
		var wheel: Vector3 = from * 0.94 + Vector3.UP * 0.085
		builder.disc(_paint(&"rubber"), wheel, 0.085, 0.055, 0.02, SIDEWAYS)
		builder.disc(_paint(&"cream"), wheel, 0.045, 0.065, 0.015, SIDEWAYS)
	# 畳んだリネンの山。上の段ほど少しずつ向きをずらす
	var colors: Array[StringName] = [&"teal", &"cream", &"rose", &"cream"]
	for index: int in range(colors.size()):
		builder.box(
			ModelMaterials.fabric(colors[index], ModelMaterials.WEAVE_CARPET),
			Vector3(0.0, 0.76 + 0.1 * float(index), 0.0),
			Vector3(0.7 - 0.03 * float(index), 0.11, 0.46),
			0.05,
			Basis(Vector3.UP, 0.05 * (float(index % 2) - 0.5))
		)


static func _build_android_body(builder: ModelBuilder) -> void:
	var shell: Material = _paint(&"cream")
	var joint: Material = _paint(&"rubber")
	var teal: Material = _paint(&"teal")
	var coral: Material = ModelMaterials.fabric(&"coral", ModelMaterials.WEAVE_WOOL)
	for side: float in [-1.0, 1.0]:
		var leg_x: float = 0.105 * side
		builder.box(teal, Vector3(leg_x, 0.055, -0.035), Vector3(0.16, 0.11, 0.26), 0.05)
		builder.tube(
			joint, [Vector3(leg_x, 0.1, 0.0), Vector3(leg_x, 0.62, 0.0)] as Array[Vector3], 0.045
		)
		builder.lathe(
			shell,
			Vector3(leg_x, 0.13, 0.0),
			[Vector2(0.0, 0.055), Vector2(0.03, 0.078), Vector2(0.14, 0.072), Vector2(0.19, 0.055)]
		)
		builder.lathe(
			shell,
			Vector3(leg_x, 0.36, 0.0),
			[Vector2(0.0, 0.055), Vector2(0.04, 0.076), Vector2(0.18, 0.09), Vector2(0.22, 0.07)]
		)
	# 胴は下ぶくれの丸い形にし、前にエプロンを掛ける
	(
		builder
		. lathe(
			shell,
			Vector3(0.0, 0.55, 0.0),
			[
				Vector2(0.0, 0.12),
				Vector2(0.03, 0.19),
				Vector2(0.12, 0.225),
				Vector2(0.26, 0.215),
				Vector2(0.40, 0.18),
				Vector2(0.47, 0.13),
				Vector2(0.49, 0.07),
			]
		)
	)
	var wrap: Callable = func(point: Vector3) -> Vector3:
		return point + Vector3(0.0, 0.0, point.x * point.x * 2.2)
	builder.box(
		coral,
		Vector3(0.0, 0.69, -0.232),
		Vector3(0.32, 0.27, 0.035),
		0.016,
		Basis.IDENTITY,
		6,
		wrap,
		APRON_SPANS
	)
	builder.box(
		coral,
		Vector3(0.0, 0.89, -0.213),
		Vector3(0.2, 0.17, 0.035),
		0.016,
		Basis(Vector3.RIGHT, -0.12),
		6,
		wrap,
		APRON_SPANS
	)
	builder.box(
		shell,
		Vector3(0.0, 0.67, -0.255),
		Vector3(0.15, 0.09, 0.02),
		0.01,
		Basis.IDENTITY,
		2,
		wrap,
		APRON_SPANS
	)
	builder.ring(coral, Vector3(0.0, 0.81, 0.0), 0.215, 0.018)
	builder.disc(joint, Vector3(0.0, 1.06, 0.0), 0.075, 0.08, 0.02)
	_android_arms(builder, shell, joint, teal)
	# 頭: 横に広い丸い箱に、暗い顔の画面と光る目。耳の先が背の高さ
	var head: Vector3 = Vector3(0.0, 1.28, 0.0)
	builder.box(shell, head, Vector3(0.46, 0.37, 0.38), 0.15)
	builder.box(
		_paint(&"navy", 0.3), head + Vector3(0.0, -0.005, -0.165), Vector3(0.36, 0.23, 0.07), 0.034
	)
	var light: Material = ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], 0.9)
	for side: float in [-1.0, 1.0]:
		builder.ball(light, head + Vector3(0.085 * side, 0.015, -0.2), Vector3(0.032, 0.045, 0.012))
		(
			builder
			. tube(
				light,
				(
					[
						head + Vector3(0.0, -0.045, -0.203),
						head + Vector3(0.022 * side, -0.06, -0.203),
						head + Vector3(0.042 * side, -0.046, -0.203),
					]
					as Array[Vector3]
				),
				0.006
			)
		)
		builder.disc(teal, head + Vector3(0.235 * side, -0.01, 0.0), 0.075, 0.04, 0.018, SIDEWAYS)
		var ear: Vector3 = Vector3(0.135 * side, 1.435, -0.01)
		builder.cat_ear(shell, ear, Vector3(0.16, ANDROID_HEIGHT_M - ear.y, 0.09))
		builder.cat_ear(
			_paint(&"rose"), ear + Vector3(0.0, 0.01, -0.027), Vector3(0.095, 0.11, 0.05)
		)


## 腕と手。右手 (前から見て左) は、毛を払うはたきを前へ構える
static func _android_arms(
	builder: ModelBuilder, shell: Material, joint: Material, glove: Material
) -> void:
	for side: float in [-1.0, 1.0]:
		var shoulder: Vector3 = Vector3(0.215 * side, 0.965, 0.0)
		var elbow: Vector3 = Vector3(0.31 * side, 0.78, 0.0)
		var hand: Vector3 = Vector3(0.33, 0.8, -0.24) if side > 0.0 else Vector3(-0.31, 0.6, -0.08)
		builder.ball(shell, shoulder, Vector3.ONE * 0.075)
		builder.tube(joint, [shoulder, elbow, hand] as Array[Vector3], 0.036)
		builder.tube(shell, [elbow.lerp(hand, 0.2), elbow.lerp(hand, 0.7)] as Array[Vector3], 0.056)
		builder.ball(glove, hand, Vector3(0.062, 0.058, 0.062))
	var grip: Vector3 = Vector3(0.33, 0.8, -0.24)
	builder.tube(
		ModelMaterials.wood(&"honey_wood", true),
		[grip + Vector3(0.0, -0.14, 0.02), grip + Vector3(0.05, 0.3, -0.04)] as Array[Vector3],
		0.016
	)
	for index: int in range(4):
		var ratio: float = float(index) / 3.0
		builder.ball(
			ModelMaterials.fabric(&"mustard", ModelMaterials.WEAVE_KNIT),
			grip + Vector3(0.045 + 0.02 * ratio, 0.24 + 0.2 * ratio, -0.035 - 0.02 * ratio),
			Vector3(1.0, 0.8, 1.0) * (0.085 - 0.035 * ratio)
		)


static func _build_processor_body(builder: ModelBuilder) -> void:
	var size: Vector3 = PROCESSOR_SIZE_M
	var teal: Material = _paint(&"teal")
	var cream: Material = _paint(&"cream")
	var brass: Material = ModelMaterials.brass()
	var front: float = -size.z * 0.5
	builder.box(teal, Vector3(0.0, 0.33, 0.0), Vector3(size.x, size.y - 0.06, size.z), 0.11)
	for x: float in [-0.16, 0.16]:
		for z: float in [-0.16, 0.16]:
			builder.disc(_paint(&"walnut"), Vector3(x, 0.035, z), 0.05, 0.07, 0.02)
	# 漏斗: 上へ広がり、口から毛があふれる
	builder.disc(cream, Vector3(0.0, 0.605, 0.0), 0.15, 0.05, 0.02)
	(
		builder
		. lathe(
			_paint(&"mustard"),
			Vector3(0.0, 0.62, 0.0),
			[
				Vector2(0.0, 0.09),
				Vector2(0.05, 0.095),
				Vector2(0.15, 0.19),
				Vector2(0.17, 0.2),
				Vector2(0.185, 0.19),
			]
		)
	)
	_fur_pile(builder, Vector3(0.0, 0.8, 0.0), 0.15)
	# 丸い窓: 中で丸まる毛玉が見える
	var window: Vector3 = Vector3(0.0, 0.405, front)
	builder.disc(_paint(&"navy", 0.3), window, 0.135, 0.02, 0.008, FRONT)
	builder.ring(brass, window + Vector3(0.0, 0.0, -0.008), 0.135, 0.022, FRONT)
	builder.ball(
		_fur(&"ginger_fur"), window + Vector3(-0.03, -0.035, -0.008), Vector3(0.075, 0.07, 0.03)
	)
	builder.ball(
		_fur(&"white_fur"), window + Vector3(0.055, -0.055, -0.01), Vector3(0.052, 0.048, 0.028)
	)
	# 受け皿と、できた毛玉
	builder.box(cream, Vector3(0.0, 0.13, front - 0.05), Vector3(0.34, 0.05, 0.17), 0.024)
	builder.ball(_fur(&"white_fur"), Vector3(-0.07, 0.2, front - 0.06), Vector3.ONE * 0.05)
	builder.ball(_fur(&"ginger_fur"), Vector3(0.05, 0.195, front - 0.065), Vector3.ONE * 0.045)
	# 押しボタンと、横の手回しの取っ手
	builder.ball(_paint(&"coral"), Vector3(0.17, 0.53, front + 0.005), Vector3(0.026, 0.026, 0.02))
	builder.ball(
		_paint(&"mustard"), Vector3(-0.17, 0.53, front + 0.005), Vector3(0.026, 0.026, 0.02)
	)


static func _build_dump_truck_body(builder: ModelBuilder) -> void:
	var mustard: Material = _paint(&"mustard")
	var coral: Material = _paint(&"coral")
	var cream: Material = _paint(&"cream")
	var rubber: Material = _paint(&"rubber")
	var glass: Material = _paint(&"blue_wall", 0.25)
	builder.box(_paint(&"walnut"), Vector3(0.0, 0.52, -0.1), Vector3(1.3, 0.24, 3.9), 0.08)
	# 運転台: 丸い箱に、前と横の大きな窓、丸い前照灯、太い緩衝材
	builder.box(mustard, Vector3(0.0, 1.2, -1.4), Vector3(1.72, 1.42, 1.25), 0.3)
	builder.box(cream, Vector3(0.0, 1.9, -1.4), Vector3(1.4, 0.14, 0.95), 0.065)
	builder.box(glass, Vector3(0.0, 1.45, -2.0), Vector3(1.28, 0.56, 0.1), 0.045)
	for side: float in [-1.0, 1.0]:
		builder.box(glass, Vector3(0.84 * side, 1.45, -1.4), Vector3(0.08, 0.54, 0.74), 0.035)
		builder.box(
			cream,
			Vector3(0.86 * side, 1.05, -1.18),
			Vector3(0.05, 0.05, 0.2),
			0.02,
			Basis.IDENTITY,
			2
		)
		builder.disc(cream, Vector3(0.56 * side, 0.86, -2.02), 0.17, 0.08, 0.03, FRONT)
		builder.ball(
			ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], 0.7),
			Vector3(0.56 * side, 0.86, -2.05),
			Vector3(0.12, 0.12, 0.05)
		)
	builder.box(cream, Vector3(0.0, 0.5, -2.05), Vector3(1.8, 0.24, 0.24), 0.11)
	builder.box(coral, Vector3(0.0, 0.88, -2.02), Vector3(0.56, 0.2, 0.08), 0.035)
	# 荷台: 上へ広がる箱に、太い縁と縦の補強を付け、毛を山盛りにする
	var flare: Callable = func(point: Vector3) -> Vector3:
		return Vector3(point.x * (1.0 + 0.12 * (point.y + 0.45)), point.y, point.z)
	builder.box(
		coral, Vector3(0.0, 1.13, 0.62), Vector3(1.75, 0.9, 2.55), 0.13, Basis.IDENTITY, 4, flare
	)
	for side: float in [-1.0, 1.0]:
		builder.tube(
			cream,
			[Vector3(0.94 * side, 1.56, -0.62), Vector3(0.94 * side, 1.56, 1.86)] as Array[Vector3],
			0.07
		)
		builder.tube(
			cream,
			(
				[Vector3(-0.94, 1.56, 0.62 + 1.24 * side), Vector3(0.94, 1.56, 0.62 + 1.24 * side)]
				as Array[Vector3]
			),
			0.07
		)
		for z: float in [-0.1, 0.62, 1.34]:
			builder.box(
				mustard,
				Vector3(0.915 * side, 1.13, z),
				Vector3(0.1, 0.72, 0.14),
				0.045,
				Basis(Vector3.BACK, -0.105 * side)
			)
	for index: int in range(3):
		_fur_pile(builder, Vector3(0.0, 1.55, -0.12 + 0.74 * float(index)), 0.62)
	for z: float in [-1.35, 1.15]:
		for side: float in [-1.0, 1.0]:
			var wheel: Vector3 = Vector3(0.83 * side, 0.42, z)
			builder.disc(rubber, wheel, 0.42, 0.32, 0.11, SIDEWAYS)
			builder.disc(cream, wheel, 0.22, 0.36, 0.05, SIDEWAYS)
			builder.disc(mustard, wheel, 0.09, 0.42, 0.03, SIDEWAYS)
	# 建物の外には地面が無いため、停める所の舗装を敷いて宙に浮いて見えないようにする
	builder.box(_paint(&"walnut"), Vector3(0.0, -0.05, -0.1), Vector3(3.0, 0.1, 5.4), 0.05)


## 毛の色 3 種のこぶを寄せた、半径 radius の毛の山。base は山の底の中心
static func _fur_pile(builder: ModelBuilder, base: Vector3, radius: float) -> void:
	var lumps: Array = [
		[&"white_fur", Vector3(0.0, 0.12, 0.0), 0.72],
		[&"ginger_fur", Vector3(0.5, 0.0, 0.2), 0.52],
		[&"white_fur", Vector3(-0.3, 0.0, 0.5), 0.5],
		[&"gray_fur", Vector3(-0.5, 0.0, -0.2), 0.5],
		[&"ginger_fur", Vector3(0.15, 0.05, -0.5), 0.5],
	]
	for lump: Array in lumps:
		var extent: float = radius * float(lump[2])
		builder.ball(
			_fur(lump[0]),
			base + (lump[1] as Vector3) * radius,
			Vector3(extent, extent * 0.75, extent)
		)


## 毛玉と毛の山の材質
static func _fur(color_name: StringName) -> Material:
	return ModelMaterials.fabric(color_name, ModelMaterials.WEAVE_KNIT)


## 塗装した部品の材質。0.5 は部屋の壁 (0.8) より照りがあり、塗った玩具と分かる粗さ
static func _paint(color_name: StringName, roughness_value: float = 0.5) -> Material:
	return ModelMaterials.paint(ModelMaterials.PALETTE[color_name], roughness_value)


## build_body が組む形を子 "Body" に持つ、名前 node_name の機械
static func _machine(node_name: String, build_body: Callable) -> Node3D:
	var machine: Node3D = Node3D.new()
	machine.name = node_name
	var body: MeshInstance3D = _model(node_name, build_body)
	body.name = "Body"
	machine.add_child(body)
	return machine


## 名前 node_name の形を置くノード。形は最初の 1 回だけ build_body (ModelBuilder に部品を足す関数) で組み立てる
static func _model(node_name: String, build_body: Callable) -> MeshInstance3D:
	if not _meshes.has(node_name):
		var builder: ModelBuilder = ModelBuilder.new()
		build_body.call(builder)
		var built: MeshInstance3D = builder.build(node_name)
		_meshes[node_name] = built.mesh
		built.free()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = _meshes[node_name]
	return instance


## 色と粗さから不透明なマテリアルを作る
static func _material(albedo: Color, roughness_value: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = roughness_value
	return material


## 親に箱を足す
static func _add_box(
	parent: Node3D,
	node_name: String,
	local_position: Vector3,
	box_size: Vector3,
	material: Material
) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = box_size
	return _add_mesh(parent, node_name, box, local_position, material)


## 親にメッシュを足す (影は落とさない。大型の道具の影が部屋の毛を隠さないため)
static func _add_mesh(
	parent: Node3D, node_name: String, mesh: Mesh, local_position: Vector3, material: Material
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = local_position
	parent.add_child(instance)
	return instance
