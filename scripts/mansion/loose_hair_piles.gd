class_name LooseHairPiles
extends RefCounted
## 床の空いている場所に個々の毛を重ねるための塊の中心と半径。描画と取得の対象は個々の毛だけ。

## 塊が接しない間隔と、家具・壁から空ける最大半径 (m)。
const SPACING: float = 1.15
const MAX_RADIUS: float = 0.20
## 根元の近くを通る照準が手前の毛を拾う幅 (m)。
const HIT_RADIUS: float = 0.012
## 根元の持ち上げを含めて、照準の候補を調べる高さの上限。
const MAX_HEIGHT: float = MAX_RADIUS + 0.02

var _centers := PackedVector2Array()
var _weights := PackedFloat32Array()
var _radii := PackedFloat32Array()


## 家具の際では塊全体が収まる場所を使う。十分な空きがない床は通常の配置に戻す。
func build(spec: Dictionary, count: int, rng: RandomNumberGenerator) -> void:
	_centers.clear()
	_weights.clear()
	_radii.clear()
	var low: Vector2 = spec["rect_min"]
	var size: Vector2 = spec["rect_max"] - low
	var grid := Vector2i((size / SPACING).floor()).max(Vector2i.ONE)
	var step := size / Vector2(grid)
	var weight_sum: float = 0.0
	for z: int in range(grid.y):
		for x: int in range(grid.x):
			var offset := Vector2(rng.randf_range(0.32, 0.68), rng.randf_range(0.32, 0.68))
			var center: Vector2 = low + (Vector2(x, z) + offset) * step
			var world: Vector3 = spec["transform"] * Vector3(center.x, 0, center.y)
			if is_excluded(world, spec["exclusions"], MAX_RADIUS):
				continue
			_centers.append(center)
			var weight: float = rng.randf_range(0.25, 1.0)
			_weights.append(weight * weight)
			weight_sum += weight * weight
	for weight: float in _weights:
		# 本数に比例した底面積にして、小さい塊でも床板を隠す密度を保つ。
		_radii.append(minf(MAX_RADIUS, sqrt(count * weight / weight_sum) * 0.0028))


## 空き場所のある床だけが塊を持つ。
func has_space() -> bool:
	return not _centers.is_empty()


## 斜面の下にも毛を積み、上の毛を取ると次の毛が現れる位置を返す。
func sample(rng: RandomNumberGenerator) -> Vector3:
	var index: int = rng.rand_weighted(_weights)
	var radial: float = sqrt(rng.randf())
	var angle: float = rng.randf_range(0.0, TAU)
	var radius: float = _radii[index]
	var point: Vector2 = _centers[index] + Vector2(cos(angle), 0.82 * sin(angle)) * radial * radius
	return Vector3(point.x, rng.randf() * radius * 0.86 * (1.0 - radial * radial), point.y)


## 家具の向きに合わせた矩形までの余白を調べる。単独の毛は根元、塊は外周までを空ける。
static func is_excluded(world: Vector3, exclusions: Array, margin: float = 0.0) -> bool:
	for exclusion: Dictionary in exclusions:
		var local: Vector3 = exclusion["inverse"] * world
		var half: Vector2 = exclusion["half"] + Vector2.ONE * margin
		if absf(local.x) <= half.x and absf(local.z) <= half.y:
			return true
	return false


## 床に近い光線区間だけを空間索引で調べ、照準を遮る一番手前の毛の根元を返す。
static func first_root(bucket: Dictionary, eye: Vector3, dir: Vector3, reach: float,
		floor_y: float) -> Vector3:
	var start: float = maxf(0.0, (floor_y + MAX_HEIGHT - eye.y) / dir.y)
	var end: float = minf(reach, (floor_y - eye.y) / dir.y)
	if start > end:
		return Vector3.INF
	var a := eye + dir * start
	var b := eye + dir * end
	var area := Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)).abs()
	var transforms: Array[Transform3D] = bucket["transforms"]
	var closest: Vector3 = Vector3.INF
	var distance: float = reach
	for slot: int in (bucket["nearby"] as HairNearby).slots_in(area.grow(HIT_RADIUS)):
		var root: Vector3 = transforms[slot].origin
		var along: float = (root - eye).dot(dir)
		if along < 0.0 or along >= distance:
			continue
		if root.distance_squared_to(eye + dir * along) <= HIT_RADIUS * HIT_RADIUS:
			closest = root
			distance = along
	return closest
