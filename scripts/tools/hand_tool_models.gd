extends RefCounted
## 手に持つ道具 (ピンセット・ガムテープ・ゴム手袋とスポンジ・粘着ローラー・掃除機・毛を光らせるライト・ブラシ) の
## 手元の姿を、箱・円柱・輪の組み合わせで組み立てる。カメラの子にして画面の右下に置き、今その道具を持っていると分かるようにする。
## 実在の商品の意匠に似せない、色の付いた単純な形にする (DIRECTION.md「決めたこと」: 実在の商品名・メーカー名・意匠を使わない)。

## 手に持つ部分は掌の幅約 0.1 m を基準にし、指やピンセットの間には画面で隙間が見える幅を残す。
## テープは肌より濃い茶と暗い芯、スポンジは黄色い面と緑の研磨面、掃除機は金属管と黒い蛇腹の組み合わせで見分ける。

## 道具の id (ToolCatalog と同じ)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")

## 手元の姿の、カメラから見た置き場 (m)。画面の右下 (視野角 75 度・横長の画面で、中央の照準から離れた所) に収まる位置
const HELD_OFFSET: Vector3 = Vector3(0.26, -0.24, -0.55)
## 手元の姿の向き (度)。先を画面の中央の側へ少し向け、持っている手の先から照準へ伸びて見える角度
const HELD_ROTATION_DEG: Vector3 = Vector3(-10.0, 20.0, 8.0)
## 粘着ローラーの転がる筒の半径 (m)。筒を回す角度 = 転がした距離 / この半径
const ROLLER_RADIUS_M: float = 0.045
## 金属の色 (ピンセット・柄の金具)
const METAL_COLOR: Color = Color(0.72, 0.74, 0.78)
## 柄の色 (濃い灰色)
const HANDLE_COLOR: Color = Color(0.2, 0.21, 0.23)
## 粘着ローラーの紙の色 (白に近い色。毛の白と並んでも筒の形と縞で見分けられる)
const ROLLER_PAPER_COLOR: Color = Color(0.93, 0.92, 0.86)
## 粘着ローラーの紙の切れ目の縞の色 (筒が回っていると分かる印)
const ROLLER_STRIPE_COLOR: Color = Color(0.55, 0.6, 0.66)
## ブラシの木の柄の色
const BRUSH_HANDLE_COLOR: Color = Color(0.72, 0.56, 0.36)
## ゴム手袋の色 (橙)
const GLOVE_COLOR: Color = Color(0.95, 0.55, 0.2)
## スポンジの色 (黄色)
const SPONGE_COLOR: Color = Color(0.96, 0.86, 0.3)
## 掃除機の色 (赤。部屋の茶色と見分けやすい色)
const VACUUM_COLOR: Color = Color(0.78, 0.2, 0.2)
## ライトの光る面の色 (ToolController の光の色に近い薄い青白)
const LENS_COLOR: Color = Color(0.75, 0.9, 1.0)
## ブラシの毛先の色 (薄い茶色)
const BRISTLE_COLOR: Color = Color(0.82, 0.72, 0.56)


## 道具 tool_id の手元の姿を組み立てて返す。手元の姿の無い道具 (手・大型の道具・表に無い道具) は null。
## 粘着ローラーは、転がる筒を "Roll" という名前の子にする (ToolController が転がした距離で回す)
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
		ToolCatalogScript.TOOL_BRUSH:
			_build_brush(model)
		_:
			model.free()
			return null
	model.position = HELD_OFFSET
	model.rotation_degrees = HELD_ROTATION_DEG
	return model


## ピンセットの 2 本の腕。根元を合わせ、先の開きは HeldToolView がつまむ時に閉じる
static func _build_tweezers(model: Node3D) -> void:
	var metal: StandardMaterial3D = _material(METAL_COLOR, 0.25)
	metal.metallic = 0.55
	for side: int in [-1, 1]:
		var pivot: Node3D = Node3D.new()
		pivot.name = "ArmLeft" if side < 0 else "ArmRight"
		pivot.position = Vector3(side * 0.003, 0.0, 0.055)
		pivot.rotation.y = -side * 0.12
		model.add_child(pivot)
		_add_box(pivot, "Shank", Vector3(0, 0, -0.09), Vector3(0.006, 0.014, 0.18), metal)
		_add_box(pivot, "Tip", Vector3(0, -0.002, -0.198), Vector3(0.005, 0.008, 0.037), metal)
	_add_contact(model, Vector3(0.0, -0.006, -0.16))


