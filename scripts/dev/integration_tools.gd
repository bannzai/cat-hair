extends RefCounted
## 手に持って使う道具とお金の入力統合テスト (scripts/dev/integration.gd から呼ぶ)。
## メインシーンを動かし、道具を買う → Q・道具のメニューで選ぶ → つまむ入力で使うと毛が減り取りこぼしが残る → 買取業者に売ると
## お金が増える流れと、8 つの道具を 1 回ずつ使った時の振る舞い (手元の姿・届く範囲の輪・使い方の 1 行)、粘着ローラーを
## 押したまま視点を動かして転がすこと、紙が 0 枚の粘着ローラー、掃除代が入ること、道具を買う画面の開閉を確かめる。

## 遊んでいる間の画面の表示の入力統合テスト
const IntegrationHudScript := preload("res://scripts/dev/integration_hud.gd")
## 道具の持ち替え (Q・数字キー・道具のメニュー)・手元の姿・粘着ローラーを転がす操作の入力統合テスト
const IntegrationHeldToolsScript := preload("res://scripts/dev/integration_held_tools.gd")
## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 毛を売る・掃除代の計算
const EconomyRulesScript := preload("res://scripts/economy/economy_rules.gd")
## 加工した物を含む在庫の売値の計算
const ProcessingRulesScript := preload("res://scripts/economy/processing_rules.gd")
## 状態管理 autoload スクリプト (買う物の種類の定数を使う)
const GameStateScript := preload("res://scripts/state/game_state.gd")
## メインシーンのスクリプト (本数の表示の書式を使う)
const MainScript := preload("res://scripts/main.gd")
## 手に持って使う道具のルールの計算 (レベル上げの値段)
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 場面名・出来事名のカタログ (効果音の名前)
const AudioCatalog := preload("res://scripts/audio/audio_catalog.gd")
## AudioManager の型解決と実行時取得用スクリプト参照
const AudioManagerScript := preload("res://scripts/audio/audio_manager.gd")
## 道具が 1 回で触れる範囲に何本も毛があるよう、検証の間だけ屋敷を組み直す毛の本数
const DENSE_HAIR_COUNT: int = 60000
## 取りこぼしの抽選の乱数のシード (結果を固定する)
const TOOL_RNG_SEED: int = 20261126
## 部屋の外 (屋敷の原点から十分離れた所) の位置。部屋のゲージを隠すことを確かめる時に立たせる
const OUTSIDE_MANSION_POSITION: Vector3 = Vector3(500.0, 0.0, 500.0)

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null
## 道具の持ち替え・手元の姿・転がす操作の検証
var _held: RefCounted = null


## 道具とお金の検証をすべて実行する (main はプレイ中のメインシーン)。終わったら元の調整値で屋敷を組み直す
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_tools.gd").new()
	suite._checker = checker
	suite._held = IntegrationHeldToolsScript.new()
	suite._held.checker = checker
	var original_tuning: MansionTuning = game_state.get_tuning()
	var dense_tuning: MansionTuning = original_tuning.clamped()
	dense_tuning.hair_count = DENSE_HAIR_COUNT
	game_state.apply_tuning_and_rebuild(dense_tuning, false)
	await checker.process_frame
	main.auto_advance_time = false
	main.tools.allow_uncaptured_use = true
	main.hand.allow_uncaptured_pluck = true
	main.tools.set_rng_seed(TOOL_RNG_SEED)
	await IntegrationHudScript.run_all(checker, main, game_state)
	await suite._verify_unowned_tool_and_shop_screen(main, game_state)
	await suite._verify_dev_money_grant(main, game_state)
	await suite._verify_dev_trader_look(main)
	await suite._verify_buy_use_and_sell(main, game_state)
	await suite._verify_empty_consumable(main, game_state)
	await suite._verify_every_tool_once(main, game_state)
	await suite._held.verify_ring_resizes(main)
	for look_step_px: float in [
		IntegrationHeldToolsScript.SLOW_LOOK_STEP_PX, IntegrationHeldToolsScript.FAST_LOOK_STEP_PX
	]:
		await suite._held.verify_roller_rolls(main, game_state, look_step_px)
	await suite._held.verify_roller_travel_and_reach(main, game_state)
	await suite._held.verify_roller_counts_reused_hair_ids(main, game_state)
	await suite._verify_cleaning_fee(main, game_state)
	await suite._verify_trader_range_and_room_gauge(main)
	await suite._verify_edge_inputs(main, game_state)
	await suite._verify_rebuild_resets_tools(main, game_state, dense_tuning)
	main.tools.allow_uncaptured_use = false
	main.hand.allow_uncaptured_pluck = false
	Input.action_release(HandController.ACTION_PLUCK)
	game_state.apply_tuning_and_rebuild(original_tuning, false)
	await checker.process_frame
	# 毛の本数を変えて組み直した直後は、きれいさの分母も新しい本数で求め直され、どの部屋も 0 になる
	var dirty_rooms: int = 0
	for room: MansionLayout.RoomDef in game_state.current_layout.rooms:
		if is_equal_approx(float(game_state.get_room_status(room.room_id)["cleanliness"]), 0.0):
			dirty_rooms += 1
	suite._check(
		dirty_rooms == game_state.current_layout.rooms.size(),
		"毛の本数を変えて屋敷を組み直した直後は、どの部屋もきれいさ 0 (%d / %d 部屋)"
		% [dirty_rooms, game_state.current_layout.rooms.size()],
	)


