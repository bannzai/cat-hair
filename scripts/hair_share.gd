extends RefCounted
## 毛の本数を面ごとに分ける純粋な計算 (重みの比での整数の配分と、1 本ずつ描く毛の上限 HairField.draw_budget の配分)。

## 物の面 (床と、床と同じ高さの敷物を除く面) に、本数の比より多く描く本数を割り当てる倍率 (issue #140)。床は描かない毛を層で描く
## が、物の面には層が無く、本数の比で分けると 10,000,000 本の屋敷でソファの座面が床より薄く見えた (owner の画面)。
## 8.0 は、物の面 (敷物を含めて) が描く本数の割合を 14.4% (変える前の毛の本数の上限の屋敷を CI の selfcheck で測った値)
## から約 57% に上げる見積もりの値 (敷物は後から倍率の対象外にした)。4.0 (約 40%) で撮った上からのソファの座面は、まだまわりの床よりまばらに見えたため倍にした。床の描く本数は
## 約半分になるが、床は描かない毛を層で描くため見た目の量は変わらない
const OBJECT_DRAW_BOOST: float = 8.0


## 総本数を表面ごとの重みに応じて整数配分する (合計は必ず total_count と一致)。
## total_count <= 0 や重みの合計が 0 以下の時はすべて 0 を返す。
static func allocate_counts(
	total_count: int, weights: PackedFloat32Array
) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	var surface_count: int = weights.size()
	if surface_count == 0:
		return result
	result.resize(surface_count)
	if total_count <= 0:
		for i: int in range(surface_count):
			result[i] = 0
		return result

	var weight_sum: float = 0.0
	for i: int in range(surface_count):
		weight_sum += maxf(weights[i], 0.0)
	if weight_sum <= 0.0:
		for i: int in range(surface_count):
			result[i] = 0
		return result

	var remainders: PackedFloat32Array = PackedFloat32Array()
	remainders.resize(surface_count)
	var assigned: int = 0
	for i: int in range(surface_count):
		var exact: float = float(total_count) * (maxf(weights[i], 0.0) / weight_sum)
		var floor_val: int = int(floor(exact))
		result[i] = floor_val
		remainders[i] = exact - float(floor_val)
		assigned += floor_val

	var leftover: int = total_count - assigned
	while leftover > 0:
		var best_idx: int = -1
		var best_rem: float = -1.0
		for i: int in range(surface_count):
			if weights[i] > 0.0 and remainders[i] > best_rem:
				best_rem = remainders[i]
				best_idx = i
		if best_idx < 0:
			break
		result[best_idx] += 1
		remainders[best_idx] = -1.0
		leftover -= 1

	return result


## 面ごとの本数 totals (合計 total) から、面ごとに 1 本ずつ描く本数を返す。floor_flags は面ごとの床か床と同じ高さの
## 面 (敷物) か。合計が budget 以下 (か上限なし) なら全部描き、超える時は毛のある面に 1 本ずつ配ってから、残りの枠を面の
## 本数 (物の面は OBJECT_DRAW_BOOST 倍) の比で分ける (比だけで分けると本数の少ない面の枠が 0 本になり、その面の毛を
## 手でも狙った所にかける道具でも取れなくなるため)。面の本数を超えた枠は、まだ描ける面に本数の残りの比で分け直す。
## 毛のある面が budget より多い時は、描く本数が budget を超えても各面に 1 本ずつ描く
static func drawn_counts(
	budget: int, totals: PackedFloat32Array, total: int, floor_flags: Array[bool]
) -> PackedInt32Array:
	var all_counts: PackedInt32Array = PackedInt32Array()
	for count: float in totals:
		all_counts.append(int(count))
	if budget <= 0 or total <= budget:
		return all_counts
	var weights: PackedFloat32Array = PackedFloat32Array()
	for index: int in range(totals.size()):
		weights.append(totals[index] * (1.0 if floor_flags[index] else OBJECT_DRAW_BOOST))
	var share: int = maxi(0, budget - (all_counts.size() - all_counts.count(0)))
	var drawn: PackedInt32Array = allocate_counts(share, weights)
	var left: int = 0
	var room := PackedFloat32Array()
	for index: int in range(drawn.size()):
		var capacity: int = maxi(0, all_counts[index] - 1)
		left += maxi(0, drawn[index] - capacity)
		drawn[index] = mini(drawn[index], capacity)
		room.append(float(capacity - drawn[index]))
	var extra: PackedInt32Array = allocate_counts(left, room)
	for index: int in range(drawn.size()):
		drawn[index] = mini(drawn[index] + extra[index], maxi(0, all_counts[index] - 1))
		if all_counts[index] > 0:
			drawn[index] += 1
	return drawn
