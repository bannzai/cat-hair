class_name ModelBuilder
extends RefCounted
## 模型調の物を、角の丸い箱・回転体・筒を足し合わせて 1 つのメッシュに組む共通のコード。決まりは documents/ART_STYLE.md。
## 材質ごとに 1 つの surface にまとめるため、部品を増やしても描画の命令は材質の数だけになる。

## 角の丸みを分ける数 (大きい物)。撮影で角の輪郭が折れ線に見えない数
const CORNER_STEPS: int = 4
## 輪 1 周を分ける数。運転席の目の前のハンドルが、撮影で折れ線に見えない数
const RING_STEPS: int = 28

## 設計の glb のパス -> {部品の名前: メッシュの配列 (Mesh.ARRAY_*)}。同じ物を何度置いても glb を 1 回だけ読む
static var _designs: Dictionary = {}

## 材質 -> {"vertices", "normals", "indices"} (足した部品の頂点)
var _parts: Dictionary = {}


## 角を半径 radius で丸めた箱を足す。center は箱の中心、basis は箱の向き。steps は角を分ける数 (本のように小さく数の多い物は 1)。
## warp (箱の中の位置 -> 位置) を渡すと、丸めた箱の頂点を動かす (先の細い座面など)。
## spans は面の平らな所を分ける数。1 では頂点が角にしか無いため、warp で面の中ほどを曲げる時に増やす
func box(
	material: Material,
	center: Vector3,
	size: Vector3,
	radius: float,
	basis: Basis = Basis.IDENTITY,
	steps: int = CORNER_STEPS,
	warp: Callable = Callable(),
	spans: int = 1,
) -> void:
	var half: Vector3 = size * 0.5
	var r: float = minf(radius, minf(half.x, minf(half.y, half.z)))
	var inner: Vector3 = half - Vector3.ONE * r
	var part: Dictionary = _part(material)
	for axis: int in range(3):
		for side: float in [-1.0, 1.0]:
			_box_face(part, axis, side, inner, r, Transform3D(basis, center), steps, warp, spans)


## 下から上への [高さ, 半径] の並び profile を、origin を通る basis の Y 軸のまわりに回した形を足す。両端は閉じる
func lathe(
	material: Material, origin: Vector3, profile: Array[Vector2], basis: Basis = Basis.IDENTITY
) -> void:
	var closed: Array[Vector2] = [Vector2(profile[0].x, 0.0)]
	closed.append_array(profile)
	closed.append(Vector2(profile[-1].x, 0.0))
	var tool: SurfaceTool = SweptMesh.begin()
	var centers: Array[Vector3] = []
	var radii: Array[Vector2] = []
	for index: int in range(closed.size()):
		# 同じ高さが続くと進む向きが決まらないため、0.1 mm ずつずらす
		centers.append(Vector3.UP * (closed[index].x + 0.0001 * float(index)))
		radii.append(Vector2.ONE * closed[index].y)
	SweptMesh.sweep(tool, centers, radii, _no_paint)
	_append_tool(material, tool, Transform3D(basis, origin))


## 球 (radii で縦横の半径を変えられる) を足す。rings は上下の分割の数で、大きく見せる球は増やす
func ball(material: Material, center: Vector3, radii: Vector3, rings: int = 8) -> void:
	var profile: Array[Vector2] = []
	for step: int in range(rings + 1):
		var angle: float = PI * (float(step) / float(rings) - 0.5)
		profile.append(Vector2(sin(angle), cos(angle)))
	lathe(material, center, profile, Basis.from_scale(radii))


## 縁を半径 rounding で丸めた円盤を足す。厚みの向きは basis の Y 軸で、center は厚みの真ん中
func disc(
	material: Material,
	center: Vector3,
	radius: float,
	thickness: float,
	rounding: float,
	basis: Basis = Basis.IDENTITY,
) -> void:
	var half: float = thickness * 0.5
	var r: float = minf(rounding, half)
	# 平らな面の端にもう 1 点置き、縁の丸みの陰が面の中央まで広がらないようにする
	var profile: Array[Vector2] = [Vector2(-half, (radius - r) * 0.97)]
	for step: int in range(CORNER_STEPS):
		var angle: float = PI * 0.5 * float(step) / float(CORNER_STEPS - 1)
		profile.append(Vector2(-half + r * (1.0 - cos(angle)), radius - r + r * sin(angle)))
	for index: int in range(profile.size() - 1, -1, -1):
		profile.append(Vector2(-profile[index].x, profile[index].y))
	lathe(material, center, profile, basis)