## 通常時と F3 の切り替え前後で、住人と道具の番号枠がプレイヤーに見えるかを確かめる
static func verify_debug_hud(checker: SceneTree, main: Node3D) -> void:
	var slots: Control = main.look_hud.get_node("ToolSlots")
	checker._check(
		not slots.is_visible_in_tree() and not main.room_gauge_panel.is_visible_in_tree()
		and main.tool_detail_label.is_visible_in_tree(),
		"通常の屋敷では住人と道具の番号枠を隠し、持っている道具の説明を表示する",
	)
	await checker._press_physical_key(KEY_F3)
	checker._check(
		main.perf_overlay.visible and main.perf_overlay.text.contains("fps")
		and slots.is_visible_in_tree() and main.room_gauge_panel.is_visible_in_tree()
		and main.player.controls_enabled,
		"F3 キー入力で住人・道具の番号枠・fps と 1 フレームの時間の表示が出て、歩く操作は続けられる",
	)
	await checker._press_physical_key(KEY_F3)
	checker._check(
		not main.perf_overlay.visible and not slots.is_visible_in_tree()
		and not main.room_gauge_panel.is_visible_in_tree(),
		"もう一度 F3 を押すと住人・道具の番号枠・fps の表示が隠れる",
	)


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 手だけを持っている時は Q でも数字キーでも持ち替わらず、持っていない道具は選べず、T キーで道具を買う画面が開閉し、
## 開いている間は操作が止まり他の画面が開かないか
func _verify_unowned_tool_and_shop_screen(main: Node3D, game_state: Node) -> void:
	var tools: ToolController = main.tools
	await _checker._press_physical_key(ToolController.NEXT_TOOL_KEY)
	await _checker._press_physical_key(KEY_2)
	_check(
		tools.get_selected_tool_id() == ToolCatalogScript.TOOL_HAND and main.hand.enabled,
		"手だけを持っている時は、Q を押しても数字キー (2) を押しても手のまま",
	)
	_check(
		not tools.select_tool(ToolCatalogScript.TOOL_TWEEZERS)
		and tools.get_selected_tool_id() == ToolCatalogScript.TOOL_HAND
		and tools.get_last_message().contains("持っていない"),
		"持っていないピンセットは選べず、手のまま「持っていない」と出る",
	)
	var slot_texts: Array[String] = main.look_hud.get_tool_slot_texts()
	_check(
		slot_texts == ["手"] and main.look_hud.get_selected_tool_slot_index() == 0,
		"右下の道具の枠は持っている道具 (手) だけで、手の枠が選ばれている (実際: %s)" % str(slot_texts),
	)
	await _checker._press_physical_key(KEY_T)
	_check(
		main.tool_shop_panel.visible and not main.player.controls_enabled
		and not main.hand.enabled and not tools.enabled,
		"T キーで道具を買う画面が開き、歩く・つまむ・道具を使う操作が止まる",
	)
	await _checker._press_physical_key(KEY_B)
	await _checker._press_physical_key(KEY_F1)
	_check(
		not main.hair_book_panel.visible and not main.dev_tuning_panel.visible,
		"道具を買う画面が開いている間は B・F1 で他の画面が開かない",
	)
	var roller_button: Button = main.tool_shop_panel.get_tool_button(
		ToolCatalogScript.TOOL_LINT_ROLLER
	)
	_check(
		game_state.get_money() == 0 and roller_button.disabled,
		"0 円では粘着ローラーの買うボタンが押せない",
	)
	await _checker._press_physical_key(KEY_T)
	_check(
		not main.tool_shop_panel.visible and main.player.controls_enabled and tools.enabled,
		"T キーをもう一度押すと道具を買う画面が閉じ、操作が戻る",
	)


## 開発者調整画面の所持金を足すボタンで、屋敷を作り直さずに所持金と右下の表示が増え、足す前は買えなかった一番高い道具が
## 道具を買う画面で買えるようになり、F5 で保存して読み込んだ後も足した額が残るか。0 円の状態から始め、終わったら 0 円に戻す
func _verify_dev_money_grant(main: Node3D, game_state: Node) -> void:
	var panel: DevTuningPanel = main.dev_tuning_panel
	var priciest: Dictionary = {}
	for tool_def: Dictionary in ToolCatalogScript.TOOLS:
		if priciest.is_empty() or int(tool_def["price"]) > int(priciest["price"]):
			priciest = tool_def
	var priciest_id: StringName = priciest["id"]
	var granted_total: int = 0
	for amount: int in DevTuningPanel.MONEY_GRANT_AMOUNTS:
		granted_total += amount
	_check(
		granted_total >= int(priciest["price"]),
		"所持金を足すボタンを全部押すと一番高い道具 (%s %d 円) を買える額になる" % [
			priciest["name"], int(priciest["price"])
		],
	)
	await _checker._press_physical_key(KEY_T)
	_check(
		game_state.get_money() == 0
		and main.tool_shop_panel.get_tool_button(priciest_id).disabled,
		"足す前 (0 円) は道具を買う画面で %s の買うボタンが押せない" % priciest["name"],
	)
	await _checker._press_physical_key(KEY_T)

	var hairs_before: int = game_state.get_total_remaining_hairs()
	await _checker._press_physical_key(KEY_F1)
	var expected_money: int = 0
	for index: int in range(panel.money_grant_buttons.size()):
		panel.money_grant_buttons[index].pressed.emit()
		await _checker.process_frame
		expected_money += DevTuningPanel.MONEY_GRANT_AMOUNTS[index]
		_check(
			game_state.get_money() == expected_money
			and main.look_hud.get_money_text()
			== "所持金 %s 円" % MainScript.format_hair_count(expected_money)
			and panel.visible,
			"開発者調整画面の「%s」で所持金が %d 円になり、右下の表示が変わり、画面は開いたまま (表示: %s)" % [
				panel.money_grant_buttons[index].text, expected_money, main.look_hud.get_money_text()
			],
		)
	_check(
		game_state.get_total_remaining_hairs() == hairs_before,
		"所持金を足しても屋敷は作り直されず、残りの毛の本数が変わらない",
	)
	var progress: BuildingProgress = game_state.save_data.building_progress
	_check(
		not progress.add_money(0) and not progress.add_money(-1)
		and game_state.get_money() == expected_money,
		"0 円以下を足そうとしても所持金は変わらない",
	)
	panel.set_comparing(true)
	var hidden_while_comparing: bool = not panel.money_grant_row.visible
	panel.set_comparing(false)
	_check(
		hidden_while_comparing and panel.money_grant_row.visible,
		"毛の描き方の比較中は所持金を足す行を隠し、通常プレイに戻ると出す",
	)
	await _checker._press_physical_key(KEY_F1)

	await _checker._press_physical_key(KEY_T)
	_check(
		not main.tool_shop_panel.get_tool_button(priciest_id).disabled,
		"所持金を足した後は道具を買う画面で %s の買うボタンが押せる" % priciest["name"],
	)
	await _checker._press_physical_key(KEY_T)

	await _checker._press_physical_key(KEY_F5)
	var saved: SaveData = SaveStorage.load_from_path(game_state.save_path)
	_check(
		saved != null and saved.building_progress.money == expected_money,
		"足した所持金 %d 円が F5 で保存され、読み込んだ後も残る" % expected_money,
	)
	game_state.save_data.building_progress.money = 0
	game_state.state_changed.emit()


