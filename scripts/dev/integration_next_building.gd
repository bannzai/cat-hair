extends RefCounted
## 次の建物へ進む入力統合テスト (scripts/dev/integration.gd から呼ぶ)。道具を買う画面の「次の建物へ進む」ボタンが、
## 住人全員がご機嫌の時だけ押せ、押すとホテル に組み直されて手の強化を持ち越すことと、
## 自動テストプレイの bot が次の建物へ進んで節目を付けることを確かめる。

## 次の建物へ進む決まりの計算
const BuildingRulesScript := preload("res://scripts/building/building_rules.gd")
## 自動テストプレイの bot (次の建物へ進む 1 手と節目)
const PlaytestBotScript := preload("res://scripts/dev/playtest_bot.gd")
## メインシーンのスクリプト (知らせを出しておく秒の定数を使う)
const MainScript := preload("res://scripts/main.gd")
## 状態管理 autoload スクリプト (買う物の種類の定数を使う)
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 手の強化の id
const HandRulesScript := preload("res://scripts/hand/hand_rules.gd")
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 道具の定義 (置いていく道具の id)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 住人全員をご機嫌にする処理と、道具を買えるよう持たせる所持金
const SelfcheckNextBuildingScript := preload("res://scripts/dev/selfcheck_next_building.gd")
## bot の取りこぼしと珍しい毛の抽選のシード (結果を毎回同じにする)
const BOT_SEED: int = 16
## 進む前に屋敷で遊んだことにする秒 (成績の知らせで 60 分と出る)
const PLAYED_SECONDS: float = 3600.0

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null


## 次の建物へ進む検証をすべて実行する (main はプレイ中のメインシーン)。終わったら成績と手の強化を消し、
## 元の調整値で最初の屋敷を組み直す
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_next_building.gd").new()
	suite._checker = checker
	var original_tuning: MansionTuning = game_state.get_tuning()
	var original_levels: Dictionary = game_state.save_data.hand_upgrade_levels.duplicate()
	var original_auto_advance: bool = main.auto_advance_time
	main.auto_advance_time = false
	await suite._verify_bot_advances(main, game_state)
	await suite._reset(game_state, original_tuning, original_levels)
	await suite._verify_advance_from_shop(main, game_state, original_tuning)
	await suite._verify_local_tools(main, game_state)
	await suite._verify_last_building_button(main)
	await load("res://scripts/dev/integration_resident_mood.gd").run_all(checker, main, game_state)
	await suite._reset(game_state, original_tuning, original_levels)
	main.auto_advance_time = original_auto_advance


## 成績と手の強化を元に戻し、元の調整値 original_tuning で最初の屋敷を組み直す (保存はしない)
func _reset(game_state: Node, original_tuning: MansionTuning, original_levels: Dictionary) -> void:
	game_state.save_data.building_records.clear()
	game_state.save_data.hand_upgrade_levels = original_levels.duplicate()
	game_state.apply_tuning_and_rebuild(original_tuning, false)
	await _checker.process_frame


