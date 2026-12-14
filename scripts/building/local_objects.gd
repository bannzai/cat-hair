extends RefCounted
## 建物に置く物の自作モデル。寸法は m、原点は底面中央、手前は +Z。
## 物の種類は保存済みの面と衝突体を選ぶ。見た目は建物ごとに作り、同じ形の部屋で共有する。

const GOLD := Color("cf9d54")
const INK := Color("21313c")
const STEEL := Color("91a4ac")
const CLOTH := Color("fff6de")
const TEAL := Color("13555a")
const WOOD := Color("975938")
const ORANGE := Color("e95821")
const BLUE := Color("176796")
const RED := Color("af3026")

var _tool: SurfaceTool = SweptMesh.begin()


## 建物を組み直す間だけ、同じ種類・同じ設置高さのメッシュを再利用する。
func model(building: StringName, obj: MansionLayout.ObjectDef,
		models: Dictionary) -> MeshInstance3D:
	var key: String = String(obj.object_kind) + ("_high" if obj.wall_mounted else "")
	if not models.has(key):
		var title: String = _build(building, obj)
		var mesh: ArrayMesh = SweptMesh.finish(_tool, 0.64)
		mesh.resource_name = title
		models[key] = mesh
	var instance := MeshInstance3D.new()
	instance.mesh = models[key]
	instance.name = instance.mesh.resource_name
	var size: Vector3 = MansionBuilder.preset_for_kind(obj.object_kind)["size"]
	instance.scale = obj.size / size
	return instance


## 組み立て中のメッシュに一つ分の部材を足す。繰り返すと重なるため model で毎回新しく作る。
func _build(building: StringName, obj: MansionLayout.ObjectDef) -> String:
	var hotel: bool = building == &"hotel"
	var pier: bool = building == &"cat_island"
	match obj.object_kind:
		MansionLayout.OBJECT_CARPET:
			_ground(hotel, pier)
			return "Mosaic" if hotel else ("FishingNet" if pier else "Drain")
		MansionLayout.OBJECT_SOFA:
			_seat(hotel, pier)
			return "Daybed" if hotel else ("PierBench" if pier else "BusStop")
		MansionLayout.OBJECT_TABLE:
			_cart(hotel, pier)
			return "LinenCart" if hotel else ("FishCrate" if pier else "MarketCart")
		MansionLayout.OBJECT_SUIT_RACK:
			_uniform(hotel, pier, obj.position.y)
			return "Suitcase" if hotel else ("LifeVest" if pier else "SafetyVest")
		MansionLayout.OBJECT_KNIT_CHAIR:
			_folding_seat(hotel, pier)
			return "DressingSeat" if hotel else ("AnglerSeat" if pier else "CafeSeat")
		_:
			_stand(hotel, pier)
			return "LuggageRack" if hotel else ("DryingRack" if pier else "RoadBarrier")


## 床と一緒に歩ける面。網の下には濡れた網を巻き取るための帆布を敷く。
func _ground(hotel: bool, pier: bool) -> void:
	_block(0, 0.013, 0, 2.4, 0.026, 1.8, TEAL if hotel else (Color("456864") if pier else INK))
	if hotel:
		for i: int in range(8):
			for j: int in range(6):
				_block((i - 3.5) * 0.30, 0.027, (j - 2.5) * 0.30, 0.296, 0.006, 0.296,
					Color("b7aa8e") if (i + j) % 2 else Color("e8dcc1"))
	elif pier:
		for i: int in range(-12, 13):
			_block(i * 0.096, 0.028, 0, 0.009, 0.006, 1.78, CLOTH)
		for i: int in range(-9, 10):
			_block(0, 0.03, i * 0.096, 2.34, 0.006, 0.009, CLOTH)
		for side: int in [-1, 1]:
			_rod(Vector3(-1.18, 0.03, side * 0.87), Vector3(1.18, 0.03, side * 0.87), 0.018, WOOD)
			for i: int in range(-4, 5):
				var p := Vector3(i * 0.26, 0.04, side * 0.87)
				_rod(p - Vector3.RIGHT * 0.055, p + Vector3.RIGHT * 0.055, 0.043,
					ORANGE if i % 2 else CLOTH)
	else:
		for i: int in range(-12, 13):
			_block(i * 0.094, 0.027, 0, 0.051, 0.006, 1.78, Color("575f66"))
		for i: int in range(-2, 3):
			_block(0, 0.028, i * 0.43, 2.4, 0.006, 0.046, STEEL)


