extends RefCounted
## 大型の道具の入力統合テスト (scripts/dev/integration.gd から呼ぶ)。業務用の吸引車・建物を覆う粘着シート・アンドロイド・
## 毛の加工機・毛を運ぶダンプカーを道具を買う画面で買って使い、加工してから売ると毛のまま売るより多く入るかを確かめる。

## 道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 状態管理 autoload スクリプト (買う物の種類の定数を使う)
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 床の毛を狙う手順 (掃除機を床の毛に向ける)
const HandAimScript := preload("res://scripts/dev/hand_aim.gd")
## 住人の依頼 (探し物・逃げた猫) の入力統合テスト (大型の道具の後に続けて動かす)
const IntegrationRequests := preload("res://scripts/dev/integration_requests.gd")
## Q で道具を持ち替える手順
const IntegrationHeldToolsScript := preload("res://scripts/dev/integration_held_tools.gd")
## 道具のルールの計算
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 毛の加工機とダンプカーの計算
const ProcessingRulesScript := preload("res://scripts/economy/processing_rules.gd")
## 面ごとの毛データ型スクリプト (色の定数を使う)
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")
## 毛・加工品在庫データ型スクリプト
const HairStockScript := preload("res://scripts/data/hair_stock.gd")
## 部屋ごとにかける道具で、部屋の毛が 1 回で取り切れないことを確かめられる屋敷全体の毛の本数
const DENSE_HAIR_COUNT: int = 60000
## この検証の間だけ使う描く本数の上限。DENSE_HAIR_COUNT の 1/10 にし、部屋の面ごとの描いている毛が吸引車・アンドロイドの
## 1 面で触れる本数より少なくなって、埋もれた毛からも取る経路を通るようにする
const DENSE_DRAW_BUDGET: int = DENSE_HAIR_COUNT / 10
## 毛の描画・管理 (描く本数の上限の既定値)
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 道具の取りこぼしの抽選の乱数のシード (結果を毎回同じにする)
const RNG_SEED: int = 20261127
## 掃除機を毛の無い所に向けるため、狙いの周りの毛を消す半径 (m)。掃除機が届く半径 (0.5 m) より広くし、範囲に毛を残さない
const VACUUM_CLEAR_RADIUS_M: float = 0.8
## 加工を確かめる在庫の、色ごとの毛のままの本数
const STOCK_HAIRS_PER_COLOR: int = 500

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null


## 大型の道具の検証をすべて実行する (main はプレイ中のメインシーン)。終わったら元の調整値で屋敷を組み直す
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_big_tools.gd").new()
	suite._checker = checker
	var original_tuning: MansionTuning = game_state.get_tuning()
	var dense_tuning: MansionTuning = original_tuning.clamped()
	dense_tuning.hair_count = DENSE_HAIR_COUNT
	# 描く本数を総本数より少なくし、部屋ごとにかける道具が埋もれた毛からも取る経路 (呼び出し元の apply_room_removal) を通す
	main.mansion_world.hair_draw_budget = DENSE_DRAW_BUDGET
	game_state.apply_tuning_and_rebuild(dense_tuning, false)
	await checker.process_frame
	main.auto_advance_time = false
	main.tools.allow_uncaptured_use = true
	main.tools.set_rng_seed(RNG_SEED)
	main.big_tools.set_rng_seed(RNG_SEED)
	game_state.save_data.building_progress.money = 20000000
	await suite._verify_suction_truck(main, game_state)
	await suite._verify_adhesive_sheet(main, game_state)
	await suite._verify_android(main, game_state)
	await suite._verify_processing_and_selling(main, game_state)
	await suite._verify_dump_truck(main, game_state)
	await suite._verify_rebuild_clears_big_tools(main, game_state, dense_tuning)
	main.tools.allow_uncaptured_use = false
	Input.action_release(HandController.ACTION_PLUCK)
	main.mansion_world.hair_draw_budget = HairFieldScript.DEFAULT_DRAW_BUDGET
	game_state.apply_tuning_and_rebuild(original_tuning, false)
	await checker.process_frame
	await IntegrationRequests.run_all(checker, main, game_state)


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 道具を買う画面で tool_id の買うボタンを押す。買えたら true
func _buy_in_shop(main: Node3D, game_state: Node, tool_id: StringName) -> bool:
	var owned_before: int = ToolRulesScript.count_owned(
		game_state.save_data.building_progress.owned_tools, tool_id
	)
	main.open_tool_shop()
	await _checker.process_frame
	main.tool_shop_panel.get_tool_button(tool_id).pressed.emit()
	await _checker.process_frame
	main.close_tool_shop()
	await _checker.process_frame
	return (
		ToolRulesScript.count_owned(game_state.save_data.building_progress.owned_tools, tool_id)
		== owned_before + 1
	)


