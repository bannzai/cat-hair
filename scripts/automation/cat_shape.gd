class_name CatShape
extends RefCounted
## 頭が大きく丸い模型調の猫の、体 (頭・胴・耳・尻尾)・脚・顔のメッシュを作る。足元が原点で、-Z が顔の向き。
## 色は頂点の色に焼き込み、頂点の色の不透明度に毛並みの長さの割合 (FurShells) を入れる。毛の色ごとに 1 回だけ作って使い回す。
## 顔・耳・脚の寸法は、猫の寄りの撮影 (make screenshot) を見て、丸い顔の猫の絵 (MansionDecor) に近づくように決めた値。

## 面ごとの毛の型 (毛の色の id)
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")
## 頭の中心と、横・縦・前後の半径 (m)。胴の幅より頭の幅を広くし、丸い顔の猫の絵 (MansionDecor) と比率をそろえる
const HEAD_CENTER: Vector3 = Vector3(0.0, 0.305, -0.205)
const HEAD_RADII_M: Vector3 = Vector3(0.122, 0.105, 0.100)
## 口元のふくらみの中心 (片側) と半径 (m)
const MUZZLE_CENTER: Vector3 = Vector3(0.022, 0.268, -0.298)
const MUZZLE_RADII_M: Vector3 = Vector3(0.030, 0.024, 0.022)
## 胴の背骨に沿った断面 (胸から尻へ)。[断面の中心 (局所の Y・Z), 横の半径・縦の半径 (m)]。胸より尻を太くした短い胴
const SPINE: Array[Array] = [
	[Vector2(0.200, -0.155), Vector2(0.0, 0.0)],
	[Vector2(0.200, -0.150), Vector2(0.045, 0.045)],
	[Vector2(0.198, -0.130), Vector2(0.072, 0.075)],
	[Vector2(0.195, -0.090), Vector2(0.088, 0.092)],
	[Vector2(0.186, -0.020), Vector2(0.094, 0.098)],
	[Vector2(0.183, 0.060), Vector2(0.100, 0.100)],
	[Vector2(0.183, 0.130), Vector2(0.098, 0.099)],
	[Vector2(0.184, 0.175), Vector2(0.078, 0.082)],
	[Vector2(0.185, 0.200), Vector2(0.050, 0.052)],
	[Vector2(0.185, 0.212), Vector2(0.0, 0.0)],
]
## 背骨と尻尾の断面の間を分ける数。撮影で輪郭が角張って見えない数
const SPINE_SMOOTH_STEPS: int = 3
## 尻尾の通る点 (局所の X は 0)。付け根を尻の中に埋め、後ろへ出てから上へ反らせる
const TAIL_PATH: Array[Vector3] = [
	Vector3(0.0, 0.215, 0.160),
	Vector3(0.0, 0.232, 0.225),
	Vector3(0.0, 0.275, 0.280),
	Vector3(0.0, 0.340, 0.305),
	Vector3(0.0, 0.400, 0.295),
	Vector3(0.0, 0.420, 0.283),
	Vector3(0.0, 0.428, 0.277),
]
## 尻尾の付け根と先の半径 (m)。先まで太いままの、ぬいぐるみのような尻尾
const TAIL_RADIUS_M: Vector2 = Vector2(0.026, 0.023)
## 耳の付け根の中心 (片側。反対の耳は X を反転する)
const EAR_BASE: Vector3 = Vector3(0.068, 0.378, -0.200)
## 耳の付け根の横と前後の半径 (m)
const EAR_BASE_RADIUS_M: Vector2 = Vector2(0.044, 0.022)
## 耳の高さ (m)
const EAR_HEIGHT_M: float = 0.078
## 耳を外へ傾ける角度 (度)
const EAR_TILT_DEG: float = 20.0
## 脚の付け根の位置 (片側の X と Z) と付け根の半径 (m)。後ろ脚は腿を太くする
const LEGS: Array[Dictionary] = [
	{"x": 0.050, "z": -0.085, "top_y": 0.125, "top_radius": 0.038},
	{"x": 0.055, "z": 0.115, "top_y": 0.125, "top_radius": 0.046},
]
## 脚の先 (足首) の半径 (m)
const LEG_BOTTOM_RADIUS_M: float = 0.029
## 丸い足先の半径 (m)
const PAW_RADIUS_M: float = 0.034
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
		var tool: SurfaceTool = SweptMesh.begin()
		var paint: Callable = _paint_for(color)
		var centers: Array[Vector3] = []
		var radii: Array[Vector2] = []
		for section: Array in SPINE:
			var center: Vector2 = section[0]
			centers.append(Vector3(0.0, center.x, center.y))
			radii.append(section[1])
		var spine: Array = SweptMesh.smoothed(centers, radii, SPINE_SMOOTH_STEPS)
		SweptMesh.sweep(tool, spine[0], spine[1], paint)
		_add_ball(tool, HEAD_CENTER, HEAD_RADII_M, paint)
		var tail_radii: Array[Vector2] = []
		for index: int in range(TAIL_PATH.size()):
			var radius: float = lerpf(
				TAIL_RADIUS_M.x, TAIL_RADIUS_M.y, float(index) / float(TAIL_PATH.size() - 1)
			)
			tail_radii.append(Vector2(radius, radius))
		tail_radii[-2] *= 0.75
		tail_radii[-1] = Vector2.ZERO
		var tail: Array = SweptMesh.smoothed(TAIL_PATH, tail_radii, SPINE_SMOOTH_STEPS)
		SweptMesh.sweep(tool, tail[0], tail[1], paint)
		var muzzle_color: Color = _muzzle_color(color)
		for side: float in [-1.0, 1.0]:
			_add_ball(
				tool, MUZZLE_CENTER * Vector3(side, 1.0, 1.0), MUZZLE_RADII_M,
				func(_point: Vector3) -> Color: return muzzle_color
			)
			# 耳の外側の毛は、桃色の内側へ突き抜けない短さにする
			_add_ear(
				tool, side, 1.0, Vector3.ZERO,
				func(point: Vector3) -> Color: return Color(_coat_color(color, point), 0.25)
			)
			# 耳の内側は、外側より一回り小さい桃色の耳を少し前に重ねる
			_add_ear(
				tool, side, 0.68, Vector3(0.0, 0.006, -0.012),
				func(_point: Vector3) -> Color: return Color(ModelMaterials.PALETTE[&"rose"], 0.1)
			)
		# 粗さは毛並みの層 (FurShells) とそろえ、毛の隙間の地肌が光らないようにする
		_body_meshes[color] = SweptMesh.finish(tool, 0.95)
	return _body_meshes[color]