## 掌に茶色のテープを巻いた手。横を回る帯と端の重なりを付け、剥がした時に掌の粘着面が見える
static func _build_packing_tape(model: Node3D) -> void:
	var skin: StandardMaterial3D = _material(Color(0.80, 0.54, 0.37), 0.78)
	_add_oval(model, "Wrist", Vector3(0, 0, 0.075), Vector3(0.085, 0.055, 0.13), skin)
	_add_oval(model, "Palm", Vector3.ZERO, Vector3(0.112, 0.06, 0.14), skin)
	for finger: int in range(4):
		var digit: MeshInstance3D = _add_oval(
			model, "Finger%d" % finger, Vector3((finger - 1.5) * 0.028, 0, -0.085),
			Vector3(0.024, 0.032, 0.082 - absf(finger - 1.0) * 0.009), skin
		)
		digit.rotation.y = (1.5 - finger) * 0.045
	var thumb: MeshInstance3D = _add_oval(
		model, "Thumb", Vector3(-0.056, -0.002, -0.02), Vector3(0.033, 0.036, 0.084), skin
	)
	thumb.rotation.z = 0.22
	thumb.rotation.y = 0.48
	var tape: StandardMaterial3D = _material(Color(0.48, 0.27, 0.11), 0.52)
	var roll: MeshInstance3D = _add_mesh(
		model, "TapeRoll", _tape_spool(), Vector3(-0.081, 0.002, 0.026), null
	)
	roll.rotation.z = -0.35
	var flap: MeshInstance3D = _add_box(
		model, "UnwoundTape", Vector3(-0.044, 0.022, 0.033), Vector3(0.081, 0.003, 0.041), tape
	)
	flap.rotation.z = 0.33
	for strip: int in range(2):
		var band: MeshInstance3D = _add_mesh(
			model, "Wrap%d" % strip, _cylinder(0.058, 0.048),
			Vector3(0, 0, -0.026 + strip * 0.041), tape
		)
		band.rotation.x = PI * 0.5
		band.scale.z = 0.59
	_add_box(
		model, "Adhesive", Vector3(0, -0.031, -0.006), Vector3(0.084, 0.006, 0.086),
		_material(Color(0.48, 0.30, 0.15), 0.62)
	)
	_add_contact(model, Vector3(0, -0.036, -0.008))


## ゴム手袋の手のひらで黄色いスポンジを押さえ、手前の縁にこすった毛を集める
static func _build_rubber_glove(model: Node3D) -> void:
	var glove: StandardMaterial3D = _material(GLOVE_COLOR, 0.42)
	_add_oval(model, "Glove", Vector3(0, 0.013, 0.006), Vector3(0.115, 0.055, 0.14), glove)
	_add_mesh(model, "Cuff", _cylinder(0.042, 0.062), Vector3(0, 0.015, 0.088), glove
	).rotation.x = PI * 0.5
	for finger: int in range(4):
		_add_oval(
			model, "Finger%d" % finger, Vector3((finger - 1.5) * 0.025, 0.011, -0.071),
			Vector3(0.025, 0.032, 0.071), glove
		)
	_add_box(
		model, "Sponge", Vector3(0, -0.018, -0.046), Vector3(0.117, 0.044, 0.13),
		_material(SPONGE_COLOR, 0.94)
	)
	_add_box(
		model, "ScouringPad", Vector3(0, -0.041, -0.046), Vector3(0.117, 0.009, 0.13),
		_material(Color(0.15, 0.34, 0.21), 0.97)
	)
	_add_contact(model, Vector3(0, -0.041, -0.114))


