class_name FloorDrift
extends RefCounted
## 屋敷の床に積もった毛の、場所による量のむら (issue #135)。抜けた毛は壁際・部屋の隅・家具の脇に吹きだまり、
## 扉の開口から部屋へ入る通り道は人と猫が通って薄くなる。何も無い所はゆるい模様だけにし、独立した山を作らない。
## 量は「物の無い所の平らな層を 1 とした倍率」(shape_at) で表し、床の毛の層 (FloorFur) の厚み・1 本ずつ重ねる毛の層の
## 上端・1 本ずつの毛を置く場所の選びやすさの 3 つが同じ倍率を使う。位置はワールド座標の XZ で測り、部屋の床と
## 扉の開口の床の継ぎ目で同じ値になるようにする。

## 壁に寄りかかる吹きだまりの高さ (平らな層に足す倍率)。隅では 2 枚の壁の分が重なり、平らな層の約 5.7 倍
## (層の厚み 8 cm の屋敷で約 45 cm、ひざの高さ) になる
const WALL_GAIN: float = 2.2
## 壁際の吹きだまりが壁から離れるにつれて低くなる距離 (m。この距離ごとに 1/e になる)。壁から 1 m で壁際の約 1 割
const WALL_FALLOFF_M: float = 0.45
## 家具の脇に寄りかかる吹きだまりの高さ (平らな層に足す倍率)。壁際より低くし、座面や天面を埋めない
const OBJECT_GAIN: float = 1.0
## 家具の脇の吹きだまりが家具から離れるにつれて低くなる距離 (m)
const OBJECT_FALLOFF_M: float = 0.3
## これより高い物の脇に毛が吹きだまる (m)。層に埋もれる敷物 (0.03 m) と床置きのスーツ掛けの台 (0.04 m) は含めない
const OBSTACLE_MIN_HEIGHT_M: float = 0.1
## 何も無い所のゆるい模様が平らな層に足す倍率の最大。層の厚み 8 cm で 2.4 cm にとどめ、まわりより 10 cm 以上高い
## 盛り上がりを作らない
const NOISE_GAIN: float = 0.3
## 模様の細かさ (1/m)。約 2.5 m ごとに濃淡が変わり、部屋の中で 2〜3 か所の厚い所と薄い所ができる
const NOISE_FREQUENCY: float = 0.4
## 扉の開口と、そこから部屋へ入る通り道の倍率。平らな層より薄いが、床板は見せない
const PATH_LEVEL: float = 0.7
## 通り道の薄い所から周りの量へ移る幅 (m)
const PATH_FADE_M: float = 0.6
## 1 本ずつ重ねる毛の層 (描く上限に収まる屋敷) の上端に掛ける倍率の上限。本数が少ない床で毛が宙に浮いて見えないよう、
## 吹きだまりでも平らな層の 2 倍 (10 cm) までにする
const LOOSE_SHAPE_MAX: float = 2.0
## 1 本ずつの毛を置く場所を選ぶ区画の幅 (m)。床の毛の層 (FloorFur) の格子と同じ細かさ
const PICK_CELL_M: float = 0.1

## 床の面の範囲 (ワールド座標の XZ) と、面の枠の原点 (局所座標へ戻す)
var _bounds: Rect2
var _origin: Vector2
## 壁の内面の線分 (ワールド座標の XZ。2 点ずつ)。X が一定の線分と Z が一定の線分を分けて持ち、隅で 2 枚の壁の分を足す
var _walls_x: PackedVector2Array
var _walls_z: PackedVector2Array
## 通り道の中心線 (ワールド座標の XZ。2 点ずつ) と、平らに薄くする半幅 (m)
var _paths: PackedVector2Array
var _path_half_width: float
## 吹きだまりを作る高い物と、層に埋める低い物と、人物が立つ所 ("keep_clear") の範囲 (HairField の除外範囲の形)
var _tall: Array[Dictionary] = []
var _low: Array[Dictionary] = []
var _clear: Array[Dictionary] = []
var _noise: FastNoiseLite = FastNoiseLite.new()
## 置き場所を選ぶ区画の数と、区画ごとの倍率の累積和 (高い物の下の区画は 0)
var _cells: Vector2i
var _cumulative := PackedFloat64Array()


## 床の面 spec ("transform"・"rect_min"・"rect_max"・"drift_geometry"・除外範囲) から、乱数の種 seed_value の模様で
## 作る。geometry は {"walls": 壁の線分, "paths": 通り道の中心線, "path_half_width": 半幅}。同じ入力からは同じ値になる
func _init(spec: Dictionary, seed_value: int) -> void:
	var frame: Transform3D = spec["transform"]
	_origin = Vector2(frame.origin.x, frame.origin.z)
	_bounds = Rect2(_origin + spec["rect_min"], spec["rect_max"] - spec["rect_min"])
	var geometry: Dictionary = spec["drift_geometry"]
	var walls: PackedVector2Array = geometry.get("walls", PackedVector2Array())
	for i: int in range(0, walls.size() - 1, 2):
		if is_equal_approx(walls[i].x, walls[i + 1].x):
			_walls_x.append_array([walls[i], walls[i + 1]])
		else:
			_walls_z.append_array([walls[i], walls[i + 1]])
	_paths = geometry.get("paths", PackedVector2Array())
	_path_half_width = geometry.get("path_half_width", 0.0)
	for footprint: Dictionary in spec.get("layer_exclusions", spec["exclusions"]):
		if footprint.get("keep_clear", false):
			_clear.append(footprint)
		elif float(footprint.get("height", 0.0)) >= OBSTACLE_MIN_HEIGHT_M:
			_tall.append(footprint)
		else:
			_low.append(footprint)
	_noise.seed = seed_value
	_noise.frequency = NOISE_FREQUENCY
	_noise.fractal_octaves = 2
	_build_cells()