## 寝台は枕と足元の帯、桟橋は板張りと係船索、バス停は標識と路線板で見分ける。
func _seat(hotel: bool, pier: bool) -> void:
	var frame: Color = WOOD if hotel else (Color("643e2b") if pier else INK)
	var seat: Color = CLOTH if hotel else (Color("bb7740") if pier else BLUE)
	for s: int in [-1, 1]:
		for z: float in [-0.24, 0.24]:
			_block(s * 0.67, 0.16, z, 0.086, 0.32, 0.086, frame)
		_block(s * 0.70, 0.303, 0.01, 0.14, 0.32, 0.51, frame, 0.022)
		_block(s * 0.70, 0.455, 0.01, 0.16, 0.018, 0.52, GOLD if hotel else seat)
	_block(0, 0.218, 0.055, 1.31, 0.118, 0.51, frame)
	if hotel:
		_block(0, 0.55, -0.25, 1.54, 0.5, 0.1, TEAL, 0.035)
		_block(0, 0.311, 0.054, 1.26, 0.13, 0.514, CLOTH, 0.025)
		# 枕を頭側の台に載せ、シーツの毛が付く範囲を空ける。
		SweptMesh.sweep(_tool, [Vector3(-0.774, 0.462, 0), Vector3(-0.728, 0.475, 0),
			Vector3(-0.662, 0.476, 0), Vector3(-0.589, 0.431, 0), Vector3(-0.55, 0.398, 0)],
			[Vector2.ZERO, Vector2(0.20, 0.05), Vector2(0.248, 0.068),
				Vector2(0.211, 0.046), Vector2.ZERO],
			func(_p: Vector3) -> Color: return Color.WHITE, Vector3.BACK)
		for i: int in range(-3, 4):
			_block(i * 0.195, 0.55, -0.198, 0.009, 0.43, 0.005, GOLD)
		_block(0.35, 0.377, 0.05, 0.26, 0.005, 0.523, TEAL)
		_block(0.35, 0.294, 0.313, 0.26, 0.17, 0.006, TEAL)
		_block(0.35, 0.236, 0.317, 0.26, 0.012, 0.004, GOLD)
		return
	for i: int in range(5):
		_block(0, 0.326, -0.144 + i * 0.102, 1.27, 0.10, 0.099,
			seat.lightened(0.035 * (i % 3)))
	for i: int in range(4):
		_block(0, 0.405 + i * 0.101, -0.248, 1.53, 0.097, 0.10, seat)
	for s: int in [-1, 1]:
		_block(s * 0.695, 0.49, -0.256, 0.08, 0.62, 0.1, frame)
		for y: float in [0.405, 0.708]:
			_rod(Vector3(s * 0.69, y, -0.205), Vector3(s * 0.69, y, -0.19), 0.014, STEEL)
	if pier:
		for s: int in [-1, 1]:
			_rod(Vector3(s * 0.70, 0, -0.25), Vector3(s * 0.70, 0.94, -0.25), 0.083, frame)
			for i: int in range(3):
				_ring(Vector3(s * 0.70, 0.82 + 0.03 * i, -0.25), 0.084, 0.016, CLOTH)
	else:
		_bus_sign()


## バスの窓、前照灯とタイヤを白抜きの標識の中に描く。
func _bus_sign() -> void:
	_rod(Vector3(-0.69, 0, -0.26), Vector3(-0.69, 1.97, -0.26), 0.036, STEEL)
	_block(-0.69, 1.83, -0.25, 0.45, 0.45, 0.074, BLUE, 0.036)
	_block(-0.69, 1.83, -0.209, 0.28, 0.3, 0.014, CLOTH)
	_block(-0.69, 1.866, -0.20, 0.238, 0.124, 0.009, INK)
	for s: int in [-1, 1]:
		var x: float = -0.69 + s * 0.086
		_block(x, 1.665, -0.21, 0.046, 0.05, 0.016, INK)
		_block(x, 1.742, -0.20, 0.04, 0.034, 0.012, BLUE)
	_block(-0.69, 1.23, -0.25, 0.31, 0.48, 0.076, CLOTH)
	for i: int in range(6):
		_block(-0.69, 1.42 - i * 0.07, -0.21, 0.24, 0.023, 0.006, RED if i == 0 else BLUE)