## 自動テストプレイの bot は、掃除ロボットを置いた後に住人全員がご機嫌なら方針を使わずに次の建物へ進み、進む直前の秒で節目を付けて成績を集計に入れる
func _verify_bot_advances(main: Node3D, game_state: Node) -> void:
	var bot: RefCounted = PlaytestBotScript.new()
	bot.setup(main, BOT_SEED)
	SelfcheckNextBuildingScript.make_everyone_happy(game_state)
	_check(
		bot.step()["kind"] != PlaytestBotScript.ACTION_ADVANCE
		and game_state.save_data.building_records.is_empty(),
		"bot は掃除ロボットの節目に着くまで、住人全員がご機嫌でも次の建物へ進まない",
	)
	SelfcheckNextBuildingScript.make_everyone_happy(game_state)
	var resident_moods: Dictionary = game_state.save_data.building_progress.resident_moods
	resident_moods[resident_moods.keys()[0]] = 0.0
	bot._milestones[PlaytestBotScript.MILESTONE_FIRST_ROBOT] = 0.0
	_check(
		bot.step()["kind"] != PlaytestBotScript.ACTION_ADVANCE
		and game_state.save_data.building_records.is_empty(),
		"bot は掃除ロボットの節目に着いていても、ご機嫌でない住人が 1 人いれば次の建物へ進まずに遊び続ける",
	)
	game_state.save_data.building_progress.elapsed_seconds = PLAYED_SECONDS
	SelfcheckNextBuildingScript.make_everyone_happy(game_state)
	# 次の建物へ進む前に他の節目に着いていても、bot の遊びは終わらない (simulate が進むまでの分を測れる)
	for milestone: String in [
		PlaytestBotScript.MILESTONE_FIRST_TOOL,
		PlaytestBotScript.MILESTONE_FIRST_ROBOT,
		PlaytestBotScript.MILESTONE_ALL_HAPPY,
	]:
		bot._milestones[milestone] = 0.0
	_check(
		not bot.all_milestones_reached(),
		"次の建物へ進む前は、他の節目に着いていても bot の節目はそろわない",
	)
	bot._last_room_id = game_state.current_layout.rooms[0].room_id
	var action: Dictionary = bot.step()
	_check(not bot.all_milestones_reached(), "ホテルに着いても bot は遊び続ける")
	_check(
		bot._last_room_id == &"",
		"次の建物へ進むと、bot は最後に掃除した部屋を忘れる (次の建物の最初の掃除に移動の秒を足さない)",
	)
	var report: Dictionary = bot.report()
	_check(
		action["kind"] == PlaytestBotScript.ACTION_ADVANCE
		and game_state.save_data.building_progress.building_id == BuildingRulesScript.BUILDING_HOTEL
		and is_equal_approx(
			float(report["milestone_seconds"].get(PlaytestBotScript.MILESTONE_NEXT_BUILDING, -1.0)),
			PLAYED_SECONDS
		)
		and (report["building_records"] as Array).size() == 1
		and is_equal_approx(bot.elapsed_seconds(), PLAYED_SECONDS)
		and game_state.save_data.building_progress.elapsed_seconds == 0.0,
		"bot はご機嫌なら次の建物へ進み、進む直前の秒 (%d 秒) で節目を付け、成績を集計に入れ、通しの秒は続ける (実際: %s)"
		% [int(PLAYED_SECONDS), str(report["milestone_seconds"])],
	)
	# 2 つ目の建物でも遊んでから進むと、節目は 1 回目の秒のまま、通しの秒は 2 つの建物の遊んだ時間の和になる
	game_state.save_data.building_progress.elapsed_seconds = PLAYED_SECONDS / 2.0
	SelfcheckNextBuildingScript.make_everyone_happy(game_state)
	bot.step()
	_check(
		game_state.save_data.building_progress.building_id == BuildingRulesScript.BUILDING_CAT_ISLAND
		and is_equal_approx(
			float(bot.report()["milestone_seconds"][PlaytestBotScript.MILESTONE_NEXT_BUILDING]),
			PLAYED_SECONDS
		)
		and is_equal_approx(bot.elapsed_seconds(), PLAYED_SECONDS * 1.5),
		"2 回目に進んでも次の建物の節目は 1 回目の秒のままで、通しの秒は 2 つの建物の遊んだ時間の和 (実際: %.1f 秒)"
		% bot.elapsed_seconds(),
	)
	var wide: MansionTuning = game_state.get_tuning().clamped()
	wide.room_size_m = MansionTuning.MAX_ROOM_SIZE_M
	wide.room_count = MansionTuning.MAX_ROOM_COUNT
	game_state.apply_tuning_and_rebuild(wide, false)
	_verify_horizon(main, game_state.current_layout)
	SelfcheckNextBuildingScript.make_everyone_happy(game_state)
	bot.step()
	_verify_horizon(main, game_state.current_layout)
	_check(not bot.all_milestones_reached(), "街に着いただけでは終わらない")
	SelfcheckNextBuildingScript.make_everyone_happy(game_state)
	bot.step()
	_check(bot.all_milestones_reached(), "街全体で全員ご機嫌になると bot の節目がそろう")
	await _checker.process_frame
	await _checker.process_frame
	_check(main.ending.visible and not main.player.controls_enabled, "一枚絵の間は歩けない")
	await _checker._press_physical_key(KEY_ESCAPE)
	_check(not main.ending.visible and main.player.controls_enabled, "絵を閉じると街で続けられる")
	game_state.apply_tuning_and_rebuild(wide, false)
	SelfcheckNextBuildingScript.make_everyone_happy(game_state)
	await _checker.process_frame
	await _checker.process_frame
	_check(not main.ending.visible, "同じセーブで街を作り直しても結末は繰り返さない")
	if main.ending.visible:
		await _checker._press_physical_key(KEY_ESCAPE)