## 面 spec に吹きだまりがあれば、毛 1 本の局所の姿勢 local の根元を、倍率の大きい所ほど選ばれやすい場所へ移す。
## 無ければ local のまま返す。高さ (局所 Y) は変えない
static func place(local: Transform3D, spec: Dictionary, rng: RandomNumberGenerator) -> Transform3D:
	var drift: FloorDrift = spec.get("drift")
	if drift == null:
		return local
	var point: Vector2 = drift._pick(rng) - drift._origin
	local.origin = Vector3(point.x, local.origin.y, point.y)
	return local


## 面 spec の、1 本ずつ重ねる毛の層の上端に掛ける倍率 (world はワールド座標)。吹きだまりの無い面は 1
static func loose_scale(spec: Dictionary, world: Vector3) -> float:
	var drift: FloorDrift = spec.get("drift")
	return 1.0 if drift == null else minf(drift.shape_at(Vector2(world.x, world.z)), LOOSE_SHAPE_MAX)


## point (ワールド座標の XZ) に積もる毛の量の、物の無い所の平らな層に対する倍率
func shape_at(point: Vector2) -> float:
	var wall_x: float = _nearest_falloff(point, _walls_x)
	var wall_z: float = _nearest_falloff(point, _walls_z)
	var beside: float = 0.0
	for footprint: Dictionary in _tall:
		beside = maxf(beside, exp(-_distance_to(point, footprint) / OBJECT_FALLOFF_M))
	var shape: float = (
		1.0 + NOISE_GAIN * (_noise.get_noise_2dv(point) * 0.5 + 0.5)
		+ WALL_GAIN * (wall_x + wall_z) + OBJECT_GAIN * beside
	)
	var on_path: float = 0.0
	for i: int in range(0, _paths.size() - 1, 2):
		var away: float = point.distance_to(
			Geometry2D.get_closest_point_to_segment(point, _paths[i], _paths[i + 1])
		)
		on_path = maxf(on_path, 1.0 - smoothstep(_path_half_width, _path_half_width + PATH_FADE_M, away))
	# 人物 (買取業者) の立つ所は、隅でも踏まれて通り道と同じ薄さにし、吹きだまりの上に立たせない
	for footprint: Dictionary in _clear:
		on_path = maxf(on_path, 1.0 - smoothstep(0.0, PATH_FADE_M, _distance_to(point, footprint)))
	shape = lerpf(shape, PATH_LEVEL, on_path)
	# 層より低い物 (敷物・台) は通り道の脇でも平らな層より薄くせず、毛に埋める (issue #133)
	for footprint: Dictionary in _low:
		if _distance_to(point, footprint) <= 0.0:
			return maxf(shape, 1.0)
	return shape


## point が高い物の範囲の中なら true (置き場所を選ばない)
func _under_tall(point: Vector2) -> bool:
	for footprint: Dictionary in _tall:
		if _distance_to(point, footprint) <= 0.0:
			return true
	return false


## 線分の組 segments (2 点ずつ) のうち一番近い壁からの距離で減る吹きだまりの割合 (壁の上で 1)
static func _nearest_falloff(point: Vector2, segments: PackedVector2Array) -> float:
	var nearest: float = INF
	for i: int in range(0, segments.size() - 1, 2):
		nearest = minf(nearest, point.distance_to(
			Geometry2D.get_closest_point_to_segment(point, segments[i], segments[i + 1])
		))
	return exp(-nearest / WALL_FALLOFF_M) if nearest < INF else 0.0


## point (ワールド座標の XZ) から物の範囲 footprint の縁までの水平の距離 (m)。範囲の中は 0
static func _distance_to(point: Vector2, footprint: Dictionary) -> float:
	var local: Vector3 = footprint["inverse"] * Vector3(point.x, 0.0, point.y)
	var outside: Vector2 = (
		Vector2(absf(local.x), absf(local.z)) - (footprint["half"] as Vector2)
	).max(Vector2.ZERO)
	return outside.length()


## 面を PICK_CELL_M ごとの区画に分け、区画の中ほどの倍率の累積和を作る
func _build_cells() -> void:
	_cells = Vector2i((_bounds.size / PICK_CELL_M).ceil()).max(Vector2i.ONE)
	var total: float = 0.0
	for z: int in range(_cells.y):
		for x: int in range(_cells.x):
			var center: Vector2 = _cell_rect(Vector2i(x, z)).get_center()
			if not _under_tall(center):
				total += shape_at(center)
			_cumulative.append(total)


## 区画 cell の範囲 (ワールド座標の XZ。面の端の区画は面の内側に切り詰める)
func _cell_rect(cell: Vector2i) -> Rect2:
	var size: Vector2 = _bounds.size / Vector2(_cells)
	return Rect2(_bounds.position + Vector2(cell) * size, size)


## 倍率に比例した確率で区画を選び、その中の一様な位置を返す (ワールド座標の XZ)。乱数は 3 回引く
func _pick(rng: RandomNumberGenerator) -> Vector2:
	var total: float = _cumulative[_cumulative.size() - 1]
	if total <= 0.0:
		return _bounds.position + _bounds.size * Vector2(rng.randf(), rng.randf())
	var index: int = mini(_cumulative.bsearch(rng.randf() * total, false), _cumulative.size() - 1)
	var cell: Rect2 = _cell_rect(Vector2i(index % _cells.x, index / _cells.x))
	return cell.position + cell.size * Vector2(rng.randf(), rng.randf())