## 部屋 room の中に立つ (部屋の南寄りから中央を向く)
func _stand_in_room(main: Node3D, room: MansionLayout.RoomDef) -> void:
	main.player.set_spawn(room.center + Vector3(0.0, 0.0, room.size.z * 0.3), 0.0)
	await _checker.physics_frame
	await _checker.physics_frame
	main.player.look_at_point(room.center)


## 吸引車を買い、Q で選ぶと運転席からの眺めになって使い方の 1 行が出て、使うと今いる部屋の毛が取り切らずに減り、描く毛も同じだけ減るか。
## 部屋の外では使えず、道具を買う画面を開くと運転席が隠れ、手に持ち替えると運転席から降りるか
func _verify_suction_truck(main: Node3D, game_state: Node) -> void:
	var truck: StringName = ToolCatalogScript.TOOL_SUCTION_TRUCK
	_check(await _buy_in_shop(main, game_state, truck), "道具を買う画面で業務用の吸引車を買える")
	var room: MansionLayout.RoomDef = game_state.current_layout.rooms[0]
	await _stand_in_room(main, room)
	await IntegrationHeldToolsScript.select_with_q(_checker, main, truck)
	await _checker.process_frame
	await _checker.process_frame
	var guide: Label = main.look_hud.get_node("GuideLabel")
	_check(
		main.tools.get_selected_tool_id() == truck and main.tools.is_in_driver_seat()
		and main.look_hud.get_tool_slot_texts().has("業務用の吸引車")
		and main.tools.held_view.get_model() == null
		and guide.is_visible_in_tree() and guide.text == ToolCatalogScript.usage(truck),
		"Q で吸引車を選ぶと運転席からの眺めになり、枠に吸引車が出て、手元の道具の姿は出さず、"
		+ "使い方の 1 行が出る (実際: %s を選んでいて操作は %s、吸引車を持っているか %s、案内: %s)"
		% [
			main.tools.get_selected_tool_id(), main.tools.enabled,
			main.tools.owns_tool(truck), "%s (見える: %s)" % [guide.text, guide.visible],
		],
	)
	await _checker.process_frame
	var detail: Label = main.tool_detail_label
	_check(
		detail.text.contains(ToolCatalogScript.find_tool(truck)["name"]) and detail.get_line_count() == 1,
		"吸引車の名前が右下の一行に収まる (行数: %d / 上限 %d)"
		% [detail.get_line_count(), detail.max_lines_visible],
	)
	var room_before: int = int(game_state.get_room_status(room.room_id)["hair_count"])
	var field_before: int = main.mansion_world.get_hair_field().get_remaining_count()
	await _checker.press_and_release_use()
	var room_after: int = int(game_state.get_room_status(room.room_id)["hair_count"])
	var removed: int = room_before - room_after
	_check(
		removed > 0 and room_after > 0
		and field_before - main.mansion_world.get_hair_field().get_remaining_count() == removed
		and main.tool_message_label.text.begins_with("+%s 本 (触れた毛 " % NumberText.grouped(removed)),
		"吸引車を使うと今いる部屋の毛が %d 本減って取り切らず (残り %d 本)、描く毛も同じだけ減り、減った本数が桁区切りで先頭に出る (%s)"
		% [removed, room_after, main.tool_message_label.text],
	)
	main.open_tool_shop()
	await _checker.process_frame
	var hidden_in_shop: bool = not main.tools.is_in_driver_seat()
	main.close_tool_shop()
	await _checker.process_frame
	_check(
		hidden_in_shop and main.tools.is_in_driver_seat(),
		"道具を買う画面を開いている間は運転席が隠れ、閉じると運転席に戻る",
	)
	main.player.set_spawn(Vector3(500.0, 0.0, 500.0), 0.0)
	await _checker.physics_frame
	await _checker.physics_frame
	var total_outside: int = game_state.get_total_remaining_hairs()
	await _checker.press_and_release_use()
	_check(
		game_state.get_total_remaining_hairs() == total_outside
		and main.tool_message_label.text.contains("部屋の中で使う"),
		"部屋の外では吸引車を使っても毛が変わらず「部屋の中で使う」と出る",
	)
	await IntegrationHeldToolsScript.select_with_q(_checker, main, ToolCatalogScript.TOOL_HAND)
	_check(
		main.tools.get_selected_tool_id() == ToolCatalogScript.TOOL_HAND
		and not main.tools.is_in_driver_seat(),
		"手に持ち替えると運転席から降りる",
	)


