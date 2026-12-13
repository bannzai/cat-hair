class_name FoundItemShapes
extends RefCounted
## 探し物 (懐中時計・絹のスカーフ・イヤホン・毛糸の手袋) の形。基本形を並べず、断面を掃く・回す形 (SweptMesh) で、見て何の
## 物か分かる部位 (文字盤と鎖・房・耳に入れる先と線・指と袖口) まで作る (documents/STAGE_MAKING_NOTES.md「何の物か見て
## 分からない物を置いた」「仮の形が写実の部屋に残っている」)。
## 座標は物の局所 (置く面に触れる所が原点・+Y が面の外向き)。大きさは実物より 2〜3 割大きくし、立った目の高さから
## 毛の上の物を見分けられるようにする

## 懐中時計の本体の半径 (m)
const WATCH_RADIUS_M: float = 0.036
## 懐中時計の本体の厚み (m)
const WATCH_THICKNESS_M: float = 0.016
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
	var tool: SurfaceTool = SweptMesh.begin()
	var top: float = WATCH_THICKNESS_M
	# SweptMesh は断面を進む向きに直交させるため、高さは下から上へ必ず少しずつ増やす (同じ高さや下りがあると面がねじれる)
	SweptMesh.lathe(tool, Vector3.ZERO, [
		Vector2(0.0, 0.0), Vector2(0.0002, WATCH_RADIUS_M * 0.8), Vector2(top * 0.3, WATCH_RADIUS_M),
		Vector2(top * 0.75, WATCH_RADIUS_M), Vector2(top, WATCH_RADIUS_M * 0.92),
		Vector2(top + 0.0002, WATCH_RADIUS_M * 0.84),
	], _paint(GOLD_COLOR))
	var dial_height: float = top * 0.9
	SweptMesh.lathe(tool, Vector3.ZERO, [
		Vector2(dial_height, WATCH_RADIUS_M * 0.86), Vector2(dial_height + 0.0002, 0.0),
	], _paint(DIAL_COLOR))
	# 時の目盛り 12 本 (3 時ごとは長い) と、10 時 10 分の針。文字盤から 1 mm ほど浮かせ、面と重なってちらつかせない
	var mark_height: float = dial_height + 0.0012
	for hour: int in range(12):
		var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, -TAU * float(hour) / 12.0)
		var inner: float = 0.6 if hour % 3 == 0 else 0.7
		_tube(tool, [
			direction * WATCH_RADIUS_M * inner + Vector3.UP * mark_height,
			direction * WATCH_RADIUS_M * 0.78 + Vector3.UP * mark_height,
		], 0.0009, DIAL_MARK_COLOR)
	for hand: Vector2 in [Vector2(10.17 / 12.0, 0.42), Vector2(10.0 / 60.0, 0.62)]:
		_tube(tool, [
			Vector3.UP * mark_height,
			Vector3.FORWARD.rotated(Vector3.UP, -TAU * hand.x) * WATCH_RADIUS_M * hand.y
			+ Vector3.UP * mark_height,
		], 0.0011, DIAL_MARK_COLOR)
	var crown: Vector3 = Vector3(0.0, top * 0.5, -WATCH_RADIUS_M)
	_tube(tool, [crown, crown + Vector3.FORWARD * 0.009], 0.0045, GOLD_COLOR)
	_ring(
		tool, crown + Vector3.FORWARD * 0.017, Vector3.RIGHT, Vector3.FORWARD, 0.009, 0.0016,
		GOLD_COLOR
	)
	# 鎖: 輪から弧を描いて横へ伸びる。平たい輪と立った輪を交互につなぎ、1 本の針金に見えないようにする
	var link_center: Vector3 = crown + Vector3.FORWARD * 0.029
	for link: int in range(14):
		var along: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, -0.16 * float(link))
		var side: Vector3 = along.cross(Vector3.UP) if link % 2 == 0 else Vector3.UP
		_ring(tool, link_center, side, along, 0.0055, 0.0012, GOLD_COLOR)
		link_center += along * 0.0088
	var watch: ArrayMesh = SweptMesh.finish(tool, 0.35)
	# 金属の艶。文字盤の白まで金属の映り込みで暗くならないよう、半分強に抑える
	(watch.surface_get_material(0) as StandardMaterial3D).metallic = 0.55
	return watch


