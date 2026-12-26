extends RefCounted
## 初めて毛を取ってから売るまでの案内の入力統合テスト (scripts/dev/integration.gd から呼ぶ)。
## 実際の入力で毛を取り、買取業者に話しかけて売り、案内が出る・向きが合う・画面を開くと隠れる・売った後は出ないことを確かめる。

## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 売値の計算
const ProcessingRulesScript := preload("res://scripts/economy/processing_rules.gd")


## 在庫が無くまだ売っていない状態から始め、終わったら所持金を元に戻す
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var progress: BuildingProgress = game_state.save_data.building_progress
	var guide: SellGuidePanel = main.play_guide.sell_guide
	var layout: MansionLayout = game_state.current_layout
	var money_before: int = progress.money
	main.hand.allow_uncaptured_pluck = true
	progress.hair_stocks.clear()
	game_state.save_data.has_sold_hairs = false
	await checker.process_frame
	await checker.process_frame
	checker._check(not guide.is_visible_in_tree(), "毛をまだ取っていない間は、売る案内が出ない")

	await _pluck_floor_hair(checker, main)
	checker._check(
		game_state.get_raw_hair_stock_count() > 0 and guide.is_visible_in_tree(),
		"初めて毛を取って在庫ができると、売る案内が出る",
	)
	main.player.set_spawn(layout.spawn_position, layout.spawn_yaw)
	await checker.process_frame
	await checker.process_frame
	checker._check(
		guide.get_place_text().contains("買取業者は左 ")
		and guide.get_place_text().contains(layout.rooms[0].display_name),
		"屋敷に入った位置では、買取業者が左にいることと部屋の名前が出る (実際: %s)" % guide.get_place_text(),
	)
	var trader: Vector3 = main.mansion_world.get_trader_position()
	main.player.look_at_point(trader + Vector3.UP)
	await checker.process_frame
	await checker.process_frame
	checker._check(
		guide.get_place_text().contains("買取業者は正面"),
		"買取業者の方を向くと、案内の向きが正面に変わる (実際: %s)" % guide.get_place_text(),
	)
	await checker._press_physical_key(KEY_T)
	await checker.process_frame
	checker._check(not guide.is_visible_in_tree(), "売る・買う画面を開いている間は、売る案内が隠れる")
	await checker._press_physical_key(KEY_T)
	await checker.process_frame
	checker._check(guide.is_visible_in_tree(), "売らずに画面を閉じると、売る案内がまた出る")

	main.player.set_spawn(trader + Vector3.FORWARD * 1.5, 0.0)
	await checker.physics_frame
	await checker.physics_frame
	main.player.look_at_point(trader + Vector3.UP * 1.1)
	await checker._press_physical_key(KEY_E)
	var stock_value: int = ProcessingRulesScript.stock_value(progress.hair_stocks)
	main.tool_shop_panel.get_sell_button().pressed.emit()
	checker._check(
		main.tool_shop_panel.visible and stock_value > 0
		and progress.money == money_before + stock_value,
		"案内のとおり買取業者に話しかけて売ると、売値 %d 円が入る" % stock_value,
	)
	main.close_tool_shop()
	await _pluck_floor_hair(checker, main)
	checker._check(
		game_state.get_raw_hair_stock_count() > 0 and not guide.is_visible_in_tree(),
		"1 度売った後は、また毛を取っても売る案内が出ない",
	)
	progress.money = money_before
	main.hand.allow_uncaptured_pluck = false


## 床の毛を狙い、E の入力で取る
static func _pluck_floor_hair(checker: SceneTree, main: Node3D) -> void:
	checker._check(await HandAim.aim_at_floor_hair(checker, main) >= 0, "売る案内の検証で床の毛を狙える")
	await checker._press_physical_key(KEY_E)
	await checker.process_frame
	await checker.process_frame