## 粘着シートを買い、Q で選ぶと使い方の 1 行が出て、部屋で使うと、床一面にシートが敷かれ、シートを 1 枚使い、床とカーペットの毛だけが減るか
func _verify_adhesive_sheet(main: Node3D, game_state: Node) -> void:
	var sheet: StringName = ToolCatalogScript.TOOL_ADHESIVE_SHEET
	_check(await _buy_in_shop(main, game_state, sheet), "道具を買う画面で建物を覆う粘着シートを買える")
	var room: MansionLayout.RoomDef = game_state.current_layout.rooms[1]
	await _stand_in_room(main, room)
	await IntegrationHeldToolsScript.select_with_q(_checker, main, sheet)
	var guide: Label = main.look_hud.get_node("GuideLabel")
	_check(
		guide.is_visible_in_tree() and guide.text == ToolCatalogScript.usage(sheet),
		"粘着シートを選ぶと使い方の 1 行が出る (実際: %s)" % guide.text,
	)
	var owned: OwnedTool = game_state.find_owned_tool(sheet)
	var non_floor_before: int = _room_hairs_not_on(
		game_state, room.room_id, MansionLayout.WALKABLE
	)
	var room_before: int = int(game_state.get_room_status(room.room_id)["hair_count"])
	await _checker.press_and_release_use()
	var trace: Node3D = main.tools.get_trace()
	await _checker.process_frame
	await _checker.process_frame
	_check(
		trace != null and trace.get_node_or_null("Film") != null,
		"粘着シートの形が、使った後の 2 フレームのうちに組み立てられる",
	)
	_check(
		main.tools.get_selected_tool_id() == sheet
		and owned.consumable_count == 2
		and trace != null and trace.name == "AdhesiveSheet"
		and absf(trace.global_position.x - room.center.x) < 0.01
		and int(game_state.get_room_status(room.room_id)["hair_count"]) < room_before
		and _room_hairs_not_on(game_state, room.room_id, MansionLayout.WALKABLE)
		== non_floor_before,
		"粘着シートを選んで使うと、部屋の床一面にシートが敷かれ、シートが 3 → %d 枚になり、床とカーペットの毛だけが減る"
		% owned.consumable_count,
	)
	var gauge: ConsumableGauge = main.look_hud.consumable_gauge
	var plenty: bool = (
		gauge.is_visible_in_tree() and gauge.get_text().begins_with("シート あと 2 枚")
		and gauge.get_segments() == Vector2i(2, 3) and not gauge.is_low()
	)
	owned.consumable_count = 1
	main._refresh_hud()
	_check(
		plenty and gauge.is_low() and gauge.get_segments() == Vector2i(1, 3)
		and gauge.get_text().contains("残りわずか"),
		"シートを敷くと残りの表示が 2 枚に減り、最後の 1 枚で少なくなった知らせが出る (実際: %s)" % gauge.get_text(),
	)
	owned.consumable_count = 0
	var total_empty: int = game_state.get_total_remaining_hairs()
	await _checker.press_and_release_use()
	_check(
		game_state.get_total_remaining_hairs() == total_empty
		and main.tool_message_label.text.contains("シートが無い"),
		"シートが 0 枚では敷けず、「シートが無い」と出る",
	)
	await IntegrationHeldToolsScript.select_with_q(_checker, main, ToolCatalogScript.TOOL_HAND)


