class_name HairNearby
extends RefCounted
## 手・道具・掃除ロボットの届く毛を、描いている根元から選ぶ。


## group が負なら全色を対象にする。近い順で少数を取る場合は、必要本数より遠い候補を保持しない。
static func find(
	bucket: Dictionary, point: Vector3, radius: float, max_count: int,
	nearest_first: bool, group: int, classify: Callable
) -> PackedInt32Array:
	var transforms: Array[Transform3D] = bucket["transforms"]
	var hair_ids: PackedInt32Array = bucket["hair_ids"]
	var colors: PackedColorArray = bucket["colors"]
	var result := PackedInt32Array()
	var candidates: Array[Vector2] = []
	var limit: float = radius * radius
	# 手・ロボットが一度に取る少数なら挿入で足りる。範囲道具の多数の候補は最後にまとめて並べる。
	var bounded: bool = max_count <= 8
	for slot: int in range((bucket["multimesh"] as MultiMesh).visible_instance_count):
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