## 道具を買い、選んで床の毛にかけると範囲の毛が減って取りこぼしが残り、跡と割合が出て、買取業者に売るとお金が増えるか
func _verify_buy_use_and_sell(main: Node3D, game_state: Node) -> void:
	var tools: ToolController = main.tools
	var roller: StringName = ToolCatalogScript.TOOL_LINT_ROLLER
	game_state.save_data.building_progress.money = 1000
	main.open_tool_shop()
	await _checker.process_frame
	var roller_button: Button = main.tool_shop_panel.get_tool_button(roller)
	_check(not roller_button.disabled, "1000 円あれば粘着ローラーの買うボタンが押せる")
	roller_button.pressed.emit()
	await _checker.process_frame
	var owned: OwnedTool = game_state.find_owned_tool(roller)
	_check(
		owned != null and owned.consumable_count == 20 and game_state.get_money() == 250
		and roller_button.text.begins_with("レベルを上げる"),
		"買うボタンで粘着ローラー (750 円・紙 20 枚) が持ち物に入り、ボタンがレベルを上げるに変わる",
	)
	main.close_tool_shop()
	await _held.verify_number_keys_do_not_switch(main)
	await _checker._press_physical_key(ToolController.NEXT_TOOL_KEY)
	_check(
		tools.get_selected_tool_id() == roller and not main.hand.enabled
		and not main.look_hud.get_node("ToolSlots").is_visible_in_tree()
		and main.look_hud.get_tool_slot_texts() == ["手", "粘着ローラー"]
		and main.look_hud.get_selected_tool_slot_index() == 1
		and main.tool_detail_label.text.contains("紙: 20 枚"),
		"番号枠を隠したまま Q を押すと、手の次に持っている粘着ローラーに持ち替わって手の操作が止まり、"
		+ "粘着ローラーの枠が選ばれ、紙の残りが出る (実際: %s)" % str(main.look_hud.get_tool_slot_texts()),
	)
	await _checker._press_physical_key(ToolController.NEXT_TOOL_KEY)
	_check(
		tools.get_selected_tool_id() == ToolCatalogScript.TOOL_HAND and main.hand.enabled,
		"持っている最後の道具 (粘着ローラー) で Q を押すと手に戻る",
	)
	_held.verify_held_view(main, ToolCatalogScript.TOOL_HAND)
	var menu_ids: Array[StringName] = [ToolCatalogScript.TOOL_HAND, roller]
	await _held.verify_tool_menu(main, menu_ids)
	_check(tools.get_selected_tool_id() == roller, "道具のメニューで粘着ローラーを選んで閉じる")
	_held.verify_held_view(main, roller)

	var result: Dictionary = await _use_on_floor(main, game_state)
	var hair_field: Node3D = main.mansion_world.get_hair_field()
	_check(
		bool(result["used"]) and int(result["in_range"]) >= 2
		and int(result["removed"]) > 0 and int(result["missed"]) > 0
		and int(result["removed"]) + int(result["missed"]) == int(result["in_range"]),
		"粘着ローラーを床の毛にかけると範囲の毛が減り、取りこぼしが残る (範囲 %d 本・取れた %d 本・残った %d 本: %s)"
		% [result["in_range"], result["removed"], result["missed"], result.get("message", "")],
	)
	_check(
		int(result["total_before"]) - game_state.get_total_remaining_hairs() == int(result["removed"])
		and int(result["field_before"]) - hair_field.get_remaining_count() == int(result["removed"])
		and game_state.get_raw_hair_stock_count() - int(result["stock_before"]) == int(result["removed"])
		and owned.consumable_count == 19,
		"取れた本数だけ残り本数・描いている毛が減って在庫が増え、紙を 1 枚使う",
	)
	var near_after: PackedInt32Array = hair_field.find_hairs_near(
		result["surface_index"],
		result["point"],
		float(ToolCatalogScript.find_tool(roller)["radius_m"]),
		hair_field.get_surface_visible_instance_count(result["surface_index"]),
	)
	_check(
		near_after.size() >= int(result["missed"]),
		"取りこぼした毛はかけた範囲に残っている (範囲に %d 本)" % near_after.size(),
	)
	var trace: MeshInstance3D = tools.get_trace()
	_check(
		trace != null and trace.global_position.distance_to(result["point"]) < 0.05
		and main.tool_message_label.text.contains("取りこぼし %d 本" % int(result["missed"]))
		and main.tool_message_label.text.contains("の %d 本のうち" % int(result["in_range"])),
		"かけた所に跡の円盤が出て、取りこぼした本数とかけた所の本数が出る (実際: %s)"
		% main.tool_message_label.text,
	)

	main.open_tool_shop()
	await _checker.process_frame
	_check(
		not main.is_near_trader() and main.tool_shop_panel.get_sell_button().disabled,
		"買取業者から離れている時は毛を売るボタンが押せない",
	)
	var money_far: int = game_state.get_money()
	main.tool_shop_panel.sell_requested.emit()
	await _checker.process_frame
	_check(game_state.get_money() == money_far, "買取業者から離れている時は売る操作でお金が変わらない")
	main.close_tool_shop()
	main.player.set_spawn(main.mansion_world.get_trader_position() + Vector3(1.0, 0.0, -1.0), 0.0)
	await _checker.physics_frame
	await _checker.physics_frame
	main.open_tool_shop()
	await _checker.process_frame
	var stock_value: int = ProcessingRulesScript.stock_value(
		game_state.save_data.building_progress.hair_stocks
	)
	var sell_button: Button = main.tool_shop_panel.get_sell_button()
	_check(
		main.is_near_trader() and not sell_button.disabled and stock_value > 0,
		"裏口の買取業者の近くでは毛を売るボタンが押せる",
	)
	var money_before: int = game_state.get_money()
	sell_button.pressed.emit()
	await _checker.process_frame
	_check(
		game_state.get_money() == money_before + stock_value
		and game_state.get_raw_hair_stock_count() == 0
		and main.look_hud.get_money_text()
		== "所持金 %s 円" % MainScript.format_hair_count(game_state.get_money())
		and (
			AudioManagerScript.resolve(_checker) == null
			or (AudioManagerScript.resolve(_checker) as AudioManagerScript).get_last_sfx_event_name()
			== AudioCatalog.SFX_EARN_MONEY
		),
		"毛を売ると売値 %d 円だけお金が増え、在庫が 0 本になり、所持金の表示が変わり、効果音 earn_money が鳴る"
		% stock_value,
	)
	main.close_tool_shop()


