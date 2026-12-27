extends RefCounted
## 撮影と統合検証で、掃除ロボットの回収位置を固定し、大量の回収をまとめて再生する。

const HairFieldScript := preload("res://scripts/hair_field.gd")
## 部屋を回って掃除する時に、毛を取る所の間隔 (m)。1 か所で取った体積を配る房の半径 (0.6 m) が隣と重なる間隔
const CLEAN_SPACING_M: float = 0.6


## 通常のロボットと同じ色別の回収処理に渡し、床・在庫・表示の残り本数をそろえる。
static func robot_pick(main: Node3D, surface_index: int, point: Vector3, count: int) -> bool:
	var state: Node = main.get_game_state()
	var world: MansionWorld = main.mansion_world
	var field: Node3D = world.get_hair_field()
	var surface: SurfaceHair = state.save_data.building_progress.find_surface_hair(
		world.get_surface_def(surface_index).surface_id)
	var before: int = field.get_surface_remaining_count(surface_index)
	var counts: Dictionary[StringName, int] = {}
	var left: int = count
	for color: StringName in SurfaceHair.STANDARD_COLORS:
		var picked := mini(left, surface.count_for_color(color))
		if picked == 0:
			continue
		counts[color] = picked
		left -= picked
	robot_pick_colors(main, surface_index, point, counts)
	return left == 0 and before - field.get_surface_remaining_count(surface_index) == count


## 回収地点にある指定色の本数だけ、ロボットの回収処理で床から在庫へ移す。
static func robot_pick_colors(
	main: Node3D, surface_index: int, point: Vector3, counts: Dictionary[StringName, int]
) -> void:
	var state: Node = main.get_game_state()
	var world: MansionWorld = main.mansion_world
	var surface: SurfaceHair = state.save_data.building_progress.find_surface_hair(
		world.get_surface_def(surface_index).surface_id)
	for color: StringName in counts:
		var picked: int = counts[color]
		AutomationController.remove_picked_hairs(world, surface_index, color, picked, point)
		surface.hair_counts[color] -= picked
		state._add_raw_stock(color, &"", picked)
	state.state_changed.emit()


## 層 layer に、取った分の残りをフレームを待たずにすべて反映させる
static func settle(layer: FloorFur) -> void:
	while not layer.is_settled():
		layer._apply_cuts()


## 部屋 room_id の毛を、面ごとに最初の本数の keep 倍 (0〜1) が残るまで取る。床は部屋の中に等間隔に並べた所から順に取り、
## 道具で部屋を回って掃除した時の減り方にする。描いている毛は、埋もれた毛が足りない時だけ取る
static func clean_room(main: Node3D, room_id: StringName, keep: float) -> void:
	var state: Node = main.get_game_state()
	var world: MansionWorld = main.mansion_world
	var field: Node3D = world.get_hair_field()
	var surfaces: Array[MansionLayout.SurfaceDef] = state.current_layout.surfaces
	for index: int in range(surfaces.size()):
		if surfaces[index].room_id != room_id:
			continue
		var initial: int = state.automation.get_initial_surface_hairs(surfaces[index].surface_id)
		var excess: int = field.get_surface_remaining_count(index) - roundi(initial * keep)
		var spots: PackedVector3Array = _spots(field, index)
		for spot: int in range(spots.size()):
			var share: int = ceili(float(excess) / (spots.size() - spot))
			for group: int in range(SurfaceHair.STANDARD_COLORS.size()):
				var color_left: int = roundi(
					share * float(HairFieldScript.buried_group_counts(field, index)[group])
					/ maxi(1, _total(HairFieldScript.buried_group_counts(field, index)))
				)
				excess -= HairFieldScript.remove_buried_hairs(
					field, index, group, mini(color_left, excess), spots[spot])
		while excess > 0:
			field.remove_hair(field.get_hair_id_at_slot(index, 0))
			excess -= 1
		var surface: SurfaceHair = state.save_data.building_progress.find_surface_hair(
			surfaces[index].surface_id)
		var counts: PackedInt32Array = HairFieldScript.count_surface_groups(field, index)
		for group: int in range(counts.size()):
			surface.hair_counts[SurfaceHair.STANDARD_COLORS[group]] = counts[group]
	state.state_changed.emit()


## 表面 index の範囲に CLEAN_SPACING_M ほどの間隔で並べた、毛を取る所 (ワールド座標)
static func _spots(field: Node3D, index: int) -> PackedVector3Array:
	var spec: Dictionary = field._surfaces[index]
	var size: Vector2 = spec["rect_max"] - spec["rect_min"]
	var cells := Vector2i((size / CLEAN_SPACING_M).ceil()).maxi(1)
	var spots := PackedVector3Array()
	for z: int in range(cells.y):
		for x: int in range(cells.x):
			var at: Vector2 = spec["rect_min"] + size * (Vector2(x, z) + Vector2.ONE * 0.5) / Vector2(cells)
			spots.append((spec["transform"] as Transform3D) * Vector3(at.x, 0.0, at.y))
	return spots


## counts の合計
static func _total(counts: PackedInt32Array) -> int:
	var total: int = 0
	for count: int in counts:
		total += count
	return total
