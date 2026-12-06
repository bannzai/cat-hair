extends RefCounted
## 屋敷の床に積もる毛のむら (FloorDrift。issue #135) の検証。壁際・隅・家具の脇に吹きだまり、扉の通り道は薄く、
## 何も無い所はゆるい模様だけで、部屋の床と扉の開口の床の継ぎ目で量がそろうか。

## 屋敷のレイアウトの生成
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 屋敷レイアウト型スクリプト
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 床の面の吹きだまりの形を作る屋敷のノード
const MansionWorldScript := preload("res://scripts/mansion/mansion_world.gd")
## 床の毛のむら
const FloorDriftScript := preload("res://scripts/mansion/floor_drift.gd")
## 吹きだまりの模様の種
const SEED: int = 7
## 置き場所の選び方を数える本数
const PICK_SAMPLES: int = 20000
## 1 本ずつの毛を置く数 (HairField の検証)
const FIELD_HAIRS: int = 3000
## 屋敷の毛のスクリプト
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 独立した盛り上がりを調べる、壁と物から離れた距離と、まわりを見る半径 (m)
const BUMP_CLEARANCE_M: float = 0.5
## まわりよりこれ以上高い所を、独立した盛り上がりとする (m)
const BUMP_HEIGHT_M: float = 0.10
## 開けた床のむらを調べる、壁から離れた距離 (m)。壁際の吹きだまりが 1/e 以下に下がる距離 (FloorDrift.WALL_FALLOFF_M の 2 倍余り)
const OPEN_WALL_CLEARANCE_M: float = 1.0
## 開けた床の層の最大が最小の何倍以上か。むらを強める前 (issue #140 の前) の値 (模様 0.3・通り道 0.7) では 2.34 倍
## (0.131 m / 0.056 m。CI run 47715385575 の selfcheck で測った) で、届かない値
const OPEN_FLOOR_RATIO: float = 3.0


## 床の毛のむらの検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	_check_box_room(checker)
	var layout: MansionLayout = MansionBuilderScript.build_layout(null)
	_check_default_layout(checker, layout)
	_check_saturated_layer(checker, layout)
	_check_field_counts(checker)