## 最大の区画でも遠景 (灯台・島・店・ビルなど) が遊べる範囲に入らないか
func _verify_horizon(main: Node3D, layout: MansionLayout) -> void:
	var first: Node = main.mansion_world.get_node("RoomsRoot/" + str(layout.rooms[0].room_id))
	var parts: Array[Node] = first.find_children("Far*", "MeshInstance3D", false, false)
	_check(not parts.is_empty(), "%s に遠景がある" % layout.building_id)
	for part: MeshInstance3D in parts:
		var bounds: AABB = part.global_transform * part.get_aabb()
		for room: MansionLayout.RoomDef in layout.rooms:
			var area := AABB(room.center - room.size * 0.5, room.size)
			_check(not bounds.intersects(area), "%s が %s の外にある" % [part.name, room.room_id])


## 各建物を順に進み、購入の制限と、実際に在庫に入った毛を確かめる
func _verify_local_tools(main: Node3D, state: Node) -> void:
	var tuning: MansionTuning = state.get_tuning().clamped()
	tuning.hair_count = 24000
	tuning.object_count = tuning.room_count * 4
	state.apply_tuning_and_rebuild(tuning, false)
	var groups: Array = [
		[&"linen_machine", &"wagon"], [&"boat", &"net"], [&"sweeper", &"convoy", &"sky_roller"]
	]
	for group: Array in groups:
		state.save_data.building_progress.money = SelfcheckNextBuildingScript.PLENTY_OF_MONEY
		await _verify_local_objects(main, state)
		state.apply_tuning_and_rebuild(tuning, false)
		main.tools.set_rng_seed(17)
		_check(not main.ending.visible, "未達の建物では絵を出さない")
		await _checker._press_physical_key(KEY_T)
		for ids: Array in groups:
			for id: StringName in ids:
				var button: Button = main.tool_shop_panel.get_tool_button(id)
				_check(button.is_visible_in_tree() == (ids == group), "%s の販売場所" % id)
				_check(not state.purchase(GameStateScript.PURCHASE_TOOL, id), "所持金 0 円で買えない")
		state.save_data.building_progress.money = SelfcheckNextBuildingScript.PLENTY_OF_MONEY
		main.tool_shop_panel.refresh(state, false)
		for ids: Array in groups:
			for id: StringName in ids:
				if ids == group:
					main.tool_shop_panel.get_tool_button(id).pressed.emit()
					_check(state.find_owned_tool(id) != null, "%s を購入" % id)
				else:
					_check(not state.purchase(GameStateScript.PURCHASE_TOOL, id), "他の建物の道具は買えない")
		main.close_tool_shop()
		main.tools.select_tool(ToolCatalogScript.TOOL_HAND)
		for id: StringName in group:
			if id in [&"wagon", &"convoy"]:
				continue
			await _checker._press_physical_key(KEY_Q)
			_check(main.tools.get_selected_tool_id() == id, "Q で %s に持ち替える" % id)
			var before: int = state.get_total_remaining_hairs()
			var stock: int = state.get_raw_hair_stock_count()
			var remote: int = _other_room_hairs(state)
			var result: Dictionary
			if id == &"net":
				main.tools.use_selected_tool_at({})
				_check(not main.tools.held_view.is_jabbing(), "狙いが外れた時は網を動かさない")
				var bot: RefCounted = PlaytestBotScript.new()
				bot.setup(main, BOT_SEED)
				var room: MansionLayout.RoomDef = state.current_layout.rooms[1]
				result = main.tools.use_selected_tool_at(bot._hair_target(room.room_id, id))
				_check(main.tools.held_view.is_jabbing(), "毛をすくう時に網を突き出す")
			else:
				result = main.tools.use_selected_tool()
			var removed: int = before - state.get_total_remaining_hairs()
			_check(result["used"] and removed > 0 and result["removed"] == removed
				and state.get_raw_hair_stock_count() == stock + removed, "%s の毛が在庫に入る" % id)
			if id == &"sweeper":
				await _verify_sweeper_drive(main, state)
			if id == &"linen_machine":
				_verify_laundry_inside(main, state.current_layout.rooms[0])
				_check(_other_room_hairs(state) < remote, "ワゴンで別の客室の布からも取れる")
		if group.has(&"convoy"):
			var stock: HairStock = state.save_data.building_progress.hair_stocks[0]
			stock.count += 3000001
			var before: int = state.get_raw_hair_stock_count()
			main.open_tool_shop()
			main.tool_shop_panel.get_haul_button().pressed.emit()
			_check(before - state.get_raw_hair_stock_count() == 3000000, "車列で 3 台分 (300 万本) を売る")
			main.close_tool_shop()
		else:
			SelfcheckNextBuildingScript.make_everyone_happy(state)
			_check(state.next_building.advance() != null, "全員ご機嫌で次の建物へ進む")
			await _checker.process_frame


