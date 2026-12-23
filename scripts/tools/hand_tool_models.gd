extends RefCounted
## 一人称で持つ道具。部品の寸法は mm、照準と毛を結ぶ接触点は屋敷と同じ m で指定する。

## 袖の生地の色の写真 (Poly Haven の CC0。出典は assets/CREDITS.md)
const SLEEVE_ALBEDO: Texture2D = preload(
	"res://assets/textures/poly_wool_herringbone/poly_wool_herringbone_diff_1k.jpg"
)
const HairLook := preload("res://scripts/hair_look.gd")
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")

## 照準と下端の知らせの間に、指から道具の先までが収まる構え
const HELD_OFFSET: Vector3 = Vector3(0.25, -0.145, -0.48)
const HELD_ROTATION_DEG: Vector3 = Vector3(9, 36, -14)
## 紙の外周を転がした距離から回転角を求める半径
const ROLLER_RADIUS_M: float = 0.045
## 手首から袖の最後の断面までの長さ。肘まで伸ばすときの基準にする。
const SLEEVE_LENGTH_M: float = 0.47
## 反射が強い窓際でも表情が残る、濃い灰色のゴムとつや消し金属
const RUBBER := Color("20252b")
const STEEL := Color("878e96")
const BRASS := Color("ad7038")


## 手・大型の道具には手元の模型を出さない。押さえる道具と握る道具で手の形を変える。
static func build(tool_id: StringName) -> Node3D:
	var model: Node3D = Node3D.new()
	model.name = "HeldTool_%s" % String(tool_id)
	match tool_id:
		ToolCatalogScript.TOOL_TWEEZERS:
			_build_tweezers(model)
		ToolCatalogScript.TOOL_PACKING_TAPE:
			_build_packing_tape(model)
		ToolCatalogScript.TOOL_RUBBER_GLOVE:
			_build_rubber_glove(model)
		ToolCatalogScript.TOOL_LINT_ROLLER:
			_build_lint_roller(model)
		ToolCatalogScript.TOOL_VACUUM:
			_build_vacuum(model)
		ToolCatalogScript.TOOL_GLOW_LIGHT:
			_build_glow_light(model)
		ToolCatalogScript.TOOL_NET:
			_build_net(model)
		ToolCatalogScript.TOOL_BRUSH:
			_build_brush(model)
		_:
			model.free()
			return null
	_build_hand(model, tool_id)
	model.position = HELD_OFFSET
	model.rotation_degrees = HELD_ROTATION_DEG
	if tool_id == ToolCatalogScript.TOOL_LINT_ROLLER:
		# 紙の幅と外側の金具が重ならない角度。
		model.rotation_degrees = Vector3(26, 6, -12)
		model.position.x -= 0.06
	return model


## 桟橋の網。柄の先の輪から奥に向けて網目をたわませる
static func _build_net(model: Node3D) -> void:
	var rim := _material(BRASS, 0.4)
	var cord := _material(Color("aad3ca"), 0.9)
	_tube(model, "Handle", rim, [Vector4(0, 0, 79, 14), Vector4(0, 0, -133, 12)])
	var hoop: Array[Vector4] = []
	for i: int in range(41):
		var angle: float = TAU * i / 40.0
		hoop.append(Vector4(100 * cos(angle), 0, -242 + 112 * sin(angle), 5))
	_tube(model, "Hoop", rim, hoop)
	for i: int in range(-5, 6):
		var t: float = i / 6.0
		var r: float = sqrt(1.0 - t * t)
		for crosswise: bool in [true, false]:
			var thread: Array[Vector4] = []
			for j: int in range(-6, 7):
				var s: float = j * r / 6.0
				thread.append(Vector4(100 * (s if crosswise else t), -65 * (r * r - s * s),
					-242 + 112 * (t if crosswise else s), 1.7))
			_tube(model, "Cord%d" % model.get_child_count(), cord, thread)