## 物の無い 4 m 四方の部屋 (北に扉 1 つ) で、隅 > 壁の中ほど > 部屋の中ほど の順に厚く、中ほどは平らな層から
## 模様の分しか離れず、扉から入る通り道は平らな層より薄いか。高い箱の脇は厚く、低い敷物の上は平らな層より薄くないか。
## 同じ種なら同じ量になり、置き場所は壁際に多く選ばれるか
static func _check_box_room(checker: SceneTree) -> void:
	var layout := MansionLayout.new()
	var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
	room.room_id = &"r"
	var outer: float = 4.0 + 2.0 * MansionWorldScript.WALL_THICKNESS_M
	room.size = Vector3(outer, 3.0, outer)
	room.open_north = true
	layout.rooms.append(room)
	var surface: MansionLayout.SurfaceDef = MansionLayoutScript.SurfaceDef.new()
	surface.surface_id = &"r_floor"
	surface.room_id = &"r"
	surface.surface_type = MansionLayoutScript.SURFACE_FLOOR
	surface.extents = Vector2(4.0, 4.0)
	var box: Dictionary = _footprint(Vector2(1.0, 0.8), Vector2(0.2, 0.2), 0.5)
	var rug: Dictionary = _footprint(Vector2(-1.0, 0.8), Vector2(0.3, 0.3), 0.03)
	var geometry: Dictionary = MansionWorldScript.floor_drift_geometry(layout, surface)
	var spec: Dictionary = _spec(surface, geometry, [box, rug])
	var drift: FloorDrift = FloorDriftScript.new(spec, SEED)
	var corner: float = drift.shape_at(Vector2(-1.99, 1.99))
	var wall: float = drift.shape_at(Vector2(-1.95, 0.0))
	var center: float = drift.shape_at(Vector2(-0.5, 0.5))
	checker._check(corner > wall and wall > center * 1.5,
		"隅 (%.2f) は壁の中ほど (%.2f) より、壁の中ほどは部屋の中ほど (%.2f) の 1.5 倍より厚い" % [corner, wall, center])
	checker._check(corner * FloorFur.LAYER_HEIGHT_M >= 0.4,
		"隅の吹きだまりは平らな層の厚みで 40 cm 以上になる (%.2f m)" % (corner * FloorFur.LAYER_HEIGHT_M))
	checker._check(center >= 1.0 and center <= 1.0 + FloorDriftScript.NOISE_GAIN + 0.2,
		"部屋の中ほどは平らな層から模様の分しか離れない (%.2f)" % center)
	var path: float = drift.shape_at(Vector2(0.0, -1.5))
	checker._check(is_equal_approx(path, FloorDriftScript.PATH_LEVEL),
		"北の扉から入る通り道は平らな層より薄い %.2f 倍になる (%.2f)" % [FloorDriftScript.PATH_LEVEL, path])
	checker._check(drift.shape_at(Vector2(0.5, -1.95)) < wall,
		"扉の開口の脇の壁の前は、扉の無い壁の前より薄い (通り道で踏まれる)")
	var beside_box: float = drift.shape_at(Vector2(1.25, 0.8))
	var open_floor: float = drift.shape_at(Vector2(1.0, -0.3))
	checker._check(beside_box > open_floor + 0.5,
		"高い箱の脇 (%.2f) は離れた床 (%.2f) より厚い" % [beside_box, open_floor])
	checker._check(drift.shape_at(Vector2(-1.0, 0.8)) >= 1.0, "低い敷物の上は平らな層より薄くならず、毛に埋もれる")
	var again: FloorDrift = FloorDriftScript.new(spec, SEED)
	var probe := Vector2(0.4, 0.7)
	checker._check(is_equal_approx(again.shape_at(probe), drift.shape_at(probe)), "同じ種なら同じ量になる")
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var near_wall: int = 0
	var middle_count: int = 0
	var under_box: int = 0
	for i: int in range(PICK_SAMPLES):
		var point: Vector2 = drift._pick(rng)
		if maxf(absf(point.x), absf(point.y)) > 1.7:
			near_wall += 1
		elif maxf(absf(point.x), absf(point.y)) < 0.3:
			middle_count += 1
		if FloorDriftScript._distance_to(point, box) <= 0.0:
			under_box += 1
	# 幅 0.3 m の壁際の帯 (2.04 m2) と中ほどの 0.6 m 四方 (0.36 m2) の 1 m2 あたりの本数の比
	var ratio: float = (near_wall / 2.04) / maxf(middle_count / 0.36, 1.0)
	checker._check(ratio > 1.5 and under_box == 0,
		"置き場所は壁際に多く選ばれ (1 m2 あたり中ほどの %.1f 倍)、高い箱の下は選ばれない (%d 本)" % [ratio, under_box])


## 既定の屋敷で、扉の開口の床は壁の吹きだまりを持たず、開口の中ほどと両側の部屋へ 0.3 m 入った所で、部屋の床の量と
## 開口の床の量がそろうか (継ぎ目に段を作らない)
static func _check_default_layout(checker: SceneTree, layout: MansionLayout) -> void:
	var drifts: Dictionary[StringName, FloorDrift] = {}
	var doorways: Array[MansionLayout.SurfaceDef] = []
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if surface.surface_type != MansionLayoutScript.SURFACE_FLOOR:
			continue
		var geometry: Dictionary = MansionWorldScript.floor_drift_geometry(layout, surface)
		if String(surface.surface_id).ends_with(MansionBuilderScript.DOORWAY_SURFACE_SUFFIX):
			doorways.append(surface)
			checker._check(not geometry.has("walls"), "扉の開口 %s の床は脇に吹きだまらない" % surface.surface_id)
		else:
			drifts[surface.room_id] = FloorDriftScript.new(
				_spec(surface, geometry, MansionWorldScript._object_footprints_in_room(layout, surface)), SEED
			)
	checker._check(doorways.size() > 0, "既定の屋敷に扉の開口の床がある")
	for doorway: MansionLayout.SurfaceDef in doorways:
		var drift: FloorDrift = FloorDriftScript.new(
			_spec(doorway, MansionWorldScript.floor_drift_geometry(layout, doorway), []), SEED
		)
		var center := Vector2(doorway.center.x, doorway.center.z)
		var across := Vector2.DOWN if doorway.extents.x > doorway.extents.y else Vector2.RIGHT
		var reach: float = minf(doorway.extents.x, doorway.extents.y) * 0.5 + 0.3
		var level: float = drift.shape_at(center)
		var even: bool = is_equal_approx(level, FloorDriftScript.PATH_LEVEL)
		for side: float in [-1.0, 1.0]:
			var point: Vector2 = center + across * reach * side
			for room_drift: FloorDrift in drifts.values():
				if room_drift._bounds.has_point(point):
					even = even and absf(room_drift.shape_at(point) - level) < 0.01
		checker._check(even, "扉の開口 %s の床と、両側の部屋へ 0.3 m 入った所の量がそろう" % doorway.surface_id)