## basis の Y 軸のまわりを 1 周する、半径 radius・太さ (筒の半径) thickness の輪を足す
func ring(
	material: Material,
	center: Vector3,
	radius: float,
	thickness: float,
	basis: Basis = Basis.IDENTITY,
) -> void:
	var points: Array[Vector3] = []
	# 1 周より 2 点長く重ね、筒の両端の細くなった所を輪の中に隠す
	for step: int in range(RING_STEPS + 3):
		var angle: float = TAU * float(step) / float(RING_STEPS)
		points.append(center + basis * (Vector3(cos(angle), 0.0, sin(angle)) * radius))
	tube(material, points, thickness)


## 点の並び points を通る太さ radius の筒を足す。両端は丸く閉じる
## reference は断面の向きの基準 (SweptMesh.sweep)。渡さない時 (長さ 0) は、途中でねじれない軸を線の向きから選ぶ
func tube(
	material: Material, points: Array[Vector3], radius: float, reference: Vector3 = Vector3.ZERO
) -> void:
	var tool: SurfaceTool = SweptMesh.begin()
	var centers: Array[Vector3] = points.duplicate()
	var radii: Array[Vector2] = []
	for _point: Vector3 in points:
		radii.append(Vector2.ONE * radius)
	var head: Vector3 = (points[0] - points[1]).normalized() * radius * 0.5
	var tail: Vector3 = (points[-1] - points[-2]).normalized() * radius * 0.5
	centers.push_front(points[0] + head)
	centers.append(points[-1] + tail)
	radii.push_front(Vector2.ZERO)
	radii.append(Vector2.ZERO)
	SweptMesh.sweep(
		tool,
		centers,
		radii,
		_no_paint,
		_steady_reference(points) if reference == Vector3.ZERO else reference
	)
	_append_tool(material, tool, Transform3D.IDENTITY)


## 先の丸い三角の猫の耳を足す。base は付け根の中心、size は幅 (X)・高さ (Y)・厚み (Z)、basis は耳の向き
func cat_ear(
	material: Material, base: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY
) -> void:
	var taper: Callable = func(point: Vector3) -> Vector3:
		# 先端で付け根の 0.22 倍まで細くする
		var narrow: float = 1.0 - 0.78 * (point.y / size.y + 0.5)
		return Vector3(point.x * narrow, point.y, point.z * narrow)
	box(
		material,
		base + basis.y * size.y * 0.5,
		size,
		minf(size.x, size.z) * 0.45,
		basis,
		CORNER_STEPS,
		taper
	)


## designs/ の設計から作った glb (`make models`。ADR 0004) の形を、frame の位置と向きで足す。glb_path は glb のパス、
## materials は glb の中の部品の名前 -> 材質。frame は裏返し (負の拡大) を使えない (面の表裏が逆になるため)
func design(
	glb_path: String, materials: Dictionary, frame: Transform3D = Transform3D.IDENTITY
) -> void:
	for part_name: StringName in _design_parts(glb_path):
		if not materials.has(part_name):
			push_error("設計 %s の部品 %s に当てる材質が渡されていない" % [glb_path, part_name])
			continue
		design_part(glb_path, part_name, materials[part_name], frame)


## design の glb の中の部品 part_name だけを、材質 material で足す
func design_part(
	glb_path: String, part_name: StringName, material: Material, frame: Transform3D
) -> void:
	_append_arrays(material, _design_parts(glb_path)[part_name], frame)


