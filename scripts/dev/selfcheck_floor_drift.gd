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


## 床の毛のむらの検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	_check_box_room(checker)
	_check_default_layout(checker, MansionBuilderScript.build_layout(null))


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