## 紙が 0 枚の粘着ローラーは使えず毛が変わらず、紙を買い足すとまた使えるか
func _verify_empty_consumable(main: Node3D, game_state: Node) -> void:
	var roller: StringName = ToolCatalogScript.TOOL_LINT_ROLLER
	var owned: OwnedTool = game_state.find_owned_tool(roller)
	owned.consumable_count = 0
	var aimed: bool = await _aim_at_floor_hairs(main)
	var before_total: int = game_state.get_total_remaining_hairs()
	await _checker.press_and_release_use()
	_check(
		aimed and game_state.get_total_remaining_hairs() == before_total
		and owned.consumable_count == 0
		and main.tool_message_label.text.contains("紙が無い"),
		"紙が 0 枚の粘着ローラーを使っても毛が減らず、「紙が無い」と出る",
	)
	main.open_tool_shop()
	await _checker.process_frame
	var refill: Button = main.tool_shop_panel.get_refill_button(roller)
	var money_before: int = game_state.get_money()
	refill.pressed.emit()
	await _checker.process_frame
	_check(
		owned.consumable_count == 20 and game_state.get_money() == money_before - 10,
		"紙の買い足しボタンで紙が 20 枚になり 10 円減る",
	)
	main.close_tool_shop()
	await _verify_capture_click(main, game_state, owned)


## マウスを捕捉していない時のクリックと、捕捉する最初のクリックでは道具を使わず、捕捉した後のクリックで使うか
func _verify_capture_click(main: Node3D, game_state: Node, owned: OwnedTool) -> void:
	var tools: ToolController = main.tools
	await _aim_at_floor_hairs(main)
	var before_total: int = game_state.get_total_remaining_hairs()
	tools.allow_uncaptured_use = false
	Input.action_press(HandController.ACTION_PLUCK)
	await _checker.process_frame
	await _checker.process_frame
	_check(
		owned.consumable_count == 20 and game_state.get_total_remaining_hairs() == before_total,
		"マウスを捕捉していない時のクリックでは道具を使わない",
	)
	Input.action_release(HandController.ACTION_PLUCK)
	await _checker.process_frame
	await _checker.process_frame
	# 捕捉する最初のクリック: 前のフレームは捕捉しておらず押してもいない所から、同じフレームで捕捉して押す
	tools.allow_uncaptured_use = true
	Input.action_press(HandController.ACTION_PLUCK)
	await _checker.process_frame
	await _checker.process_frame
	Input.action_release(HandController.ACTION_PLUCK)
	await _checker.process_frame
	_check(
		owned.consumable_count == 20 and game_state.get_total_remaining_hairs() == before_total,
		"マウスを捕捉する最初のクリックでは道具を使わず、紙も減らない",
	)
	await _checker.press_and_release_use()
	_check(owned.consumable_count == 19, "捕捉した後のクリックでは道具を使い、紙が 1 枚減る")
	await _verify_switch_while_held(main, owned)


