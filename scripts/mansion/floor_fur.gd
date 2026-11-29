class_name FloorFur
extends MeshInstance3D
## 床に埋もれた毛をひとつの起伏のある面で描く。表面に見える 1 本の配置と照準にも同じ三角形の高さを使う。

## 房の輪郭と家具の縁を表せる格子の間隔 (m)。1 辺 6 m の部屋で約 3,600 頂点。
const SPACING: float = 0.1
## 傾きは格子間隔の 1 割だけ横の高さで測る。根元を更新する範囲にもこの分を含める。
const SLOPE_SAMPLE_M: float = SPACING * 0.1
## 立った人のひざを超え、ソファの背 (85 cm) と並ぶ山の高さ (m)。
const MAX_HEIGHT: float = 0.84
## 1 m² にこの本数が埋もれているとき、毛が床全面を覆う。
const FULL_DENSITY: float = 14000.0
## 毛を 1 本取るたびに全員の位置を更新せず、1 cm 分薄くなったときに山の形を更新する。
const DEPTH_STEP: float = 0.01

## 毛を置く床の範囲。ワールド座標の X と Z を使う。
var _bounds: Rect2
## 床を覆う格子の X 方向と Z 方向の頂点数。
var _grid: Vector2i
## 全体を残り本数に応じて沈める前の各頂点の高さ (m)。同じ Z の頂点を X 順に並べている。
var _heights: PackedFloat32Array
## 残り本数に応じて、最も厚い状態から毛の層を床の中へ沈めた距離 (m)。
var _depth: float
## 次の描画までに取られた毛による、格子頂点ごとの沈み量 (m)。
var _cuts: Dictionary[int, float] = {}
## 頂点番号を高さの格子とそろえ、山肌を変えるときも同じ UV と三角形を使う。
var _arrays: Array = []


## 山の上では毛の根元を山肌に乗せて傾ける。ほかの面の毛はそのまま返す。
static func drape(strand: Transform3D, fur: FloorFur) -> Transform3D:
	if fur == null or not fur.visible:
		return strand
	var h: float = fur.height_at(strand.origin)
	if h <= 0:
		return strand
	strand.basis = fur._slope_at(strand.origin, h, fur._depth, fur._heights) * strand.basis
	strand.origin.y += h
	return strand


## 露出している山肌の高さの差から、水平な床の法線を山の法線へ向ける回転を返す。
func _slope_at(point: Vector3, height: float, depth: float, heights: PackedFloat32Array) -> Basis:
	if height <= 0.0:
		return Basis.IDENTITY
	var p: Vector2 = Vector2(point.x, point.z)
	var step: float = SLOPE_SAMPLE_M
	var dx: float = maxf(_sample(p + Vector2.RIGHT * step, heights) - depth, 0.0) - height
	var dz: float = maxf(_sample(p + Vector2.DOWN * step, heights) - depth, 0.0) - height
	return Basis(Quaternion(Vector3.UP, Vector3(-dx, step, -dz).normalized()))


## 水平な床に残っている、1 本ずつは描かない毛の層を作る。家具の下では、層が家具の表面に出ないようにする。
func build(spec: Dictionary, buried: int) -> void:
	var frame: Transform3D = spec["transform"]
	var corner: Vector2 = spec["rect_min"] + Vector2(frame.origin.x, frame.origin.z)
	_bounds = Rect2(corner, spec["rect_max"] - spec["rect_min"])
	_grid = Vector2i((_bounds.size / SPACING).ceil()) + Vector2i.ONE
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var noise: FastNoiseLite = FastNoiseLite.new()
	# 玄関ではソファ幅ほどの起伏がいくつか並び、居間の入口からも輪郭を見分けられる間隔。
	noise.frequency = 0.58
	noise.fractal_octaves = 2
	_heights.resize(_grid.x * _grid.y)
	for z: int in range(_grid.y):
		for x: int in range(_grid.x):
			var uv: Vector2 = Vector2(x, z) / Vector2(_grid - Vector2i.ONE)
			var p: Vector2 = _bounds.position + uv * _bounds.size
			var relief: float = noise.get_noise_2dv(p)
			var margin: float = INF
			for footprint: Dictionary in spec["exclusions"]:
				var local: Vector3 = footprint["inverse"] * Vector3(p.x, frame.origin.y, p.y)
				var outside: Vector2 = Vector2(absf(local.x), absf(local.z)) - footprint["half"]
				margin = minf(margin, maxf(outside.x, outside.y))
			# なだらかな谷にも 6.5 cm 残す。敷物の下だけは 6 mm に抑え、外側へ距離に応じて戻す。
			var mound: float = smoothstep(-0.32, 0.58, relief)
			# 縁の格子は敷物の下に入る薄さにし、外では床板を覆ったまま山へつなぐ。
			var h: float = 0.065 + (MAX_HEIGHT - 0.065) * mound * mound
			h = minf(h, 0.006 + maxf(margin - SPACING * sqrt(2.0), 0.0) * 0.9)
			_heights[z * _grid.x + x] = h
			# 束ごとに毛並みの向きと色が少しずつ違う。隣り合う頂点の UV はつながったままにする。
			uvs.append(p * 1.5 + Vector2(relief, noise.get_noise_2dv(p + Vector2(7, 9))) * 0.06)
			var shade: float = clampf(0.83 + relief * 0.32, 0.65, 1.0)
			colors.append(Color(shade, shade, shade, 1))
			vertices.append(Vector3(p.x, h, p.y))
	for z: int in range(_grid.y - 1):
		for x: int in range(_grid.x - 1):
			var i: int = z * _grid.x + x
			for idx: int in [i, i + 1, i + _grid.x, i + 1, i + _grid.x + 1, i + _grid.x]:
				indices.append(idx)
	_arrays.resize(Mesh.ARRAY_MAX)
	_arrays[Mesh.ARRAY_VERTEX] = vertices
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	_arrays[Mesh.ARRAY_NORMAL] = normals
	_arrays[Mesh.ARRAY_TEX_UV] = uvs
	_arrays[Mesh.ARRAY_COLOR] = colors
	_arrays[Mesh.ARRAY_INDEX] = indices
	_update_mesh(Rect2i(Vector2i.ZERO, _grid))
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.albedo_texture = preload("res://assets/textures/floor_fur.png")
	coat.vertex_color_use_as_albedo = true
	coat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	coat.roughness = 0.98
	material_override = coat
	_depth = _depth_for(buried)
	position.y = -_depth
	visible = _depth < MAX_HEIGHT


