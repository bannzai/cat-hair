class_name CatShape
extends RefCounted
## 猫の体 (頭から尻までつながった胴・耳・尻尾) と脚のメッシュを作る。足元が原点で、-Z が顔の向き。
## 形は背骨に沿って楕円の断面を掃いて (SweptMesh) 作り、頭・胴・尻の継ぎ目が見えない 1 つの面にする (issue #147。基本形を
## 重ねた猫は継ぎ目と球の頭で猫に見えなかった)。色は頂点の色に焼き込み、毛の色ごとに 1 回だけ作って使い回す。

## 面ごとの毛の型 (毛の色の id)
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")
## 背骨に沿った断面 (鼻先から尻へ)。[断面の中心 (局所の Y・Z), 横の半径・縦の半径 (m)]。
## 家猫の寸法 (頭の幅 9 cm 前後・胴の長さ 45 cm 前後・肩の高さ 25 cm 前後) を見当にし、頬を横に張らせ、首を細く
## 絞り、胸から尻へ太くして、横から見て猫の輪郭になる値を撮影で確かめて決めた
const SPINE: Array[Array] = [
	[Vector2(0.285, -0.292), Vector2(0.0, 0.0)],
	[Vector2(0.285, -0.289), Vector2(0.028, 0.022)],
	[Vector2(0.290, -0.279), Vector2(0.048, 0.042)],
	[Vector2(0.296, -0.262), Vector2(0.068, 0.064)],
	[Vector2(0.300, -0.238), Vector2(0.080, 0.076)],
	[Vector2(0.302, -0.210), Vector2(0.076, 0.077)],
	[Vector2(0.285, -0.184), Vector2(0.058, 0.064)],
	[Vector2(0.258, -0.150), Vector2(0.066, 0.080)],
	[Vector2(0.236, -0.105), Vector2(0.082, 0.092)],
	[Vector2(0.226, -0.040), Vector2(0.090, 0.095)],
	[Vector2(0.226, 0.040), Vector2(0.088, 0.093)],
	[Vector2(0.230, 0.120), Vector2(0.092, 0.096)],
	[Vector2(0.232, 0.180), Vector2(0.082, 0.086)],
	[Vector2(0.232, 0.218), Vector2(0.056, 0.060)],
	[Vector2(0.232, 0.238), Vector2(0.0, 0.0)],
]
## 背骨と尻尾の断面の間を分ける数。断面を 2〜3 cm おきに置いた頭と首が、撮影で角張って見えない数
const SPINE_SMOOTH_STEPS: int = 3
## 尻尾の通る点 (局所の X は 0)。付け根を尻の上に埋め、後ろへ出てから上へ反らせる
const TAIL_PATH: Array[Vector3] = [
	Vector3(0.0, 0.262, 0.190),
	Vector3(0.0, 0.272, 0.260),
	Vector3(0.0, 0.312, 0.325),
	Vector3(0.0, 0.390, 0.365),
	Vector3(0.0, 0.470, 0.360),
	Vector3(0.0, 0.520, 0.335),
]
## 尻尾の付け根と先の半径 (m)。家猫の尻尾の付け根の太さ 4〜5 cm の見当で、先は撮影で棒に見えない細さまで絞った
const TAIL_RADIUS_M: Vector2 = Vector2(0.024, 0.013)
## 耳の付け根の中心 (片側。反対の耳は X を反転する)・付け根の横と前後の半径・高さ (m)・外への傾き (度)
const EAR_BASE: Vector3 = Vector3(0.042, 0.362, -0.222)
## 耳の付け根の横と前後の半径 (m)
const EAR_BASE_RADIUS_M: Vector2 = Vector2(0.032, 0.016)
## 耳の高さ (m)。家猫の耳の高さ 5〜6 cm の見当
const EAR_HEIGHT_M: float = 0.06
## 耳を外へ傾ける角度 (度)。正面の撮影で耳が真上に立たず、猫の頭の三角の輪郭に見える角度
const EAR_TILT_DEG: float = 22.0
## 脚の付け根の位置 (片側の X と Z) と付け根の半径 (m)。前脚は細く、後ろ脚は腿を太くする
const LEGS: Array[Dictionary] = [
	{"x": 0.048, "z": -0.110, "top_y": 0.215, "top_radius": 0.030},
	{"x": 0.050, "z": 0.135, "top_y": 0.215, "top_radius": 0.042},
]
## 脚の先 (足首) の半径 (m)。家猫の足首の太さ 3〜4 cm の見当
const LEG_BOTTOM_RADIUS_M: float = 0.017
## 足先の高さの中心 (m)。床に着く丸い足先の半径と同じ
const PAW_RADIUS_M: float = 0.021
## 目と鼻の形を置く高さ (局所の Y) と、目の左右の間隔の半分 (m)
const EYE_Y_M: float = 0.309
## 目の左右の間隔の半分 (m)
const EYE_HALF_SPAN_M: float = 0.032
## 目の半径 (m)。家猫の目の径 2.5 cm 前後の見当
const EYE_RADIUS_M: float = 0.013
## 目の球の中心を顔の面 (face_surface_z) から奥へ下げる量 (m)。半径 13 mm のうち前の 5 mm だけを出し、目が頭から
## 飛び出して見えない量
const EYE_DEPTH_M: float = 0.008
## 鼻の高さ (m)
const NOSE_Y_M: float = 0.289
## 鼻の半径 (m)。家猫の鼻の幅 1.5 cm 前後の見当
const NOSE_RADIUS_M: float = 0.008
## 鼻の球の中心を顔の面から奥へ下げる量 (m。負は前へ出す)。顔の面は鼻の高さより目の高さの方が前に出るため、鼻の前の端が
## 目の前の端より前に来るよう、鼻は半分より多くを面の前に出す
const NOSE_DEPTH_M: float = -0.001
## 耳の内側の色 (薄い桃色)
const INNER_EAR_COLOR: Color = Color(0.86, 0.6, 0.6)
## 毛の色ごとの体の色。白・黒は毛の色そのもの、三毛は白地に茶と黒のぶち
const BODY_COLORS: Dictionary = {
	SurfaceHairScript.COLOR_WHITE: Color(0.93, 0.92, 0.88),
	SurfaceHairScript.COLOR_BLACK: Color(0.09, 0.08, 0.08),
	SurfaceHairScript.COLOR_CALICO: Color(0.95, 0.93, 0.88),
}
## 三毛猫のぶちの色 (茶・黒)
const CALICO_PATCH_COLORS: Array[Color] = [Color(0.82, 0.47, 0.18), Color(0.12, 0.1, 0.09)]
## 目の色。白と三毛は黄緑、黒猫は暗い体の上で見える黄色
const EYE_COLORS: Dictionary = {
	SurfaceHairScript.COLOR_WHITE: Color(0.45, 0.62, 0.25),
	SurfaceHairScript.COLOR_BLACK: Color(0.85, 0.7, 0.15),
	SurfaceHairScript.COLOR_CALICO: Color(0.45, 0.62, 0.25),
}
## 毛の色 -> 作った体のメッシュ
static var _body_meshes: Dictionary = {}
## 毛の色 -> 作った脚のメッシュ
static var _leg_meshes: Dictionary = {}
## 顔の面の位置を求めるための、体のメッシュの三角形 (face_surface_z が初めて呼ばれた時に作る)
static var _body_triangles: TriangleMesh = null