## 手でつまむ入力を押したまま道具へ持ち替えると、押し直すまで道具を使わないか
func _verify_switch_while_held(main: Node3D, owned: OwnedTool) -> void:
	var tools: ToolController = main.tools
	await IntegrationHeldToolsScript.select_with_q(_checker, main, ToolCatalogScript.TOOL_HAND)
	await HandAim.aim_at_floor_hair(_checker, main)
	Input.action_press(HandController.ACTION_PLUCK)
	await _checker.process_frame
	await _checker.process_frame
	await _checker._press_physical_key(ToolController.NEXT_TOOL_KEY)
	await _checker.process_frame
	await _checker.process_frame
	_check(
		tools.get_selected_tool_id() == ToolCatalogScript.TOOL_LINT_ROLLER
		and owned.consumable_count == 19,
		"手の操作を押したまま粘着ローラーへ持ち替えても道具を使わない",
	)
	Input.action_release(HandController.ACTION_PLUCK)
	await _checker.process_frame
	await _checker.press_and_release_use()
	_check(owned.consumable_count == 18, "持ち替えた後に押し直すと粘着ローラーを使う")


## 手に持つ 8 つの道具を 1 回ずつ使う: 手はつまんで 1 本抜け、毛を取る 5 つは範囲の毛が減り、ライトは点いて消え、
## ブラシは猫がいないので何も変わらない (大型の道具は scripts/dev/integration_big_tools.gd が確かめる)
func _verify_every_tool_once(main: Node3D, game_state: Node) -> void:
	var tools: ToolController = main.tools
	game_state.save_data.building_progress.money = 100000
	var hand_tools: Array[Dictionary] = ToolCatalogScript.hand_held_tools()
	for tool_def: Dictionary in hand_tools:
		if tool_def["id"] != ToolCatalogScript.TOOL_HAND:
			game_state.purchase(GameStateScript.PURCHASE_TOOL, tool_def["id"])
	_check(
		game_state.save_data.building_progress.owned_tools.size() == 7,
		"手以外の 7 つの道具を買える",
	)
	await _held.verify_q_cycle(main)
	await _held.verify_tool_menu_fits_with_every_tool(main)
	var used_ids: Array[StringName] = []
	for tool_def: Dictionary in hand_tools:
		var tool_id: StringName = tool_def["id"]
		if not await IntegrationHeldToolsScript.select_with_q(_checker, main, tool_id):
			_check(false, "%s を Q で選べる" % tool_def["name"])
			continue
		_held.verify_held_view(main, tool_id)
		match tool_def["kind"]:
			ToolCatalogScript.KIND_HAND:
				if await _pluck_with_hand(main, game_state):
					used_ids.append(tool_id)
			ToolCatalogScript.KIND_SWEEP:
				var result: Dictionary = await _use_on_floor(main, game_state)
				var removed: int = int(result.get("removed", 0))
				_check(
					bool(result.get("ring_visible", false))
					and is_equal_approx(float(result["ring_radius"]), float(tool_def["radius_m"])),
					"%s で床の毛を狙うと、狙いの点に届く半径 %.2f m の輪が出る"
					% [tool_def["name"], float(tool_def["radius_m"])],
				)
				_check(
					bool(result.get("used", false)) and removed > 0
					and int(result["total_before"]) - game_state.get_total_remaining_hairs() == removed,
					"%s を床の毛にかけると %d 本取れて残り本数が同じだけ減る (範囲 %d 本: %s)"
					% [
						tool_def["name"],
						removed,
						int(result.get("in_range", 0)),
						result.get("message", ""),
					],
				)
				if removed > 0:
					used_ids.append(tool_id)
				if bool(result.get("used", false)):
					var left_in_range: int = main.mansion_world.get_hair_field().find_hairs_near(
						result["surface_index"],
						result["point"],
						float(tool_def["radius_m"]),
						game_state.get_total_remaining_hairs()
					).size()
					_check(
						left_in_range == int(result["missed"])
						and left_in_range >= 1
						and removed <= int(tool_def["max_hairs"]),
						"%s の取りこぼしの本数 %d が、かけた範囲に実際に残る本数 %d と同じで、取れた本数は 1 回で触れる上限 %d 以下"
						% [tool_def["name"], int(result["missed"]), left_in_range, int(tool_def["max_hairs"])],
					)
			ToolCatalogScript.KIND_LIGHT:
				_check(
					not tools.held_view.get_ring().visible,
					"毛を光らせるライト (毛を範囲で取らない道具) では床を狙っても届く範囲の輪を出さない",
				)
				var before_light: int = game_state.get_total_remaining_hairs()
				await _checker.press_and_release_use()
				var on: bool = tools.is_glow_light_on()
				await _checker.press_and_release_use()
				_check(
					on and not tools.is_glow_light_on()
					and game_state.get_total_remaining_hairs() == before_light,
					"毛を光らせるライトは 1 回目で点き、2 回目で消え、毛の本数は変わらない",
				)
				if on:
					used_ids.append(tool_id)
			ToolCatalogScript.KIND_CAT:
				var before_brush: int = game_state.get_total_remaining_hairs()
				var money_brush: int = game_state.get_money()
				# 猫を狙いの先から外す (猫がいない時の振る舞いを確かめる。猫を狙った時は integration_automation.gd で確かめる)
				var cats_root: Node3D = main.automation.get_node("Cats")
				cats_root.position = Vector3(0.0, -100.0, 0.0)
				await _checker.press_and_release_use()
				cats_root.position = Vector3.ZERO
				_check(
					main.tool_message_label.text.contains("猫がいない")
					and game_state.get_total_remaining_hairs() == before_brush
					and game_state.get_money() == money_brush
					and not bool(tools.brush_cat(&"")["used"]),
					"ブラシは狙いの先 (床の毛) に猫がいなければ「猫がいない」と出て、毛の本数とお金が変わらない",
				)
				used_ids.append(tool_id)
	_check(
		used_ids.size() == 8,
		"8 つの道具を 1 回ずつ使えた (実際: %s)" % str(used_ids),
	)

	await preload("res://scripts/dev/integration_tool_contact.gd").verify(_checker, main)