## 足した部品を 1 つのメッシュにした MeshInstance3D を、名前 node_name で作る
func build(node_name: String) -> MeshInstance3D:
	var mesh: ArrayMesh = ArrayMesh.new()
	for material: Material in _parts:
		var part: Dictionary = _parts[material]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part["vertices"]
		arrays[Mesh.ARRAY_NORMAL] = part["normals"]
		arrays[Mesh.ARRAY_INDEX] = part["indices"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	return instance


## 材質 material の部品の入れ物
func _part(material: Material) -> Dictionary:
	if not _parts.has(material):
		_parts[material] = {
			"vertices": PackedVector3Array(),
			"normals": PackedVector3Array(),
			"indices": PackedInt32Array(),
		}
	return _parts[material]


## 丸い箱の 1 つの面 (axis の軸の side の側) を part に足す。inner は丸みの中心がある箱の半分の大きさ
func _box_face(
	part: Dictionary,
	axis: int,
	side: float,
	inner: Vector3,
	r: float,
	frame: Transform3D,
	steps: int,
	warp: Callable,
	spans: int,
) -> void:
	var u_axis: int = (axis + 1) % 3
	var v_axis: int = (axis + 2) % 3
	var vertices: PackedVector3Array = part["vertices"]
	var normals: PackedVector3Array = part["normals"]
	var indices: PackedInt32Array = part["indices"]
	var first: int = vertices.size()
	var count: int = steps * 2 + spans + 1
	for i: int in range(count):
		for j: int in range(count):
			var core: Vector3 = Vector3.ZERO
			var direction: Vector3 = Vector3.ZERO
			core[axis] = side * inner[axis]
			direction[axis] = side
			for pair: Array in [[u_axis, i], [v_axis, j]]:
				var index: int = pair[1]
				# 角の側は 45 度まで開き、隣の面の端と同じ点で終わる
				var turn: float = float(mini(index - steps, 0) + maxi(index - steps - spans, 0))
				var across: float = float(clampi(index - steps, 0, spans)) / float(spans)
				core[pair[0]] = lerpf(-inner[pair[0]], inner[pair[0]], across)
				direction[pair[0]] = tan(PI * 0.25 * turn / float(steps))
			direction = direction.normalized()
			var point: Vector3 = core + direction * r
			if warp.is_valid():
				point = warp.call(point)
			vertices.append(frame * point)
			normals.append((frame.basis * direction).normalized())
	for i: int in range(count - 1):
		for j: int in range(count - 1):
			var a: int = first + i * count + j
			var b: int = a + count
			# Godot の表の面は時計回り
			if side > 0.0:
				indices.append_array(PackedInt32Array([a, b + 1, b, a, a + 1, b + 1]))
			else:
				indices.append_array(PackedInt32Array([a, b, b + 1, a, b + 1, a + 1]))
	part["vertices"] = vertices
	part["normals"] = normals
	part["indices"] = indices


## SweptMesh で作った形を、frame の位置と向きで材質 material の部品に足す
func _append_tool(material: Material, tool: SurfaceTool, frame: Transform3D) -> void:
	tool.generate_normals()
	_append_arrays(material, tool.commit_to_arrays(), frame)


## メッシュの配列 arrays (Mesh.ARRAY_*) を、frame の位置と向きで材質 material の部品に足す
func _append_arrays(material: Material, arrays: Array, frame: Transform3D) -> void:
	var part: Dictionary = _part(material)
	var first: int = (part["vertices"] as PackedVector3Array).size()
	var normal_basis: Basis = frame.basis.inverse().transposed()
	var normals: PackedVector3Array = part["normals"]
	for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		normals.append((normal_basis * normal).normalized())
	var indices: PackedInt32Array = part["indices"]
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		indices.append(first + index)
	part["vertices"] = (
		(part["vertices"] as PackedVector3Array)
		+ (frame * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	)
	part["normals"] = normals
	part["indices"] = indices


## glb の中の部品の名前 -> メッシュの配列。preload にしない理由は FurnitureModels.SCENE_PATHS と同じ
static func _design_parts(glb_path: String) -> Dictionary:
	if not _designs.has(glb_path):
		var arrays_by_part: Dictionary = {}
		var scene: Node = (load(glb_path) as PackedScene).instantiate()
		for part: Node in scene.find_children("*", "MeshInstance3D", true, false):
			arrays_by_part[part.name] = (part as MeshInstance3D).mesh.surface_get_arrays(0)
		scene.free()
		_designs[glb_path] = arrays_by_part
	return _designs[glb_path]


## 筒の断面の向きの基準にする軸。どの区間ともいちばん平行になりにくい軸を選び、曲がりの途中で基準が替わって筒が
## ねじれて細く見えることを防ぐ
static func _steady_reference(points: Array[Vector3]) -> Vector3:
	var best: Vector3 = Vector3.RIGHT
	var best_overlap: float = INF
	for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var overlap: float = 0.0
		for index: int in range(points.size() - 1):
			overlap = maxf(overlap, absf((points[index + 1] - points[index]).normalized().dot(axis)))
		if overlap < best_overlap:
			best = axis
			best_overlap = overlap
	return best


## SweptMesh が求める頂点の色 (材質の色を使うため、白のまま)
static func _no_paint(_point: Vector3) -> Color:
	return Color.WHITE
