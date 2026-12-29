class_name CatShape
extends RefCounted
## 頭が大きく丸い模型調の猫の、体 (頭・胴・耳・尻尾)・脚・顔のメッシュを作る。足元が原点で、-Z が顔の向き。
## 体と脚の形は designs/cat/ の設計から作った glb。glb は色と毛の長さを持たないため、読み込んだ頂点の位置から、頂点の色に
## 毛色を、その不透明度に毛並みの長さの割合 (FurShells) を付ける。毛の色ごとに 1 回だけ作って使い回す。
## 目・鼻・口・ひげは、設計した顔の面 (face_surface_z) に合わせてコードで置く。

## 面ごとの毛の型 (毛の色の id)
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")
## 体の設計の glb。部品は fur (頭・胴・外耳・尻尾)・muzzle (口元)・lining (耳の内側)
const BODY_DESIGN_PATH: String = "res://assets/models/cat/catbody.glb"
## 脚の設計の glb。部品は fur
const LEGS_DESIGN_PATH: String = "res://assets/models/cat/catlegs.glb"
## 設計した頭の中心と、横・縦・前後の半径 (m)。顔と耳の毛の長さと、三毛の顔のぶちの位置を決める
const HEAD_CENTER: Vector3 = Vector3(0.0, 0.305, -0.205)
const HEAD_RADII_M: Vector3 = Vector3(0.122, 0.105, 0.100)
## 設計した胴の、中ほどの軸の高さと、尻の後ろの端 (局所の Y・Z。m)。尻尾はこれより後ろへ出る
const TORSO_AXIS_Y_M: float = 0.186
const TORSO_BACK_Z_M: float = 0.212
## 目の高さ (局所の Y。m)
const EYE_Y_M: float = 0.305
## 目の左右の間隔の半分 (m)
const EYE_HALF_SPAN_M: float = 0.052
## 目の半径 (m)。離れても表情が読める大きさ
const EYE_RADIUS_M: float = 0.026
## 目の球の中心を顔の面 (face_surface_z) から奥へ下げる量 (m)
const EYE_DEPTH_M: float = 0.014
## 瞳の球の半径と、目の球の中心から前へ出す量 (m)。目の色が瞳のまわりに輪で残る値
const PUPIL_RADIUS_M: float = 0.021
const PUPIL_FORWARD_M: float = 0.0075
## 鼻の高さ (m)
const NOSE_Y_M: float = 0.284
## 鼻の半径 (m)
const NOSE_RADIUS_M: float = 0.009
## 鼻の球の中心を顔の面から奥へ下げる量 (m。負は前へ出す)
const NOSE_DEPTH_M: float = -0.003
## 口の線の片側が通る点 (局所の X・Y。鼻の下から口角へ)
const MOUTH_PATH: Array[Vector2] = [
	Vector2(0.0, 0.274), Vector2(0.001, 0.262), Vector2(0.010, 0.252),
	Vector2(0.022, 0.250), Vector2(0.034, 0.258),
]
## ひげの先の高さ (局所の Y。m)
const WHISKER_TIP_Y_M: Array[float] = [0.292, 0.268, 0.244]
## 毛の色 -> 体の色の名前 (ModelMaterials.PALETTE)
const BODY_COLOR_NAMES: Dictionary = {
	SurfaceHairScript.COLOR_WHITE: &"white_fur",
	SurfaceHairScript.COLOR_BLACK: &"black_fur",
	SurfaceHairScript.COLOR_CALICO: &"white_fur",
}
## 三毛猫のぶちの色の名前
const CALICO_PATCH_NAMES: Array[StringName] = [&"ginger_fur", &"black_fur"]
## 毛の色 -> 目の色の名前。白い猫は青緑、黒猫は暗い体の上で光る黄、三毛は葉の緑
const EYE_COLOR_NAMES: Dictionary = {
	SurfaceHairScript.COLOR_WHITE: &"teal",
	SurfaceHairScript.COLOR_BLACK: &"mustard",
	SurfaceHairScript.COLOR_CALICO: &"leaf",
}
## 毛の色 -> 作った体のメッシュ
static var _body_meshes: Dictionary = {}
## 毛の色 -> 作った脚のメッシュ
static var _leg_meshes: Dictionary = {}
## 顔の面の位置を求めるための、体のメッシュの三角形 (face_surface_z が初めて呼ばれた時に作る)
static var _body_triangles: TriangleMesh = null


## 毛の色 color の体の地の色
static func body_color(color: StringName) -> Color:
	return ModelMaterials.PALETTE[BODY_COLOR_NAMES.get(color, &"white_fur")]