## 時間が 60 秒の区切りをまたぐと、機嫌に比例した掃除代が所持金に入り、今いる部屋のゲージが部屋の様子と一致するか
func _verify_cleaning_fee(main: Node3D, game_state: Node) -> void:
	await _checker.process_frame
	var room: MansionLayout.RoomDef = main.get_current_room()
	await _checker._press_physical_key(KEY_F3)
	_check(room != null and main.room_gauge_panel.visible, "部屋の中では部屋のゲージが出る")
	if room == null:
		return
	var status: Dictionary = game_state.get_room_status(room.room_id)
	_check(
		is_equal_approx(main.cleanliness_bar.value, 100.0 * float(status["cleanliness"]))
		and is_equal_approx(main.mood_bar.value, 100.0 * float(status["mood"]))
		and main.cleaning_fee_label.text.contains("%d 円" % int(status["cleaning_fee"]))
		and main.room_name_label.text.contains(room.display_name),
		"部屋のゲージのきれいさ・機嫌・掃除代が今いる部屋の様子と一致する",
	)
	var progress: BuildingProgress = game_state.save_data.building_progress
	progress.elapsed_seconds = EconomyRulesScript.PAYMENT_INTERVAL_SECONDS - 0.001
	var money_before: int = game_state.get_money()
	await IntegrationHeldToolsScript.select_with_q(_checker, main, ToolCatalogScript.TOOL_HAND)
	main.player.look_at_point(main.player.get_camera().global_position + Vector3.UP)
	main.auto_advance_time = true
	await _checker.create_timer(0.2).timeout
	main.auto_advance_time = false
	await _checker._press_physical_key(KEY_E)
	_check(
		game_state.get_money() > money_before
		and progress.elapsed_seconds > EconomyRulesScript.PAYMENT_INTERVAL_SECONDS
		and main.get_pluck_popup_text().contains("掃除代"),
		"プレイ中に 60 秒の区切りをまたぐと掃除代が所持金に入り、空振りしても「掃除代 +N 円」が残る (%d → %d 円)"
		% [money_before, game_state.get_money()],
	)


## 道具の届く範囲 (粘着ローラーの半径) に毛が IntegrationHeldTools.MIN_HAIRS_IN_RANGE 本以上ある床の点を、画面中央で狙う。狙えたら true
func _aim_at_floor_hairs(main: Node3D) -> bool:
	return (
		await HandAim.aim_at_floor_hairs(
			_checker,
			main,
			float(ToolCatalogScript.find_tool(ToolCatalogScript.TOOL_LINT_ROLLER)["radius_m"]),
			IntegrationHeldToolsScript.MIN_HAIRS_IN_RANGE
		)
		>= 0
	)


## F1 の選択欄から候補を順に試し、帽子姿に戻す。どの姿でも E で販売画面を開けるかを確かめる。
func _verify_dev_trader_look(main: Node3D) -> void:
	var panel: DevTuningPanel = main.dev_tuning_panel
	var option: OptionButton = panel.trader_look_option
	var models: Array[String] = ["buyer", "buyer_cat_hood", "buyer_cat_mask", "buyer_peddler"]
	var captions: Array[String] = ["帽子をかぶせた見た目", "猫耳のフード", "猫の面", "大帽子の行商人"]
	var body: Node3D = main.mansion_world.get_node("Trader/Body")
	_check(
		option.item_count == models.size() and option.get_selected_id() == MansionWorld.TraderLook.HAT
		and body.get_child(0).scene_file_path == "res://assets/models/buyer.glb",
		"開発者調整画面には買取業者の見た目が 4 つあり、はじめは帽子の見た目",
	)
	for look: MansionWorld.TraderLook in [
		MansionWorld.TraderLook.CAT_HOOD,
		MansionWorld.TraderLook.CAT_MASK,
		MansionWorld.TraderLook.PEDDLER,
		MansionWorld.TraderLook.HAT,
	]:
		await _checker._press_physical_key(KEY_F1)
		var index: int = option.get_item_index(look)
		option.select(index)
		option.item_selected.emit(index)
		await _checker.process_frame
		body = main.mansion_world.get_node("Trader/Body")
		_check(
			panel.visible and option.get_item_text(index) == captions[look]
			and main.mansion_world.get_trader_look() == look
			and body.get_child_count() == 1
			and body.get_child(0).scene_file_path == "res://assets/models/%s.glb" % models[look],
			"「%s」を選ぶと買取業者がその場で選んだモデルに替わる" % captions[look],
		)
		await _checker._press_physical_key(KEY_F1)
		await _verify_talk_to_trader(main)


