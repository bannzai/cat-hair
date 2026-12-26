extends RefCounted
## 住人の機嫌の一覧 (ResidentMoodPanel) の入力統合テスト (scripts/dev/integration_next_building.gd から、部屋が最も多い
## 最後の建物で呼ぶ)。K キーの開閉、部屋の毛と機嫌を変えた時の状態の切り替わり、ほかの表示と重ならないことを確かめる。

## 掃除代・機嫌の計算 (取る本数)
const EconomyRulesScript := preload("res://scripts/economy/economy_rules.gd")
## 屋敷の作り (部屋の住人の id)
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 画面の表示の検証 (照準の周りとして空けておく大きさ)
const IntegrationHudScript := preload("res://scripts/dev/integration_hud.gd")
## 幅の検証に使う、1 部屋に残る毛の本数 (既定の 9,999,999 本の建物で 1 部屋に残る本数と同じ 7 桁)
const WIDE_HAIR_COUNT: int = 2888888

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null


## 一覧の検証をすべて実行する (main はプレイ中のメインシーン。毛の本数と機嫌は変えたまま返す)
static func run_all(checker: SceneTree, main: Node3D, state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_resident_mood.gd").new()
	suite._checker = checker
	# 猫と掃除ロボットが毛の本数を動かさないようにする
	var automation_was_running: bool = main.automation.auto_advance
	main.automation.auto_advance = false
	var tuning: MansionTuning = state.get_tuning().clamped()
	# 最初の屋敷の既定の部屋の数。最後の建物では 10 部屋になる
	tuning.room_count = MansionTuning.new().room_count
	state.apply_tuning_and_rebuild(tuning, false)
	await suite._verify_open_and_current_room(main, state)
	await suite._verify_state_changes(main, state)
	await suite._verify_hidden_by_other_views(main)
	await suite._verify_layout(main, state)
	await checker._press_physical_key(KEY_K)
	suite._check(not main.resident_mood_panel.visible, "K キーをもう一度押すと一覧が閉じる")
	main.automation.auto_advance = automation_was_running


## 部屋 room_id の残りの毛を hair_count 本、住人の機嫌を mood にする (屋敷の描き直しはしない)
static func set_room(state: Node, room_id: StringName, hair_count: int, mood: float) -> void:
	var progress: BuildingProgress = state.save_data.building_progress
	var remaining: int = hair_count
	for surface_def: MansionLayout.SurfaceDef in state.current_layout.surfaces:
		if surface_def.room_id != room_id:
			continue
		var surface: SurfaceHair = progress.find_surface_hair(surface_def.surface_id)
		if surface == null:
			continue
		surface.hair_counts = {SurfaceHair.COLOR_WHITE: remaining}
		remaining = 0
	progress.resident_moods[MansionBuilderScript.resident_id_for_room(room_id)] = mood


## 最初は閉じていて、K キーで開き、部屋に入った時の知らせが消えた後も今いる部屋のきれいさと機嫌が見える
func _verify_open_and_current_room(main: Node3D, state: Node) -> void:
	var panel: ResidentMoodPanel = main.resident_mood_panel
	var room: MansionLayout.RoomDef = state.current_layout.rooms[0]
	set_room(state, room.room_id, 0, 0.5)
	main.player.set_spawn(room.center, 0.0)
	await _checker.physics_frame
	await _checker.process_frame
	_check(not panel.visible, "住人の機嫌の一覧は、開くまで出さない")
	await _checker._press_physical_key(KEY_K)
	main.notices._process(HudNotices.ROOM_STATUS_SECONDS + 0.1)
	await _checker.process_frame
	var lines: PackedStringArray = panel.get_lines()
	_check(
		panel.is_visible_in_tree() and main.player.controls_enabled
		and not main.notices.room_status_label.visible
		and not main.perf_overlay.visible
		and lines[-1].contains("きれいさ 100%") and lines[-1].contains("機嫌 50%"),
		"K キーで開くと、操作を止めずに、部屋に入った知らせが消えた後も今いる部屋のきれいさと機嫌が見える (実際: %s)" % lines[-1],
	)
	_check(
		lines.size() == state.current_layout.rooms.size() + 1,
		"今いる部屋の行の前に、全部の部屋の行がある (実際: %d 行)" % lines.size(),
	)


## 部屋の毛の本数と機嫌を変えると、片付け不足 → 待てばご機嫌 → ご機嫌 → ご機嫌 低下中 に切り替わる
func _verify_state_changes(main: Node3D, state: Node) -> void:
	var room: MansionLayout.RoomDef = state.current_layout.rooms[1]
	var initial: int = state.get_room_status(room.room_id)["initial_hair_count"]
	var allowed: int = initial - EconomyRulesScript.hairs_to_clean(initial, initial)
	set_room(state, room.room_id, allowed + 1, 0.5)
	await _check_row(main, "%s 片付け不足 あと 1 本" % room.display_name)
	set_room(state, room.room_id, allowed, 0.5)
	await _check_row(main, "%s 待てばご機嫌 約 30 秒" % room.display_name)
	# 掃除をせずに時間だけを進める (小数の誤差の分、30 秒より 1 秒長くする)
	state.advance_time(10.0)
	await _check_row(main, "%s 待てばご機嫌 約 20 秒" % room.display_name)
	state.advance_time(21.0)
	await _check_row(main, "%s ご機嫌" % room.display_name)
	set_room(state, room.room_id, allowed + 1, 0.9)
	await _check_row(main, "%s ご機嫌 低下中 あと 1 本" % room.display_name)


## 道具を買う画面と開発者向けの表示を出している間は隠れて K も効かず、閉じると開いたまま戻る。
## 道具を買う画面には、片付けが足りない部屋と待てばよい部屋の数を出す
func _verify_hidden_by_other_views(main: Node3D) -> void:
	var panel: ResidentMoodPanel = main.resident_mood_panel
	var state: Node = main.get_game_state()
	var rooms: Array[MansionLayout.RoomDef] = state.current_layout.rooms
	for index: int in range(rooms.size()):
		var initial: int = state.get_room_status(rooms[index].room_id)["initial_hair_count"]
		set_room(state, rooms[index].room_id, initial if index < 3 else 0, 0.5 if index < 5 else 1.0)
	main.open_tool_shop()
	await _checker._press_physical_key(KEY_K)
	var summary: String = main.tool_shop_panel.get_mood_summary_label().text
	_check(
		not panel.visible
		and summary.begins_with("片付け不足 3 部屋・待てばご機嫌 2 部屋 (約 30 秒)"),
		"道具を買う画面では一覧を隠し、片付け不足と待てばよい部屋の数を出す (実際: %s)" % summary,
	)
	for index: int in range(3):
		set_room(state, rooms[index].room_id, 0, 0.7)
	await _checker.process_frame
	await _checker.process_frame
	summary = main.tool_shop_panel.get_mood_summary_label().text
	_check(
		summary.begins_with("待てばご機嫌 5 部屋 (約 30 秒)"),
		"片付けがすべて足りると、待つ秒数だけを出す (実際: %s)" % summary,
	)
	main.close_tool_shop()
	await _checker.process_frame
	await _checker.process_frame
	_check(panel.visible, "道具を買う画面を閉じると、開いていた一覧が戻る")
	main.set_debug_hud_visible(true)
	await _checker.process_frame
	await _checker.process_frame
	_check(not panel.visible, "開発者向けの表示を出している間は一覧を隠す")
	main.set_debug_hud_visible(false)
	await _checker.process_frame
	await _checker.process_frame


## 10 部屋の一覧が最も広い文言でも、画面に収まり、照準の周り・在庫の枠・操作の一覧・右下の消耗品の面の場所に重ならない
func _verify_layout(main: Node3D, state: Node) -> void:
	var rooms: Array[MansionLayout.RoomDef] = state.current_layout.rooms
	for index: int in range(rooms.size()):
		set_room(state, rooms[index].room_id, WIDE_HAIR_COUNT, 0.9 if index == 0 else 0.5)
	main.play_guide.set_controls_guide_open(true)
	await _checker.process_frame
	await _checker.process_frame
	await _checker.process_frame
	var rect: Rect2 = main.resident_mood_panel.get_global_rect()
	var screen: Rect2 = main.get_viewport().get_visible_rect()
	var half: Vector2 = IntegrationHudScript.CROSSHAIR_CLEAR_HALF_SIZE_PX
	var crosshair_area: Rect2 = Rect2(screen.size * 0.5 - half, half * 2.0)
	var controls: Control = main.play_guide.get_node("ControlsGuide")
	var stock: Control = main.stock_label.get_parent()
	var gauge_top: float = (
		screen.size.y - LookPrototypeHud.SCREEN_MARGIN_PX - LookPrototypeHud.CONSUMABLE_BOTTOM_LIFT_PX
		- LookPrototypeHud.CONSUMABLE_MAX_HEIGHT_PX
	)
	_check(
		rooms.size() == 10 and screen.encloses(rect)
		and is_equal_approx(rect.end.x, screen.size.x - LookPrototypeHud.SCREEN_MARGIN_PX)
		and not rect.intersects(crosshair_area)
		and not rect.intersects(controls.get_global_rect())
		and not rect.intersects(stock.get_global_rect())
		and rect.end.y <= gauge_top,
		"%d 部屋の一覧 %s は、照準の周り %s・在庫の枠 %s・操作の一覧 %s・右下の面 (上端 %.0f) に重ならない" % [
			rooms.size(), rect, crosshair_area, stock.get_global_rect(),
			controls.get_global_rect(), gauge_top,
		],
	)
	main.play_guide.set_controls_guide_open(false)


## 一覧を描き直した後に、行 expected がちょうどあるか
func _check_row(main: Node3D, expected: String) -> void:
	await _checker.process_frame
	await _checker.process_frame
	var lines: PackedStringArray = main.resident_mood_panel.get_lines()
	_check(lines.has(expected), "一覧に「%s」の行がある (実際: %s)" % [expected, "｜".join(lines)])


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)
