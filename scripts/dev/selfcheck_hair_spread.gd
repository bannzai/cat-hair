extends RefCounted
## 落ちた毛の横への流れ・物の上の毛の描く本数・床の毛のむらの強さ (issue #140) の検証。

## 屋敷のレイアウトの生成
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 屋敷レイアウト型スクリプト
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 床の面の物の範囲と吹きだまりの形を作る屋敷のノード
const MansionWorldScript := preload("res://scripts/mansion/mansion_world.gd")
## 屋敷の調整値
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")
## 毛の本数を面ごとに分ける計算
const HairShareScript := preload("res://scripts/hair_share.gd")
## 屋敷の毛のスクリプト
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 床の毛のむら
const FloorDriftScript := preload("res://scripts/mansion/floor_drift.gd")
## 降らせた毛を各面が受け止める広さ
const HairFall := preload("res://scripts/mansion/hair_fall.gd")
## 吹きだまりの模様の種
const SEED: int = 7
## ソファの座面の描く毛の密度が、同じ部屋の床の何倍以上か。issue の下限 (半分) を満たした上で、床は描かない毛を層で
## 描くため、物の面には床より多く描く (HairShare.OBJECT_DRAW_BOOST)。変える前の 1.80 倍では届かない値
const SEAT_TO_FLOOR_RATIO: float = 4.0
## 横に流す検証で落とす毛の本数
const SCATTER_SAMPLES: int = 4000


## 検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.hair_count = MansionTuningScript.MAX_HAIR_COUNT
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	_check_scatter(checker)
	_check_under_open_objects(checker, layout, tuning.hair_count)
	_check_drawn_density(checker, layout, tuning.hair_count)
	_check_drawn_share(checker)


## 描く上限を面に分ける時、物の面 (層の無い面) は本数の比の OBJECT_DRAW_BOOST 倍を受け取り、面の本数を超えた分は
## ほかの面に回して合計が上限と同じになり、上限に収まる屋敷は全部描くか
static func _check_drawn_share(checker: SceneTree) -> void:
	var floors: Array[bool] = [true, false]
	var boosted: PackedInt32Array = HairShareScript.drawn_counts(
		52, PackedFloat32Array([1000.0, 100.0]), 1100, floors
	)
	# 毛のある 2 面に 1 本ずつ配った残り 50 本を 1000 : 800 で分ける
	checker._check(boosted == PackedInt32Array([29, 23]),
		"物の面は本数の比の %.0f 倍を受け取る (%s)" % [HairShareScript.OBJECT_DRAW_BOOST, boosted])
	var capped: PackedInt32Array = HairShareScript.drawn_counts(
		52, PackedFloat32Array([100.0, 10.0]), 110, floors
	)
	# 物の面の取り分 22 本 (100 : 80) のうち、本数 10 本を超える分を床に回す
	checker._check(capped == PackedInt32Array([42, 10]),
		"物の面の本数を超えた分は床に回し、合計は上限の 52 本 (%s)" % capped)
	var fits: PackedInt32Array = HairShareScript.drawn_counts(
		2000, PackedFloat32Array([1000.0, 100.0]), 1100, floors
	)
	checker._check(fits == PackedInt32Array([1000, 100]), "上限に収まる屋敷は全部描く (%s)" % fits)