## 粘着ローラー: 柄と、先に横向きに付いた紙の筒 (縞で回って見える)
static func _build_lint_roller(model: Node3D) -> void:
	var handle_mesh: CylinderMesh = _cylinder(0.014, 0.2)
	var handle: MeshInstance3D = _add_mesh(
		model, "Handle", handle_mesh, Vector3(0.0, 0.0, 0.02), _material(HANDLE_COLOR, 0.5)
	)
	handle.rotation_degrees = Vector3(70.0, 0.0, 0.0)
	var roll: Node3D = Node3D.new()
	roll.name = "Roll"
	roll.position = Vector3(0.0, -0.035, -0.1)
	model.add_child(roll)
	var paper: MeshInstance3D = _add_mesh(
		roll, "Paper", _cylinder(ROLLER_RADIUS_M, 0.16), Vector3.ZERO,
		_material(ROLLER_PAPER_COLOR, 0.9)
	)
	paper.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	# 紙の切れ目の縞は筒の外周の 1 か所にだけ付け、筒が回ると縞が上下に動いて転がって見える
	_add_box(
		roll, "Stripe", Vector3(0.0, ROLLER_RADIUS_M, 0.0), Vector3(0.162, 0.004, 0.012),
		_material(ROLLER_STRIPE_COLOR, 0.9)
	)


## 掃除機の吸い口。先は平たく幅広く、金属管の手前を黒い蛇腹のホースに接続する
static func _build_vacuum(model: Node3D) -> void:
	var body: StandardMaterial3D = _material(VACUUM_COLOR, 0.35)
	var rubber: StandardMaterial3D = _material(Color(0.085, 0.095, 0.10), 0.82)
	var ridge: StandardMaterial3D = _material(Color(0.22, 0.23, 0.24), 0.65)
	_add_mesh(
		model, "Wand", _cylinder(0.022, 0.24), Vector3(0, 0.03, -0.014), _material(METAL_COLOR, 0.3)
	).rotation.x = 1.15
	_add_oval(model, "Swivel", Vector3(0, -0.004, -0.12), Vector3(0.075, 0.076, 0.077), rubber)
	_add_box(model, "Nozzle", Vector3(0, -0.037, -0.16), Vector3(0.215, 0.048, 0.090), body)
	_add_box(model, "Intake", Vector3(0, -0.050, -0.207), Vector3(0.193, 0.021, 0.014), rubber)
	var hose_point: Vector3 = Vector3(0, 0.078, 0.095)
	for i: int in range(14):
		var t: float = (i + 1.0) / 14.0
		var next: Vector3 = Vector3(0.16 * t * t, 0.078 + 0.036 * sin(t * PI), 0.095 + 0.22 * t)
		var joint: Basis = Basis(Quaternion(Vector3.UP, hose_point.direction_to(next)))
		var middle: Vector3 = (hose_point + next) * 0.5
		_add_mesh(
			model, "Hose%d" % i, _cylinder(0.022, hose_point.distance_to(next) + 0.004), middle, rubber
		).basis = joint
		_add_mesh(model, "Rib%d" % i, _cylinder(0.027, 0.008), middle, ridge).basis = joint
		hose_point = next
	_add_contact(model, Vector3(0, -0.054, -0.217))


## 毛を光らせるライト: 前を向いた筒と、先の光る面
static func _build_glow_light(model: Node3D) -> void:
	var tube: MeshInstance3D = _add_mesh(
		model, "Tube", _cylinder(0.022, 0.16), Vector3.ZERO, _material(HANDLE_COLOR, 0.5)
	)
	tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var lens_material: StandardMaterial3D = _material(LENS_COLOR, 0.2)
	lens_material.emission_enabled = true
	lens_material.emission = LENS_COLOR
	var lens: MeshInstance3D = _add_mesh(
		model, "Lens", _cylinder(0.026, 0.01), Vector3(0.0, 0.0, -0.085), lens_material
	)
	lens.rotation_degrees = Vector3(90.0, 0.0, 0.0)


## ブラシ: 柄と、下向きの毛先
static func _build_brush(model: Node3D) -> void:
	_add_box(
		model, "BrushHandle", Vector3(0.0, 0.0, 0.03), Vector3(0.04, 0.02, 0.16),
		_material(BRUSH_HANDLE_COLOR, 0.6)
	)
	_add_box(
		model, "Bristles", Vector3(0.0, -0.02, -0.06), Vector3(0.06, 0.03, 0.08),
		_material(BRISTLE_COLOR, 1.0)
	)


