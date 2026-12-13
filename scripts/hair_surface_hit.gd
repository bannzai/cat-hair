extends RefCounted
## 照準の光線と屋敷の毛が乗っている表面の交点。

## 光線が当たる距離の差がこれ以下の 2 つの面は、同じ高さに重なった面 (層に埋もれた敷物・台の上面と、層が上面より薄く
## なった後にその上面に乗る床の毛。issue #141) とみなす (m)。層の面の交点を二分探索で求める誤差 (FloorFur.hit_distance の
## 刻み 5 cm の 1/256 = 約 0.2 mm) の 5 倍で、毛の根元の高さの違い (数 mm) より小さい
const SAME_HEIGHT_M: float = 0.001
## 重なった面のどちらを選ぶかを決める時に、当たった点の近くの毛を探す半径 (m)
const OVERLAP_SEARCH_M: float = 0.1


## from から direction 向きの半直線が表から当たる表面のうち、max_distance 以内で最も近いものを返す。
## 同じ高さに重なった面 (当たる距離の差が SAME_HEIGHT_M 以下) は、当たった点のいちばん近くに描いている毛がある面を選ぶ。
## 当たれば {"surface_index", "point", "distance"}、どこにも当たらなければ空の辞書
static func nearest(surfaces: Array[Dictionary], buckets: Array[Dictionary],
		from: Vector3, direction: Vector3,
		max_distance: float) -> Dictionary:
	var best: Dictionary = {}
	var dir: Vector3 = direction.normalized()
	for surface_idx: int in range(surfaces.size()):
		var spec: Dictionary = surfaces[surface_idx]
		var surface_transform: Transform3D = spec["transform"]
		var normal: Vector3 = surface_transform.basis.y.normalized()
		var facing: float = dir.dot(normal)
		if facing >= -0.0001:
			continue
		var distance: float = (surface_transform.origin - from).dot(normal) / facing
		var fur: FloorFur = spec.get("fur")
		if fur != null and fur.visible:
			distance = fur.hit_distance(from, dir, max_distance, distance)
		var point: Vector3 = from + dir * distance
		if surface_idx < buckets.size() and buckets[surface_idx]["piled"]:
			var root := LooseHairPiles.first_root(buckets[surface_idx], from, dir,
				minf(max_distance, best.get("distance", max_distance)), surface_transform.origin.y)
			if root.is_finite():
				point = root
				distance = (point - from).dot(dir)
		if distance < 0.0 or distance > max_distance:
			continue
		if not best.is_empty() and distance > float(best["distance"]) + SAME_HEIGHT_M:
			continue
		var local: Vector3 = surface_transform.affine_inverse() * point
		var rect_min: Vector2 = spec["rect_min"]
		var rect_max: Vector2 = spec["rect_max"]
		if (
			local.x < rect_min.x or local.x > rect_max.x
			or local.z < rect_min.y or local.z > rect_max.y
		):
			continue
		var hit: Dictionary = {"surface_index": surface_idx, "point": point, "distance": distance}
		if best.is_empty() or _prefer(hit, best, buckets):
			best = hit
	return best


## 当たり hit を、今までにいちばん近い当たり best より選ぶか。距離の差が SAME_HEIGHT_M より大きければ近い方、重なった
## 面なら当たった点のいちばん近くに描いている毛がある方 (どちらも OVERLAP_SEARCH_M 以内に毛が無ければ近い方)
static func _prefer(hit: Dictionary, best: Dictionary, buckets: Array[Dictionary]) -> bool:
	var closer: bool = float(hit["distance"]) < float(best["distance"])
	if absf(float(hit["distance"]) - float(best["distance"])) > SAME_HEIGHT_M:
		return closer
	var hit_root: float = _nearest_root(buckets, hit)
	var best_root: float = _nearest_root(buckets, best)
	if hit_root == best_root:
		return closer
	return hit_root < best_root


## 当たり hit の面に描いている毛のうち、当たった点に最も近い根元までの距離 (m)。OVERLAP_SEARCH_M 以内に無ければ INF
static func _nearest_root(buckets: Array[Dictionary], hit: Dictionary) -> float:
	var surface_idx: int = hit["surface_index"]
	if surface_idx >= buckets.size():
		return INF
	var bucket: Dictionary = buckets[surface_idx]
	var point: Vector3 = hit["point"]
	var transforms: Array[Transform3D] = bucket["transforms"]
	var extent := Vector2.ONE * OVERLAP_SEARCH_M
	var nearest: float = INF
	for slot: int in (bucket["nearby"] as HairNearby).slots_in(
		Rect2(Vector2(point.x, point.z) - extent, extent * 2.0)
	):
		nearest = minf(nearest, transforms[slot].origin.distance_to(point))
	return nearest if nearest <= OVERLAP_SEARCH_M else INF
