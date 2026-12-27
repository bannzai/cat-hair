extends RefCounted
## 床の毛の層 (FloorFur) に埋もれた低い物 (敷物・床置きのスーツ掛けの台) の上の毛を、層が物の上面より薄くなった後も
## 手で取れるかの検証 (issue #141)。層を薄くした後の今の毛・取った後に描き足す毛・薄い層から作り直した (再開した) 床の毛の
## 根元が物の上面より下に沈まず、物の真上から狙うと床の面に当たってその毛を取れるか。物の上の面の毛は物の面で取れるか。

## 毛を 1 本ずつ持って描くノードのスクリプト
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 層に取った分をすべて反映させる手順
const PilePick := preload("res://scripts/dev/floor_pile_pick.gd")
## 層を作る床の幅と奥行き (m)
const FLOOR_SIZE := Vector2(3.0, 3.0)
## 1 本ずつ描く本数の上限 (selfcheck_floor_dig と同じく、1,000 万本の屋敷の床と同じくらいの描いている毛の密度にする)
const DRAW_BUDGET: int = 300
## 床の毛の本数。層が最も厚くなる本数 (FloorFur.FULL_DENSITY) の 2 倍で、層は LAYER_HEIGHT_M (0.08 m) になる
const FLOOR_COUNT: int = int(FLOOR_SIZE.x * FLOOR_SIZE.y * FloorFur.FULL_DENSITY * 2.0)
## 配置の乱数の種
const SEED: int = 141
## 物の中心 (床の上) と半分の幅 (m)。敷物ほどの広さ
const OBJECT_CENTER := Vector3(0.4, 0.0, -0.3)
const OBJECT_HALF := Vector2(0.6, 0.45)
## 確かめる物の高さ (m)。敷物 (MansionBuilder の OBJECT_PRESETS の敷物の高さ) と床置きのスーツ掛けの台
## (MansionBuilder.SUIT_RACK_BASE_HEIGHT_M)。どちらも層 (0.08 m) より低く、層に埋もれる
const OBJECT_HEIGHTS: Array[float] = [0.03, 0.04]
## 床の毛を取って層を薄くする割合。層は 0.08 m の 2 割 (0.016 m) になり、どちらの物の上面より低い
const THIN_RATIO: float = 0.8
## 根元が物の上面より下に沈んだとみなす深さ (m。浮動小数の丸めの分)
const SINK_TOLERANCE_M: float = 0.0001
## 手でつまめる範囲 (m。HandRules の床の素手の半径より狭く取る)
const GRAB_RADIUS_M: float = 0.02
## 取った後に描き足す毛を数える、取る本数
const REFILL_PICKS: int = 60

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 低い物の上の毛の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_low_object_fur.gd").new()
	suite._checker = checker
	for height: float in OBJECT_HEIGHTS:
		suite._check_thinned_layer(height)
		suite._check_resumed_thin_layer(height)


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 高さ height の物を置いた FLOOR_SIZE の床 (表面 0) と、物の上面 (表面 1。毛 0 本) を作り、床に FLOOR_COUNT 本を置く。
## initial_count を渡すと、最初の本数がそれで今の本数が FLOOR_COUNT の床 (保存データから再開した床) にする
static func _make_floor(height: float, initial_count: int = -1) -> Node3D:
	var field: Node3D = HairFieldScript.new()
	field.draw_budget = DRAW_BUDGET
	var exclusions: Array[Dictionary] = [{
		"inverse": Transform3D(Basis.IDENTITY, OBJECT_CENTER).affine_inverse(),
		"half": OBJECT_HALF,
		"height": height,
	}]
	field.add_oriented_surface("floor", Transform3D.IDENTITY, FLOOR_SIZE, 1.0, exclusions, true)
	var no_exclusions: Array[Dictionary] = []
	field.add_oriented_surface(
		"object_top", Transform3D(Basis.IDENTITY, OBJECT_CENTER + Vector3.UP * height),
		OBJECT_HALF * 2.0, 1.0, no_exclusions, false, {}, true
	)
	var rows: Array[PackedInt32Array] = [
		PackedInt32Array([FLOOR_COUNT, 0, 0]), PackedInt32Array([0, 0, 0])
	]
	field.populate_with_group_counts(
		rows, SEED,
		PackedInt32Array([initial_count, 0]) if initial_count > 0 else PackedInt32Array()
	)
	return field


## point (ワールド座標) が物の範囲に入るか
static func _on_object(point: Vector3) -> bool:
	var local: Vector3 = point - OBJECT_CENTER
	return absf(local.x) <= OBJECT_HALF.x and absf(local.z) <= OBJECT_HALF.y


## field の床に描いている毛のうち、根元が物の範囲に入る毛の ID
static func _floor_hairs_on_object(field: Node3D) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		var hair_id: int = field.get_hair_id_at_slot(0, slot)
		if _on_object(field.get_hair_transform(hair_id).origin):
			ids.append(hair_id)
	return ids


## hair_ids の毛のうち、根元が高さ height の物の上面より下に沈んだ本数と、いちばん低い根元の高さ (m)
static func _sunk(field: Node3D, hair_ids: PackedInt32Array, height: float) -> Vector2:
	var sunk: int = 0
	var lowest: float = INF
	for hair_id: int in hair_ids:
		var y: float = field.get_hair_transform(hair_id).origin.y
		lowest = minf(lowest, y)
		if y < height - SINK_TOLERANCE_M:
			sunk += 1
	return Vector2(sunk, lowest)