## 埋もれた本数を厚みに換算し、目に見える厚みが変化した時だけ毛の根元と傾きを山肌に合わせ直す。
func update_buried(buried: int, bucket: Dictionary) -> void:
	var next: float = _depth_for(buried)
	if is_equal_approx(next, _depth):
		return
	var old: float = _depth
	_depth = next
	position.y = -_depth
	visible = _depth < MAX_HEIGHT
	_redrape(bucket, _heights, old, (bucket["nearby"] as HairNearby).slots_in(_bounds))


## 掘った所で露出する次の毛を、同じ房の範囲に置く。
func refill_area(spec: Dictionary, point: Vector3) -> Dictionary:
	var local: Vector3 = (spec["transform"] as Transform3D).affine_inverse() * point
	var center := Vector2(local.x, local.z)
	var nearby: Dictionary = spec.duplicate()
	nearby["rect_min"] = (spec["rect_min"] as Vector2).max(center - Vector2.ONE * SPACING)
	nearby["rect_max"] = (spec["rect_max"] as Vector2).min(center + Vector2.ONE * SPACING)
	return nearby


## 毛を取った場所を中心に、次の描画で沈める量を足す。同時に複数本取った時も面の更新は一度で済む。
func pluck(point: Vector3, bucket: Dictionary) -> void:
	if _cuts.is_empty():
		_apply_cuts.call_deferred(bucket)
	var center: Vector2 = (Vector2(point.x, point.z) - _bounds.position) / _bounds.size
	center *= Vector2(_grid - Vector2i.ONE)
	var cell := Vector2i(center.round())
	# 中心は 1 本で 5 mm 下げ、30 cm 先で 0 にする。1 本では山を残し、300 本で床板が見える深さを取る。
	for z: int in range(maxi(0, cell.y - 3), mini(_grid.y, cell.y + 4)):
		for x: int in range(maxi(0, cell.x - 3), mini(_grid.x, cell.x + 4)):
			var weight: float = 1.0 - smoothstep(0.0, 3.0, center.distance_to(Vector2(x, z)))
			if weight > 0:
				var i: int = z * _grid.x + x
				_cuts[i] = _cuts.get(i, 0.0) + weight * 0.005


## 山の頂点・法線と、その上の毛の姿勢を同じ高さに合わせる。
func _apply_cuts(bucket: Dictionary) -> void:
	var old_heights: PackedFloat32Array = _heights.duplicate()
	var dirty := Rect2i()
	var touched: Dictionary[Vector2i, bool] = {}
	var step: Vector2 = _bounds.size / Vector2(_grid - Vector2i.ONE)
	for i: int in _cuts:
		_heights[i] = maxf(-DEPTH_STEP, _heights[i] - _cuts[i])
		@warning_ignore("integer_division")
		var cell := Vector2i(i % _grid.x, i / _grid.x)
		var area := Rect2i(cell, Vector2i.ONE)
		dirty = area if dirty.size == Vector2i.ZERO else dirty.merge(area)
		# この頂点を使う三角形と、傾きのサンプルが届く隣の根元だけを対象にする。
		var center: Vector2 = _bounds.position + Vector2(cell) * step
		var reach: Vector2 = step + Vector2.ONE * SLOPE_SAMPLE_M
		var first := Vector2i(((center - reach) / HairNearby.CELL_SIZE).floor())
		var last := Vector2i(((center + reach) / HairNearby.CELL_SIZE).floor())
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				touched[Vector2i(x, z)] = true
	_cuts.clear()
	dirty = dirty.grow(1).intersection(Rect2i(Vector2i.ZERO, _grid))
	_update_mesh(dirty)
	for cell: Vector2i in touched:
		_redrape(bucket, old_heights, _depth, (bucket["nearby"] as HairNearby).slots_at(cell))