## 毛の色 color の猫の体 (頭・胴・耳・尻尾) のメッシュ
static func body_mesh(color: StringName) -> ArrayMesh:
	if not _body_meshes.has(color):
		var muzzle_color: Color = _muzzle_color(color)
		_body_meshes[color] = _painted_mesh(BODY_DESIGN_PATH, {
			&"fur": func(point: Vector3) -> Color:
				return Color(_coat_color(color, point), _coat_length(point)),
			&"muzzle": func(_point: Vector3) -> Color: return muzzle_color,
			&"lining": func(_point: Vector3) -> Color:
				return Color(ModelMaterials.PALETTE[&"rose"], 0.1),
		})
	return _body_meshes[color]


## 毛の色 color の猫の 4 本の脚 (付け根は胴の中に埋め、足先は床に着く丸い形) のメッシュ
static func leg_mesh(color: StringName) -> ArrayMesh:
	if not _leg_meshes.has(color):
		var leg_color: Color = body_color(color)
		_leg_meshes[color] = _painted_mesh(LEGS_DESIGN_PATH, {
			# 足先の毛は短くし、床の下へ毛が突き抜けず、指の溝が埋もれないようにする
			&"fur": func(point: Vector3) -> Color:
				return Color(leg_color, lerpf(0.12, 0.7, smoothstep(0.02, 0.075, point.y))),
		})
	return _leg_meshes[color]


## 毛の色 color の猫の鼻・口・ひげ (名前は Face)
static func build_face(color: StringName) -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	builder.ball(
		ModelMaterials.paint(ModelMaterials.PALETTE[&"rose"], 0.45),
		Vector3(0.0, NOSE_Y_M, face_surface_z(0.0, NOSE_Y_M) + NOSE_DEPTH_M),
		Vector3(1.35, 0.9, 1.0) * NOSE_RADIUS_M
	)
	# 口は口元の色より暗い線、ひげは体の色の上で見える明暗にする
	var dark_fur: bool = color == SurfaceHairScript.COLOR_BLACK
	var mouth: Material = ModelMaterials.paint(
		ModelMaterials.PALETTE[&"ink" if dark_fur else &"walnut"]
	)
	var whisker: Material = ModelMaterials.paint(
		ModelMaterials.PALETTE[&"cream" if dark_fur else &"walnut"]
	)
	for side: float in [-1.0, 1.0]:
		var points: Array[Vector3] = []
		for point: Vector2 in MOUTH_PATH:
			points.append(_on_face(side * point.x, point.y, 0.0015))
		builder.tube(mouth, points, 0.0022, Vector3.BACK)
		for tip_y: float in WHISKER_TIP_Y_M:
			var root_y: float = lerpf(0.268, tip_y, 0.3)
			var root: Vector3 = _on_face(side * 0.040, root_y, -0.003)
			var tip: Vector3 = Vector3(side * 0.135, tip_y, HEAD_CENTER.z - 0.055)
			var middle: Vector3 = root.lerp(tip, 0.5) + Vector3(0.0, 0.004, -0.012)
			builder.tube(whisker, [root, middle, tip] as Array[Vector3], 0.0011)
	return builder.build("Face")


## 毛の色 color の猫の開いた目 (名前は Eyes)
static func build_eyes(color: StringName) -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var iris: Color = ModelMaterials.PALETTE[EYE_COLOR_NAMES.get(color, &"leaf")]
	for side: float in [-1.0, 1.0]:
		var x: float = side * EYE_HALF_SPAN_M
		var center: Vector3 = Vector3(x, EYE_Y_M, face_surface_z(x, EYE_Y_M) + EYE_DEPTH_M)
		var forward: Vector3 = Vector3(side * 0.18, 0.0, -1.0).normalized()
		# 目だけは濡れて見えるよう、つやを出す
		builder.ball(
			ModelMaterials.paint(iris.lightened(0.15), 0.2), center, Vector3.ONE * EYE_RADIUS_M
		)
		var pupil: Vector3 = center + forward * PUPIL_FORWARD_M
		builder.ball(
			ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"], 0.15), pupil,
			Vector3.ONE * PUPIL_RADIUS_M
		)
		builder.ball(
			ModelMaterials.paint(ModelMaterials.PALETTE[&"cream"], 0.3),
			pupil + Vector3(-0.35, 0.42, -0.84).normalized() * PUPIL_RADIUS_M,
			Vector3.ONE * 0.0048
		)
	return builder.build("Eyes")