## 指の付け根から手首へ絞った作業用手袋。太い柄は四指で包み、ピンセットは人差し指と親指だけで挟む。
static func _build_hand(model: Node3D, tool_id: StringName) -> void:
	var hand := Node3D.new()
	hand.name = "Hand"
	model.add_child(hand)
	var scrub: bool = tool_id == ToolCatalogScript.TOOL_RUBBER_GLOVE
	var flat: bool = scrub or tool_id == ToolCatalogScript.TOOL_PACKING_TAPE
	var pinch: bool = tool_id == ToolCatalogScript.TOOL_TWEEZERS
	var glove := _material(Color("ac5213") if scrub else Color("215053"), 0.52)
	var edge := _material(Color("793910") if scrub else Color("122d31"), 0.74)
	var trim := _material(Color("d39139"), 0.48)
	if flat:
		_profile(hand, "Palm", glove, [
			Vector4(-64, 34, 10, 3), Vector4(-46, 49, 23, 3), Vector4(-4, 51, 27, 2),
			Vector4(36, 42, 25, 0), Vector4(67, 34, 23, 0), Vector4(97, 34, 24, 0)
		], 0.74)
		for i: int in range(4):
			var end: float = -125.0 + absf(i - 1.0) * 10.0
			var finger := _profile(hand, "Finger%d" % i, glove, [
				Vector4(end, 3, 3, -12), Vector4(end + 5, 10, 10, -10),
				Vector4(end + 23, 11, 12, -3), Vector4(-75, 11, 13, 4),
				Vector4(-54, 12, 15, 6), Vector4(-38, 13, 14, 5)
			])
			finger.position.x = (i - 1.5) * 0.023
			finger.rotation.y = (1.5 - i) * 0.055
		_tube(hand, "Thumb", glove, [
			Vector4(-29, 0, 31, 17), Vector4(-49, -4, 3, 17), Vector4(-59, -8, -34, 14),
			Vector4(-58, -13, -58, 12), Vector4(-55, -14, -66, 4)
		])
	else:
		if tool_id == ToolCatalogScript.TOOL_VACUUM:
			hand.position.y = 0.042
		_profile(hand, "Palm", glove, [
			Vector4(-47, 12, 8, 23), Vector4(-30, 30, 16, 24), Vector4(12, 38, 20, 26),
			Vector4(47, 39, 23, 24), Vector4(68, 34, 24, 18), Vector4(94, 33, 24, 12)
		], 0.8).position.x = 0.019
		for i: int in range(4):
			var z: float = -32.0 + i * 22.0
			var curl: float = 0.65 if pinch else 1.0
			_tube(hand, "Finger%d" % i, glove, [
				Vector4(21, 30, z + 9, 15), Vector4(35 * curl, 16, z, 13),
				Vector4(31 * curl, -10, z - 3, 12), Vector4(15 * curl, -24 * curl, z, 11),
				Vector4(-6, -26 * curl, z + 3, 9), Vector4(-12, -23 * curl, z + 4, 3)
			])
		_tube(hand, "Thumb", glove, [
			Vector4(12, 18, 53, 20), Vector4(-13, 14, 33, 17), Vector4(-24, 7, 8, 15),
			Vector4(-23, 5, -23, 13), Vector4(-17, 6, -43, 11), Vector4(-14, 5, -49, 4)
		])
	var wrist := Node3D.new()
	wrist.name = "Wrist"
	hand.add_child(wrist)
	wrist.position = Vector3(0, 0, 0.079) if flat else Vector3(0.019, 0.014, 0.079)
	_profile(wrist, "Cuff", edge, [
		Vector4(-15, 35, 26, 0), Vector4(-11, 40, 30, 0), Vector4(16, 42, 32, 0),
		Vector4(21, 40, 30, 0)
	])
	for z: int in [-7, 5]:
		_bar(wrist, "Hem", trim, Vector3(0, 0, z), 43, 2).scale.z = 0.78
	var cloth := _fabric(Color("657ca6"), 0.31)
	_profile(wrist, "Sleeve", cloth, [
		Vector4(8, 30, 24, 0), Vector4(26, 39, 33, 0), Vector4(33, 43, 35, 0),
		Vector4(39, 39, 34, 0), Vector4(55, 48, 39, 2), Vector4(80, 46, 41, -2),
		Vector4(112, 52, 45, 0), Vector4(142, 49, 42, 2), Vector4(SLEEVE_LENGTH_M * 1000, 61, 52, 0)
	], 0.85)