## 買取業者の胸を狙うと売る操作が案内され、案内されたキーで販売画面を開けるか。
## 照準を外した時や話せる距離の外では同じ入力で販売画面を開かないか。
func _verify_talk_to_trader(main: Node3D) -> void:
	var trader: Vector3 = main.mansion_world.get_trader_position()
	var chest: Vector3 = trader + Vector3.UP * 1.1
	var guide: Label = main.look_hud.get_node("GuideLabel")
	main.player.set_spawn(trader + Vector3.FORWARD * 1.5, 0.0)
	await _checker.physics_frame
	main.player.look_at_point(chest)
	main.hand.allow_uncaptured_pluck = false
	await _checker._press_physical_key(KEY_E)
	_check(not guide.is_visible_in_tree() and not main.tool_shop_panel.visible,
		"マウスを解放した状態では買取業者の案内が消え、E で販売画面が開かない")
	main.hand.allow_uncaptured_pluck = true
	main.player.controls_enabled = false
	await _checker._press_physical_key(KEY_E)
	_check(not guide.is_visible_in_tree() and not main.tool_shop_panel.visible,
		"操作を止めている間は買取業者を狙っても案内と販売画面が出ない")
	main.player.controls_enabled = true
	var blocker := HandAim.block_view(main, main.player.get_camera().global_position, chest)
	await _checker.physics_frame
	await _checker.physics_frame
	await _checker._press_physical_key(KEY_E)
	_check(not (guide.is_visible_in_tree() and guide.text == LookPrototypeHud.TALK_GUIDE_TEXT)
		and not main.tool_shop_panel.visible, "間に壁があると買取業者の案内と販売画面が出ない")
	blocker.queue_free()
	await _checker.physics_frame
	await _checker.physics_frame
	await _checker.process_frame
	await _checker.process_frame
	_check(
		guide.is_visible_in_tree() and guide.text == LookPrototypeHud.TALK_GUIDE_TEXT
		and main.crosshair.is_visible_in_tree(),
		"近くの買取業者に照準を合わせると、E / 左クリックで話しかける案内が見える (実際: %s)" % guide.text,
	)
	await _checker._press_physical_key(KEY_E)
	_check(
		main.tool_shop_panel.is_visible_in_tree()
		and main.tool_shop_panel.get_sell_button().is_visible_in_tree(),
		"買取業者に向けて E を押すと毛を売るボタンが見える",
	)
	main.close_tool_shop()
	main.player.look_at_point(main.player.get_camera().global_position + Vector3.FORWARD)
	await _checker.process_frame
	await _checker.process_frame
	await _checker._press_physical_key(KEY_E)
	_check(
		not (guide.is_visible_in_tree() and guide.text == LookPrototypeHud.TALK_GUIDE_TEXT)
		and not main.tool_shop_panel.visible, "照準を外すと売る案内が消え、E で販売画面が開かない",
	)
	main.player.set_spawn(trader + Vector3.FORWARD * 2.5, 0.0)
	await _checker.physics_frame
	main.player.look_at_point(chest)
	await _checker.process_frame
	await _checker.process_frame
	await _checker._press_physical_key(KEY_E)
	_check(
		not (guide.is_visible_in_tree() and guide.text == LookPrototypeHud.TALK_GUIDE_TEXT)
		and not main.tool_shop_panel.visible, "離れた買取業者を狙っても売る案内と販売画面が出ない",
	)


## 買取業者に売れるのは足元から 2m (main.TRADER_RANGE_M) の内側だけで、部屋の外では部屋のゲージを隠し、
## 図鑑を開いている間は T キーで道具を買う画面が開かないか
func _verify_trader_range_and_room_gauge(main: Node3D) -> void:
	var trader: Vector3 = main.mansion_world.get_trader_position()
	main.player.set_spawn(trader + Vector3(0.0, 0.0, -(main.TRADER_RANGE_M - 0.1)), 0.0)
	await _checker.physics_frame
	await _checker.physics_frame
	var near_inside: bool = main.is_near_trader()
	main.player.set_spawn(trader + Vector3(0.0, 0.0, -(main.TRADER_RANGE_M + 0.1)), 0.0)
	await _checker.physics_frame
	await _checker.physics_frame
	_check(
		near_inside and not main.is_near_trader(),
		"買取業者の足元から 1.9m では売れ、2.1m では売れない",
	)
	main.toggle_hair_book()
	await _checker._press_physical_key(KEY_T)
	_check(
		main.hair_book_panel.visible and not main.tool_shop_panel.visible,
		"図鑑を開いている間は T キーで道具を買う画面が開かない",
	)
	main.close_hair_book()
	main.player.set_spawn(OUTSIDE_MANSION_POSITION, 0.0)
	await _checker.process_frame
	await _checker.process_frame
	_check(
		main.perf_overlay.visible and main.get_current_room() == null
		and not main.room_gauge_panel.visible,
		"F3 の表示中も、どの部屋の床の上にもいない時は部屋のゲージを隠す",
	)
	await _checker._press_physical_key(KEY_F3)


