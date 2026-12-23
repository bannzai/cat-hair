extends RefCounted
## 屋敷に置く家具 (ソファ・机・サイドボード・椅子) の模型調の形と、物の箱に合わせて置く関数。形は ModelBuilder で組む。
## 毛の付く面の位置は MansionBuilder の比率の定数と ObjectFaceRules.measured_extra_specs が決めているため、座面・背もたれ・
## 肘掛け・天板の表面をその位置にそろえる (ずれると毛が宙に浮くか家具に埋まる)。

## 屋敷のレイアウト定義スクリプト (物の種別の定数)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")

## 形をここで作る物の種別。ほかの種別 (カーペット・スーツのラック) は MansionWorld が描く
const KINDS: Array[StringName] = [
	MansionLayoutScript.OBJECT_SOFA,
	MansionLayoutScript.OBJECT_TABLE,
	MansionLayoutScript.OBJECT_SIDEBOARD,
	MansionLayoutScript.OBJECT_KNIT_CHAIR,
]


## 物の種別 object_kind の形をここで作るか
static func has_model(object_kind: StringName) -> bool:
	return KINDS.has(object_kind)


## object_kind の家具を、底面の中心が原点で幅・高さ・奥行が box_size の箱にちょうど収まるように作る。
## 返すノードの名前は "Model"。ここで作らない種別では null
static func instantiate_fitted(object_kind: StringName, box_size: Vector3) -> Node3D:
	if not has_model(object_kind):
		return null
	var builder: ModelBuilder = ModelBuilder.new()
	match object_kind:
		MansionLayoutScript.OBJECT_SOFA:
			_build_sofa(builder, box_size)
		MansionLayoutScript.OBJECT_TABLE:
			_build_table(builder, box_size)
		MansionLayoutScript.OBJECT_SIDEBOARD:
			_build_sideboard(builder, box_size)
		MansionLayoutScript.OBJECT_KNIT_CHAIR:
			_build_chair(builder, box_size)
	var model: Node3D = Node3D.new()
	model.add_child(builder.build("Body"))
	var bounds: AABB = merged_mesh_aabb(model)
	var fitted: Node3D = Node3D.new()
	fitted.name = "Model"
	# 形は箱の大きさで組んであり、丸みの分だけ箱より 1〜3% 小さい所を箱にそろえる
	fitted.scale = Vector3(
		box_size.x / bounds.size.x, box_size.y / bounds.size.y, box_size.z / bounds.size.z
	)
	model.position = -bottom_center(bounds)
	fitted.add_child(model)
	return fitted


## 箱の比率 low〜high (物の幅・高さ・奥行に対する比率) を占める、角の丸い箱を足す
static func _ratio_box(
	builder: ModelBuilder,
	material: Material,
	size: Vector3,
	low: Vector3,
	high: Vector3,
	radius: float,
	basis: Basis = Basis.IDENTITY,
	warp: Callable = Callable(),
) -> void:
	(
		builder
		. box(
			material,
			(low + high) * 0.5 * size,
			(high - low) * size,
			radius,
			basis,
			ModelBuilder.CORNER_STEPS,
			warp,
		)
	)


## 床から高さ height までの、丸い足先と膨らみのある木の脚を、比率の位置 (x, z) に足す
static func _leg(
	builder: ModelBuilder, material: Material, position: Vector3, height: float, radius: float
) -> void:
	(
		builder
		. lathe(
			material,
			position,
			[
				Vector2(0.0, radius * 0.75),
				Vector2(height * 0.04, radius * 1.05),
				Vector2(height * 0.10, radius * 1.05),
				Vector2(height * 0.16, radius * 0.7),
				Vector2(height * 0.55, radius * 0.95),
				Vector2(height * 0.84, radius * 1.2),
				Vector2(height * 0.90, radius * 0.9),
				Vector2(height, radius * 1.1),
			]
		)
	)