## 先端へ絞ったばね鋼。根元を支点に、閉じた時は両側の先が接する。
static func _build_tweezers(model: Node3D) -> void:
	var metal := _material(STEEL, 0.25, 0.72)
	var grip := _material(Color("74351d"), 0.58)
	for side: int in [-1, 1]:
		var pivot := Node3D.new()
		pivot.name = "ArmLeft" if side < 0 else "ArmRight"
		pivot.position = Vector3(side * 0.003, 0.0, 0.055)
		pivot.rotation.y = -side * 0.12
		model.add_child(pivot)
		_profile(pivot, "Shank", metal, [
			Vector4(-215, 3, 2, -5), Vector4(-195, 3, 4, -1), Vector4(-145, 3, 10, 2),
			Vector4(-118, 3, 11, 2), Vector4(-12, 3, 10, 0), Vector4(0, 3, 5, 0)
		], 0.35)
		_profile(pivot, "Grip", grip, [
			Vector4(-132, 3, 10, 2), Vector4(-126, 5, 12, 2), Vector4(-38, 5, 12, 1),
			Vector4(-31, 3, 10, 1)
		], 0.55).position.x = side * 0.003
		for i: int in range(6):
			_bar(pivot, "Knurl", metal, Vector3(side * 3, 2, -121 + i * 5), 5.5, 2).scale.z = 2.3
	_add_contact(model, Vector3(0, -0.007, -0.16))


## 手に巻いたテープ。紙の小口・芯・粘着面を別の材質にする。
static func _build_packing_tape(model: Node3D) -> void:
	var tape := _material(Color("844015"), 0.5)
	var paper := _material(Color("b28550"), 0.72)
	var spool := Node3D.new()
	model.add_child(spool)
	spool.position = Vector3(-0.09, 0.007, 0.031)
	spool.rotation = Vector3(2.07, -0.28, 0)
	_profile(spool, "TapeRoll", tape, [
		Vector4(-22, 28, 28, 0), Vector4(-22, 46, 46, 0), Vector4(-20, 48, 48, 0),
		Vector4(20, 48, 48, 0), Vector4(22, 46, 46, 0), Vector4(22, 28, 28, 0),
		Vector4(-22, 28, 28, 0)
	], 1.0, false)
	_profile(spool, "Core", paper, [
		Vector4(-23, 25, 25, 0), Vector4(-23, 29, 29, 0), Vector4(23, 29, 29, 0),
		Vector4(23, 25, 25, 0), Vector4(-23, 25, 25, 0)
	], 1.0, false)
	for z: int in [-28, 10]:
		_bar(model, "Wrap", tape, Vector3(0, 0, z), 54, 42).scale.z = 0.59
	_bar(model, "Overlap", paper, Vector3(0, 0, -9), 55, 2).scale.z = 0.59
	_pad(model, "Adhesive", paper, Vector3(0, -32, -8), Vector3(88, 8, 86))
	_add_contact(model, Vector3(0, -0.036, -0.008))


## スポンジの厚みと研磨面が上からも見えるよう、手袋の指先より前に出す。
static func _build_rubber_glove(model: Node3D) -> void:
	var foam := _material(Color("d99c2b"), 0.97)
	var scrub := _fabric(Color("29ae89"), 0.58)
	_pad(model, "Sponge", foam, Vector3(0, -34, -55), Vector3(143, 40, 174))
	_pad(model, "ScouringPad", scrub, Vector3(0, -56, -55), Vector3(144, 11, 175))
	_add_contact(model, Vector3(0, -0.062, -0.144))


