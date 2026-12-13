class_name SweptMesh
extends RefCounted
## 中心の並びに沿って楕円の断面を掃いた筒をつないで、1 つのメッシュを作る (猫の体・掃除ロボット・上着の肩・ハンガー・
## ニットの折り返しなど、基本形を重ねると継ぎ目が見える自作の形に使う。issue #147)。頂点の色を albedo に使う。

## 楕円の断面の頂点の数。撮影で猫の胴の輪郭と掃除ロボットの円が角張って見えない数
const RING_SEGMENTS: int = 20
## SurfaceTool に足した頂点の数を持たせる meta の名前 (SurfaceTool は足した数を返さず、次の筒の頂点の添字を決めるため)
const VERTEX_COUNT_META: StringName = &"swept_mesh_vertex_count"
## 呼び出し側が material_override で材質を差し替えるメッシュ (屋敷の物・掃除ロボット) の finish に渡す粗さ。
## 描画には使われないため、StandardMaterial3D の既定の粗さ 1.0 にそろえる
const OVERRIDDEN_ROUGHNESS: float = 1.0


## 三角形を足し始めた SurfaceTool
static func begin() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_meta(VERTEX_COUNT_META, 0)
	return tool


## 中心の並び centers に沿って、半径 radii (横・縦) の楕円の断面を掃いた筒を tool に足す。
## 端に蓋は足さないため、閉じる端は呼び出し側が半径 0 の断面を渡す (渡さない端は開いたまま)。断面の横の向きは reference (既定は局所の X) を進む向きに直交させた向き、縦の向きは
## 進む向きと横の向きに直交する向き。進む向きが reference と平行になる筒 (X に沿う棒) には別の reference を渡す
## (渡し忘れても、平行に近い所は別の向きを基準にする)。
## 頂点の色は paint (頂点の位置 -> 色) で決める。三角形は Godot の表の面の向き (時計回り) で並べる
static func sweep(
	tool: SurfaceTool, centers: Array[Vector3], radii: Array[Vector2], paint: Callable,
	reference: Vector3 = Vector3.RIGHT,
) -> void:
	var first_index: int = int(tool.get_meta(VERTEX_COUNT_META, 0))
	for ring: int in range(centers.size()):
		var tangent: Vector3 = (
			centers[mini(ring + 1, centers.size() - 1)] - centers[maxi(ring - 1, 0)]
		).normalized()
		# 進む向きが基準とほぼ平行な所 (針金の曲がり目) では、別の向きを基準にする。円の断面ではねじれが見えない
		var basis_hint: Vector3 = reference
		if absf(tangent.dot(reference)) > 0.95:
			basis_hint = Vector3.UP if absf(reference.dot(Vector3.UP)) < 0.5 else Vector3.RIGHT
		var side: Vector3 = (basis_hint - tangent * tangent.dot(basis_hint)).normalized()
		var up: Vector3 = tangent.cross(side)
		for segment: int in range(RING_SEGMENTS):
			var angle: float = TAU * float(segment) / float(RING_SEGMENTS)
			var point: Vector3 = (
				centers[ring] + side * radii[ring].x * cos(angle) + up * radii[ring].y * sin(angle)
			)
			tool.set_color(paint.call(point))
			tool.add_vertex(point)
	for ring: int in range(centers.size() - 1):
		for segment: int in range(RING_SEGMENTS):
			var a: int = first_index + ring * RING_SEGMENTS + segment
			var b: int = first_index + ring * RING_SEGMENTS + (segment + 1) % RING_SEGMENTS
			var c: int = b + RING_SEGMENTS
			var d: int = a + RING_SEGMENTS
			for index: int in [a, c, b, a, d, c]:
				tool.add_index(index)
	tool.set_meta(VERTEX_COUNT_META, first_index + centers.size() * RING_SEGMENTS)


## 回転体 (局所の Y を軸にした円の断面) を tool に足す。profile は下から上への [高さ, 半径] (Vector2(高さ, 半径)) の並び
static func lathe(
	tool: SurfaceTool, origin: Vector3, profile: Array[Vector2], paint: Callable
) -> void:
	var centers: Array[Vector3] = []
	var radii: Array[Vector2] = []
	for point: Vector2 in profile:
		centers.append(origin + Vector3.UP * point.x)
		radii.append(Vector2(point.y, point.y))
	sweep(tool, centers, radii, paint)


## 中心の並び centers と半径 radii の各区間を、通る点を変えずに steps 個に分けて滑らかにつないだ並び
## ([中心の並び, 半径の並び])。断面の数が少ない所で輪郭が角張って見えないようにする (Catmull-Rom の補間)。
## 空の並びには空の並びを返す
static func smoothed(centers: Array[Vector3], radii: Array[Vector2], steps: int) -> Array:
	var out_centers: Array[Vector3] = []
	var out_radii: Array[Vector2] = []
	if centers.is_empty():
		return [out_centers, out_radii]
	var last: int = centers.size() - 1
	for index: int in range(last):
		var p0: int = maxi(index - 1, 0)
		var p3: int = mini(index + 2, last)
		for step: int in range(steps):
			var t: float = float(step) / float(steps)
			out_centers.append(_catmull_rom(
				centers[p0], centers[index], centers[index + 1], centers[p3], t
			))
			var radius: Vector3 = _catmull_rom(
				Vector3(radii[p0].x, radii[p0].y, 0.0), Vector3(radii[index].x, radii[index].y, 0.0),
				Vector3(radii[index + 1].x, radii[index + 1].y, 0.0),
				Vector3(radii[p3].x, radii[p3].y, 0.0), t,
			)
			out_radii.append(Vector2(maxf(radius.x, 0.0), maxf(radius.y, 0.0)))
	out_centers.append(centers[last])
	out_radii.append(radii[last])
	return [out_centers, out_radii]


## 隣り合う三角形で共有する頂点の法線をならし、頂点の色を albedo に使う粗さ roughness の材質を付けてメッシュにする。
## 頂点の色は材質の albedo と同じ sRGB の値で書くため、sRGB として読ませる (読ませないと黒猫が灰色に見えた)
static func finish(tool: SurfaceTool, roughness: float) -> ArrayMesh:
	tool.generate_normals()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	tool.set_material(material)
	return tool.commit()


## p1 から p2 への区間の、割合 t の点 (p0 と p3 は前後の点。Catmull-Rom の補間)
static func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	return p1.cubic_interpolate(p2, p0, p3, t)
