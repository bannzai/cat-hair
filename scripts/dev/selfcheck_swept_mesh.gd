extends RefCounted
## 断面を掃いてメッシュを作る SweptMesh の境界の検証 (issue #152)。空の並び・断面 1 つの掃き方、進む向きが断面の
## 基準の向きと平行に近い所の断面の向き、回転体の断面の高さと半径、滑らかにした並びの点の数・通る点・負の半径。

## 頂点の位置の比較に使う誤差 (m)。単精度の浮動小数の計算の誤差より大きく、形の寸法 (mm) より十分小さい
const POSITION_TOLERANCE_M: float = 1e-5
## 検証で掃く断面の半径 (m)。誤差 POSITION_TOLERANCE_M より十分大きければよく、猫の胴ほどの太さにした
const SECTION_RADIUS_M: float = 0.1


## 検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	_check_empty_sweep(checker)
	_check_single_section(checker)
	_check_reference_threshold(checker)
	_check_lathe(checker)
	_check_smoothed(checker)


## 空の並びを掃くと頂点も三角形も足さず、後から足す筒の三角形が自分の頂点を指すこと
static func _check_empty_sweep(checker: SceneTree) -> void:
	var tool: SurfaceTool = SweptMesh.begin()
	SweptMesh.sweep(tool, [] as Array[Vector3], [] as Array[Vector2], _paint())
	checker._check(int(tool.get_meta(SweptMesh.VERTEX_COUNT_META)) == 0,
		"空の並びを掃いても頂点の数が 0 のまま (実際: %d)" % int(tool.get_meta(SweptMesh.VERTEX_COUNT_META)))
	_add_tube(tool)
	_check_tube_after(checker, tool.commit_to_arrays(), 0, "空の並び")


## 断面 1 つの並びは、頂点を 1 周分だけ足して三角形を足さず、後から足す筒の三角形がその後ろの頂点を指すこと
static func _check_single_section(checker: SceneTree) -> void:
	var tool: SurfaceTool = SweptMesh.begin()
	SweptMesh.sweep(
		tool, [Vector3(5.0, 0.0, 0.0)] as Array[Vector3],
		[Vector2(SECTION_RADIUS_M, SECTION_RADIUS_M)] as Array[Vector2], _paint(),
	)
	checker._check(int(tool.get_meta(SweptMesh.VERTEX_COUNT_META)) == SweptMesh.RING_SEGMENTS,
		"断面 1 つを掃くと頂点の数が 1 周分 (%d) (実際: %d)"
		% [SweptMesh.RING_SEGMENTS, int(tool.get_meta(SweptMesh.VERTEX_COUNT_META))])
	_add_tube(tool)
	_check_tube_after(checker, tool.commit_to_arrays(), SweptMesh.RING_SEGMENTS, "断面 1 つ")


## 進む向きと基準の向き (局所の X) の内積が 0.94 の所は基準を進む向きに直交させた向き、0.96 と 1.0 (平行) の所は
## 上向きを断面の横の向きにし、どの断面も中心から半径の距離で進む向きに直交する円になること
static func _check_reference_threshold(checker: SceneTree) -> void:
	for alignment: float in [0.94, 0.96, 1.0]:
		var tangent: Vector3 = Vector3(alignment, 0.0, sqrt(1.0 - alignment * alignment))
		var tool: SurfaceTool = SweptMesh.begin()
		SweptMesh.sweep(
			tool, [Vector3.ZERO, tangent] as Array[Vector3],
			[Vector2(SECTION_RADIUS_M, SECTION_RADIUS_M), Vector2(SECTION_RADIUS_M, SECTION_RADIUS_M)]
			as Array[Vector2],
			_paint(),
		)
		var vertices: PackedVector3Array = tool.commit_to_arrays()[Mesh.ARRAY_VERTEX]
		# 角度 0 の頂点は中心から断面の横の向きにある。0.94 は基準 (X) を進む向きに直交させた向き (XZ の面の中)、
		# 0.96 と 1.0 は上向き
		var expected_side: Vector3 = (
			(Vector3.RIGHT - tangent * alignment).normalized() if alignment < 0.95 else Vector3.UP
		)
		checker._check(
			vertices[0].distance_to(expected_side * SECTION_RADIUS_M) < POSITION_TOLERANCE_M,
			"基準との内積 %.2f の断面の横の向きが %s (実際の角度 0 の頂点: %s)"
			% [alignment, expected_side, vertices[0]],
		)
		var round_section: bool = true
		for segment: int in range(SweptMesh.RING_SEGMENTS):
			round_section = (
				round_section
				and absf(vertices[segment].dot(tangent)) < POSITION_TOLERANCE_M
				and absf(vertices[segment].length() - SECTION_RADIUS_M) < POSITION_TOLERANCE_M
			)
		checker._check(round_section,
			"基準との内積 %.2f の断面が、進む向きに直交する半径 %.2f m の円" % [alignment, SECTION_RADIUS_M])