## 物の無い 4 m 四方の床に、脚の間が開いた机 (1.2 m x 0.7 m) と中まで詰まった箱 (0.6 m 四方) を置き、同じ所に落とした毛を
## FloorDrift.scatter で流すと、動いた毛と動かない毛の両方があり、動いた距離が毛ごとに違い、机の下には入るが箱の下と
## 面の外には出ず、同じ種からは同じ置かれ方になるか
static func _check_scatter(checker: SceneTree) -> void:
	var table: Dictionary = _box_footprint(Vector2(0.0, 0.0), Vector2(0.6, 0.35), 0.8, true)
	var box: Dictionary = _box_footprint(Vector2(1.2, 0.0), Vector2(0.3, 0.3), 0.9, false)
	var spec: Dictionary = {
		"transform": Transform3D.IDENTITY,
		"rect_min": Vector2(-2.0, -2.0),
		"rect_max": Vector2(2.0, 2.0),
		"exclusions": [table, box],
		"floor_fur": true,
	}
	FloorDriftScript.split_open_under(spec)
	checker._check(
		(spec["exclusions"] as Array) == [box] and (spec["fall_exclusions"] as Array) == [table, box],
		"脚の間が開いた机は、上から落ちる毛だけを受け止める範囲に分かれ、毛を置かない範囲から外れる",
	)
	var runs: Array[PackedVector3Array] = []
	for run: int in range(2):
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED
		var points := PackedVector3Array()
		for sample: int in range(SCATTER_SAMPLES):
			# 机の長い縁の 5 cm 外と、箱の縁の 5 cm 外に交互に落とす
			var start: Vector3 = Vector3(0.0, 0.0, 0.4) if sample % 2 == 0 else Vector3(0.85, 0.0, 0.0)
			points.append(FloorDriftScript.scatter(Transform3D(Basis.IDENTITY, start), spec, rng).origin)
		runs.append(points)
	var stayed: int = 0
	var distances: Dictionary = {}
	var under_table: int = 0
	var bad: int = 0
	for sample: int in range(SCATTER_SAMPLES):
		var start: Vector3 = Vector3(0.0, 0.0, 0.4) if sample % 2 == 0 else Vector3(0.85, 0.0, 0.0)
		var point: Vector3 = runs[0][sample]
		var moved: float = point.distance_to(start)
		if moved == 0.0:
			stayed += 1
		else:
			distances[snappedf(moved, 0.01)] = true
		if LooseHairPiles.is_excluded(point, [table]):
			under_table += 1
		if LooseHairPiles.is_excluded(point, [box]) or absf(point.x) > 2.0 or absf(point.z) > 2.0:
			bad += 1
	checker._check(stayed > 0 and stayed < SCATTER_SAMPLES,
		"落とした毛には動かない毛 (%d 本) と動いた毛 (%d 本) の両方がある" % [stayed, SCATTER_SAMPLES - stayed])
	checker._check(distances.size() >= 50,
		"動いた毛の距離は毛ごとに違う (1 cm 刻みで %d 通り)" % distances.size())
	checker._check(under_table > 0, "机の縁の外に落ちた毛の一部は机の下に流れ込む (%d 本)" % under_table)
	checker._check(bad == 0, "箱の下と面の外には流れない (%d 本)" % bad)
	checker._check(runs[0] == runs[1], "同じ種からは同じ所に流れる")