## 入口の三つの物は、従来のセーブの面を狙って手でもピンセットでも取れる。
func _verify_local_objects(main: Node3D, state: Node) -> void:
	var layout: MansionLayout = state.current_layout
	var expected: Array = {
		&"hotel": ["Daybed", "LinenCart", "Suitcase"],
		&"cat_island": ["PierBench", "FishCrate", "LifeVest"],
		&"city": ["BusStop", "MarketCart", "SafetyVest"],
	}[layout.building_id]
	var garment: String = {&"hotel": "制服", &"cat_island": "救命胴衣", &"city": "反射ベスト"}[
		layout.building_id]
	main.requests.panel.refresh(state)
	var rows: String = "\n".join(main.requests.panel.get_row_texts())
	var roller: String = ToolShopPanel.describe_tool(
		ToolCatalogScript.TOOL_LINT_ROLLER, null, 0, layout.building_id)
	_check(rows.contains(garment + "の毛") and not rows.contains("黒いスーツ")
		and roller.contains(garment), "%s の依頼と得意な道具に同じ服の名前が出る" % garment)
	var objects: Node = main.mansion_world.get_node("ObjectsRoot")
	for root: Node in objects.get_children():
		for old: String in ["Model", "CarpetBody", "SuitJacket", "KnitThrow"]:
			_check(not root.has_node(old), "%s の %s に屋敷の %s がない" % [
				layout.building_id, root.name, old])
	var tweezers: StringName = ToolCatalogScript.TOOL_TWEEZERS
	_check(state.purchase(GameStateScript.PURCHASE_TOOL, tweezers), "ピンセットを買える")
	for i: int in range(expected.size()):
		var kind: String = ["sofa", "table", "suit_rack"][i]
		var id: String = "obj_%d_%s" % [(i + 1) * layout.rooms.size(), kind]
		var mesh := objects.get_node_or_null("%s/%s" % [id, expected[i]]) as MeshInstance3D
		_check(mesh != null and mesh.mesh != null and mesh.is_visible_in_tree(),
			"%s に %s が見える" % [layout.building_id, expected[i]])
		var face: StringName = StringName(id + "_surface")
		var index: int = layout.surfaces.find(layout.find_surface(face))
		var hairs: SurfaceHair = state.save_data.building_progress.find_surface_hair(face)
		_check(index >= 0 and hairs != null, "%s に保存済みの面がある" % expected[i])
		if index < 0 or hairs == null:
			continue
		for tool: StringName in [ToolCatalogScript.TOOL_HAND, tweezers]:
			_check(main.tools.select_tool(tool), "%s を持てる" % tool)
			var aimed: int = await HandAim.aim_at_surface_hair(_checker, main, [index])
			var before: int = hairs.total_count()
			if aimed >= 0:
				if tool == tweezers:
					main.tools.set_rng_seed(BOT_SEED)
					main.tools.use_selected_tool()
				else:
					main.hand.pluck_aimed()
			_check(hairs.total_count() < before, "%s の毛を %s で取れる" % [expected[i], tool])
	_check(state.save_current_state() == OK, "掃除途中の建物を保存できる")
	var reloaded: Node = GameStateScript.new()
	reloaded.initialize_from_storage(state.save_path)
	_check(reloaded.loaded_from_save and reloaded.current_layout.building_id == layout.building_id
		and reloaded.get_total_remaining_hairs() == state.get_total_remaining_hairs()
		and reloaded.find_owned_tool(tweezers) != null, "%s の掃除を再開できる" % layout.building_id)
	reloaded.free()


