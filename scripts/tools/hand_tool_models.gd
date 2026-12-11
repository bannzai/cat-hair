extends RefCounted
## 手に持つ道具 (ピンセット・ガムテープ・ゴム手袋とスポンジ・粘着ローラー・掃除機・毛を光らせるライト・ブラシ) の
## 手元の姿を、箱・円柱・輪の組み合わせで組み立てる。カメラの子にして画面の右下に置き、今その道具を持っていると分かるようにする。
## 実在の商品の意匠に似せない、色の付いた単純な形にする (DIRECTION.md「決めたこと」: 実在の商品名・メーカー名・意匠を使わない)。
## 状態は持たない。寸法と色は CI の撮影 (tmp/screenshot-held-*.png) で、照準と毛を隠さず道具と分かる大きさを目で見て決めた値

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
## ガムテープの色 (茶色の紙のテープ)
const TAPE_COLOR: Color = Color(0.72, 0.56, 0.36)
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


## ピンセット: 先の開いた細い金属の 2 本
static func _build_tweezers(model: Node3D) -> void:
	var metal: StandardMaterial3D = _material(METAL_COLOR, 0.3)
	var left: MeshInstance3D = _add_box(
		model, "ArmLeft", Vector3(-0.012, 0.0, -0.06), Vector3(0.008, 0.006, 0.2), metal
	)
	left.rotation_degrees = Vector3(0.0, -4.0, 0.0)
	var right: MeshInstance3D = _add_box(
		model, "ArmRight", Vector3(0.012, 0.0, -0.06), Vector3(0.008, 0.006, 0.2), metal
	)
	right.rotation_degrees = Vector3(0.0, 4.0, 0.0)


## ガムテープ: 輪に巻いたテープと、輪から垂れた貼る面
static func _build_packing_tape(model: Node3D) -> void:
	var tape: StandardMaterial3D = _material(TAPE_COLOR, 0.8)
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.035
	ring.outer_radius = 0.07
	var roll: MeshInstance3D = _add_mesh(model, "TapeRoll", ring, Vector3.ZERO, tape)
	roll.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_add_box(model, "TapeFlap", Vector3(0.0, -0.05, -0.08), Vector3(0.05, 0.004, 0.12), tape)


## ゴム手袋とスポンジ: 橙の手袋の手のひらと、その先の黄色いスポンジ
static func _build_rubber_glove(model: Node3D) -> void:
	_add_box(
		model, "Glove", Vector3(0.0, 0.0, 0.03), Vector3(0.09, 0.04, 0.12),
		_material(GLOVE_COLOR, 0.6)
	)
	_add_box(
		model, "Sponge", Vector3(0.0, -0.01, -0.07), Vector3(0.1, 0.05, 0.08),
		_material(SPONGE_COLOR, 0.9)
	)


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


## 掃除機: 細い管と、先の平たい吸い口
static func _build_vacuum(model: Node3D) -> void:
	var body: StandardMaterial3D = _material(VACUUM_COLOR, 0.4)
	var pipe: MeshInstance3D = _add_mesh(
		model, "Pipe", _cylinder(0.016, 0.26), Vector3(0.0, 0.02, 0.0), _material(METAL_COLOR, 0.3)
	)
	pipe.rotation_degrees = Vector3(70.0, 0.0, 0.0)
	_add_box(model, "Nozzle", Vector3(0.0, -0.03, -0.13), Vector3(0.16, 0.03, 0.05), body)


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
		_material(TAPE_COLOR, 0.6)
	)
	_add_box(
		model, "Bristles", Vector3(0.0, -0.02, -0.06), Vector3(0.06, 0.03, 0.08),
		_material(BRISTLE_COLOR, 1.0)
	)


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