## ソファ: ふくらんだ 2 人掛けの座面と背もたれ、丸い肘掛け、短い木の足
static func _build_sofa(builder: ModelBuilder, size: Vector3) -> void:
	var cloth: Material = ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_WOOL)
	var walnut: Material = ModelMaterials.wood(&"walnut", true)
	_ratio_box(builder, cloth, size, Vector3(-0.48, 0.13, -0.42), Vector3(0.48, 0.34, 0.455), 0.03)
	# 背もたれの後ろの面 (高さ 0.50 で奥行 -0.45、0.85 で -0.48) に合わせて 4 度倒す
	_ratio_box(
		builder,
		cloth,
		size,
		Vector3(-0.485, 0.16, -0.465),
		Vector3(0.485, 1.0, -0.35),
		0.04,
		Basis(Vector3.RIGHT, -0.07)
	)
	# 左右の座面の継ぎ目の奥を塞ぐ布。継ぎ目の上に載る毛が宙に浮かない
	_ratio_box(
		builder, cloth, size, Vector3(-0.02, 0.30, -0.34), Vector3(0.025, 0.455, 0.46), 0.005
	)
	for side: float in [-1.0, 1.0]:
		_ratio_box(
			builder,
			cloth,
			size,
			Vector3(0.2 * side - 0.197, 0.26, -0.36),
			Vector3(0.2 * side + 0.197, 0.47, 0.47),
			0.03
		)
		_ratio_box(
			builder,
			cloth,
			size,
			Vector3(0.2 * side - 0.197, 0.42, -0.42),
			Vector3(0.2 * side + 0.197, 0.93, -0.30),
			0.035
		)
		_ratio_box(
			builder,
			cloth,
			size,
			Vector3(0.445 * side - 0.049, 0.13, -0.44),
			Vector3(0.445 * side + 0.049, 0.58, 0.49),
			0.035
		)
		for button: float in [-0.09, 0.09]:
			builder.ball(
				ModelMaterials.brass(),
				Vector3(0.2 * side + button, 0.80, -0.30) * size,
				Vector3(0.014, 0.014, 0.007)
			)
		for z_ratio: float in [-0.38, 0.40]:
			_leg(builder, walnut, Vector3(0.43 * side, 0.0, z_ratio) * size, size.y * 0.15, 0.032)


## 椅子: 前に広がる座面、倒した木枠の背もたれ、先の丸い肘掛け。座面の上の掛け布は MansionWorld が足す
static func _build_chair(builder: ModelBuilder, size: Vector3) -> void:
	var cloth: Material = ModelMaterials.fabric(&"coral", ModelMaterials.WEAVE_WOOL)
	var wood: Material = ModelMaterials.wood(&"honey_wood", true)
	# 座面の横は、奥行 -0.25 で幅の 0.37、0.35 で 0.49 へまっすぐ広がる。0.03 は座面の箱の中心の奥行
	var spread: Callable = func(point: Vector3) -> Vector3:
		var half_ratio: float = 0.42 + 0.2 * (point.z / size.z + 0.03)
		return Vector3(point.x * half_ratio / 0.49, point.y, point.z)
	# 座面の前の端は、前に垂らした掛け布 (MansionWorld の KnitDrape) のすぐ後ろ
	for cushion: Array in [
		[cloth, Vector3(-0.49, 0.29, -0.36), Vector3(0.49, 0.4395, 0.42), 0.03],
		[wood, Vector3(-0.47, 0.22, -0.35), Vector3(0.47, 0.30, 0.41), 0.02],
	]:
		_ratio_box(
			builder, cushion[0], size, cushion[1], cushion[2], cushion[3], Basis.IDENTITY, spread
		)
	# 背もたれの後ろの面 (高さ 0.68 で奥行 -0.41、0.90 で -0.47) に合わせて約 9.6 度倒す
	var lean: float = 0.168
	_ratio_box(
		builder,
		wood,
		size,
		Vector3(-0.43, 0.42, -0.418),
		Vector3(0.43, 1.0, -0.37),
		0.02,
		Basis(Vector3.RIGHT, -lean)
	)
	# 背もたれのクッションは前の面が縦で、後ろの面だけを木枠に沿って倒す
	var follow: Callable = func(point: Vector3) -> Vector3:
		return point - Vector3(0.0, 0.0, point.y * lean if point.z < 0.0 else 0.0)
	_ratio_box(
		builder,
		cloth,
		size,
		Vector3(-0.36, 0.45, -0.385),
		Vector3(0.36, 0.88, -0.295),
		0.025,
		Basis.IDENTITY,
		follow
	)
	for side: float in [-1.0, 1.0]:
		_ratio_box(
			builder,
			wood,
			size,
			Vector3(0.45 * side - 0.05, 0.575, -0.40),
			Vector3(0.45 * side + 0.05, 0.635, 0.45),
			0.022
		)
		builder.lathe(
			wood,
			Vector3(0.45 * side, 0.27, 0.38) * size,
			[Vector2(0.0, 0.022), Vector2(size.y * 0.15, 0.03), Vector2(size.y * 0.32, 0.02)]
		)
		_leg(builder, wood, Vector3(0.43 * side, 0.0, 0.44) * size, size.y * 0.27, 0.03)
		_leg(builder, wood, Vector3(0.33 * side, 0.0, -0.31) * size, size.y * 0.24, 0.032)