## 脚の間から床を掃除できる高さに、布・魚箱の蓋・屋台のカウンターを置く。
func _cart(hotel: bool, pier: bool) -> void:
	var frame: Color = GOLD if hotel else (WOOD if pier else INK)
	for s: int in [-1, 1]:
		for end: int in [-1, 1]:
			var x: float = s * 0.46
			var z: float = end * 0.28
			_rod(Vector3(x, 0 if pier else 0.075, z), Vector3(x, 0.76, z), 0.031, frame)
			if not pier:
				_rod(Vector3(x, 0.075, z - 0.03), Vector3(x, 0.075, z + 0.03), 0.075, INK)
				_rod(Vector3(x, 0.075, z - 0.034), Vector3(x, 0.075, z + 0.034), 0.037, STEEL)
	_block(0, 0.76, 0, 1.13, 0.08, 0.71, CLOTH if hotel else frame)
	if hotel:
		for s: int in [-1, 1]:
			var x: float = s * 0.54
			_tube([Vector3(x, 0.78, -0.29), Vector3(x, 0.91, -0.29),
				Vector3(x, 0.94, -0.25), Vector3(x, 0.94, 0.25),
				Vector3(x, 0.91, 0.29), Vector3(x, 0.78, 0.29)], 0.017, GOLD)
		_block(0, 0.48, 0, 1.01, 0.043, 0.63, TEAL)
		for i: int in range(4):
			for s: int in [-1, 1]:
				_block(s * 0.21, 0.525 + i * 0.055, 0, 0.405, 0.054, 0.56,
					Color("e1ddc9") if i % 2 else CLOTH, 0.02)
		for s: int in [-1, 1]:
			_block(0, 0.742, s * 0.355, 1.13, 0.116, 0.006, CLOTH)
			_block(0, 0.705, s * 0.359, 1.13, 0.013, 0.003, TEAL)
	elif pier:
		for i: int in range(7):
			_block(0, 0.798, (i - 3) * 0.1, 1.12, 0.006, 0.097, WOOD.lightened(i % 3 * 0.06))
		for s: int in [-1, 1]:
			for i: int in range(3):
				_block(0, 0.545 + i * 0.07, s * 0.305, 1.03, 0.064, 0.045, WOOD)
			_block(s * 0.512, 0.61, 0, 0.042, 0.202, 0.65, WOOD.lightened(0.14))
			_block(s * 0.535, 0.655, 0, 0.006, 0.047, 0.19, INK)
			for end: int in [-1, 1]:
				_block(s * 0.41, 0.65, end * 0.327, 0.049, 0.29, 0.014, STEEL)
			# 魚の焼き印。尾びれまで楕円断面を絞ってつなぐ。
			var fish: Vector3 = Vector3(0, 0.615, s * 0.33)
			SweptMesh.sweep(_tool, [fish - Vector3.RIGHT * 0.16, fish - Vector3.RIGHT * 0.07,
				fish + Vector3.RIGHT * 0.045, fish + Vector3.RIGHT * 0.12,
				fish + Vector3.RIGHT * 0.18], [Vector2.ZERO, Vector2(0.061, 0.01),
				Vector2(0.048, 0.01), Vector2(0.012, 0.01), Vector2(0.057, 0.01)],
				func(_p: Vector3) -> Color: return CLOTH, Vector3.UP)
	else:
		for s: int in [-1, 1]:
			_rod(Vector3(s * 0.535, 0.77, -0.31), Vector3(s * 0.535, 1.97, -0.31), 0.023, INK)
			_block(0, 0.61, s * 0.31, 0.96, 0.22, 0.031, RED)
			_block(0, 0.525, s * 0.328, 0.96, 0.02, 0.009, GOLD)
		for i: int in range(9):
			var x: float = (i - 4) * 0.125
			var stripe: Color = RED if i % 2 == 0 else CLOTH
			_block(x, 1.97, 0, 0.125, 0.046, 0.71, stripe)
			for s: int in [-1, 1]:
				_block(x, 1.91, s * 0.343, 0.125, 0.13, 0.024, stripe)
				_rod(Vector3(x, 1.85, s * 0.331), Vector3(x, 1.85, s * 0.355), 0.062, stripe)