## 片側から曲げた金具で支える紙の筒。切れ目と小口も筒と一緒に回る。
static func _build_lint_roller(model: Node3D) -> void:
	var metal := _material(STEEL, 0.26, 0.65)
	var grip := _material(RUBBER, 0.63)
	_bar(model, "Handle", grip, Vector3(0, 0, -12), 18, 174)
	_bar(model, "Collar", metal, Vector3(0, 0, -99), 19, 14)
	_tube(model, "Frame", metal, [
		Vector4(0, 0, -104, 5), Vector4(0, 0, -121, 5), Vector4(10, 0, -128, 5),
		Vector4(90, 0, -128, 5), Vector4(100, 0, -138, 5), Vector4(100, 0, -193, 5),
		Vector4(91, 0, -201, 5), Vector4(75, 0, -201, 5)
	])
	var roll := Node3D.new()
	roll.name = "Roll"
	roll.position.z = -0.201
	model.add_child(roll)
	_add_contact(model, roll.position + Vector3.DOWN * ROLLER_RADIUS_M)
	# 窓際でも白い毛が紙の反射に紛れない生成りの紙。
	var paper := _material(Color("948975"), 0.92)
	_bar(roll, "Paper", paper, Vector3.ZERO, ROLLER_RADIUS_M * 1000, 170).rotation.y = PI / 2
	for side: int in [-1, 1]:
		_bar(roll, "Edge", _material(Color("887355"), 0.84),
			Vector3(side * 85, 0, 0), 42, 2).rotation.y = PI / 2
		_bar(roll, "Bearing", grip, Vector3(side * 87, 0, 0), 20, 5).rotation.y = PI / 2
		_bar(roll, "Hub", metal, Vector3(side * 90, 0, 0), 9, 4).rotation.y = PI / 2
	_pad(roll, "Seam", _material(Color("967a53"), 0.88),
		Vector3(0, 45, 0), Vector3(168, 1, 3))


## 吸い口を包むゴム、空気の通る溝、首振りの軸、伸縮管。
static func _build_vacuum(model: Node3D) -> void:
	var body := _material(Color("86241e"), 0.31, 0.25)
	var rubber := _material(RUBBER, 0.76)
	var metal := _material(STEEL, 0.23, 0.8)
	_pad(model, "Intake", rubber, Vector3(0, -55, -211), Vector3(247, 24, 95))
	_pad(model, "Nozzle", body, Vector3(0, -37, -210), Vector3(244, 31, 90))
	_pad(model, "Lip", metal, Vector3(0, -26, -244), Vector3(217, 5, 6))
	for side: int in [-1, 1]:
		for i: int in range(5):
			_pad(model, "Vent", rubber, Vector3(side * (48 + i * 12), -21, -207),
				Vector3(6, 3, 36))
		_bar(model, "Axle", metal, Vector3(side * 32, -19, -184), 17, 6).rotation.y = PI / 2
	_bar(model, "Swivel", rubber, Vector3(0, -19, -184), 32, 62).rotation.y = PI / 2
	_tube(model, "Wand", metal, [
		Vector4(0, -18, -184, 19), Vector4(0, 1, -158, 19),
		Vector4(0, 42, -68, 17), Vector4(0, 42, 80, 17)
	])
	_bar(model, "Grip", rubber, Vector3(0, 42, -5), 19, 132)
	_bar(model, "Catch", body, Vector3(0, 42, -69), 21, 16)
	_add_contact(model, Vector3(0, -0.067, -0.258))


## 広がった反射鏡の縁と放熱フィン。光は道具の操作側にある光源を使う。
static func _build_glow_light(model: Node3D) -> void:
	var body := _material(Color("252c35"), 0.35, 0.54)
	var trim := _material(BRASS, 0.32, 0.6)
	_profile(model, "Torch", body, [
		Vector4(-173, 40, 40, 0), Vector4(-168, 42, 42, 0), Vector4(-127, 39, 39, 0),
		Vector4(-95, 21, 21, 0), Vector4(-87, 19, 19, 0), Vector4(74, 19, 19, 0)
	])
	for i: int in range(4):
		_bar(model, "Fin", body, Vector3(0, 0, -129 + i * 8), 41 - 4 * i, 4)
	_bar(model, "Bezel", trim, Vector3(0, 0, -167), 43, 7)
	_bar(model, "Switch", trim, Vector3(0, 20, -71), 9, 7).rotation.x = 0
	var glass := _material(Color("8ebac7"), 0.16, 0.35)
	_bar(model, "Lens", glass, Vector3(0, 0, -174), 37, 4)