## アンドロイドを買うと選ばずに働き、時間が進むと毛のいちばん多い部屋を掃除し、描く毛も同じだけ減り、姿が出るか
func _verify_android(main: Node3D, game_state: Node) -> void:
	_check(
		await _buy_in_shop(main, game_state, ToolCatalogScript.TOOL_ANDROID),
		"道具を買う画面でアンドロイドを買える",
	)
	var dirtiest: StringName = main.big_tools.dirtiest_room_id()
	var room_before: int = int(game_state.get_room_status(dirtiest)["hair_count"])
	var total_before: int = game_state.get_total_remaining_hairs()
	main.auto_advance_time = true
	await _checker.create_timer(BigToolSite.ANDROID_INTERVAL_SECONDS + 0.5).timeout
	main.auto_advance_time = false
	var removed: int = total_before - game_state.get_total_remaining_hairs()
	var root: Node3D = main.big_tools.get_models_root()
	_check(
		removed > 0
		and int(game_state.get_room_status(dirtiest)["hair_count"]) < room_before
		and main.mansion_world.get_hair_field().get_remaining_count()
		== game_state.get_total_remaining_hairs()
		and root != null and root.get_node_or_null("Android") != null,
		"アンドロイドは %.0f 秒たつと毛のいちばん多い部屋を掃除し (%d 本)、描く毛も同じ本数になり、屋敷に姿が出る"
		% [BigToolSite.ANDROID_INTERVAL_SECONDS, removed],
	)
	await _verify_android_exchanges_vacuum_pack(main, game_state)