## 手の脇に持つ紙テープの巻き。手元に戻した時も巻いた紙と芯の両方の幅が見えるよう、穴を外径の約半分にする
static func _tape_spool() -> ArrayMesh:
	var geometry: SurfaceTool = SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material: StandardMaterial3D = _material(Color.WHITE, 0.64)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	geometry.set_material(material)
	var profile: Array[Vector2] = [
		Vector2(0.047, -0.022), Vector2(0.047, 0.022),
		Vector2(0.030, 0.022), Vector2(0.026, 0.022),
		Vector2(0.026, -0.022), Vector2(0.030, -0.022),
	]
	var paper: Color = Color(0.63, 0.41, 0.19)
	var core: Color = Color(0.27, 0.16, 0.08)
	for i: int in range(32):
		var a: float = TAU * i / 32.0
		var b: float = TAU * (i + 1) / 32.0
		for j: int in range(profile.size()):
			var start: Vector2 = profile[j]
			var end: Vector2 = profile[(j + 1) % profile.size()]
			geometry.set_color(core if j in [2, 3, 4] else paper)
			var corners: Array[Vector3] = [
				Vector3(cos(a) * start.x, start.y, sin(a) * start.x),
				Vector3(cos(b) * start.x, start.y, sin(b) * start.x),
				Vector3(cos(b) * end.x, end.y, sin(b) * end.x),
				Vector3(cos(a) * end.x, end.y, sin(a) * end.x)
			]
			for k: int in [0, 1, 2, 0, 2, 3]:
				geometry.add_vertex(corners[k])
	geometry.generate_normals()
	return geometry.commit()


## 道具に付く毛は数 cm の長さにし、近づけた時にも板状に見えないよう、先に向かって細く曲がる 3 本の毛筋に分ける
static func build_caught_hair() -> ArrayMesh:
	var geometry: SurfaceTool = SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand: int in range(3):
		var previous: PackedVector3Array = []
		for i: int in range(9):
			var t: float = i / 8.0
			var bend: float = sin(t * PI)
			var middle: Vector3 = Vector3(
				(strand - 1.0) * (0.0018 + 0.0035 * t) + bend * (0.005 + 0.001 * strand),
				bend * (0.002 + 0.0008 * strand), t * (0.043 - 0.004 * strand)
			)
			var radius: float = 0.00085 * (1.0 - 0.8 * t)
			var ring: PackedVector3Array = []
			for side: int in range(3):
				var angle: float = TAU * side / 3.0
				ring.append(middle + Vector3(cos(angle), sin(angle), 0) * radius)
			if i > 0:
				for side: int in range(3):
					var next: int = (side + 1) % 3
					for vertex: Vector3 in [
						previous[side], previous[next], ring[next], previous[side], ring[next], ring[side]
					]:
						geometry.add_vertex(vertex)
			previous = ring
	return geometry.commit()


## 表面に当てる点と、そこで毛が集まる位置
static func _add_contact(model: Node3D, point: Vector3) -> void:
	var contact: Marker3D = Marker3D.new()
	contact.name = "Contact"
	contact.position = point
	model.add_child(contact)
	var hairs: Node3D = Node3D.new()
	hairs.name = "Hairs"
	contact.add_child(hairs)


## 指や掌など丸みのある部分を、指定した幅・高さ・奥行きで作る
static func _add_oval(
	parent: Node3D, node_name: String, point: Vector3, size: Vector3, material: Material
) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radial_segments = 16
	mesh.rings = 8
	var oval: MeshInstance3D = _add_mesh(parent, node_name, mesh, point, material)
	oval.scale = size
	return oval


## 半径 radius・長さ length の円柱の形
static func _cylinder(radius: float, length: float) -> CylinderMesh:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	return mesh


## 色 color・ざらつき roughness の材質
static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


## parent に大きさ size の箱を position に足して返す
static func _add_box(
	parent: Node3D, node_name: String, position: Vector3, size: Vector3, material: Material
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _add_mesh(parent, node_name, mesh, position, material)


## parent に形 mesh を position に足して返す (手元の姿は影を落とさない。部屋の床に道具の影が浮いて見えないように)
static func _add_mesh(
	parent: Node3D, node_name: String, mesh: Mesh, position: Vector3, material: Material
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