## 机: 角の丸い厚い天板と太い脚
static func _build_table(builder: ModelBuilder, size: Vector3) -> void:
	_ratio_box(
		builder,
		ModelMaterials.wood(&"honey_wood"),
		size,
		Vector3(-0.5, 0.9, -0.5),
		Vector3(0.5, 1.0, 0.5),
		0.022
	)
	_ratio_box(
		builder,
		ModelMaterials.wood(&"walnut"),
		size,
		Vector3(-0.43, 0.79, -0.39),
		Vector3(0.43, 0.91, 0.39),
		0.015
	)
	for x_ratio: float in [-0.41, 0.41]:
		for z_ratio: float in [-0.36, 0.36]:
			_leg(
				builder,
				ModelMaterials.wood(&"honey_wood", true),
				Vector3(x_ratio, 0.0, z_ratio) * size,
				size.y * 0.88,
				0.045
			)


## サイドボード: 引き出しの付いた箱を太い脚で持ち上げた形 (脚の間は開いていて、下の床の毛が見える)
static func _build_sideboard(builder: ModelBuilder, size: Vector3) -> void:
	var walnut: Material = ModelMaterials.wood(&"walnut")
	_ratio_box(
		builder,
		ModelMaterials.wood(&"honey_wood"),
		size,
		Vector3(-0.5, 0.945, -0.5),
		Vector3(0.5, 1.0, 0.5),
		0.02
	)
	_ratio_box(
		builder, walnut, size, Vector3(-0.40, 0.76, -0.33), Vector3(0.40, 0.955, 0.33), 0.012
	)
	for side: float in [-1.0, 1.0]:
		_ratio_box(
			builder,
			ModelMaterials.paint(ModelMaterials.PALETTE[&"teal"]),
			size,
			Vector3(0.195 * side - 0.18, 0.79, 0.30),
			Vector3(0.195 * side + 0.18, 0.93, 0.337),
			0.008
		)
		builder.ball(
			ModelMaterials.brass(), Vector3(0.195 * side, 0.86, 0.35) * size, Vector3.ONE * 0.018
		)
		for z_ratio: float in [-0.25, 0.25]:
			_leg(
				builder,
				ModelMaterials.wood(&"walnut", true),
				Vector3(0.35 * side, 0.0, z_ratio) * size,
				size.y * 0.78,
				0.042
			)


## 箱 bounds の底面の中心の位置を返す (モデルの足元の中心を原点へ動かす量に使う)
static func bottom_center(bounds: AABB) -> Vector3:
	return Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)


## root の下の全部の MeshInstance3D のメッシュの範囲を、root の局所座標で合わせた箱を返す (root がツリーの外でも測れる)。
## excluded_name を渡すと、その名前のノードのメッシュを除く (既定の空文字は何も除かない)。
## メッシュが 1 つも無い時は大きさ 0 の箱
static func merged_mesh_aabb(root: Node3D, excluded_name: String = "") -> AABB:
	var merged: AABB = AABB()
	var found: bool = false
	for mesh_node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = mesh_node as MeshInstance3D
		if (
			mesh_instance.mesh == null
			or (not excluded_name.is_empty() and mesh_instance.name == excluded_name)
		):
			continue
		var bounds: AABB = (
			transform_to_ancestor(mesh_instance, root) * mesh_instance.mesh.get_aabb()
		)
		merged = merged.merge(bounds) if found else bounds
		found = true
	return merged


## node の局所座標から祖先 ancestor の局所座標への変換を返す (ツリーの外でも使えるよう親を辿って掛け合わせる)
static func transform_to_ancestor(node: Node3D, ancestor: Node3D) -> Transform3D:
	var to_ancestor: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != ancestor and current is Node3D:
		to_ancestor = (current as Node3D).transform * to_ancestor
		current = current.get_parent()
	return to_ancestor