## 絹のスカーフ: 薄い帯がゆるく波打って S 字に落ちた形。両端に色の違う帯と房が付く
static func silk_scarf() -> ArrayMesh:
	var path: Array[Vector3] = [
		Vector3(-0.15, 0.006, 0.05), Vector3(-0.09, 0.016, 0.02), Vector3(-0.03, 0.008, 0.045),
		Vector3(0.025, 0.022, 0.03), Vector3(0.05, 0.012, -0.01), Vector3(0.02, 0.026, -0.045),
		Vector3(0.06, 0.01, -0.075), Vector3(0.12, 0.02, -0.06), Vector3(0.17, 0.006, -0.085),
	]
	var radii: Array[Vector2] = []
	for index: int in range(path.size()):
		# 断面の横 (基準の上向き) が布の厚み、縦が帯の半幅。幅を少しずつ変えて、布がよれて見えるようにする
		radii.append(Vector2(0.0045, 0.034 + 0.007 * sin(float(index) * 1.9)))
	var smooth: Array = SweptMesh.smoothed(path, radii, 6)
	var tool: SurfaceTool = SweptMesh.begin()
	SweptMesh.sweep(tool, smooth[0], smooth[1], _paint_scarf, Vector3.UP)
	for tip: Array in [[path[0], path[0] - path[1]], [path[-1], path[-1] - path[-2]]]:
		var out: Vector3 = (tip[1] as Vector3).slide(Vector3.UP).normalized()
		var across: Vector3 = out.cross(Vector3.UP)
		for strand: int in range(-5, 6):
			var root: Vector3 = (tip[0] as Vector3) + across * float(strand) * 0.006
			_tube(tool, [
				root, root + out * 0.014 + across * sin(float(strand) * 2.1) * 0.002,
				root + out * 0.028 + across * sin(float(strand) * 2.1) * 0.005 + Vector3.DOWN * 0.003,
			], 0.0016, SCARF_TRIM_COLOR)
	# 絹の艶が出る粗さ (毛糸の 0.95 と金属の 0.35 の間)
	return SweptMesh.finish(tool, 0.42)


## スカーフの頂点の色。両端 (帯と房) だけ色を変える
static func _paint_scarf(point: Vector3) -> Color:
	return SCARF_TRIM_COLOR if point.x < -0.128 or point.x > 0.15 else SCARF_COLOR


## イヤホン: 絡んだ白い線の両端に耳に入れる 2 つの先、反対の端に差し込む先
static func earphones() -> ArrayMesh:
	var tool: SurfaceTool = SweptMesh.begin()
	var joint: Vector3 = Vector3(0.0, 0.006, 0.01)
	_cable(tool, [
		joint, Vector3(0.045, 0.007, 0.035), Vector3(0.075, 0.009, 0.0), Vector3(0.03, 0.012, -0.03),
		Vector3(-0.035, 0.009, -0.02), Vector3(-0.07, 0.006, 0.02), Vector3(-0.03, 0.012, 0.055),
		Vector3(0.04, 0.008, 0.07), Vector3(0.1, 0.005, 0.06),
	])
	_tube(tool, [Vector3(0.1, 0.005, 0.06), Vector3(0.122, 0.005, 0.055)], 0.005, EARPHONE_TIP_COLOR)
	_tube(
		tool, [Vector3(0.122, 0.005, 0.055), Vector3(0.14, 0.005, 0.051)], 0.0022, GOLD_COLOR
	)
	for side: float in [-1.0, 1.0]:
		var bud: Vector3 = Vector3(side * 0.05, 0.014, -0.075)
		_cable(tool, [
			joint, Vector3(side * 0.022, 0.01, -0.025), Vector3(side * 0.06, 0.007, -0.045), bud,
		])
		# 耳に入れる先: 持ち手の細い軸と、丸い本体と、その先の黒いゴム
		var out: Vector3 = Vector3(side * 0.6, 0.15, -0.8).normalized()
		SweptMesh.sweep(tool, [
			bud - out * 0.016, bud - out * 0.013, bud, bud + out * 0.01, bud + out * 0.014,
		] as Array[Vector3], [
			Vector2.ZERO, Vector2.ONE * 0.006, Vector2.ONE * 0.0135, Vector2.ONE * 0.0105, Vector2.ZERO,
		] as Array[Vector2], _paint(EARPHONE_COLOR))
		SweptMesh.sweep(tool, [
			bud + out * 0.011, bud + out * 0.013, bud + out * 0.021, bud + out * 0.024,
		] as Array[Vector3], [
			Vector2.ZERO, Vector2.ONE * 0.0095, Vector2.ONE * 0.0075, Vector2.ZERO,
		] as Array[Vector2], _paint(EARPHONE_TIP_COLOR))
	return SweptMesh.finish(tool, 0.4)


