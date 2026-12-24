class_name HairNearby
extends RefCounted
## 手・道具・掃除ロボットの届く毛を、描いている根元から選ぶ。


## ひと房の周囲を少数の区画で探索できる一辺の長さ (m)。
const CELL_SIZE: float = 0.5

## 片手で取る程度の本数だけ、距離順の挿入にする。多数の範囲道具では全体をまとめてソートする。
const INSERTION_LIMIT: int = 8

## 床に沿った区画ごとに、そこに根元を置いた MultiMesh のスロットを持つ。
var _cells: Dictionary[Vector2i, Dictionary] = {}


## スロットを配置・入れ替えした時に、根元の区画へ登録する。
func put(slot: int, root: Vector3) -> void:
	var cell := Vector2i((Vector2(root.x, root.z) / CELL_SIZE).floor())
	if not _cells.has(cell):
		_cells[cell] = {}
	_cells[cell][slot] = true


## スロットを取り除く前に古い位置の区画から外す。
func erase(slot: int, root: Vector3) -> void:
	var cell := Vector2i((Vector2(root.x, root.z) / CELL_SIZE).floor())
	_cells[cell].erase(slot)
	if _cells[cell].is_empty():
		_cells.erase(cell)


## 一つの区画の根元。区画どうしは重ならないため、複数の房が沈んでも各根元は一度だけ更新する。
func slots_at(cell: Vector2i) -> PackedInt32Array:
	return PackedInt32Array(_cells[cell].keys()) if _cells.has(cell) else PackedInt32Array()


## 指定した水平範囲と重なる区画のスロットを列挙する。
func slots_in(area: Rect2) -> PackedInt32Array:
	var slots := PackedInt32Array()
	for cell: Vector2i in _cells_in(area):
		slots.append_array(slots_at(cell))
	return slots


## 水平の点 points のどれかから縦横 margin 以内にかかる区画のスロットを、重なりを除いて列挙する。
func slots_around(points: PackedVector2Array, margin: float) -> PackedInt32Array:
	var cells: Dictionary[Vector2i, bool] = {}
	for point: Vector2 in points:
		for cell: Vector2i in _cells_in(Rect2(point, Vector2.ZERO).grow(margin)):
			cells[cell] = true
	var slots := PackedInt32Array()
	for cell: Vector2i in cells:
		slots.append_array(slots_at(cell))
	return slots


## 水平範囲 area と重なる区画
static func _cells_in(area: Rect2) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var first := Vector2i((area.position / CELL_SIZE).floor())
	var last := Vector2i((area.end / CELL_SIZE).floor())
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			cells.append(Vector2i(x, z))
	return cells


## group が負なら全色を対象にする。近い順で少数を取る場合は、必要本数より遠い候補を保持しない。
func find(
	bucket: Dictionary, point: Vector3, radius: float, max_count: int,
	nearest_first: bool, group: int, classify: Callable
) -> PackedInt32Array:
	var transforms: Array[Transform3D] = bucket["transforms"]
	var hair_ids: PackedInt32Array = bucket["hair_ids"]
	var colors: PackedColorArray = bucket["colors"]
	# 到達距離のないロボットもまず近傍を探す。要求本数に足りない時だけ範囲を広げ、最後に面全体を探す。
	# 最初の半径は区画の半分。探す幅が区画 1 つ分になり、どこを中心にしても調べる区画が 2×2 に収まる最大の半径
	# (次の半径の 2 区画では 5×5 まで増える)
	if nearest_first and is_inf(radius) and max_count <= INSERTION_LIMIT:
		for reach: float in [0.5 * CELL_SIZE, 2.0 * CELL_SIZE]:
			var close: PackedInt32Array = find(
				bucket, point, reach, max_count, true, group, classify
			)
			if close.size() == max_count:
				return close
	var result := PackedInt32Array()
	var candidates: Array[Vector2] = []
	var limit: float = radius * radius
	# 手・ロボットが一度に取る少数なら挿入で足りる。範囲道具の多数の候補は最後にまとめて並べる。
	var bounded: bool = max_count <= INSERTION_LIMIT
	var slots: Variant
	if nearest_first and radius <= 4.0 * CELL_SIZE:
		var extent := Vector2.ONE * radius
		slots = slots_in(Rect2(Vector2(point.x, point.z) - extent, extent * 2.0))
	else:
		slots = range((bucket["multimesh"] as MultiMesh).visible_instance_count)
	for slot: int in slots:
		var distance: float = transforms[slot].origin.distance_squared_to(point)
		if distance > limit or (group >= 0 and classify.call(colors[slot]) != group):
			continue
		if not nearest_first:
			result.append(hair_ids[slot])
			if result.size() == max_count:
				break
			continue
		var candidate := Vector2(distance, float(hair_ids[slot]))
		if bounded:
			candidates.insert(candidates.bsearch(candidate), candidate)
			if candidates.size() >= max_count:
				candidates.resize(max_count)
				limit = candidates.back().x
		else:
			candidates.append(candidate)
	if not bounded:
		candidates.sort()
	for i: int in range(mini(max_count, candidates.size())):
		result.append(int(candidates[i].y))
	return result
