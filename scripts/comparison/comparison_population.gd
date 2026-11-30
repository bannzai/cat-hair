class_name ComparisonPopulation
extends RefCounted
## 比較用屋敷の床に積もる毛。ID を区画と深さの組に割り当て、回収した分だけ記録する。

const HairField := preload("res://scripts/hair_field.gd")
## 三方式で比較する屋敷の初期本数。
const TOTAL: int = 9999999999
## 同じ山にある七つの小区画の間隔と、各区画の底面の半径 (m)。
const TUFT_SPACING: float = 0.12
const TUFT_RADIUS: float = 0.078
## 一本の毛に割り当てる表面の面積が約 2 平方 cm になる本数。下の層は上の層に覆われる。
const STRANDS_PER_LAYER: int = 96
## 各小区画の床の中心。
var centers := PackedVector3Array()
## 一本ずつ拾った履歴。区画番号から、その区画で拾った ID の集合を引く。
var _picked: Dictionary[int, Dictionary] = {}
## 道具で床まで掃除した区画番号の集合。
var _swept: Dictionary[int, bool] = {}


## 同じ玄関・同じ乱数列で家具を避けて山を配置し、回収前に戻す。
func setup(layout: MansionLayout) -> void:
	centers.clear()
	_picked.clear()
	_swept.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = HairField.DEFAULT_SEED
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if surface.surface_type != MansionLayout.SURFACE_FLOOR:
			continue
		var exclusions := MansionWorld._object_footprints_in_room(layout, surface)
		if surface.room_id == layout.rooms[0].room_id:
			var room := layout.rooms[0]
			var trader := room.center + Vector3(
				-room.size.x * 0.5 + MansionWorld.TRADER_WEST_OFFSET_M, 0.0,
				room.size.z * 0.5 - MansionWorld.TRADER_SOUTH_OFFSET_M)
			exclusions.append({"inverse": Transform3D(Basis.IDENTITY, -trader),
				"half": MansionWorld.TRADER_HALF_SIZE})
		_place_on_floor(surface, exclusions, rng)


## 既存の個別描画と同じ間隔で山を並べ、各山の輪郭の内側に色別の小区画を置く。
func _place_on_floor(surface: MansionLayout.SurfaceDef, exclusions: Array[Dictionary],
		rng: RandomNumberGenerator) -> void:
	var size := surface.extents * 2.0
	var grid := Vector2i((size / LooseHairPiles.SPACING).floor()).max(Vector2i.ONE)
	var step := size / Vector2(grid)
	for z: int in grid.y:
		for x: int in grid.x:
			var margin := LooseHairPiles.CELL_MARGIN
			var offset := Vector2(rng.randf_range(margin, 1.0 - margin),
				rng.randf_range(margin, 1.0 - margin))
			var point := (Vector2(x, z) + offset) * step - surface.extents
			var center := surface.center + Vector3(point.x, 0.0, point.y)
			if LooseHairPiles.is_excluded(center, exclusions, LooseHairPiles.MAX_RADIUS):
				continue
			centers.append(center)
			var rotation := rng.randf() * TAU
			for side: int in 6:
				var angle := rotation + TAU * side / 6.0
				centers.append(center + Vector3(cos(angle), 0.0, sin(angle)) * TUFT_SPACING)


## 区画の先頭から順に深くなる ID。玄関でも 32 bit を超える ID を扱う。
func strand_id(tuft: int, depth: int) -> int:
	return TOTAL - 1 - tuft - depth * centers.size()


## ID の区画を返す。ID が有効な時だけ呼ぶ。
func tuft_of(id: int) -> int:
	return (TOTAL - 1 - id) % centers.size()


## 最上層から順に各区画へ一本ずつ配った結果。最後の層は端数だけになる。
func initial_count(tuft: int) -> int:
	@warning_ignore("integer_division")
	return (TOTAL - 1 - tuft) / centers.size() + 1


## 白・黒・三毛の順に異なる色の束を並べる。遠景と在庫も同じ区画から色を引く。
func color_index(tuft: int) -> int:
	return tuft % SurfaceHair.STANDARD_COLORS.size()


## 小区画に残る本数を 64 bit のまま返す。
func tuft_remaining(tuft: int) -> int:
	if _swept.has(tuft):
		return 0
	return initial_count(tuft) - _picked.get(tuft, {}).size()