## 毛糸の手袋: 平たい掌、4 本の指と親指、色の違う畝のある袖口。指先が -Z を向く
static func knit_glove() -> ArrayMesh:
	var tool: SurfaceTool = SweptMesh.begin()
	SweptMesh.sweep(tool, [
		Vector3(0.0, 0.015, 0.045), Vector3(0.0, 0.015, 0.04), Vector3(0.0, 0.016, 0.0),
		Vector3(0.0, 0.015, -0.035), Vector3(0.0, 0.014, -0.05),
	] as Array[Vector3], [
		Vector2.ZERO, Vector2(0.033, 0.013), Vector2(0.041, 0.015), Vector2(0.04, 0.013), Vector2.ZERO,
	] as Array[Vector2], _paint(GLOVE_COLOR))
	# 4 本の指は付け根の位置・長さ・開きを変え、人の手の並びにする ([付け根の x, 長さ, 先の開き])
	for finger: Array in [
		[-0.03, 0.05, -0.01], [-0.0105, 0.062, -0.003], [0.0105, 0.058, 0.004], [0.03, 0.044, 0.012],
	]:
		var base: Vector3 = Vector3(finger[0], 0.014, -0.035)
		_finger(tool, base, Vector3(finger[2], -0.002, -float(finger[1])))
	_finger(tool, Vector3(-0.034, 0.013, 0.012), Vector3(-0.032, -0.002, -0.034))
	# 袖口: 畝ごとに太さを変えて、折り返した編み地に見せる
	var centers: Array[Vector3] = []
	var radii: Array[Vector2] = []
	for ridge: int in range(13):
		centers.append(Vector3(0.0, 0.016, 0.038 + 0.0036 * float(ridge)))
		radii.append(Vector2(0.034, 0.0145) + Vector2.ONE * (0.0022 if ridge % 2 == 0 else 0.0))
	centers.append(centers[-1])
	radii.append(Vector2.ZERO)
	SweptMesh.sweep(tool, centers, radii, _paint(GLOVE_CUFF_COLOR))
	return SweptMesh.finish(tool, 0.95)


## 手袋の指 1 本を、付け根 base から先 base + reach まで、先を丸く閉じて足す
static func _finger(tool: SurfaceTool, base: Vector3, reach: Vector3) -> void:
	SweptMesh.sweep(tool, [
		base, base + reach * 0.1, base + reach * 0.75, base + reach * 0.93, base + reach,
	] as Array[Vector3], [
		Vector2.ZERO, Vector2.ONE * 0.0108, Vector2.ONE * 0.0105, Vector2.ONE * 0.0075, Vector2.ZERO,
	] as Array[Vector2], _paint(GLOVE_COLOR))


## イヤホンの線を、通る点 points を滑らかにつないで足す
static func _cable(tool: SurfaceTool, points: Array[Vector3]) -> void:
	var radii: Array[Vector2] = []
	for _point: Vector3 in points:
		radii.append(Vector2.ONE * 0.0021)
	var smooth: Array = SweptMesh.smoothed(points, radii, 8)
	SweptMesh.sweep(tool, smooth[0], smooth[1], _paint(EARPHONE_COLOR), Vector3.UP)


## 点 points を通る太さ radius の、両端を閉じた筒を足す
static func _tube(
	tool: SurfaceTool, points: Array[Vector3], radius: float, color: Color
) -> void:
	var centers: Array[Vector3] = [points[0]]
	centers.append_array(points)
	centers.append(points[-1])
	var radii: Array[Vector2] = [Vector2.ZERO]
	for _point: Vector3 in points:
		radii.append(Vector2.ONE * radius)
	radii.append(Vector2.ZERO)
	SweptMesh.sweep(tool, centers, radii, _paint(color), Vector3.UP)


## 中心 center の、axis_a と axis_b が張る面にある半径 ring_radius・太さ wire_radius の輪を足す
static func _ring(
	tool: SurfaceTool, center: Vector3, axis_a: Vector3, axis_b: Vector3, ring_radius: float,
	wire_radius: float, color: Color
) -> void:
	var centers: Array[Vector3] = []
	var radii: Array[Vector2] = []
	# 輪の区切りの数は、半径 1 cm 以下の輪が撮影で角張って見えない数
	for step: int in range(13):
		var angle: float = TAU * float(step) / 12.0
		centers.append(center + (axis_a * cos(angle) + axis_b * sin(angle)) * ring_radius)
		radii.append(Vector2.ONE * wire_radius)
	SweptMesh.sweep(tool, centers, radii, _paint(color), axis_a.cross(axis_b).normalized())


## 頂点の色をすべて color にする塗り方
static func _paint(color: Color) -> Callable:
	return func(_point: Vector3) -> Color: return color