## 木の背を先に向けて広げ、縁の内側から植毛の列が見えるように傾ける。
static func _build_brush(model: Node3D) -> void:
	var wood := _material(Color("76401e"), 0.46)
	var pad := _material(Color("371c11"), 0.75)
	var bristle := _material(Color("ac8651"), 0.88)
	_profile(model, "Back", wood, [
		Vector4(-243, 9, 4, 0), Vector4(-236, 35, 9, 0), Vector4(-215, 48, 12, 0),
		Vector4(-166, 51, 13, 0), Vector4(-130, 46, 12, 0), Vector4(-109, 26, 11, 0),
		Vector4(-91, 15, 11, 0), Vector4(-58, 15, 12, 0), Vector4(69, 19, 13, 0)
	], 0.67)
	_bar(model, "Ferrule", _material(BRASS, 0.32, 0.62),
		Vector3(0, 0, -77), 16, 12).scale.z = 0.78
	_pad(model, "Rubber", pad, Vector3(0, -10, -175), Vector3(85, 10, 110))
	for row: int in range(8):
		for col: int in range(-3, 4):
			if absi(col) == 3 and row in [0, 7]:
				continue
			var tuft := _bar(model, "Bristles", bristle,
				Vector3(col * 12, -28, -220 + row * 13), 4, 30)
			tuft.rotation = Vector3(0, 0, col * 0.056)


## 木や樹脂の面取り。長手方向の両端を絞り、角は丸い四角の断面にする。
static func _pad(
	parent: Node3D, label: String, mat: Material, center: Vector3, size: Vector3
) -> void:
	var half := size * 0.5
	var r: float = minf(6.0, half[half.min_axis_index()] * 0.56)
	_profile(parent, label, mat, [
		Vector4(-half.z, half.x - r, half.y - r, 0),
		Vector4(-half.z + r, half.x, half.y, 0),
		Vector4(half.z - r, half.x, half.y, 0),
		Vector4(half.z, half.x - r, half.y - r, 0)
	], 0.28).position = center * 0.001