## 洗濯機とワゴンの外側の端も客室の壁より内側にあるか
func _verify_laundry_inside(main: Node3D, room: MansionLayout.RoomDef) -> void:
	var laundry: Node3D = main.big_tools.get_models_root().get_node("Laundry")
	for path: String in ["Washer", "Wagon/Basket"]:
		var part := laundry.get_node(path) as MeshInstance3D
		var bounds: AABB = part.global_transform * part.get_aabb()
		var limit: Vector3 = room.size * 0.5 - Vector3.ONE * MansionWorld.WALL_THICKNESS_M
		_check(bounds.position.x >= room.center.x - limit.x and bounds.end.x <= room.center.x + limit.x
			and bounds.position.z >= room.center.z - limit.z and bounds.end.z <= room.center.z + limit.z,
			"%s がホテルの壁の内側に収まる" % path)


## 清掃車を押したまま停車し、別の道路へ走ってから離す
func _verify_sweeper_drive(main: Node3D, state: Node) -> void:
	main.tools.allow_uncaptured_use = true
	await _checker.process_frame
	await _checker.process_frame
	Input.action_press(HandController.ACTION_PLUCK)
	await _checker.process_frame
	await _checker.process_frame
	var parked: int = state.get_total_remaining_hairs()
	await _checker.process_frame
	_check(state.get_total_remaining_hairs() == parked, "停車中は吸い続けない")
	var start: Vector3 = main.player.global_position
	var sweeps: Array[Dictionary] = []
	var collect := func(result: Dictionary) -> void: sweeps.append(result)
	main.tools.tool_used.connect(collect)
	# 同じフレーム内に移動させ、衝突による位置の補正を挟まず走行距離だけを変える。
	for distance: float in [0.75, 0.0, 0.5, 2.5]:
		main.player.global_position = start + Vector3.RIGHT * distance
		main.tools._continue_use(0.0)
		_check(sweeps.size() == {0.75: 0, 0.0: 1, 0.5: 2, 2.5: 4}[distance],
			"清掃車は折り返しと端数を含めて 1 m ごとに吸う (位置 %s)" % distance)
	main.tools.tool_used.disconnect(collect)
	parked = state.get_total_remaining_hairs()
	main.player.set_spawn(state.current_layout.rooms[1].center, 0.0)
	await _checker.process_frame
	await _checker.process_frame
	_check(state.get_total_remaining_hairs() < parked, "清掃車は押したまま隣の道路へ進むと毛を吸う")
	Input.action_release(HandController.ACTION_PLUCK)
	await _checker.process_frame
	await _checker.process_frame
	var released: int = state.get_total_remaining_hairs()
	main.player.set_spawn(start, 0.0)
	await _checker.process_frame
	await _checker.process_frame
	_check(state.get_total_remaining_hairs() == released, "離してから道路を戻っても吸わない")
	main.tools.allow_uncaptured_use = false


## 最初の客室から離れた客室に残っている毛の本数
func _other_room_hairs(state: Node) -> int:
	return state.get_room_status(state.current_layout.rooms[1].room_id)["hair_count"]