## 掃除機のパックが一杯の時、アンドロイドがいれば掃除機を選んで使うとパックを交換してから吸い、
## アンドロイドがいなければ吸わずに「パックが一杯」と出るか
func _verify_android_exchanges_vacuum_pack(main: Node3D, game_state: Node) -> void:
	var vacuum: StringName = ToolCatalogScript.TOOL_VACUUM
	if game_state.find_owned_tool(vacuum) == null:
		game_state.purchase(GameStateScript.PURCHASE_TOOL, vacuum)
	var owned: OwnedTool = game_state.find_owned_tool(vacuum)
	await IntegrationHeldToolsScript.select_with_q(_checker, main, vacuum)
	await HandAimScript.aim_at_floor_hair(_checker, main)
	main.player.look_at_point(main.player.global_position + Vector3(0.0, 10.0, 0.0))
	owned.consumable_count = 0
	var money_at_ceiling: int = game_state.get_money()
	await _checker.press_and_release_use()
	_check(
		owned.consumable_count == 0 and game_state.get_money() == money_at_ceiling
		and main.tool_message_label.text.contains("毛の付く表面が無い"),
		"パックが一杯の掃除機で天井を狙って使っても、アンドロイドは交換せずお金が減らない (%s)"
		% main.tool_message_label.text,
	)
	await HandAimScript.aim_at_floor_hair(_checker, main)
	var target: Dictionary = main.hand.aim_target()
	var hair_field: Node3D = main.mansion_world.get_hair_field()
	var near_ids: PackedInt32Array = hair_field.find_hairs_near(
		target["surface_index"], target["point"], VACUUM_CLEAR_RADIUS_M,
		hair_field.get_remaining_count()
	)
	# 消した毛を GameState からも同じ本数だけ減らすため、毛を取るのに消耗品の要らないピンセットを使う
	if game_state.find_owned_tool(ToolCatalogScript.TOOL_TWEEZERS) == null:
		game_state.purchase(GameStateScript.PURCHASE_TOOL, ToolCatalogScript.TOOL_TWEEZERS)
	var cleared: Dictionary = {}
	# 描いている毛を消すと埋もれた毛から描き足され、狙いの範囲にまた毛が出るため、この面の埋もれた毛を先に消す
	var buried: PackedInt32Array = HairFieldScript.buried_group_counts(
		hair_field, target["surface_index"]
	)
	for group: int in range(buried.size()):
		HairFieldScript.remove_buried_hairs(hair_field, target["surface_index"], group, buried[group])
		var buried_color: StringName = SurfaceHairScript.STANDARD_COLORS[group]
		cleared[buried_color] = int(cleared.get(buried_color, 0)) + buried[group]
	for hair_id: int in near_ids:
		var color_id: StringName = main.mansion_world.get_hair_color_id(hair_id)
		cleared[color_id] = int(cleared.get(color_id, 0)) + 1
		hair_field.remove_hair(hair_id)
	game_state.apply_tool_sweep(
		ToolCatalogScript.TOOL_TWEEZERS,
		{main.mansion_world.get_surface_def(target["surface_index"]).surface_id: cleared},
	)
	var money_bare: int = game_state.get_money()
	await _checker.press_and_release_use()
	_check(
		owned.consumable_count == 0 and game_state.get_money() == money_bare
		and main.tool_message_label.text.contains("範囲に取れる毛が無い")
		and not main.tool_message_label.text.contains("円が足りない"),
		"パックが一杯の掃除機で毛の無い所を狙って使っても、アンドロイドは交換せずお金が減らず、お金ではなく毛が無いことを出す (%s)"
		% main.tool_message_label.text,
	)
	await HandAimScript.aim_at_floor_hair(_checker, main)
	var money_before: int = game_state.get_money()
	var total_before: int = game_state.get_total_remaining_hairs()
	await _checker.press_and_release_use()
	_check(
		main.tools.get_selected_tool_id() == vacuum
		and owned.consumable_count == ToolRulesScript.refilled_count(vacuum, 0) - 1
		and (
			game_state.get_money()
			== money_before - int(ToolCatalogScript.find_tool(vacuum)["refill_price"])
		)
		and game_state.get_total_remaining_hairs() < total_before
		and main.tool_message_label.text.begins_with("アンドロイドがパックを交換した"),
		"パックが一杯の掃除機を使うと、アンドロイドが交換してから吸い、空きが 24 回になり、「アンドロイドがパックを交換した」と出る (%s)"
		% main.tool_message_label.text,
	)
	var android: OwnedTool = game_state.find_owned_tool(ToolCatalogScript.TOOL_ANDROID)
	game_state.save_data.building_progress.owned_tools.erase(android)
	owned.consumable_count = 0
	var total_without: int = game_state.get_total_remaining_hairs()
	await _checker.press_and_release_use()
	game_state.save_data.building_progress.owned_tools.append(android)
	_check(
		owned.consumable_count == 0
		and game_state.get_total_remaining_hairs() == total_without
		and main.tool_message_label.text.contains("パックが一杯"),
		"アンドロイドがいない時、パックが一杯の掃除機は吸わず「パックが一杯」と出る (%s)" % main.tool_message_label.text,
	)
	var money_saved: int = game_state.get_money()
	game_state.save_data.building_progress.money = 29
	await _checker.press_and_release_use()
	_check(
		owned.consumable_count == 0 and game_state.get_money() == 29
		and main.tool_message_label.text.contains("30 円が足りない"),
		"アンドロイドがいてもお金が交換の値段に足りない時は、交換せず「30 円が足りない」と出る (%s)"
		% main.tool_message_label.text,
	)
	game_state.save_data.building_progress.money = money_saved
	owned.consumable_count = ToolRulesScript.refilled_count(vacuum, 0)
	await IntegrationHeldToolsScript.select_with_q(_checker, main, ToolCatalogScript.TOOL_HAND)


