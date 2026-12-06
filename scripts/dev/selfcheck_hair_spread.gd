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
## 屋敷の毛のスクリプト
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 床の毛のむら
const FloorDriftScript := preload("res://scripts/mansion/floor_drift.gd")
## 降らせた毛を各面が受け止める広さ
const HairFall := preload("res://scripts/mansion/hair_fall.gd")
## 吹きだまりの模様の種
const SEED: int = 7


## 検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.hair_count = MansionTuningScript.MAX_HAIR_COUNT
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	_measure_drawn_density(checker, layout, tuning.hair_count)
	_measure_layer(checker, layout)


## 毛の本数の上限の屋敷で、ソファの座面と同じ部屋の床の、1 本ずつ描く毛の受け止める広さあたりの本数と、
## 物の面が描く本数に占める割合をログに出す
static func _measure_drawn_density(
	_checker: SceneTree, layout: MansionLayout, hair_count: int
) -> void:
	var drawn: PackedInt32Array = drawn_counts_of(layout, hair_count)
	var blockers: Array[Dictionary] = HairFall.fall_blockers(layout)
	var object_drawn: int = 0
	var all_drawn: int = 0
	for index: int in range(layout.surfaces.size()):
		all_drawn += drawn[index]
		if layout.surfaces[index].surface_type != MansionLayoutScript.SURFACE_FLOOR:
			object_drawn += drawn[index]
	print("描く本数 %d 本のうち床でない面 %d 本 (%.1f%%)" % [
		all_drawn, object_drawn, 100.0 * object_drawn / maxf(1.0, all_drawn)])
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.object_kind != MansionLayoutScript.OBJECT_SOFA:
			continue
		var seat_id: StringName = MansionBuilderScript.object_surface_id(obj.object_id)
		var seat_index: int = _surface_index(layout, seat_id)
		var floor_index: int = _surface_index(layout, StringName("%s_floor" % obj.room_id))
		if seat_index < 0 or floor_index < 0:
			continue
		var seat: MansionLayout.SurfaceDef = layout.surfaces[seat_index]
		var floor_surface: MansionLayout.SurfaceDef = layout.surfaces[floor_index]
		var seat_density: float = drawn[seat_index] / HairFall.catch_area(blockers, seat, obj)
		var floor_density: float = drawn[floor_index] / HairFall.catch_area(blockers, floor_surface, null)
		print("ソファ %s の座面 %d 本 (%.0f 本/m2)・床 %d 本 (%.0f 本/m2)・比 %.2f" % [
			obj.object_id, drawn[seat_index], seat_density, drawn[floor_index], floor_density,
			seat_density / maxf(1.0, floor_density)])


## 毛の本数の上限まで積もった床の層の、机の真下・机の縁の外と内・物の無い所の厚みをログに出す
static func _measure_layer(_checker: SceneTree, layout: MansionLayout) -> void:
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if (
			surface.surface_type != MansionLayoutScript.SURFACE_FLOOR
			or String(surface.surface_id).ends_with(MansionBuilderScript.DOORWAY_SURFACE_SUFFIX)
		):
			continue
		var fur: FloorFur = saturated_layer(layout, surface)
		var footprints: Array[Dictionary] = MansionWorldScript._object_footprints_in_room(layout, surface)
		var thickest: float = 0.0
		var thinnest: float = INF
		for z: int in range(fur._grid.y):
			for x: int in range(fur._grid.x):
				var uv: Vector2 = Vector2(x, z) / Vector2(fur._grid - Vector2i.ONE)
				var p: Vector2 = fur._bounds.position + uv * fur._bounds.size
				var clear: float = INF
				for footprint: Dictionary in footprints:
					clear = minf(clear, FloorDriftScript._distance_to(p, footprint))
				if clear <= 0.0:
					continue
				var h: float = fur._full_heights[z * fur._grid.x + x]
				thickest = maxf(thickest, h)
				thinnest = minf(thinnest, h)
		print("床の層 %s: 物の無い所の最大 %.3f m・最小 %.3f m・比 %.2f" % [
			surface.surface_id, thickest, thinnest, thickest / maxf(0.0001, thinnest)])
		for obj: MansionLayout.ObjectDef in layout.objects:
			if obj.room_id != surface.room_id or obj.wall_mounted:
				continue
			var front: Vector3 = Basis(Vector3.UP, obj.rotation_y) * Vector3.BACK
			var edge: Vector3 = obj.position + front * obj.size.z * 0.5
			print("床の層 %s %s: 真下 %.3f m・縁の外 10 cm %.3f m・縁の内 10 cm %.3f m" % [
				surface.surface_id, obj.object_id, fur.height_at(obj.position),
				fur.height_at(edge + front * 0.1), fur.height_at(edge - front * 0.1)])
		fur.free()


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
			surface.surface_type == MansionLayoutScript.SURFACE_FLOOR,
		)
	var drawn: PackedInt32Array = field._drawn_counts(totals, total)
	field.free()
	return drawn


## 面 surface の床の層を、毛が上限の密度まで積もった時の厚みで作る (呼ぶ側が free する)
static func saturated_layer(layout: MansionLayout, surface: MansionLayout.SurfaceDef) -> FloorFur:
	var spec: Dictionary = {
		"transform": surface.frame(),
		"rect_min": -surface.extents * 0.5,
		"rect_max": surface.extents * 0.5,
		"exclusions": MansionWorldScript._object_footprints_in_room(layout, surface),
		"drift_geometry": MansionWorldScript.floor_drift_geometry(layout, surface),
	}
	spec["drift"] = FloorDriftScript.new(spec, SEED)
	spec["layer_density"] = FloorFur.FULL_DENSITY
	var fur := FloorFur.new()
	fur.build(spec, 1, 1, 1)
	return fur


## layout の面 surface_id の番号 (無ければ -1)
static func _surface_index(layout: MansionLayout, surface_id: StringName) -> int:
	for index: int in range(layout.surfaces.size()):
		if layout.surfaces[index].surface_id == surface_id:
			return index
	return -1