## 回転体の各断面が、原点の上の高さ・半径どおりの水平な円になり、半径 0 の断面が 1 点に閉じること
static func _check_lathe(checker: SceneTree) -> void:
	var origin: Vector3 = Vector3(1.0, 2.0, 3.0)
	var profile: Array[Vector2] = [Vector2(0.0, 0.1), Vector2(0.2, 0.05), Vector2(0.3, 0.0)]
	var tool: SurfaceTool = SweptMesh.begin()
	SweptMesh.lathe(tool, origin, profile, _paint())
	var vertices: PackedVector3Array = tool.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	checker._check(vertices.size() == profile.size() * SweptMesh.RING_SEGMENTS,
		"回転体の頂点の数が断面 %d 個分 (実際: %d)" % [profile.size(), vertices.size()])
	for ring: int in range(profile.size()):
		var on_profile: bool = true
		for segment: int in range(SweptMesh.RING_SEGMENTS):
			var vertex: Vector3 = vertices[ring * SweptMesh.RING_SEGMENTS + segment]
			on_profile = (
				on_profile
				and absf(vertex.y - (origin.y + profile[ring].x)) < POSITION_TOLERANCE_M
				and absf(Vector2(vertex.x - origin.x, vertex.z - origin.z).length() - profile[ring].y)
				< POSITION_TOLERANCE_M
			)
		checker._check(on_profile,
			"回転体の断面 %d が高さ %.2f m・半径 %.2f m の水平な円" % [ring, profile[ring].x, profile[ring].y])


## 滑らかにした並びが、区間ごとに steps 個の点と最後の点を持ち、元の点をそのまま通り、行き過ぎて負になる半径を 0 にすること。
## 点 1 つの並びはその点だけ、空の並びは空を返すこと
static func _check_smoothed(checker: SceneTree) -> void:
	var centers: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(1.0, 1.0, 0.0), Vector3(2.0, 1.0, 0.0),
	]
	# 両端が太く中の 2 点が 0 の半径。Catmull-Rom の補間は中の区間の真ん中で -0.125 倍まで行き過ぎる
	var radii: Array[Vector2] = [Vector2.ONE, Vector2.ZERO, Vector2.ZERO, Vector2.ONE]
	var steps: int = 2
	var smoothed: Array = SweptMesh.smoothed(centers, radii, steps)
	var out_centers: Array[Vector3] = smoothed[0]
	var out_radii: Array[Vector2] = smoothed[1]
	var expected_count: int = (centers.size() - 1) * steps + 1
	checker._check(out_centers.size() == expected_count and out_radii.size() == expected_count,
		"点 %d 個を区間ごとに %d 個に分けると %d 個 (実際: 中心 %d・半径 %d)"
		% [centers.size(), steps, expected_count, out_centers.size(), out_radii.size()])
	if out_centers.size() != expected_count or out_radii.size() != expected_count:
		return
	for index: int in range(centers.size()):
		checker._check(
			out_centers[index * steps].distance_to(centers[index]) < POSITION_TOLERANCE_M
			and out_radii[index * steps].distance_to(radii[index]) < POSITION_TOLERANCE_M,
			"滑らかにした並びが元の点 %d をそのまま通る (実際: %s・%s)"
			% [index, out_centers[index * steps], out_radii[index * steps]],
		)
	# 区間を 2 つに分けるため、中の区間 (元の点 1 から 2) の真ん中は元の点 1 の次の点
	checker._check(out_radii[steps + 1] == Vector2.ZERO,
		"中の区間の真ん中の行き過ぎた半径を 0 にする (実際: %s)" % out_radii[steps + 1])
	var single: Array = SweptMesh.smoothed(
		[centers[1]] as Array[Vector3], [Vector2.ONE] as Array[Vector2], steps
	)
	checker._check(
		(single[0] as Array).size() == 1 and single[0][0] == centers[1]
		and (single[1] as Array).size() == 1 and single[1][0] == Vector2.ONE,
		"点 1 つの並びを滑らかにするとその点だけ (実際: %s)" % [single],
	)
	var empty: Array = SweptMesh.smoothed([] as Array[Vector3], [] as Array[Vector2], steps)
	checker._check((empty[0] as Array).is_empty() and (empty[1] as Array).is_empty(),
		"空の並びを滑らかにすると空 (実際: %s)" % [empty])


## tool に、原点から +Z へ伸びる断面 2 つの筒を足す (掃いた後の頂点の添字の続きを確かめるため)
static func _add_tube(tool: SurfaceTool) -> void:
	SweptMesh.sweep(
		tool, [Vector3.ZERO, Vector3.BACK] as Array[Vector3],
		[Vector2(SECTION_RADIUS_M, SECTION_RADIUS_M), Vector2(SECTION_RADIUS_M, SECTION_RADIUS_M)]
		as Array[Vector2],
		_paint(),
	)


## 前に頂点を before 個足した tool に _add_tube で足した筒の、commit_to_arrays の配列 arrays が、筒の頂点 2 周分と
## 三角形 2 周分を持ち、三角形がどれも筒の頂点 (添字 before 以上) を指すこと。label は検証の名前に入れる場合の名前
static func _check_tube_after(
	checker: SceneTree, arrays: Array, before: int, label: String
) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	checker._check(vertices.size() == before + 2 * SweptMesh.RING_SEGMENTS,
		"%sの後の筒で頂点が %d 個 (実際: %d)" % [label, before + 2 * SweptMesh.RING_SEGMENTS, vertices.size()])
	checker._check(indices.size() == 6 * SweptMesh.RING_SEGMENTS,
		"%sは三角形を足さず、後の筒の三角形の添字だけが %d 個 (実際: %d)"
		% [label, 6 * SweptMesh.RING_SEGMENTS, indices.size()])
	var in_tube: bool = not indices.is_empty()
	for index: int in indices:
		in_tube = in_tube and index >= before and index < vertices.size()
	checker._check(in_tube, "%sの後の筒の三角形が、どれも筒の頂点 (添字 %d 以上) を指す" % [label, before])


## 頂点の色の決め方 (検証は色を見ないため白)
static func _paint() -> Callable:
	return func(_point: Vector3) -> Color: return Color.WHITE