## 加工機を道具を買う画面で並べて買い、時間が進むと在庫が加工され、買取業者に売ると毛のまま売るより多く入るか
func _verify_processing_and_selling(main: Node3D, game_state: Node) -> void:
	var progress: BuildingProgress = game_state.save_data.building_progress
	progress.hair_stocks = standard_stocks(STOCK_HAIRS_PER_COLOR)
	var raw_value: int = ProcessingRulesScript.stock_value(progress.hair_stocks)
	var bought: int = 0
	for _index: int in range(3):
		if await _buy_in_shop(main, game_state, ToolCatalogScript.TOOL_HAIR_PROCESSOR):
			bought += 1
	var root: Node3D = main.big_tools.get_models_root()
	_check(
		bought == 3 and root != null and root.get_node_or_null("HairProcessor2") != null,
		"道具を買う画面で毛の加工機を 3 台並べて買え、買取業者の横に 3 台並ぶ",
	)
	await _verify_processor_work_view(main, game_state)
	progress.hair_stocks = standard_stocks(STOCK_HAIRS_PER_COLOR)
	progress.elapsed_seconds = ProcessingRulesScript.PROCESS_INTERVAL_SECONDS - 0.01
	main.auto_advance_time = true
	await _checker.create_timer(0.3).timeout
	main.auto_advance_time = false
	_check(
		ProcessingRulesScript.stock_value(progress.hair_stocks) > raw_value,
		"プレイ中の時間が加工の区切り (10 秒) をまたぐと、手で時間を進めなくても加工機が加工する",
	)
	game_state.advance_time(ProcessingRulesScript.PROCESS_INTERVAL_SECONDS * 3.0)
	var processed_value: int = ProcessingRulesScript.stock_value(progress.hair_stocks)
	var has_doll: bool = false
	for stock: HairStock in progress.hair_stocks:
		if stock.form == HairStockScript.FORM_DOLL and stock.hair_color == SurfaceHairScript.COLOR_WHITE:
			has_doll = true
	_check(
		has_doll and processed_value > raw_value,
		"プレイ中に時間が進むと加工機 3 台が色ごとに加工し、白の人形ができて在庫の売値が上がる (%d → %d 円)"
		% [raw_value, processed_value],
	)
	main.player.set_spawn(main.mansion_world.get_trader_position() + Vector3(1.0, 0.0, -1.0), 0.0)
	await _checker.physics_frame
	await _checker.physics_frame
	main.open_tool_shop()
	await _checker.process_frame
	var label_has_products: bool = main.tool_shop_panel.get_money_label_text().contains("人形")
	var money_before: int = game_state.get_money()
	main.tool_shop_panel.get_sell_button().pressed.emit()
	await _checker.process_frame
	main.close_tool_shop()
	var earned: int = game_state.get_money() - money_before
	_check(
		label_has_products and earned == processed_value and earned > raw_value
		and progress.hair_stocks.is_empty(),
		"加工してから買取業者に売ると %d 円入り、同じ毛を毛のまま売る %d 円より多い (道具を買う画面に人形の個数が出る)"
		% [earned, raw_value],
	)


## 加工機が毛を待たせている間は揺れ、加工すると弾んで作った物の個数を上に出し、毛が無くなると止まるか
func _verify_processor_work_view(main: Node3D, game_state: Node) -> void:
	var progress: BuildingProgress = game_state.save_data.building_progress
	main.big_tools.auto_advance_effects = false
	var view: ProcessorWorkView = main.big_tools.get_processor_view(0)
	progress.hair_stocks = standard_stocks(400)
	main.big_tools.refresh_models()
	main.big_tools.advance_effects(0.06)
	_check(
		view.has_work and absf(view.body.rotation.z) > 0.001 and not view.popup.visible,
		"加工する毛がある間、加工機は小さく揺れ、作った物の字はまだ出ない",
	)
	progress.elapsed_seconds = 0.0
	game_state.advance_time(ProcessingRulesScript.PROCESS_INTERVAL_SECONDS)
	await _checker.process_frame
	main.big_tools.advance_effects(0.06)
	_check(
		view.popup.visible and view.popup.text == "人形 +1" and absf(view.body.scale.y - 1.0) > 0.01,
		"毛 400 本を加工すると、加工機の上に「人形 +1」が出て本体が弾む (実際: %s)" % view.popup.text,
	)
	main.big_tools.advance_effects(ProcessorWorkView.POPUP_SECONDS)
	_check(
		not view.has_work and not view.popup.visible
		and view.body.scale.is_equal_approx(Vector3.ONE) and is_zero_approx(view.body.rotation.z),
		"加工する毛が無くなると、字が消えて加工機が元の姿で止まる",
	)
	main.big_tools.auto_advance_effects = true