## 毛が上限の密度まで積もった屋敷 (1,000 万本の屋敷の層) の玄関ホールの床で、物の無い所の層の厚みの最大が最小の
## 4 倍以上あり、壁から OPEN_WALL_CLEARANCE_M・物から BUMP_CLEARANCE_M 以上離れた開けた床だけでも最大が最小の
## OPEN_FLOOR_RATIO 倍以上あり (issue #140)、いちばん厚い所がひざの高さ (40 cm) 以上か。壁と物から BUMP_CLEARANCE_M 以上離れた所に、半径
## BUMP_CLEARANCE_M のまわりのどこよりも BUMP_HEIGHT_M 以上高い所 (独立した盛り上がり) が無いか
static func _check_saturated_layer(checker: SceneTree, layout: MansionLayout) -> void:
	var surface: MansionLayout.SurfaceDef = layout.surfaces[0]
	var footprints: Array[Dictionary] = MansionWorldScript._object_footprints_in_room(layout, surface)
	var geometry: Dictionary = MansionWorldScript.floor_drift_geometry(layout, surface)
	var spec: Dictionary = _spec(surface, geometry, footprints)
	spec["drift"] = FloorDriftScript.new(spec, SEED)
	spec["layer_density"] = FloorFur.FULL_DENSITY
	var fur := FloorFur.new()
	fur.build(spec, 1, 1, 1)
	var thickest: float = 0.0
	var thinnest: float = INF
	var open_thickest: float = 0.0
	var open_thinnest: float = INF
	var open_floor: Rect2 = fur._bounds.grow(-OPEN_WALL_CLEARANCE_M)
	var bump: Vector2 = Vector2.INF
	var inner: Rect2 = fur._bounds.grow(-BUMP_CLEARANCE_M)
	for z: int in range(fur._grid.y):
		for x: int in range(fur._grid.x):
			var h: float = fur._full_heights[z * fur._grid.x + x]
			var uv: Vector2 = Vector2(x, z) / Vector2(fur._grid - Vector2i.ONE)
			var p: Vector2 = fur._bounds.position + uv * fur._bounds.size
			var clear: float = INF
			for footprint: Dictionary in footprints:
				clear = minf(clear, FloorDriftScript._distance_to(p, footprint))
			if clear <= 0.0:
				continue
			thickest = maxf(thickest, h)
			thinnest = minf(thinnest, h)
			if open_floor.has_point(p) and clear >= BUMP_CLEARANCE_M:
				open_thickest = maxf(open_thickest, h)
				open_thinnest = minf(open_thinnest, h)
			if not inner.has_point(p) or clear < BUMP_CLEARANCE_M:
				continue
			var around: float = 0.0
			for step: int in range(8):
				var q: Vector2 = p + Vector2.RIGHT.rotated(TAU * step / 8.0) * BUMP_CLEARANCE_M
				around = maxf(around, fur.height_at(Vector3(q.x, 0.0, q.y)))
			if h - around >= BUMP_HEIGHT_M:
				bump = p
	checker._check(thinnest > 0.0 and thickest >= thinnest * 4.0,
		"上限まで積もった玄関ホールの床の層は、物の無い所の最大 (%.3f m) が最小 (%.3f m) の 4 倍以上ある"
		% [thickest, thinnest])
	checker._check(open_thinnest > 0.0 and open_thickest >= open_thinnest * OPEN_FLOOR_RATIO,
		"壁と物から離れた開けた床でも、層の最大 (%.3f m) が最小 (%.3f m) の %.1f 倍以上ある"
		% [open_thickest, open_thinnest, OPEN_FLOOR_RATIO])
	checker._check(thickest >= 0.4, "上限まで積もった床のいちばん厚い所はひざの高さ 40 cm 以上ある (%.3f m)" % thickest)
	checker._check(not bump.is_finite(),
		"壁と物から離れた所に、まわりより %.2f m 以上高い独立した盛り上がりが無い (%s)" % [BUMP_HEIGHT_M, bump])
	fur.free()


