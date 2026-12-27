class_name HairRemovalQueue
extends RefCounted
## 部屋全体にかける道具が取り、まだ画面から消していない描いている毛の列。取った毛は残り本数からすぐに引き、画面からは
## フレームごとに分けて消す。1 度にまとめて消すと画面が約 0.2 秒止まるため (issue #246)

## 1 フレームに毛を消し続ける時間の上限 (μs)。1 本にかかる時間は、壁や物の面の毛と、層を下げる床の毛とで数倍違い (GPU のある
## Mac で 400 本に 5〜17 ms)、本数だけでは時間を抑えられない。同じフレームに床の毛の層の反映 (FloorFur) も最長 13 ms 走る
const FRAME_BUDGET_USEC: int = 5000
## 1 フレームに画面から消す毛の本数の上限。速い機械でも一瞬で消えず、吸い取られていくように見える本数
const HAIRS_PER_FRAME: int = 400

## 最後に毛を足したフレーム。取る毛を選んだフレームでは時間を使い切っているため、画面から消すのは次のフレームから始める
var added_frame: int = -1
## 消す順に並べた毛 ID。_head より前は消し終えている
var _ids: PackedInt32Array = PackedInt32Array()
## _ids のうち、次に消す毛の位置
var _head: int = 0
## 毛 ID ごとの、まだ消していない毛なら 1 (足りない後ろの ID は 0 とみなす)
var _waiting: PackedByteArray = PackedByteArray()
## 表面の添字 -> その表面のまだ消していない毛の本数
var _count_by_surface: Dictionary[int, int] = {}


## field の表面 surface_index の描いている毛を {"count": 本数, "hair_ids": 毛 ID, "groups": HairColorGroup} で返す。
## 2 つの配列は同じ並びで、count より後ろは使わない。画面から消すのを待っている毛は含めない
static func drawn_hairs(field: Node3D, surface_index: int) -> Dictionary:
	var hair_ids: PackedInt32Array = PackedInt32Array()
	var groups: PackedByteArray = PackedByteArray()
	var visible_count: int = field.get_surface_visible_instance_count(surface_index)
	if visible_count > 0:
		hair_ids = field._buckets[surface_index]["hair_ids"]
		groups = field._buckets[surface_index]["groups"]
	var queue: HairRemovalQueue = field._removal_queue
	if queue.count_on(surface_index) == 0:
		return {"count": visible_count, "hair_ids": hair_ids, "groups": groups}
	var left_ids: PackedInt32Array = PackedInt32Array()
	var left_groups: PackedByteArray = PackedByteArray()
	for slot: int in range(visible_count):
		if not queue.has(hair_ids[slot]):
			left_ids.append(hair_ids[slot])
			left_groups.append(groups[slot])
	return {"count": left_ids.size(), "hair_ids": left_ids, "groups": left_groups}


## field の描いている毛 hair_ids を取る。残り本数はすぐに減り、画面からはフレームごとに分けて消える (HairRemovalQueue)。
## field が tree に入っていない時はフレームが来ないため、その場で全部消す
static func remove_over_frames(field: Node3D, hair_ids: PackedInt32Array) -> void:
	field._removal_queue.add(hair_ids, field._id_to_surface)
	field.set_process(true)
	while not field.is_inside_tree() and not field._removal_queue.is_empty():
		field._remove_queued_hairs()


## 毛 ids を列に足す。id_to_surface は HairField の毛 ID -> 表面の逆引きで、既に無い毛と列にある毛は足さない
func add(ids: PackedInt32Array, id_to_surface: PackedInt32Array) -> void:
	added_frame = Engine.get_process_frames()
	if _waiting.size() < id_to_surface.size():
		var zeros: PackedByteArray = PackedByteArray()
		zeros.resize(id_to_surface.size() - _waiting.size())
		zeros.fill(0)
		_waiting.append_array(zeros)
	for hair_id: int in ids:
		var surface_index: int = id_to_surface[hair_id]
		if surface_index < 0 or _waiting[hair_id] == 1:
			continue
		_waiting[hair_id] = 1
		_ids.append(hair_id)
		_count_by_surface[surface_index] = _count_by_surface.get(surface_index, 0) + 1


## 先頭の毛を列から外して返す (空でない時に呼ぶ)
func take(id_to_surface: PackedInt32Array) -> int:
	var hair_id: int = _ids[_head]
	_head += 1
	_waiting[hair_id] = 0
	_count_by_surface[id_to_surface[hair_id]] -= 1
	if is_empty():
		clear()
	return hair_id


## 毛 hair_id が、取られたがまだ画面から消えていない毛か
func has(hair_id: int) -> bool:
	return hair_id < _waiting.size() and _waiting[hair_id] == 1


## 画面から消す毛が残っていないか
func is_empty() -> bool:
	return _head == _ids.size()


## 表面 surface_index の、取られたがまだ画面から消えていない毛の本数
func count_on(surface_index: int) -> int:
	return _count_by_surface.get(surface_index, 0)


## 列を空にする
func clear() -> void:
	_ids = PackedInt32Array()
	_head = 0
	_waiting = PackedByteArray()
	_count_by_surface.clear()