## 最後の建物 (街全体) では、道具を買う画面の「次の建物へ進む」は押せず、最後の建物にいると出す
func _verify_last_building_button(main: Node3D) -> void:
	main.open_tool_shop()
	await _checker.process_frame
	var button: Button = main.tool_shop_panel.get_advance_button()
	_check(
		button.disabled and button.text.contains("最後の建物 (街全体) にいる"),
		"最後の建物 (街全体) では次の建物へ進むボタンを押せず、最後の建物にいると出す (実際: %s)" % button.text,
	)
	main.close_tool_shop()


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 道具を買う画面のボタンで進む: ご機嫌でない時は押せず、全員がご機嫌なら押せて、押すと次の建物で始まる
func _verify_advance_from_shop(
	main: Node3D, game_state: Node, base_tuning: MansionTuning
) -> void:
	var progress: BuildingProgress = game_state.save_data.building_progress
	progress.money = SelfcheckNextBuildingScript.PLENTY_OF_MONEY
	_check(
		game_state.purchase(GameStateScript.PURCHASE_TOOL, ToolCatalogScript.TOOL_PACKING_TAPE)
		and game_state.purchase(GameStateScript.PURCHASE_HAND_UPGRADE, HandRulesScript.UPGRADE_DEXTERITY),
		"検証の前提: 道具と手の強化を買える",
	)
	var levels_before: Dictionary = game_state.save_data.hand_upgrade_levels.duplicate()
	for resident_key: Variant in progress.resident_moods.keys():
		progress.resident_moods[resident_key] = 0.0
	main.open_tool_shop()
	await _checker.process_frame
	var button: Button = main.tool_shop_panel.get_advance_button()
	_check(
		button != null and button.visible and button.disabled,
		"住人がご機嫌でない時は、道具を買う画面の「次の建物へ進む」を押せない",
	)
	_check(
		button != null and button.text.contains("ホテル") and button.text.contains("0 / "),
		"押せない時は、次の建物の名前とご機嫌の住人の数を出す (実際: %s)" % (button.text if button else ""),
	)
	var summary: Label = main.tool_shop_panel.get_mood_summary_label()
	_check(
		summary.is_visible_in_tree()
		and summary.text.contains("片付け不足 %d 部屋" % game_state.current_layout.rooms.size()),
		"押せない時は、片付けが足りない部屋の数を出す (実際: %s)" % summary.text,
	)
	button.pressed.emit()
	await _checker.process_frame
	_check(
		game_state.save_data.building_progress == progress
		and game_state.save_data.building_records.is_empty(),
		"ご機嫌でない時に押しても進まない",
	)
	var resident_keys: Array = progress.resident_moods.keys()
	progress.resident_moods[resident_keys[0]] = 1.0
	main.close_tool_shop()
	main.open_tool_shop()
	await _checker.process_frame
	var expected_count: String = "今 1 / %d 人" % resident_keys.size()
	_check(
		button.disabled and button.text.contains(expected_count),
		"1 人だけご機嫌の時は押せず、「%s」と出す (実際: %s)" % [expected_count, button.text],
	)
	_check(
		main.tools.select_tool(ToolCatalogScript.TOOL_PACKING_TAPE),
		"検証の前提: 買った道具を手に持てる",
	)
	progress.elapsed_seconds = PLAYED_SECONDS
	progress.found_items[0].is_returned = true

	SelfcheckNextBuildingScript.make_everyone_happy(game_state)
	await _checker.process_frame
	await _checker.process_frame
	_check(
		not button.disabled,
		"道具を買う画面を開いたまま住人全員がご機嫌になると「次の建物へ進む」を押せる (実際: %s)" % button.text,
	)
	_check(not summary.visible, "住人全員がご機嫌の時は、片付けと待ちの 1 行を隠す")
	_check(
		button.text.contains("お金・道具・在庫は置いていく"),
		"押せる時は、売っていない在庫も置いていくことを押す前に出す (実際: %s)" % button.text,
	)
	button.pressed.emit()
	await _checker.process_frame
	await _checker.process_frame

	var next_tuning: MansionTuning = BuildingRulesScript.building_tuning(base_tuning, 1)
	_check(
		game_state.save_data.building_progress.building_id == BuildingRulesScript.BUILDING_HOTEL
		and game_state.save_data.building_records.size() == 1,
		"押すとホテルへ進み、屋敷の成績を記録する",
	)
	_check(
		not main.tool_shop_panel.visible
		and main.get_pluck_popup_text() == (
			"ホテルへ進んだ\n屋敷の成績: かかった時間 %d 分 / 返した探し物 1 個" % int(PLAYED_SECONDS / 60.0)
		),
		"進むと道具を買う画面を閉じ、進んだことと成績を知らせる (実際: %s)" % main.get_pluck_popup_text(),
	)
	_check(
		absf(
			main.pluck_popup_label.get_global_rect().get_center().x
			- main.get_viewport().get_visible_rect().get_center().x
		) < 1.0,
		"進んだ知らせは、長い文でも画面の左右の中央に出る (実際: %s)"
		% str(main.pluck_popup_label.get_global_rect()),
	)
	_check(
		main.mansion_world.get_room_node_count() == next_tuning.room_count
		and game_state.current_layout.rooms.size() == next_tuning.room_count
		and game_state.get_total_remaining_hairs() == next_tuning.hair_count,
		"次の建物は部屋が %d のホテルを組み直し、毛は最初の本数 (%d 本) から" % [
			next_tuning.room_count, next_tuning.hair_count
		],
	)
	_check(
		game_state.get_money() == 0
		and game_state.find_owned_tool(ToolCatalogScript.TOOL_PACKING_TAPE) == null
		and _total_levels(game_state.save_data.hand_upgrade_levels) == _total_levels(levels_before) + 1
		and _levels_kept(game_state.save_data.hand_upgrade_levels, levels_before),
		"お金と道具は置いていき、買った手の強化に返した探し物 1 つ分の 1 段を足して持ち越す",
	)
	_check(
		main.tools.get_selected_tool_id() == ToolCatalogScript.TOOL_HAND,
		"道具を手に持ったまま進んでも、次の建物では手に戻る (実際: %s)" % main.tools.get_selected_tool_id(),
	)
	var room: MansionLayout.RoomDef = main.get_current_room()
	_check(
		room != null
		and main.notices.room_status_label.visible
		and main.notices.room_status_label.text.contains(room.display_name),
		"進んだ直後に、次の建物で今いる部屋の住人の様子を知らせる (実際: %s)"
		% main.notices.room_status_label.text,
	)
	_verify_advance_popup_duration(main)
	_verify_reload(game_state, next_tuning)