## 毛の色 color の猫の体 (頭から尻・耳・尻尾) のメッシュ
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
		var tail_radii: Array[Vector2] = []
		for index: int in range(TAIL_PATH.size()):
			var radius: float = lerpf(
				TAIL_RADIUS_M.x, TAIL_RADIUS_M.y, float(index) / float(TAIL_PATH.size() - 1)
			)
			tail_radii.append(Vector2(radius, radius))
		tail_radii[-1] = Vector2.ZERO
		var tail: Array = SweptMesh.smoothed(TAIL_PATH, tail_radii, SPINE_SMOOTH_STEPS)
		SweptMesh.sweep(tool, tail[0], tail[1], paint)
		var body_color: Color = BODY_COLORS.get(color, Color.WHITE)
		for side: float in [-1.0, 1.0]:
			_add_ear(tool, side, 1.0, Vector3.ZERO, func(_point: Vector3) -> Color: return body_color)
			# 耳の内側は、外側より一回り小さい桃色の耳を少し前に重ねる
			_add_ear(
				tool, side, 0.72, Vector3(0.0, 0.004, -0.006),
				func(_point: Vector3) -> Color: return INNER_EAR_COLOR
			)
		# 粗さ 0.85 は、毛並みが艶で白く光らず、写実の部屋の布の家具 (ソファ) と並んで浮かない見当
		_body_meshes[color] = SweptMesh.finish(tool, 0.85)
	return _body_meshes[color]