## 毛の色 color の猫の、昼寝で閉じた目 (下へふくらむ弧。名前は ClosedEyes)
static func build_closed_eyes(color: StringName) -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var line: Material = ModelMaterials.paint(
		ModelMaterials.PALETTE[&"cream" if color == SurfaceHairScript.COLOR_BLACK else &"ink"]
	)
	for side: float in [-1.0, 1.0]:
		var points: Array[Vector3] = []
		for step: int in range(9):
			var t: float = float(step) / 4.0 - 1.0
			points.append(
				_on_face(side * EYE_HALF_SPAN_M + t * 0.021, EYE_Y_M - 0.010 * (1.0 - t * t), 0.004)
			)
		builder.tube(line, points, 0.0028, Vector3.BACK)
	return builder.build("ClosedEyes")


## 顔の前 (-Z) から見て、横 x・高さ y の点が体のメッシュ (body_mesh) の面に出る Z (面の最も前の点)。体に当たらなければ INF
static func face_surface_z(x: float, y: float) -> float:
	if _body_triangles == null:
		# 形は毛の色によらず同じで、色は頂点の色だけが違う
		_body_triangles = body_mesh(SurfaceHairScript.COLOR_WHITE).generate_triangle_mesh()
	var hit: Dictionary = _body_triangles.intersect_ray(Vector3(x, y, -1.0), Vector3.BACK)
	return INF if hit.is_empty() else (hit["position"] as Vector3).z


## 顔の面から前へ lift (m) 浮かせた点 (負は面の奥)
static func _on_face(x: float, y: float, lift: float) -> Vector3:
	return Vector3(x, y, face_surface_z(x, y) - lift)


## 設計の glb の部品をまとめ、頂点の位置から色を決めた 1 つのメッシュにする。paints は部品の名前 -> 色の決め方 (位置 -> 色と毛の長さ)
static func _painted_mesh(glb_path: String, paints: Dictionary) -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	var parts: Dictionary = ModelBuilder.design_parts(glb_path)
	for part_name: StringName in paints:
		var arrays: Array = parts[part_name]
		var paint: Callable = paints[part_name]
		var first: int = vertices.size()
		for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			colors.append(paint.call(point))
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			indices.append(first + index)
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
	var surface: Array = []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_COLOR] = colors
	surface[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	# 粗さは毛並みの層 (FurShells) とそろえ、毛の隙間の地肌が光らないようにする
	mesh.surface_set_material(0, SweptMesh.vertex_color_material(0.95))
	return mesh


## 口元の色。黒猫は体より少し明るい灰色、ほかは生成り。毛並みは口の線が埋もれない短さにする
static func _muzzle_color(color: StringName) -> Color:
	if color == SurfaceHairScript.COLOR_BLACK:
		return Color(body_color(color).lerp(ModelMaterials.PALETTE[&"gray_fur"], 0.45), 0.1)
	return Color((ModelMaterials.PALETTE[&"white_fur"] as Color).lightened(0.12), 0.1)


## 位置 point の体の毛の長さの割合。顔の前は目と口が埋もれないよう短くし、耳は毛が桃色の内側へ突き抜けず、
## 頭のてっぺんの毛の房は形が毛に埋もれない短さにする
static func _coat_length(point: Vector3) -> float:
	if point.z > HEAD_CENTER.z + HEAD_RADII_M.z or point.y < HEAD_CENTER.y - HEAD_RADII_M.y:
		return 1.0
	var length: float = lerpf(0.18, 0.75, smoothstep(-0.29, -0.2, point.z))
	if point.y > HEAD_CENTER.y:
		var outside: float = ((point - HEAD_CENTER) / HEAD_RADII_M).length()
		length = minf(length, lerpf(0.75, 0.25, smoothstep(1.02, 1.12, outside)))
	return length


## 位置 point の体の色。三毛猫は、背の右と顔の右上に茶、顔の左上と尻の左に黒のぶちを置き、尻尾を茶にする
static func _coat_color(color: StringName, point: Vector3) -> Color:
	var ginger: Color = ModelMaterials.PALETTE[CALICO_PATCH_NAMES[0]]
	var black: Color = ModelMaterials.PALETTE[CALICO_PATCH_NAMES[1]]
	if color != SurfaceHairScript.COLOR_CALICO:
		return body_color(color)
	if point.z < HEAD_CENTER.z + HEAD_RADII_M.z and point.y > 0.318:
		if point.x < -0.018:
			return black
		return ginger if point.x > 0.03 else body_color(color)
	if point.z > -0.1 and point.z < 0.07 and point.x > -0.03 and point.y > 0.19:
		return ginger
	if point.z > 0.09 and point.z < 0.2 and point.x < 0.01 and point.y > 0.15:
		return black
	return ginger if point.z > 0.215 else body_color(color)