## 小区画の地表に露出した層だけを展開する。途中まで取った層には新たな毛を足さない。
func surface_ids(tuft: int) -> PackedInt64Array:
	var ids := PackedInt64Array()
	if tuft_remaining(tuft) == 0:
		return ids
	var picked: Dictionary = _picked.get(tuft, {})
	var start: int = 0
	while ids.is_empty() and start < initial_count(tuft):
		for depth: int in range(start, mini(start + STRANDS_PER_LAYER, initial_count(tuft))):
			var id := strand_id(tuft, depth)
			if not picked.has(id):
				ids.append(id)
		start += STRANDS_PER_LAYER
	return ids


## 山の底から頂点までの高さ。中央の束を高く、外側の六つの束を低くする。
func height(tuft: int) -> float:
	return 0.095 if tuft % 7 == 0 else 0.058


## この ID の根元と向き。ほかの ID の回収・区画の展開順に依存しない。
func strand_transform(tuft: int, id: int) -> Transform3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = HairField.DEFAULT_SEED ^ id
	var angle := rng.randf() * TAU
	var radial := sqrt(rng.randf()) * 0.96
	var offset := Vector3(cos(angle), 0.0, sin(angle)) * (TUFT_RADIUS * radial)
	var dome := sqrt(1.0 - radial * radial)
	@warning_ignore("integer_division")
	var depth: int = (TOTAL - 1 - id) / centers.size()
	var fraction := 1.0 - float(depth) / initial_count(tuft)
	offset.y = dome * height(tuft) * fraction + HairField.SURFACE_LIFT_M
	var normal := Vector3(offset.x * height(tuft) * fraction / (TUFT_RADIUS * TUFT_RADIUS),
		dome, offset.z * height(tuft) * fraction / (TUFT_RADIUS * TUFT_RADIUS)).normalized()
	var basis := Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, rng.randf() * TAU)
	return Transform3D(basis, centers[tuft] + offset)


## 手の回収は一本の ID を一度だけ記録する。
func take(id: int) -> void:
	var tuft := tuft_of(id)
	if not _picked.has(tuft):
		_picked[tuft] = {}
	_picked[tuft][id] = true


## 道具が取り切った区画を丸ごと記録する。先に手で取った分を二重に数えない。
func sweep(tuft: int) -> int:
	var count := tuft_remaining(tuft)
	_swept[tuft] = true
	_picked.erase(tuft)
	return count


## 一本ずつの記録と区画単位の記録を同じ色別在庫に集計する。
func inventory() -> Dictionary:
	var counts: Dictionary = {}
	for tuft: int in _picked:
		var color := SurfaceHair.STANDARD_COLORS[color_index(tuft)]
		counts[color] = int(counts.get(color, 0)) + _picked[tuft].size()
	for tuft: int in _swept:
		var color := SurfaceHair.STANDARD_COLORS[color_index(tuft)]
		counts[color] = int(counts.get(color, 0)) + initial_count(tuft)
	return counts


## 保存値は疎な回収履歴だけ。残数・在庫・描画用の座標は復元時に計算できる。
func snapshot() -> Dictionary:
	var picked: Array[int] = []
	for tuft: int in _picked:
		for id: int in _picked[tuft]:
			picked.append(id)
	return {"picked": picked, "swept": _swept.keys()}


## ID の範囲・重複を検査し、有効な記録だけを一括反映する。
func restore(data: Dictionary) -> bool:
	if not data.get("picked") is Array or not data.get("swept") is Array or centers.is_empty():
		return false
	var picked: Dictionary[int, Dictionary] = {}
	var swept: Dictionary[int, bool] = {}
	for value: Variant in data["swept"]:
		if not _index_valid(value, centers.size()) or swept.has(int(value)):
			return false
		swept[int(value)] = true
	for value: Variant in data["picked"]:
		if not _index_valid(value, TOTAL):
			return false
		var id := int(value)
		var tuft := tuft_of(id)
		if swept.has(tuft) or picked.get(tuft, {}).has(id):
			return false
		if not picked.has(tuft):
			picked[tuft] = {}
		picked[tuft][id] = true
	_picked = picked
	_swept = swept
	return true


## JSON の整数値は読み込みで float になるため、端数のない範囲内の数も受け取る。
static func _index_valid(value: Variant, limit: int) -> bool:
	return (value is int or value is float) and value >= 0 and value < limit and value == int(value)