## 毛の色 color の猫の 4 本の脚 (付け根は胴の中に埋め、足先は床に着く丸い形) のメッシュ
static func leg_mesh(color: StringName) -> ArrayMesh:
	if not _leg_meshes.has(color):
		var tool: SurfaceTool = SweptMesh.begin()
		var body_color: Color = BODY_COLORS.get(color, Color.WHITE)
		var paint: Callable = func(_point: Vector3) -> Color: return body_color
		for leg: Dictionary in LEGS:
			for side: float in [-1.0, 1.0]:
				var x: float = side * float(leg["x"])
				var z: float = float(leg["z"])
				var top_radius: float = float(leg["top_radius"])
				var centers: Array[Vector3] = [
					Vector3(x, float(leg["top_y"]) + top_radius, z),
					Vector3(x, float(leg["top_y"]), z),
					Vector3(x, 0.10, z),
					Vector3(x, PAW_RADIUS_M * 1.6, z),
					Vector3(x, PAW_RADIUS_M, z - 0.008),
					Vector3(x, PAW_RADIUS_M * 0.25, z - 0.012),
					Vector3(x, 0.0, z - 0.012),
				]
				var radii: Array[Vector2] = [
					Vector2.ZERO,
					Vector2(top_radius, top_radius * 1.25),
					Vector2(LEG_BOTTOM_RADIUS_M * 1.2, LEG_BOTTOM_RADIUS_M * 1.3),
					Vector2(LEG_BOTTOM_RADIUS_M, LEG_BOTTOM_RADIUS_M),
					Vector2(PAW_RADIUS_M, PAW_RADIUS_M * 1.25),
					Vector2(PAW_RADIUS_M * 0.85, PAW_RADIUS_M * 1.1),
					Vector2.ZERO,
				]
				SweptMesh.sweep(tool, centers, radii, paint)
		# 粗さは胴と同じ毛並み (body_mesh の値の根拠)
		_leg_meshes[color] = SweptMesh.finish(tool, 0.85)
	return _leg_meshes[color]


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


## 顔の前 (-Z) から見て、横 x・高さ y の点が体のメッシュ (body_mesh) の面に出る Z (面の最も前の点)。体に当たらなければ INF。
## 断面を滑らかにつなぎ進む向きに傾けて掃いた面は、SPINE の断面を直線でつないだ楕円より前に出るため、作ったメッシュに当てて求める
static func face_surface_z(x: float, y: float) -> float:
	if _body_triangles == null:
		# 形は毛の色によらず同じで、色は頂点の色だけが違う
		_body_triangles = body_mesh(SurfaceHairScript.COLOR_WHITE).generate_triangle_mesh()
	var hit: Dictionary = _body_triangles.intersect_ray(Vector3(x, y, -1.0), Vector3.BACK)
	return INF if hit.is_empty() else (hit["position"] as Vector3).z


## 片側 side (-1 は左・1 は右) の耳を、大きさ scale で足す。shift は耳全体をずらす量 (m)
static func _add_ear(
	tool: SurfaceTool, side: float, scale: float, shift: Vector3, paint: Callable
) -> void:
	var tilt: Basis = Basis(Vector3.BACK, deg_to_rad(-side * EAR_TILT_DEG))
	var base: Vector3 = Vector3(side * EAR_BASE.x, EAR_BASE.y, EAR_BASE.z) + shift
	var centers: Array[Vector3] = [
		base + tilt * Vector3(0.0, -0.012, 0.0),
		base,
		base + tilt * Vector3(0.0, EAR_HEIGHT_M * scale, 0.0),
	]
	var radii: Array[Vector2] = [
		EAR_BASE_RADIUS_M * scale * 0.8, EAR_BASE_RADIUS_M * scale, Vector2.ZERO,
	]
	SweptMesh.sweep(tool, centers, radii, paint)


## 毛の色 color の体の頂点の色の決め方 (位置 -> 色)。三毛猫は背の右・頭の左上・尻の左と、尻から後ろ (尻尾の側) にぶちを置く
static func _paint_for(color: StringName) -> Callable:
	var body_color: Color = BODY_COLORS.get(color, Color.WHITE)
	if color != SurfaceHairScript.COLOR_CALICO:
		return func(_point: Vector3) -> Color: return body_color
	return func(point: Vector3) -> Color:
		if point.y > 0.24 and point.x > -0.02 and point.z > -0.12 and point.z < 0.1:
			return CALICO_PATCH_COLORS[0]
		if point.z < -0.19 and point.x < 0.01 and point.y > 0.3:
			return CALICO_PATCH_COLORS[1]
		if point.z > 0.12 and point.x < 0.0 and point.y > 0.2:
			return CALICO_PATCH_COLORS[1]
		if point.z > 0.24:
			return CALICO_PATCH_COLORS[0]
		return body_color