## ダンプカーを買うと、買取業者から離れていても道具を買う画面から呼んで在庫を運び出して売れるか
func _verify_dump_truck(main: Node3D, game_state: Node) -> void:
	_check(
		await _buy_in_shop(main, game_state, ToolCatalogScript.TOOL_DUMP_TRUCK),
		"道具を買う画面で毛を運ぶダンプカーを買える",
	)
	var progress: BuildingProgress = game_state.save_data.building_progress
	progress.hair_stocks = []
	main.open_tool_shop()
	await _checker.process_frame
	_check(
		main.tool_shop_panel.get_haul_button().visible
		and main.tool_shop_panel.get_haul_button().disabled,
		"在庫が空の時は、ダンプカーのボタンは出るが押せない",
	)
	main.close_tool_shop()
	await _checker.process_frame
	progress.hair_stocks = standard_stocks(STOCK_HAIRS_PER_COLOR)
	var stock_value: int = ProcessingRulesScript.stock_value(progress.hair_stocks)
	var rooms: Array = game_state.current_layout.rooms
	await _stand_in_room(main, rooms[rooms.size() - 1])
	main.open_tool_shop()
	await _checker.process_frame
	var haul_button: Button = main.tool_shop_panel.get_haul_button()
	var can_haul: bool = (
		not main.is_near_trader() and main.tool_shop_panel.get_sell_button().disabled
		and haul_button.visible and not haul_button.disabled
	)
	var money_before: int = game_state.get_money()
	haul_button.pressed.emit()
	await _checker.process_frame
	main.close_tool_shop()
	var root: Node3D = main.big_tools.get_models_root()
	_check(
		can_haul and game_state.get_money() == money_before + stock_value
		and progress.hair_stocks.is_empty()
		and main.get_pluck_popup_text().contains("ダンプカー")
		and root != null and root.get_node_or_null("DumpTruck") != null,
		"買取業者から離れていてもダンプカーのボタンで在庫 (%d 円分) を運び出して売れ、「ダンプカーで…運んだ」と出て、裏口の外に停まる"
		% stock_value,
	)


## 屋敷を組み直すと、大型の道具の姿 (加工機・ダンプカー・アンドロイド) が消え、運転席から降りるか
func _verify_rebuild_clears_big_tools(
	main: Node3D, game_state: Node, tuning: MansionTuning
) -> void:
	await _stand_in_room(main, game_state.current_layout.rooms[0])
	await IntegrationHeldToolsScript.select_with_q(
		_checker, main, ToolCatalogScript.TOOL_SUCTION_TRUCK
	)
	var seated: bool = main.tools.is_in_driver_seat()
	game_state.apply_tuning_and_rebuild(tuning, false)
	await _checker.process_frame
	var root: Node3D = main.big_tools.get_models_root()
	_check(
		seated and not main.tools.is_in_driver_seat()
		and root != null and root.get_child_count() == 0,
		"運転席に座ったまま屋敷を組み直すと運転席から降り、大型の道具の姿が消える",
	)


## 部屋 room_id の毛のうち、表面の種類が surface_types に入らない面の本数を返す
func _room_hairs_not_on(
	game_state: Node, room_id: StringName, surface_types: Array[StringName]
) -> int:
	var total: int = 0
	for surface_def: MansionLayout.SurfaceDef in game_state.current_layout.surfaces:
		if surface_def.room_id != room_id or surface_types.has(surface_def.surface_type):
			continue
		var surface: SurfaceHair = game_state.save_data.building_progress.find_surface_hair(
			surface_def.surface_id
		)
		if surface != null:
			total += surface.total_count()
	return total


## 白・黒・三毛の毛のままを hairs_per_color 本ずつ持つ在庫を作る (大型の道具の撮影も使う)
static func standard_stocks(hairs_per_color: int) -> Array[HairStock]:
	var stocks: Array[HairStock] = []
	for color_id: StringName in SurfaceHairScript.STANDARD_COLORS:
		var stock: HairStock = HairStockScript.new()
		stock.hair_color = color_id
		stock.count = hairs_per_color
		stocks.append(stock)
	return stocks