## 依頼の服。胴・袖と台を従来の面に合わせ、入口で持ち上がる分も支柱を床まで延ばす。
func _uniform(hotel: bool, pier: bool, lift: float) -> void:
	var size: Vector3 = MansionBuilder.preset_for_kind(MansionLayout.OBJECT_SUIT_RACK)["size"]
	var body: Vector3 = size * MansionBuilder.SUIT_JACKET_SIZE_RATIO
	var y: float = size.y * MansionBuilder.SUIT_JACKET_CENTER_RATIO.y
	var z: float = body.z * 0.5
	var color: Color = INK if hotel else (ORANGE if pier else Color("e6b934"))
	var frame: Color = GOLD if hotel else (WOOD if pier else INK)
	_block(0, 0.02 - lift, 0, size.x, MansionBuilder.SUIT_RACK_BASE_HEIGHT_M,
		size.z * MansionBuilder.SUIT_RACK_BASE_DEPTH_RATIO, frame)
	_rod(Vector3(0, -lift, 0), Vector3(0, 1.49, 0), 0.032, frame)
	_block(0, y, 0, body.x, body.y, body.z, color, 0.05)
	_tube([Vector3(-0.34, 1.36, 0), Vector3(-0.16, 1.43, 0), Vector3(0, 1.47, 0),
		Vector3(0.16, 1.43, 0), Vector3(0.34, 1.36, 0)], 0.022, frame)
	for s: int in [-1, 1]:
		_block(s * (body.x + MansionBuilder.SUIT_SLEEVE_WIDTH_M) * 0.5,
			y + body.y * MansionBuilder.SUIT_SLEEVE_LIFT_RATIO, 0,
			MansionBuilder.SUIT_SLEEVE_WIDTH_M, body.y * MansionBuilder.SUIT_SLEEVE_LENGTH_RATIO,
			body.z * MansionBuilder.SUIT_SLEEVE_DEPTH_RATIO, color, 0.033)
		_tube([Vector3(s * 0.11, 1.42, 0), Vector3(s * 0.105, 1.38, z),
			Vector3(0, 1.205, z)], 0.022, CLOTH if hotel else INK)
		_block(s * 0.316, 0.76, 0, 0.113, 0.046, 0.177, GOLD if hotel else CLOTH)
		if not hotel:
			_block(s * 0.152, 1.18, z, 0.066, 0.345, 0.009, CLOTH)
	_block(0, y, z, 0.019, body.y * 0.89, 0.006, GOLD if hotel else INK)
	if hotel:
		for i: int in range(4):
			_rod(Vector3(0.032, 0.81 + i * 0.108, z),
				Vector3(0.032, 0.81 + i * 0.108, z + 0.01), 0.013, GOLD)
		# 壁掛けの分だけ上がるのは服だけで、旅行かばんとロープは床の台に載せる。
		_block(0, 0.306 - lift, 0, 0.72, 0.42, 0.258, Color("833e24"), 0.042)
		for s: int in [-1, 1]:
			_block(s * 0.224, 0.306 - lift, 0, 0.044, 0.427, 0.262, GOLD)
			_rod(Vector3(s * 0.28, 0.075 - lift, -0.04),
				Vector3(s * 0.28, 0.075 - lift, 0.04), 0.035, INK)
		_tube([Vector3(-0.098, 0.51 - lift, 0), Vector3(-0.084, 0.585 - lift, 0),
			Vector3(0.084, 0.585 - lift, 0), Vector3(0.098, 0.51 - lift, 0)], 0.018, INK)
	else:
		for h: float in [0.82, 0.96]:
			_block(0, h, 0, 0.544, 0.05, body.z + 0.008, INK if pier else CLOTH)
			_block(0, h, z + 0.006, 0.076, 0.064, 0.01, STEEL)
		if pier:
			for i: int in range(5):
				_ring(Vector3(0, 0.063 - lift + i * 0.043, 0), 0.108, 0.023, CLOTH)
		else:
			for i: int in range(7):
				_block((i - 3) * 0.105, 0.375, 0, 0.105, 0.16, 0.055, RED if i % 2 else CLOTH)