## 毛の本数の上限の屋敷の、脚の間が開いた物 (机・サイドボード) のある部屋の床 (まだ調べていない種類のある部屋) で、物の真下の奥 (中心) の層が 0 でなく、
## 物の縁の内と外 5 cm の層の厚みが急に切れず、1 本ずつ描く毛の根元が物の下にもあるか
static func _check_under_open_objects(
	checker: SceneTree, layout: MansionLayout, hair_count: int
) -> void:
	var totals: Array[SurfaceHair] = MansionBuilderScript.distribute_hairs(layout, hair_count)
	var drawn: PackedInt32Array = drawn_counts_of(layout, hair_count)
	var checked: Dictionary[StringName, bool] = {}
	for index: int in range(layout.surfaces.size()):
		var surface: MansionLayout.SurfaceDef = layout.surfaces[index]
		if surface.surface_type != MansionLayoutScript.SURFACE_FLOOR:
			continue
		var open_objects: Array[MansionLayout.ObjectDef] = []
		for obj: MansionLayout.ObjectDef in layout.objects:
			if (
				obj.room_id == surface.room_id and not obj.wall_mounted
				and MansionBuilderScript.OPEN_UNDER_KINDS.has(obj.object_kind)
				and not checked.has(obj.object_kind)
			):
				open_objects.append(obj)
		if open_objects.is_empty():
			continue
		for obj: MansionLayout.ObjectDef in open_objects:
			checked[obj.object_kind] = true
		var field: Node3D = HairFieldScript.new()
		field.draw_budget = drawn[index]
		field.add_oriented_surface(
			String(surface.surface_id), surface.frame(), surface.extents, 1.0,
			MansionWorldScript._object_footprints_in_room(layout, surface), true,
			MansionWorldScript.floor_drift_geometry(layout, surface),
		)
		var total: int = totals[index].total_count()
		var rows: Array[PackedInt32Array] = [PackedInt32Array([total, 0, 0])]
		field.populate_with_group_counts(rows, HairFieldScript.DEFAULT_SEED, PackedInt32Array([total]))
		var spec: Dictionary = field._surfaces[0]
		var fur: FloorFur = spec.get("fur")
		var roots: Array[Transform3D] = field._buckets[0]["transforms"]
		for obj: MansionLayout.ObjectDef in open_objects:
			var footprint: Dictionary = _object_footprint(obj)
			var under: int = 0
			for root: Transform3D in roots:
				if LooseHairPiles.is_excluded(root.origin, [footprint]):
					under += 1
			var front: Vector3 = Basis(Vector3.UP, obj.rotation_y) * Vector3.BACK
			var edge: Vector3 = obj.position + front * obj.size.z * 0.5
			var outside: float = fur.height_at(edge + front * 0.05)
			var inside: float = fur.height_at(edge - front * 0.05)
			checker._check(fur.height_at(obj.position) > 0.0,
				"%s の真下の奥の床の層は 0 でない (%.3f m)" % [obj.object_id, fur.height_at(obj.position)])
			checker._check(inside >= outside * 0.6,
				"%s の縁の内 5 cm の層 (%.3f m) は外 5 cm (%.3f m) の 6 割以上で、縁で垂直に切れない"
				% [obj.object_id, inside, outside])
			checker._check(under > 0, "%s の下に 1 本ずつ描く毛がある (%d 本)" % [obj.object_id, under])
		field.free()
	checker._check(checked.size() == MansionBuilderScript.OPEN_UNDER_KINDS.size(),
		"脚の間が開いた物の種類ごとに真下を調べた (%s)" % [checked.keys()])


## 物 obj の床の上の範囲 (HairField の除外範囲の形)
static func _object_footprint(obj: MansionLayout.ObjectDef) -> Dictionary:
	return {
		"inverse": Transform3D(Basis(Vector3.UP, obj.rotation_y), obj.position).affine_inverse(),
		"half": Vector2(obj.size.x, obj.size.z) * 0.5,
	}


## 中心 center (XZ)・半分の幅 half・高さ height の物の範囲。open_under は脚の間が開いた物か
static func _box_footprint(
	center: Vector2, half: Vector2, height: float, open_under: bool
) -> Dictionary:
	return {
		"inverse": Transform3D(Basis.IDENTITY, Vector3(center.x, 0.0, center.y)).affine_inverse(),
		"half": half,
		"height": height,
		"open_under": open_under,
	}