## 進んだ知らせは、「+N 本」の知らせが消える秒を過ぎても残り、ADVANCE_POPUP_SECONDS が過ぎると消える。
## 進んだ直後に 1 回だけ呼ぶ (画面の時計を進めるため、2 回目は知らせが残っていない)
func _verify_advance_popup_duration(main: Node3D) -> void:
	main._process(MainScript.PLUCK_POPUP_SECONDS)
	_check(
		main.get_pluck_popup_text().begins_with("ホテルへ進んだ"),
		"進んだ知らせは、「+N 本」の知らせが消える %.1f 秒を過ぎても残る (実際: %s)"
		% [MainScript.PLUCK_POPUP_SECONDS, main.get_pluck_popup_text()],
	)
	main._process(MainScript.ADVANCE_POPUP_SECONDS - MainScript.PLUCK_POPUP_SECONDS)
	_check(
		main.get_pluck_popup_text().is_empty(),
		"進んだ知らせは %.1f 秒で消える (実際: %s)"
		% [MainScript.ADVANCE_POPUP_SECONDS, main.get_pluck_popup_text()],
	)


## 進んだ時に保存したセーブを別の GameState で読み戻し、同じ建物・残りの毛・お金と道具なし・手の強化で続きから遊べる
func _verify_reload(game_state: Node, next_tuning: MansionTuning) -> void:
	var reloaded: Node = GameStateScript.new()
	reloaded.initialize_from_storage(game_state.save_path)
	_check(
		reloaded.loaded_from_save
		and reloaded.save_data.building_progress.building_id == BuildingRulesScript.BUILDING_HOTEL
		and reloaded.current_layout.rooms.size() == next_tuning.room_count
		and reloaded.get_total_remaining_hairs() == next_tuning.hair_count
		and reloaded.get_money() == 0
		and reloaded.find_owned_tool(ToolCatalogScript.TOOL_PACKING_TAPE) == null
		and reloaded.save_data.hand_upgrade_levels == game_state.save_data.hand_upgrade_levels
		and reloaded.save_data.building_records.size() == 1,
		"進んだ後のセーブを読み戻しても、同じ建物で毛が戻り、お金と道具が無く、手の強化が残っている",
	)
	reloaded.free()


## 手の強化の段 levels の合計
func _total_levels(levels: Dictionary) -> int:
	var total: int = 0
	for upgrade_id: StringName in HandRulesScript.UPGRADE_IDS:
		total += HandRulesScript.upgrade_level(levels, upgrade_id)
	return total


## 手の強化の段 levels が、どの強化も before の段を下回っていないか
func _levels_kept(levels: Dictionary, before: Dictionary) -> bool:
	for upgrade_id: StringName in HandRulesScript.UPGRADE_IDS:
		if (
			HandRulesScript.upgrade_level(levels, upgrade_id)
			< HandRulesScript.upgrade_level(before, upgrade_id)
		):
			return false
	return true