## 毛の色 color の猫の 4 本の脚 (付け根は胴の中に埋め、足先は床に着く丸い形) のメッシュ
static func leg_mesh(color: StringName) -> ArrayMesh:
	if not _leg_meshes.has(color):
		var tool: SurfaceTool = SweptMesh.begin()
		var leg_color: Color = body_color(color)
		var paint: Callable = func(point: Vector3) -> Color:
			# 足先の毛は短くし、床の下へ毛が突き抜けないようにする
			return Color(leg_color, lerpf(0.15, 0.7, smoothstep(0.01, 0.07, point.y)))
		for leg: Dictionary in LEGS:
			for side: float in [-1.0, 1.0]:
				var x: float = side * float(leg["x"])
				var z: float = float(leg["z"])
				var top_radius: float = float(leg["top_radius"])
				var centers: Array[Vector3] = [
					Vector3(x, float(leg["top_y"]) + top_radius, z),
					Vector3(x, float(leg["top_y"]), z),
					Vector3(x, 0.075, z),
					Vector3(x, 0.050, z - 0.002),
					Vector3(x, 0.030, z - 0.010),
					Vector3(x, 0.010, z - 0.012),
					Vector3(x, 0.0, z - 0.012),
				]
				var radii: Array[Vector2] = [
					Vector2.ZERO,
					Vector2(top_radius, top_radius * 1.15),
					Vector2(LEG_BOTTOM_RADIUS_M * 1.1, LEG_BOTTOM_RADIUS_M * 1.15),
					Vector2(LEG_BOTTOM_RADIUS_M, LEG_BOTTOM_RADIUS_M),
					Vector2(PAW_RADIUS_M, PAW_RADIUS_M * 1.2),
					Vector2(PAW_RADIUS_M * 0.85, PAW_RADIUS_M * 1.05),
					Vector2.ZERO,
				]
				SweptMesh.sweep(tool, centers, radii, paint)
		_leg_meshes[color] = SweptMesh.finish(tool, 0.95)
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