## 毛の本数の上限の屋敷で、1 本ずつ描く本数の合計が描く上限と同じで、ソファの座面の受け止める広さあたりの描く本数が、
## 同じ部屋の床の SEAT_TO_FLOOR_RATIO 倍以上か (issue #140。変える前の main は 1.80 倍。CI run 47696284675 で測った)
static func _check_drawn_density(
	checker: SceneTree, layout: MansionLayout, hair_count: int
) -> void:
	var drawn: PackedInt32Array = drawn_counts_of(layout, hair_count)
	var blockers: Array[Dictionary] = HairFall.fall_blockers(layout)
	var all_drawn: int = 0
	for count: int in drawn:
		all_drawn += count
	checker._check(all_drawn == HairFieldScript.DEFAULT_DRAW_BUDGET,
		"毛の本数の上限の屋敷で描く本数の合計 (%d 本) は描く上限と同じ" % all_drawn)
	var sofas: int = 0
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.object_kind != MansionLayoutScript.OBJECT_SOFA:
			continue
		var seat_id: StringName = MansionBuilderScript.object_surface_id(obj.object_id)
		var seat_index: int = _surface_index(layout, seat_id)
		var floor_index: int = _surface_index(layout, StringName("%s_floor" % obj.room_id))
		var seat: MansionLayout.SurfaceDef = layout.surfaces[seat_index]
		var floor_surface: MansionLayout.SurfaceDef = layout.surfaces[floor_index]
		var seat_density: float = drawn[seat_index] / HairFall.catch_area(blockers, seat, obj)
		var floor_density: float = drawn[floor_index] / HairFall.catch_area(blockers, floor_surface, null)
		checker._check(seat_density >= floor_density * SEAT_TO_FLOOR_RATIO,
			"ソファ %s の座面の描く毛 (%.0f 本/m2) は、同じ部屋の床 (%.0f 本/m2) の %.1f 倍以上"
			% [obj.object_id, seat_density, floor_density, SEAT_TO_FLOOR_RATIO])
		sofas += 1
	checker._check(sofas > 0, "ソファの座面を調べた (%d 個)" % sofas)
	# 床と同じ高さの敷物は、床の層に埋もれて見えないため、床より多く描かない
	var totals: Array[SurfaceHair] = MansionBuilderScript.distribute_hairs(layout, hair_count)
	var carpets: int = 0
	for index: int in range(layout.surfaces.size()):
		var surface: MansionLayout.SurfaceDef = layout.surfaces[index]
		if surface.surface_type != MansionLayoutScript.SURFACE_CARPET:
			continue
		var floor_index: int = _surface_index(layout, StringName("%s_floor" % surface.room_id))
		var carpet_share: float = float(drawn[index]) / maxi(1, totals[index].total_count())
		var floor_share: float = float(drawn[floor_index]) / maxi(1, totals[floor_index].total_count())
		checker._check(carpet_share <= floor_share * 1.1,
			"敷物 %s の描く本数の割合 (%.4f) は、同じ部屋の床 (%.4f) と同じ程度で、物の面の倍率を受けない"
			% [surface.surface_id, carpet_share, floor_share])
		carpets += 1
	checker._check(carpets > 0, "敷物を調べた (%d 枚)" % carpets)


## layout の各面の、毛の本数 hair_count の屋敷で 1 本ずつ描く本数 (HairField が描く上限で配る本数)
static func drawn_counts_of(layout: MansionLayout, hair_count: int) -> PackedInt32Array:
	var totals := PackedFloat32Array()
	var total: int = 0
	for initial: SurfaceHair in MansionBuilderScript.distribute_hairs(layout, hair_count):
		totals.append(float(initial.total_count()))
		total += initial.total_count()
	var field: Node3D = HairFieldScript.new()
	var no_exclusions: Array[Dictionary] = []
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		field.add_oriented_surface(
			String(surface.surface_id), surface.frame(), surface.extents, surface.hair_weight,
			no_exclusions,
			surface.surface_type == MansionLayoutScript.SURFACE_FLOOR, {},
			surface.surface_type in MansionWorldScript.FLOOR_LIKE_SURFACE_TYPES,
		)
	var drawn: PackedInt32Array = field._drawn_counts(totals, total)
	field.free()
	return drawn


## layout の面 surface_id の番号 (無ければ -1)
static func _surface_index(layout: MansionLayout, surface_id: StringName) -> int:
	for index: int in range(layout.surfaces.size()):
		if layout.surfaces[index].surface_id == surface_id:
			return index
	return -1