## field の毛 hair_id の真上から真下へ狙った時に、表面 surface_index に当たり、GRAB_RADIUS_M 以内にその毛があるか
static func _aim_takes(field: Node3D, hair_id: int, surface_index: int) -> bool:
	var root: Vector3 = field.get_hair_transform(hair_id).origin
	var hit: Dictionary = field.intersect_surfaces(
		Vector3(root.x, 1.5, root.z), Vector3.DOWN, 2.0)
	if hit.is_empty() or int(hit["surface_index"]) != surface_index:
		return false
	return field.find_hairs_near(surface_index, hit["point"], GRAB_RADIUS_M, 8).has(hair_id)


## 層を物の上面より薄くした後も、物の上の床の毛 (今の毛・取った後に描き足す毛) が物の上面より下に沈まず、物の真上から
## 狙うと床の面に当たって取れるか。物の上面に猫が落とした毛は、物の面に当たって取れるか
func _check_thinned_layer(height: float) -> void:
	var field: Node3D = _make_floor(height)
	var before: PackedInt32Array = _floor_hairs_on_object(field)
	var buried: int = HairFieldScript.buried_group_counts(field, 0)[0]
	HairFieldScript.remove_buried_hairs(field, 0, 0, int(FLOOR_COUNT * THIN_RATIO))
	var layer: FloorFur = field.get_child(0).get_child(0) as FloorFur
	PilePick.settle(layer)
	var layer_height: float = layer.height_at(OBJECT_CENTER)
	var existing: Vector2 = _sunk(field, before, height)
	_check(
		buried > int(FLOOR_COUNT * THIN_RATIO) and layer_height < height and before.size() > 0
		and existing.x == 0,
		"層を物の上面 (%.2f m) より薄く (%.3f m) した後も、物の上の床の毛 %d 本は上面より下に沈まない (沈んだ %d 本・最も低い %.4f m)"
		% [height, layer_height, before.size(), int(existing.x), existing.y],
	)
	var aimed: int = 0
	for hair_id: int in before:
		if _aim_takes(field, hair_id, 0):
			aimed += 1
	_check(aimed == before.size(),
		"層を物の上面 (%.2f m) より薄くした後も、物の上の床の毛を真上から狙うと床の面に当たって取れる (%d 本中 %d 本)"
		% [height, before.size(), aimed])
	# 物の上の床の毛を取り、描き足された毛がどこに出ても物の上面より下に沈まないか
	var refilled := PackedInt32Array()
	var picks: int = 0
	for hair_id: int in before:
		if picks >= REFILL_PICKS:
			break
		var drawn_before: Dictionary = {}
		for slot: int in range(field.get_surface_visible_instance_count(0)):
			drawn_before[field.get_hair_id_at_slot(0, slot)] = true
		field.remove_hair(hair_id)
		picks += 1
		for slot: int in range(field.get_surface_visible_instance_count(0)):
			var drawn: int = field.get_hair_id_at_slot(0, slot)
			if not drawn_before.has(drawn) and _on_object(field.get_hair_transform(drawn).origin):
				refilled.append(drawn)
	var refill_sunk: Vector2 = _sunk(field, refilled, height)
	_check(refilled.size() > 0 and refill_sunk.x == 0,
		"薄い層の物の上で毛を取った後に物の上へ描き足した毛 %d 本は、上面 (%.2f m) より下に沈まない (沈んだ %d 本・最も低い %.4f m)"
		% [refilled.size(), height, int(refill_sunk.x), refill_sunk.y])
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var dropped: int = HairFieldScript.add_hair(field, 1, OBJECT_CENTER, 0.0, 0, rng)
	_check(dropped != HairFieldScript.INVALID_SLOT and _aim_takes(field, dropped, 1),
		"薄い層の物の上面 (%.2f m) に落ちた物の面の毛は、真上から狙うと物の面に当たって取れる" % height)
	field.free()


## 物の上面より薄い層の本数から作り直した (保存データから再開した) 床でも、物の上の床の毛が上面より下に沈まず、真上から
## 狙うと床の面に当たって取れるか
func _check_resumed_thin_layer(height: float) -> void:
	var field: Node3D = _make_floor(height, int(FLOOR_COUNT / (1.0 - THIN_RATIO)))
	var layer: FloorFur = field.get_child(0).get_child(0) as FloorFur
	var on_object: PackedInt32Array = _floor_hairs_on_object(field)
	var sunk: Vector2 = _sunk(field, on_object, height)
	var aimed: int = 0
	for hair_id: int in on_object:
		if _aim_takes(field, hair_id, 0):
			aimed += 1
	_check(
		layer.height_at(OBJECT_CENTER) < height and on_object.size() > 0 and sunk.x == 0
		and aimed == on_object.size(),
		("物の上面 (%.2f m) より薄い層 (%.3f m) から作り直した床でも、物の上の床の毛 %d 本は上面より下に"
		+ "沈まず (沈んだ %d 本・最も低い %.4f m)、真上から狙って取れる (%d 本)")
		% [height, layer.height_at(OBJECT_CENTER), on_object.size(), int(sunk.x), sunk.y, aimed],
	)
	field.free()