## 背骨の断面 (SPINE) の、局所の Z = z での断面の中心の高さと半径。[中心の Y, 横と縦の半径]
static func spine_section_at(z: float) -> Array:
	for index: int in range(SPINE.size() - 1):
		var near: Vector2 = SPINE[index][0]
		var far: Vector2 = SPINE[index + 1][0]
		if z >= near.y and z <= far.y:
			var weight: float = inverse_lerp(near.y, far.y, z)
			return [
				lerpf(near.x, far.x, weight),
				(SPINE[index][1] as Vector2).lerp(SPINE[index + 1][1], weight),
			]
	return [0.0, Vector2.ZERO]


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


## 前後の軸 (Z) に沿って断面を掃いた、つぶれた球を足す
static func _add_ball(
	tool: SurfaceTool, center: Vector3, ball_radii: Vector3, paint: Callable
) -> void:
	var centers: Array[Vector3] = []
	var radii: Array[Vector2] = []
	for ring: int in range(17):
		var angle: float = PI * float(ring) / 16.0
		centers.append(center + Vector3(0.0, 0.0, -cos(angle) * ball_radii.z))
		radii.append(Vector2(ball_radii.x, ball_radii.y) * sin(angle))
	SweptMesh.sweep(tool, centers, radii, paint)


## 片側 side (-1 は左・1 は右) の耳を、大きさ scale で足す。shift は耳全体をずらす量 (m)
static func _add_ear(
	tool: SurfaceTool, side: float, scale: float, shift: Vector3, paint: Callable
) -> void:
	var tilt: Basis = Basis(Vector3.BACK, deg_to_rad(-side * EAR_TILT_DEG))
	var base: Vector3 = Vector3(side * EAR_BASE.x, EAR_BASE.y, EAR_BASE.z) + shift
	var centers: Array[Vector3] = []
	var radii: Array[Vector2] = []
	# [耳の高さに対する比率, 付け根の半径に対する比率]。先を丸める
	for ring: Vector2 in [
		Vector2(-0.2, 0.9), Vector2(0.0, 1.0), Vector2(0.45, 0.68), Vector2(0.8, 0.34),
		Vector2(0.95, 0.17), Vector2(1.0, 0.0),
	]:
		centers.append(base + tilt * Vector3(0.0, EAR_HEIGHT_M * scale * ring.x, 0.0))
		radii.append(EAR_BASE_RADIUS_M * scale * ring.y)
	SweptMesh.sweep(tool, centers, radii, paint)


## 口元の色。黒猫は体より少し明るい灰色、ほかは生成り。毛並みは口の線が埋もれない短さにする
static func _muzzle_color(color: StringName) -> Color:
	if color == SurfaceHairScript.COLOR_BLACK:
		return Color(body_color(color).lerp(ModelMaterials.PALETTE[&"gray_fur"], 0.45), 0.1)
	return Color((ModelMaterials.PALETTE[&"white_fur"] as Color).lightened(0.12), 0.1)


## 毛の色 color の体の頂点の色の決め方 (位置 -> 色と毛並みの長さ)。顔の前は目と口が埋もれないよう毛を短くする
static func _paint_for(color: StringName) -> Callable:
	return func(point: Vector3) -> Color:
		var length: float = 1.0
		if point.z < HEAD_CENTER.z + HEAD_RADII_M.z and point.y > HEAD_CENTER.y - HEAD_RADII_M.y:
			length = lerpf(0.18, 0.75, smoothstep(-0.29, -0.2, point.z))
		return Color(_coat_color(color, point), length)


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
