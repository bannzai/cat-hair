extends RefCounted
## 初めて売るまでの案内の検証スイート (scripts/dev/selfcheck.gd から呼ぶ)。
## 向きの名前と、1 度でも売ったかの記録の保存・読み込みを確かめる。

## 保存データの型
const SaveDataScript := preload("res://scripts/data/save_data.gd")
## 案内の画面
const SellGuidePanelScript := preload("res://scripts/ui/sell_guide_panel.gd")
## 建物の進行の型
const BuildingProgressScript := preload("res://scripts/data/building_progress.gd")
## 持っている道具の型
const OwnedToolScript := preload("res://scripts/data/owned_tool.gd")
## 終えた建物の成績の型
const BuildingRecordScript := preload("res://scripts/data/building_record.gd")
## 開発者向け調整値の型
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")


## 案内の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	_check_directions(checker)
	_check_sold_record(checker)


## 北 (-Z) と東 (+X) を向いた時に、周りの相手の向きが正しい名前になるか
static func _check_directions(checker: SceneTree) -> void:
	var north: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 0.0, 2.0))
	var east: Transform3D = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO)
	var cases: Array[Array] = [
		[north, Vector3(0.0, 0.0, -3.0), "正面"], [north, Vector3(3.0, 0.0, -3.0), "右前"],
		[north, Vector3(3.0, 0.0, 0.0), "右"], [north, Vector3(3.0, 0.0, 3.0), "右後ろ"],
		[north, Vector3(0.0, 0.0, 3.0), "真後ろ"], [north, Vector3(-3.0, 0.0, 3.0), "左後ろ"],
		[north, Vector3(-3.0, 0.0, 0.0), "左"], [north, Vector3(-3.0, 0.0, -3.0), "左前"],
		[east, Vector3(3.0, 0.0, 0.0), "正面"], [east, Vector3(0.0, 0.0, 3.0), "右"],
	]
	for entry: Array in cases:
		var viewer: Transform3D = entry[0]
		var actual: String = SellGuidePanelScript.direction_name(
			SellGuidePanelScript.clockwise_angle(viewer, viewer.origin + entry[1])
		)
		checker._check(
			actual == entry[2], "売る案内の向き: %s は%s (実際: %s)" % [entry[1], entry[2], actual]
		)


## 売ったかの記録が保存と読み込みで戻り、記録が無い前の保存データは進み具合から決まり、型が違うデータは読まないか
static func _check_sold_record(checker: SceneTree) -> void:
	var save: SaveData = SaveDataScript.new()
	save.tuning = MansionTuningScript.new()
	save.building_progress = BuildingProgressScript.new()
	for sold: bool in [false, true]:
		save.has_sold_hairs = sold
		var loaded: SaveData = SaveDataScript.from_dict(
			JSON.parse_string(JSON.stringify(save.to_dict()))
		)
		checker._check(
			loaded != null and loaded.has_sold_hairs == sold,
			"1 度でも売ったか (%s) が保存と読み込みで戻る" % sold,
		)
	var old_save: Dictionary = save.to_dict()
	old_save.erase("has_sold_hairs")
	var old_new_player: SaveData = SaveDataScript.from_dict(old_save)
	checker._check(
		old_new_player != null and not old_new_player.has_sold_hairs,
		"記録が無い前の保存データは、道具・手の強化・終えた建物のどれも無ければ、まだ売っていないと読む",
	)
	var record: BuildingRecord = BuildingRecordScript.new()
	record.building_id = BuildingProgressScript.BUILDING_MANSION
	var tool: OwnedTool = OwnedToolScript.new()
	tool.tool_id = &"lint_roller"
	var advanced: Dictionary = {
		"道具": func(target: SaveData) -> void: target.building_progress.owned_tools.append(tool),
		"手の強化": func(target: SaveData) -> void: target.hand_upgrade_levels[&"dexterity"] = 1,
		"終えた建物": func(target: SaveData) -> void: target.building_records.append(record),
	}
	for owned_name: String in advanced:
		var target: SaveData = SaveDataScript.from_dict(old_save)
		advanced[owned_name].call(target)
		var target_dict: Dictionary = target.to_dict()
		target_dict.erase("has_sold_hairs")
		var loaded_target: SaveData = SaveDataScript.from_dict(target_dict)
		checker._check(
			loaded_target != null and loaded_target.has_sold_hairs,
			"記録が無い前の保存データは、%sがあれば売ったことがあると読む" % owned_name,
		)
	old_save["has_sold_hairs"] = "yes"
	checker._check(
		SaveDataScript.from_dict(old_save) == null, "売ったかの記録の型が違う保存データは読まない"
	)