## 道具を使う・選ぶ・買う操作の端の入力: 狙いの先に毛の付く表面が無い時、道具を買う画面を開いている間の Q キー、
## 表に無い道具の id、開発者画面を開いている間の T キー、持っている道具のボタン (レベル上げ)、x だけが部屋の範囲に入る位置
func _verify_edge_inputs(main: Node3D, game_state: Node) -> void:
	var tools: ToolController = main.tools
	var roller: StringName = ToolCatalogScript.TOOL_LINT_ROLLER
	var owned: OwnedTool = game_state.find_owned_tool(roller)
	await _aim_at_floor_hairs(main)
	await IntegrationHeldToolsScript.select_with_q(_checker, main, roller)
	main.player.look_at_point(main.player.get_camera().global_position + Vector3(0.0, 5.0, 0.01))
	await _checker.physics_frame
	var paper_before: int = owned.consumable_count
	var total_before: int = game_state.get_total_remaining_hairs()
	await _checker.press_and_release_use()
	_check(
		main.hand.aim_target().is_empty()
		and owned.consumable_count == paper_before
		and game_state.get_total_remaining_hairs() == total_before
		and tools.get_last_message().contains("表面が無い"),
		"天井を狙って道具を使うと、紙も毛も変わらず「表面が無い」と出る (%s)" % tools.get_last_message(),
	)
	var guide: Label = main.look_hud.get_node("GuideLabel")
	_check(
		main.crosshair.is_visible_in_tree() and guide.is_visible_in_tree()
		and guide.text == ToolCatalogScript.usage(roller)
		and not tools.held_view.get_ring().visible,
		"粘着ローラーで毛の無い天井を狙うと、照準と粘着ローラーの使い方の 1 行が見え、届く範囲の輪は出ない (実際: %s)"
		% guide.text,
	)
	main.open_tool_shop()
	await _checker._press_physical_key(ToolController.NEXT_TOOL_KEY)
	_check(
		not main.crosshair.is_visible_in_tree()
		and not main.look_hud.get_node("GuideLabel").is_visible_in_tree(),
		"粘着ローラーを持って道具を買う画面を開くと照準と手の案内が消える",
	)
	_check(
		tools.get_selected_tool_id() == roller,
		"道具を買う画面を開いている間は Q で道具を持ち替えない",
	)
	game_state.save_data.building_progress.money = 100000
	main.tool_shop_panel.refresh(game_state, main.is_near_trader())
	var level_before: int = owned.level
	main.tool_shop_panel.get_tool_button(roller).pressed.emit()
	await _checker.process_frame
	var audio_manager: AudioManagerScript = AudioManagerScript.resolve(_checker) as AudioManagerScript
	_check(
		owned.level == level_before + 1
		and game_state.get_money() == 100000 - ToolRulesScript.level_up_price(roller, level_before)
		and (
			audio_manager == null
			or audio_manager.get_last_sfx_event_name() == AudioCatalog.SFX_BUY_TOOL
		),
		"持っている道具のボタンを押すとレベルが 1 上がり、その値段だけお金が減り、効果音 buy_tool が鳴る",
	)
	main.close_tool_shop()
	_check(
		not tools.select_tool(&"no_such_tool") and tools.get_selected_tool_id() == roller,
		"表に無い道具の id では持ち替えない",
	)
	main.open_dev_panel()
	await _checker._press_physical_key(KEY_T)
	_check(
		main.dev_tuning_panel.visible and not main.tool_shop_panel.visible,
		"開発者画面を開いている間は T キーで道具を買う画面が開かない",
	)
	main.close_dev_panel()
	var room: MansionLayout.RoomDef = game_state.current_layout.rooms[0]
	main.player.set_spawn(Vector3(room.center.x, 0.0, OUTSIDE_MANSION_POSITION.z), 0.0)
	await _checker.process_frame
	_check(
		main.get_current_room() == null,
		"x だけが部屋の範囲に入り z が外れる位置は、どの部屋にもいない",
	)


## 毛を光らせるライトを点けた後に屋敷を組み直すと、手に持ち替わってライトが消えるか
## (組み直した進行にはライトが無く、点けたまま消す手段が無くなるため)
func _verify_rebuild_resets_tools(main: Node3D, game_state: Node, tuning: MansionTuning) -> void:
	var tools: ToolController = main.tools
	await IntegrationHeldToolsScript.select_with_q(_checker, main, ToolCatalogScript.TOOL_GLOW_LIGHT)
	if not tools.is_glow_light_on():
		await _checker.press_and_release_use()
	var lit: bool = tools.is_glow_light_on()
	game_state.apply_tuning_and_rebuild(tuning, false)
	await _checker.process_frame
	_check(
		lit and not tools.is_glow_light_on()
		and tools.get_selected_tool_id() == ToolCatalogScript.TOOL_HAND
		and main.hand.enabled
		and game_state.find_owned_tool(ToolCatalogScript.TOOL_GLOW_LIGHT) == null,
		"ライトを点けた後に屋敷を組み直すと、ライトが消えて手に持ち替わる",
	)


## 床の毛を狙い、選んでいる道具を 1 回使い、結果と使う前の本数を返す (狙えなければ "used" が false)
func _use_on_floor(main: Node3D, game_state: Node) -> Dictionary:
	if not await _aim_at_floor_hairs(main):
		return {
			"used": false,
			"in_range": 0,
			"removed": 0,
			"missed": 0,
			"message": "床の毛を狙える位置が見つからない",
			"total_before": game_state.get_total_remaining_hairs(),
		}
	await _checker.process_frame
	var target: Dictionary = main.hand.aim_target()
	var ring: MeshInstance3D = main.tools.held_view.get_ring()
	var before: Dictionary = {
		"ring_visible": ring.visible and ring.global_position.distance_to(target["point"]) < 0.05,
		"ring_radius": (ring.mesh as TorusMesh).outer_radius,
		"total_before": game_state.get_total_remaining_hairs(),
		"field_before": main.mansion_world.get_hair_field().get_remaining_count(),
		"stock_before": game_state.get_raw_hair_stock_count(),
		"surface_index": int(target["surface_index"]),
		"point": target["point"],
	}
	var captured: Array[Dictionary] = []
	var on_used: Callable = func(result: Dictionary) -> void: captured.append(result)
	main.tools.tool_used.connect(on_used)
	await _checker.press_and_release_use()
	main.tools.tool_used.disconnect(on_used)
	var result: Dictionary = (
		captured[0]
		if not captured.is_empty()
		else {
			"used": false,
			"in_range": 0,
			"removed": 0,
			"missed": 0,
			"message": "つまむ入力で道具が使われなかった",
		}
	)
	result.merge(before, true)
	return result


## 手で床の毛を 1 本つまんで抜く。抜けたら true
func _pluck_with_hand(main: Node3D, game_state: Node) -> bool:
	var aimed: int = await HandAim.aim_at_floor_hair(_checker, main)
	var before_total: int = game_state.get_total_remaining_hairs()
	await _checker._press_physical_key(KEY_E)
	await _checker.process_frame
	var plucked: bool = aimed >= 0 and game_state.get_total_remaining_hairs() < before_total
	_check(plucked, "手を選んでつまむ入力を 1 回押すと床の毛が抜ける")
	return plucked
