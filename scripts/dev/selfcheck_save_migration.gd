extends RefCounted
## 屋敷の作りが変わった後に、前の作りで保存した進行を読み込んだ時の検証 (issue #151)。

## 状態管理 autoload スクリプト
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 屋敷ビルダーロジックスクリプト
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## JSON 保存ストレージスクリプト
const SaveStorageScript := preload("res://scripts/state/save_storage.gd")


## 面・探し物・住人が今の屋敷と合わない broken_save を path に保存して読み込むと、所持金を保ち「続きから」を出したまま
## 面・探し物・住人が今の屋敷と重複なく一致するか
static func assert_reconcile_migrates(
	checker: SceneTree, case_label: String, broken_save: SaveData, path: String
) -> void:
	broken_save.building_progress.money = 888
	checker._check(
		SaveStorageScript.save_to_path(broken_save, path) == OK,
		"不整合フィクスチャ (%s) の保存が成功する" % case_label,
	)
	var state: Node = GameStateScript.new()
	state.initialize_from_storage(path)
	var initial: BuildingProgress = MansionBuilderScript.build_initial_progress(
		state.current_layout, state.get_tuning()
	)
	checker._check(
		state.loaded_from_save and state.get_money() == 888
		and _sorted_ids(state.save_data.building_progress) == _sorted_ids(initial),
		"レイアウト不整合 (%s) を所持金と「続きから」を保って今の屋敷に合わせる" % case_label,
	)
	state.free()


## progress の住人・面・探し物の id を種類ごとに並べ替えた一覧 (重なった id も数える)
static func _sorted_ids(progress: BuildingProgress) -> Array:
	var ids: Array = [progress.resident_moods.keys()]
	ids.append(progress.surface_hairs.map(
		func(entry: SurfaceHair) -> StringName: return entry.surface_id
	))
	ids.append(progress.found_items.map(
		func(item: FoundItemProgress) -> StringName: return item.found_item_id
	))
	for kind: Array in ids:
		kind.sort()
	return ids