## 長手が Z 軸の丸棒。
static func _bar(
	parent: Node3D, label: String, mat: Material, center: Vector3, radius: float, length: float
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.001
	mesh.bottom_radius = mesh.top_radius
	mesh.height = length * 0.001
	mesh.radial_segments = 32
	var part := _part(parent, label, mesh, mat)
	part.position = center * 0.001
	part.rotation.x = PI / 2
	return part


## 断面の列 (Z、横半径、縦半径、中心の高さ)。丸みは 1 で楕円、小さいほど角が立つ。
static func _profile(
	parent: Node3D, label: String, mat: Material, sections: Array[Vector4],
	roundness: float = 1.0, caps: bool = true
) -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	for section: Vector4 in sections:
		var ring := PackedVector3Array()
		for i: int in range(32):
			var a: float = TAU * i / 32.0
			var x: float = signf(cos(a)) * pow(absf(cos(a)), roundness)
			var y: float = signf(sin(a)) * pow(absf(sin(a)), roundness)
			ring.append(Vector3(x * section.y, y * section.z + section.w, section.x))
		rings.append(ring)
	return _part(parent, label, _skin(rings, caps), mat)


## 中心と半径を通る管。曲がった指や金具でも、隣の断面の向きに合わせてねじれを抑える。
static func _tube(parent: Node3D, label: String, mat: Material, path: Array[Vector4]) -> void:
	_part(parent, label, _tube_mesh(path, 16), mat)


## 中心線に沿って太さを変える部品の形。画面で数画素の細い毛は断面の頂点を減らせる。
static func _tube_mesh(path: Array[Vector4], sides: int) -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	var axis := Vector3.BACK
	for i: int in range(path.size()):
		var p: Vector4 = path[i]
		var delta: Vector4 = path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var direction := Vector3(delta.x, delta.y, delta.z).normalized()
		axis = axis.slide(direction).normalized()
		if axis.is_zero_approx():
			axis = Vector3.UP.slide(direction).normalized()
		var ring := PackedVector3Array()
		for j: int in range(sides):
			ring.append(Vector3(p.x, p.y, p.z) + p.w * axis.rotated(direction, TAU * j / sides))
		rings.append(ring)
	return _skin(rings, true)


## 隣り合う断面をつないだ曲面。小口の縁だけ法線を分ける。
static func _skin(rings: Array[PackedVector3Array], caps: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = rings[0].size()
	for i: int in range(rings.size()):
		for point: Vector3 in rings[i]:
			surface.add_vertex(point * 0.001)
		if i == 0:
			continue
		for j: int in range(count):
			var a: int = (i - 1) * count + j
			var b: int = (i - 1) * count + (j + 1) % count
			for index: int in [a, a + count, b, b, a + count, b + count]:
				surface.add_index(index)
	if caps:
		surface.set_smooth_group(-1)
		for end: int in [0, rings.size() - 1]:
			var start: int = rings.size() * count if end == 0 else (rings.size() + 1) * count
			for point: Vector3 in rings[end]:
				surface.add_vertex(point * 0.001)
			for j: int in range(1, count - 1):
				surface.add_index(start)
				surface.add_index(start + j if end == 0 else start + j + 1)
				surface.add_index(start + j + 1 if end == 0 else start + j)
	surface.generate_normals()
	return surface.commit()


## 道具ごとの部品。手元の影が離れた床に落ちるのを避ける。
static func _part(
	parent: Node3D, label: String, mesh: Mesh, mat: Material
) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


## 手元で動く布や研磨面の繊維。屋敷にある布目を部品の座標で投影する。
static func _fabric(color: Color, repeat_m: float) -> StandardMaterial3D:
	var material := _material(color, 0.94)
	material.albedo_texture = SLEEVE_ALBEDO
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE / repeat_m
	return material


## 同じ室内光での色、表面の粗さ、金属の反射。
static func _material(color: Color, roughness: float, metallic: float = 0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


## 床で見えていた毛束の絵を、道具の面や毛の垂れ方に合わせて曲げた帯に貼る。
static func build_caught_hair(
	tool_id: StringName, rng: RandomNumberGenerator, color: Color, size: Vector2
) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(color)
	var curl: float = rng.randf_range(-0.006, 0.006)
	var tilt: float = rng.randf_range(-0.85, 0.85)
	# 紙の丸みに沿うよう、毛の長さを約5 mmずつに分ける。
	for i: int in range(11):
		var t: float = i / 10.0
		var wave: float = sin(t * PI)
		var along: float = (t - 0.5) * HairLook.HAIR_LENGTH_M * size.y
		for side: int in [0, 1]:
			var across: float = (2 * side - 1) * HairLook.CARD_HALF_WIDTH_M * size.x
			var bend: float = curl * wave
			var point := Vector3(across + bend, -0.001 * wave, along)
			match tool_id:
				ToolCatalogScript.TOOL_LINT_ROLLER:
					var flat := Vector2(across + bend, along).rotated(tilt)
					var r: float = ROLLER_RADIUS_M + 0.0008 + 0.0005 * wave
					point = Vector3(flat.x, r * cos(flat.y / r), r * sin(flat.y / r))
				ToolCatalogScript.TOOL_TWEEZERS:
					point = Vector3(across + bend + tilt * 0.028 * t,
						-t * HairLook.HAIR_LENGTH_M * size.y, -0.012 * wave + curl * t)
				ToolCatalogScript.TOOL_RUBBER_GLOVE:
					point = Vector3(across + bend, -0.001 - 0.002 * wave, along)
				ToolCatalogScript.TOOL_BRUSH:
					point = Vector3(-0.01 * wave, across - 0.014 * wave + tilt * along, along)
				ToolCatalogScript.TOOL_VACUUM:
					# 吸い上げる途中で帯が真横を向かないよう、回転と逆に傾けておく。
					point = Vector3(bend, wave * 0.006, along) + Vector3(across, 0, 0).rotated(
						Vector3.BACK, -0.7
					)
			surface.set_uv(Vector2(side, 1.0 - t))
			surface.add_vertex(point)
		if i > 0:
			var a: int = (i - 1) * 2
			for index: int in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
				surface.add_index(index)
	surface.generate_normals()
	return surface.commit()


## 表面に当てる点。粘着ローラーは筒が回転しても接触点は真下にある。
static func _add_contact(model: Node3D, point: Vector3) -> void:
	var contact: Marker3D = Marker3D.new()
	contact.name = "Contact"
	contact.position = point
	model.add_child(contact)