## 折り畳みの背と座布、交差する脚と肘掛け。
func _folding_seat(hotel: bool, pier: bool) -> void:
	var frame: Color = GOLD if hotel else (STEEL if pier else INK)
	var fabric: Color = TEAL if hotel else (Color("34534b") if pier else RED)
	_block(0, 0.446, 0.04, 0.606, 0.08, 0.49, fabric, 0.022)
	_block(0, 0.38, 0.287, 0.47, 0.212, 0.021, fabric)
	_block(0, 0.306, 0.299, 0.47, 0.019, 0.006, CLOTH)
	_block(0, 0.772, -0.244, 0.48, 0.4, 0.102, fabric, 0.025)
	for s: int in [-1, 1]:
		var x: float = s * 0.29
		for end: int in [-1, 1]:
			_rod(Vector3(x, 0, end * 0.27), Vector3(x, 0.67, -end * 0.19), 0.024, frame)
		_rod(Vector3(x, 0.46, -0.177), Vector3(s * 0.24, 1, -0.27), 0.026, frame)
		_block(x, 0.657, 0, 0.068, 0.033, 0.426, frame)
		_block(s * 0.307, 0.392, 0.03, 0.031, 0.137, 0.35, frame)
		_block(s * 0.20, 0.77, -0.19, 0.025, 0.38, 0.007, CLOTH)


## 細長い天板の下を開け、荷物台の革帯、干し網の桟、工事柵の反射板を作る。
func _stand(hotel: bool, pier: bool) -> void:
	var frame: Color = GOLD if hotel else (WOOD if pier else INK)
	_block(0, 0.825, 0, 1.232, 0.17, 0.39, frame)
	for s: int in [-1, 1]:
		for end: int in [-1, 1]:
			_rod(Vector3(s * 0.56, 0, end * 0.269), Vector3(s * 0.56, 0.81, -end * 0.185),
				0.029, frame)
	for i: int in range(11):
		var color: Color = TEAL if hotel else (WOOD if pier else RED)
		if i % 2:
			color = INK if hotel else (WOOD.lightened(0.14) if pier else CLOTH)
		_block((i - 5) * 0.14, 0.93, 0, 0.136, 0.04, 0.59, color)
		if not hotel and not pier:
			_block((i - 5) * 0.111, 0.825, 0, 0.111, 0.152, 0.398, color)


## 角の丸い板。各面の縁に一列ずつ頂点を足し、芯の箱から丸みのぶんだけ法線方向に膨らませる。
func _block(x: float, y: float, z: float, w: float, h: float, d: float,
		color: Color, radius: float = 0.008) -> void:
	var half := Vector3(w, h, d) * 0.5
	var bevel: float = minf(radius, half[half.min_axis_index()] * 0.95)
	var core: Vector3 = half - Vector3.ONE * bevel
	var start: int = _tool.get_meta(SweptMesh.VERTEX_COUNT_META)
	for axis: int in range(3):
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for s: int in [-1, 1]:
			var p := Vector3.ZERO
			p[axis] = s * half[axis]
			for a: float in [-half[u], -core[u], core[u], half[u]]:
				p[u] = a
				for b: float in [-half[v], -core[v], core[v], half[v]]:
					p[v] = s * b
					var nearest: Vector3 = p.clamp(-core, core)
					_tool.set_color(color)
					_tool.add_vertex(Vector3(x, y, z) + nearest + (p - nearest).normalized() * bevel)
			for row: int in range(3):
				for col: int in range(3):
					var i: int = start + row * 4 + col
					for index: int in [i, i + 1, i + 5, i, i + 5, i + 4]:
						_tool.add_index(index)
			start += 16
	_tool.set_meta(SweptMesh.VERTEX_COUNT_META, start)


## 支柱や取っ手は端をふさいだ円形断面を道に沿わせる。
func _tube(points: Array[Vector3], radius: float, color: Color) -> void:
	var radii: Array[Vector2] = []
	radii.resize(points.size())
	radii.fill(Vector2.ONE * radius)
	points.push_front(points[0] + (points[0] - points[1]).normalized() * 0.001)
	points.append(points[-1] + (points[-1] - points[-2]).normalized() * 0.001)
	radii.push_front(Vector2.ZERO)
	radii.append(Vector2.ZERO)
	SweptMesh.sweep(_tool, points, radii, func(_p: Vector3) -> Color: return color)


## 丸棒の両端は部材の取り付け位置。
func _rod(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	_tube([a, b], radius, color)


## 柱に巻いたロープの一巻き。
func _ring(center: Vector3, radius: float, thickness: float, color: Color) -> void:
	var points: Array[Vector3] = []
	for i: int in range(25):
		var angle: float = TAU * i / 24.0
		points.append(center + Vector3(cos(angle), 0, sin(angle)) * radius)
	_tube(points, thickness, color)
