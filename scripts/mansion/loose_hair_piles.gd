class_name LooseHairPiles
extends RefCounted
## 床に個々の毛を重ねる層の決まり (照準が最初に当たる根元・家具の下を空ける範囲) と、描き方の比較 (comparison) の画面が
## 床に並べる毛の塊の間隔。屋敷の床では、毛を物の無い所に床から LAYER_HEIGHT_M までの層で重ね、塊にしない
## (下に物の無い盛り上がりを作らない。issue #133)。壁際・家具の脇は吹きだまって厚く、通り道は薄い (FloorDrift。issue #135)

## 比較の画面の塊の間隔。6 m 幅の部屋を約 5 区画に分け、家具の間に床板が見える距離を残す (m)
const SPACING: float = 1.15
## 比較の画面の塊が隣の区画や家具へ食い込まない半径 (m)
const MAX_RADIUS: float = 0.20
## 比較の画面の塊の中心を区画の中央約 1/3 でずらす。端からこの割合を空け、狭い床の外に毛を置かない
const CELL_MARGIN: float = 0.32
## 根元の近くを通る照準が手前の毛を拾う幅 (m)。
const HIT_RADIUS: float = 0.012
## 屋敷の床に重ねる毛の、物の無い所の平らな層の厚み (m)。床に置くスーツ掛けの台の高さ
## (MansionBuilder.SUIT_RACK_BASE_HEIGHT_M 0.04 m) より厚くし、台と物の足元を毛に埋もれさせる。吹きだまりでは
## FloorDrift.LOOSE_SHAPE_MAX 倍まで厚くなる
const LAYER_HEIGHT_M: float = 0.05
## 根元の持ち上げを含めて、照準の候補を調べる高さの上限。比較の画面の塊 (半径 MAX_RADIUS) の上まで調べ、屋敷の床の層
## (LAYER_HEIGHT_M の FloorDrift.LOOSE_SHAPE_MAX 倍と根元を浮かせる高さ) もこの中に収まる
const MAX_HEIGHT: float = MAX_RADIUS + 0.02


## world が入る範囲 (exclusions の要素の形) のうち、いちばん高い物の高さ "height" (m)。どの範囲にも入らなければ -1
static func covered_height(world: Vector3, exclusions: Array) -> float:
	var height: float = -1.0
	for exclusion: Dictionary in exclusions:
		if is_excluded(world, [exclusion]):
			height = maxf(height, float(exclusion.get("height", 0.0)))
	return height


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
	var entry := eye + dir * start
	var exit_point := eye + dir * end
	var area := Rect2(Vector2(entry.x, entry.z), Vector2.ZERO)
	area = area.expand(Vector2(exit_point.x, exit_point.z))
	var transforms: Array[Transform3D] = bucket["transforms"]
	var closest: Vector3 = Vector3.INF
	var distance: float = reach
	for slot: int in (bucket["nearby"] as HairNearby).slots_in(area.grow(HIT_RADIUS)):
		var root: Vector3 = transforms[slot].origin
		var along: float = (root - eye).dot(dir)
		if along < 0.0 or along > distance:
			continue
		if root.distance_squared_to(eye + dir * along) <= HIT_RADIUS * HIT_RADIUS:
			closest = root
			distance = along
	return closest