## 吹きだまりのある床に 1 本ずつの毛を置いても、置いた本数は頼んだ本数のままで、根元はどれも床の範囲の中かつ高い物の
## 下の外にあり、同じ種からは同じ位置になるか
static func _check_field_counts(checker: SceneTree) -> void:
	var layout := MansionLayout.new()
	var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
	room.room_id = &"r"
	room.size = Vector3(4.4, 3.0, 4.4)
	layout.rooms.append(room)
	var surface: MansionLayout.SurfaceDef = MansionLayoutScript.SurfaceDef.new()
	surface.surface_id = &"r_floor"
	surface.room_id = &"r"
	surface.surface_type = MansionLayoutScript.SURFACE_FLOOR
	surface.extents = Vector2(4.0, 4.0)
	var box: Dictionary = _footprint(Vector2(0.5, 0.5), Vector2(0.3, 0.3), 0.5)
	var placed: Array[PackedVector3Array] = []
	for run: int in range(2):
		var field: Node3D = HairFieldScript.new()
		field.draw_budget = FIELD_HAIRS
		var exclusions: Array[Dictionary] = [box]
		field.add_oriented_surface(
			"floor", surface.frame(), surface.extents, 1.0, exclusions, true,
			MansionWorldScript.floor_drift_geometry(layout, surface),
		)
		var rows: Array[PackedInt32Array] = [PackedInt32Array([FIELD_HAIRS, 0, 0])]
		field.populate_with_group_counts(rows, SEED)
		var roots := PackedVector3Array()
		for slot: int in range(field.get_surface_visible_instance_count(0)):
			roots.append(field.get_hair_transform(field.get_hair_id_at_slot(0, slot)).origin)
		checker._check(field.get_remaining_count() == FIELD_HAIRS and roots.size() == FIELD_HAIRS,
			"吹きだまりのある床でも置いた本数は %d 本のまま (残り %d 本・描いた %d 本)"
			% [FIELD_HAIRS, field.get_remaining_count(), roots.size()])
		var inside: bool = true
		for root: Vector3 in roots:
			var p := Vector2(root.x, root.z)
			inside = inside and absf(p.x) <= 2.0 and absf(p.y) <= 2.0
			inside = inside and FloorDriftScript._distance_to(p, box) > 0.0
		checker._check(inside, "吹きだまりのある床の毛の根元は床の範囲の中で、高い箱の下に無い")
		# 壁から 0.3 m までの帯 (2.04 m2) と、箱から離れた 0.6 m 四方 (0.36 m2) の 1 m2 あたりの本数を比べる
		var near_wall: int = 0
		var open_floor: int = 0
		for root: Vector3 in roots:
			if maxf(absf(root.x), absf(root.z)) > 1.7:
				near_wall += 1
			elif absf(root.x + 0.6) < 0.3 and absf(root.z + 0.6) < 0.3:
				open_floor += 1
		var ratio: float = (near_wall / 2.04) / maxf(open_floor / 0.36, 1.0)
		checker._check(ratio > 1.5,
			"同じ床の中で、壁際の毛の 1 m2 あたりの本数は離れた所の %.1f 倍 (1.5 倍より多い)" % ratio)
		placed.append(roots)
		field.free()
	checker._check(placed[0] == placed[1], "同じ種なら吹きだまりのある床の毛は同じ位置に置かれる")


## 面 surface の HairField の面 spec (吹きだまりの形 geometry・物の範囲 exclusions) を作る
static func _spec(
	surface: MansionLayout.SurfaceDef, geometry: Dictionary, exclusions: Array
) -> Dictionary:
	return {
		"transform": surface.frame(),
		"rect_min": -surface.extents * 0.5,
		"rect_max": surface.extents * 0.5,
		"exclusions": exclusions,
		"drift_geometry": geometry,
	}


## 中心 center (XZ)・半幅 half・高さ height の物の範囲 (HairField の除外範囲の形)
static func _footprint(center: Vector2, half: Vector2, height: float) -> Dictionary:
	return {
		"inverse": Transform3D(Basis.IDENTITY, Vector3(center.x, 0.0, center.y)).affine_inverse(),
		"half": half,
		"height": height,
	}
