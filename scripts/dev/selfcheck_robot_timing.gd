extends RefCounted
## 猫が毛を落とす時刻と掃除ロボットが毛を取る時刻の前後の検証 (scripts/dev/selfcheck.gd から呼ぶ)。
## 上限の面での検証は scripts/dev/selfcheck_automation.gd にある。

## 掃除ロボットの値段と台数の上限
const RobotRulesScript := preload("res://scripts/automation/robot_rules.gd")
## 屋敷レイアウト型スクリプト (掃除ロボットが取る表面の種類)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 状態管理 autoload スクリプト
const GameStateScript := preload("res://scripts/state/game_state.gd")
## selfcheck が使う一時セーブファイルパス (GameState の初期化だけに使い、保存はしない)
const TEST_SAVE_PATH: String = "user://selfcheck_robot_timing_save_data.json"


## 掃除ロボットの時刻の検証を実行し、判定を selfcheck 本体に記録する
static func run_all(checker: SceneTree) -> void:
	_check_drop_after_pick(checker)


## 毛の無い床で、掃除ロボットが取った後の時刻に猫が落とした毛は、時間をどう刻んでも同じ秒に床へ残るか。
## 整数の秒に取る 1 台目は、同じ秒に落ちた毛を取って違いを隠すため動かさない
static func _check_drop_after_pick(checker: SceneTree) -> void:
	var by_step: Array[PackedInt32Array] = []
	for step: float in [1.0, 0.25]:
		var state: Node = GameStateScript.new()
		state.initialize_from_storage(TEST_SAVE_PATH, PackedStringArray(["--hair-count=300"]))
		for surface_def: MansionLayout.SurfaceDef in state.current_layout.surfaces:
			var counts: Dictionary = state.save_data.building_progress.find_surface_hair(
				surface_def.surface_id
			).hair_counts
			for color_id: StringName in counts:
				counts[color_id] = 0
		state.save_data.building_progress.money = (
			RobotRulesScript.ROBOT_PRICE * RobotRulesScript.MAX_ROBOTS
		)
		var room_id: StringName = state.automation.get_cat_routes()[0]["stops"][0]["room_id"]
		for _robot: int in range(RobotRulesScript.MAX_ROBOTS):
			state.automation.buy_robot(room_id)
		state.automation.set_robot_route(0, [] as Array[StringName])
		var left_on_floor := PackedInt32Array()
		for _second: int in range(60):
			for _part: int in range(roundi(1.0 / step)):
				state.automation.advance(step)
			var left: int = 0
			for surface_def: MansionLayout.SurfaceDef in state.current_layout.surfaces:
				if (
					surface_def.room_id == room_id
					and surface_def.surface_type in MansionLayoutScript.WALKABLE
				):
					left += state.save_data.building_progress.find_surface_hair(
						surface_def.surface_id
					).total_count()
			left_on_floor.append(left)
		by_step.append(left_on_floor)
		state.free()
	checker._check(
		by_step[0] == by_step[1] and by_step[1].count(0) < 60 and by_step[1].count(0) > 0,
		"掃除ロボットが取った後に猫が落とした毛は、1 秒ずつ・0.25 秒ずつ進めても同じ秒に床へ残る (1 秒ごとの残り: %s)"
		% str(by_step),
	)