## 格子の変更範囲の頂点と法線を更新し、色・UV・面のつながりを保って描き直す。
func _update_mesh(dirty: Rect2i) -> void:
	var step: Vector2 = _bounds.size / Vector2(_grid - Vector2i.ONE)
	var vertices: PackedVector3Array = _arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = _arrays[Mesh.ARRAY_NORMAL]
	for z: int in range(dirty.position.y, dirty.end.y):
		for x: int in range(dirty.position.x, dirty.end.x):
			var i: int = z * _grid.x + x
			vertices[i].y = _heights[i]
			var dx: float = _heights[z * _grid.x + mini(x + 1, _grid.x - 1)]
			dx -= _heights[z * _grid.x + maxi(x - 1, 0)]
			var dz: float = _heights[mini(z + 1, _grid.y - 1) * _grid.x + x]
			dz -= _heights[maxi(z - 1, 0) * _grid.x + x]
			normals[i] = Vector3(-dx / (2.0 * step.x), 1.0, -dz / (2.0 * step.y)).normalized()
	_arrays[Mesh.ARRAY_VERTEX] = vertices
	_arrays[Mesh.ARRAY_NORMAL] = normals
	var changed := ArrayMesh.new()
	changed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)
	mesh = changed


## 高さまたは傾きの変わった格子に乗っている根元を、新しい山肌へ移す。
func _redrape(
	bucket: Dictionary, old_heights: PackedFloat32Array, old: float, slots: PackedInt32Array
) -> void:
	var transforms: Array[Transform3D] = bucket["transforms"]
	var strands: MultiMesh = bucket["multimesh"]
	for slot: int in slots:
		var strand: Transform3D = transforms[slot]
		var p := Vector2(strand.origin.x, strand.origin.z)
		var old_height: float = maxf(_sample(p, old_heights) - old, 0.0)
		var new_height: float = height_at(strand.origin)
		if old_height == 0.0 and new_height == 0.0:
			continue
		var old_slope: Basis = _slope_at(strand.origin, old_height, old, old_heights)
		var new_slope: Basis = _slope_at(strand.origin, new_height, _depth, _heights)
		if old_height == new_height and old_slope.is_equal_approx(new_slope):
			continue
		strand.basis = new_slope * old_slope.transposed() * strand.basis
		strand.origin.y += new_height - old_height
		transforms[slot] = strand
		strands.set_instance_transform(slot, strand)


## 指でつまむ毛を床から持ち上げる高さ (m)。層が床に埋まった所は 0。
func height_at(point: Vector3) -> float:
	return maxf(0.0, _sample(Vector2(point.x, point.z), _heights) - _depth)


## 床への光線が最初に山に当たる距離。格子間隔の半分ずつ進み、交点を二分探索する。
func hit_distance(from: Vector3, dir: Vector3, limit: float, floor_distance: float) -> float:
	var first: float = maxf(0.0, (MAX_HEIGHT - _depth - from.y) / dir.y)
	var last: float = minf(limit, floor_distance)
	var distance: float = first
	while distance < last:
		var previous: float = distance
		distance = minf(last, distance + SPACING * 0.5)
		var point: Vector3 = from + distance * dir
		if point.y > height_at(point):
			continue
		for _i: int in range(8):
			var mid: float = (previous + distance) * 0.5
			point = from + mid * dir
			if point.y > height_at(point):
				previous = mid
			else:
				distance = mid
		return distance
	return floor_distance


## 埋もれた毛の面積当たりの本数を、床の中へ層を沈める距離 (m) に換算する。
func _depth_for(buried: int) -> float:
	var fullness: float = clampf(float(buried) / (_bounds.get_area() * FULL_DENSITY), 0.0, 1.0)
	return snappedf((1.0 - fullness) * MAX_HEIGHT, DEPTH_STEP)


## 四角を描画と同じ対角線で 2 つに割り、各三角形の頂点から高さを内挿する。
func _sample(p: Vector2, heights: PackedFloat32Array) -> float:
	if not _bounds.has_point(p):
		return 0.0
	var grid_pos: Vector2 = (p - _bounds.position) / _bounds.size * Vector2(_grid - Vector2i.ONE)
	var cell: Vector2i = Vector2i(grid_pos).clamp(Vector2i.ZERO, _grid - Vector2i(2, 2))
	var t: Vector2 = grid_pos - Vector2(cell)
	var i: int = cell.y * _grid.x + cell.x
	var next_x_height: float = heights[i + 1]
	var next_z_height: float = heights[i + _grid.x]
	if t.x + t.y <= 1.0:
		return heights[i] * (1.0 - t.x - t.y) + next_x_height * t.x + next_z_height * t.y
	return (
		heights[i + _grid.x + 1] * (t.x + t.y - 1.0)
		+ next_x_height * (1.0 - t.y) + next_z_height * (1.0 - t.x)
	)
