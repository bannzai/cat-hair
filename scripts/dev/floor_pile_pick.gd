extends RefCounted
## 撮影と統合検証で、掃除ロボットの回収位置を固定し、大量の回収をまとめて再生する。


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
