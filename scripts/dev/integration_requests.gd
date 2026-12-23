extends RefCounted
## 住人の依頼の入力統合テスト (scripts/dev/integration_big_tools.gd から呼ぶ)。メインシーンを動かし、J キーで依頼を聞く →
## 毛を取って探し物を見つける → 合う道具で取る → 持ち主の部屋に入って返す → お金が増える、の一連と、合わない道具 (掃除機) で
## 取ると傷んでお礼が減ること、逃げた猫を毛の跡の先で抱えて持ち主の部屋に届けると住人がご機嫌になることを確かめる。

## 依頼の計算
const RequestRulesScript := preload("res://scripts/requests/request_rules.gd")
## 探し物の状態の型
const FoundItemProgressScript := preload("res://scripts/data/found_item_progress.gd")
## 道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 状態管理 autoload スクリプト (買う物の種類の定数を使う)
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 住人の依頼の検証スイート (次の掃除代で入るお礼の計算)
const SelfcheckRequestsScript := preload("res://scripts/dev/selfcheck_requests.gd")
## 屋敷ビルダー (住人の id)
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 毛を描くノード (描く本数の上限の既定値)
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 検証の間だけ屋敷を組み直す毛の本数。手でつまむ回数を少なくし、探し物の面の毛を短い時間で半分にできて、物の面のどれにも
## 毛が付く本数 (面は物 1 つに 5〜9 枚あり、600 本では毛の無い面ができて、埋めた探し物が最初から出てくる)
const FEW_HAIR_COUNT: int = 6000
## 粘着ローラーの 1 回で毛が取れることを確かめる時の毛の本数。FEW_HAIR_COUNT では面の毛がまばらで、ローラーの範囲に 1 本も
## 入らない所があるため、10 倍にして範囲に何本も入るようにする
const DENSE_HAIR_COUNT: int = FEW_HAIR_COUNT * 10
## 床の毛を層の面にする時の毛の本数。層の厚みは 1 cm 刻みで (FloorFur.build)、埋もれた毛が床 1 m2 あたり 2,000 本ほど無いと
## 0 に丸められて層ができないため、既定の屋敷の床で数 cm の層になる本数にする
const LAYER_HAIR_COUNT: int = 1000000
## 取りこぼしのある道具を、1 本以上取れるまでかける回数の上限 (粘着ローラーは取りこぼすより取れることが多く、
## この回数続けて 1 本も取れないのは、狙う所に毛が無い時だけ)
const SAME_USE_MAX_ATTEMPTS: int = 10
## 部屋の中心へ立たせた後に、歩いて起きる操作 (返す・届ける) を待つフレーム数
const SETTLE_FRAMES: int = 3

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null


## 住人の依頼の検証をすべて実行する (main はプレイ中のメインシーン)。終わったら時計の進み方と屋敷を元に戻す
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_requests.gd").new()
	suite._checker = checker
	var original_tuning: MansionTuning = game_state.get_tuning()
	var few_tuning: MansionTuning = original_tuning.clamped()
	few_tuning.hair_count = FEW_HAIR_COUNT
	game_state.apply_tuning_and_rebuild(few_tuning, false)
	await checker.process_frame
	var clock_was_running: bool = main.auto_advance_time
	main.auto_advance_time = false
	main.tools.allow_uncaptured_use = true
	await suite._verify_request_list_screen(main, game_state)
	await suite._verify_find_take_and_return(main, game_state)
	await suite._verify_rough_tool_damages(main, game_state)
	await suite._verify_room_tool_damages(main, game_state)
	await suite._verify_android_cleans_items(main, game_state)
	await suite._verify_same_use_reveal(main, game_state)
	await suite._verify_heights_on_floor_hair(main, game_state)
	await suite._verify_hidden_during_comparison(main, game_state)
	await suite._verify_runaway_cat(main, game_state)
	main.tools.allow_uncaptured_use = false
	main.tools.select_tool(ToolCatalogScript.TOOL_HAND)
	main.auto_advance_time = clock_was_running
	game_state.apply_tuning_and_rebuild(original_tuning, false)
	await checker.process_frame


## 検証結果を integration 本体へ記録する
func _check(cond: bool, label: String) -> void:
	_checker._check(cond, label)


## J キーで依頼の一覧が開閉し、開いている間は操作が止まって他の画面が開かず、探し物の残りの数が出るか (依頼を聞く)
func _verify_request_list_screen(main: Node3D, game_state: Node) -> void:
	main._set_title_mode()
	await _checker._press_physical_key(KEY_J)
	var opened_on_title: bool = main.requests.panel.visible
	main.enter_mansion()
	await _checker.process_frame
	_check(not opened_on_title, "タイトル表示中は J キーで依頼の一覧が開かない")
	var count: int = game_state.current_layout.found_item_spots.size()
	await _checker._press_physical_key(KEY_J)
	var panel: RequestListPanel = main.requests.panel
	var rows: PackedStringArray = panel.get_row_texts()
	_check(
		panel.visible and not main.player.controls_enabled and not main.tools.enabled
		and panel.get_summary_text() == "探し物: 残り %d / %d 件" % [count, count]
		and count > 0 and rows[0].contains("埋もれている")
		and Array(rows).any(func(row: String) -> bool: return row.begins_with("・黒いスーツ"))
		and Array(rows).any(func(row: String) -> bool: return row.begins_with("・逃げた猫")),
		"J キーで住人の依頼の一覧が開き、操作が止まり、探し物の残り %d 件・スーツ・逃げた猫の依頼が出る (実際: %s)"
		% [count, panel.get_summary_text()],
	)
	await _checker._press_physical_key(KEY_T)
	await _checker._press_physical_key(KEY_B)
	_check(
		not main.tool_shop_panel.visible and not main.hair_book_panel.visible,
		"依頼の一覧が開いている間は T・B で他の画面が開かない",
	)
	await _checker._press_physical_key(KEY_J)
	_check(
		not panel.visible and main.player.controls_enabled and main.tools.enabled,
		"J キーをもう一度押すと依頼の一覧が閉じ、操作が戻る",
	)
	await _checker._press_physical_key(KEY_J)
	var opened_again: bool = panel.visible
	(panel.find_child("CloseButton", true, false) as Button).pressed.emit()
	await _checker.process_frame
	_check(
		opened_again and not panel.visible and main.player.controls_enabled,
		"依頼の一覧は「閉じる」ボタンでも閉じ、操作が戻る",
	)
	main.open_tool_shop()
	await _checker._press_physical_key(KEY_J)
	var opened_over_shop: bool = panel.visible
	main.close_tool_shop()
	await _checker.process_frame
	_check(not opened_over_shop, "道具を買う画面を開いている間は J キーで依頼の一覧が開かない")


## 探し物の面の毛を手でつまんで半分にすると探し物が出てきて、合う道具で取り、持ち主の部屋に入ると返してお礼が入るか
func _verify_find_take_and_return(main: Node3D, game_state: Node) -> void:
	var spot: MansionLayout.FoundItemSpotDef = game_state.current_layout.found_item_spots[0]
	var item: FoundItemProgress = game_state.requests.find_item(spot.found_item_id)
	var kind: Dictionary = RequestRulesScript.kind_for_item_id(spot.found_item_id)
	var popups: Array[String] = []
	var on_notice: Callable = func(text: String) -> void: popups.append(text)
	main.requests.notice_posted.connect(on_notice)
	pluck_until_revealed(game_state, spot)
	await _checker.process_frame
	var item_node: Node3D = main.requests.get_item_node(spot.found_item_id)
	_check(
		item.condition == FoundItemProgressScript.Condition.FOUND
		and item_node != null and item_node.visible and main.notices.request_label.is_visible_in_tree()
		and main.notices.request_label.text.begins_with("探し物が出てきた: %s" % kind["name"]),
		"面の毛を手でつまんで半分にすると、%s が毛の上に出てきて知らせが出る (実際: %s)"
		% [kind["name"], main.notices.request_label.text],
	)
	# 普通に遊ぶ時と同じに、埋まっている部屋に立って道具をかける
	await _stand_in_room(main, spot.room_id)
	var match_tool: StringName = kind["match_tool"]
	# 合う道具と掃除機を両方買っても足りなくならない額 (ToolCatalog の値段より十分大きい)
	game_state.save_data.building_progress.money = 100000
	game_state.purchase(GameStateScript.PURCHASE_TOOL, match_tool)
	main.tools.select_tool(match_tool)
	var result: Dictionary = main.tools.use_selected_tool_at(_target_at(main, spot))
	await _checker.process_frame
	_check(
		bool(result["used"]) and item.condition == FoundItemProgressScript.Condition.CLEAN
		and not item_node.visible and popups.any(
			func(text: String) -> bool: return text.begins_with("%sをきれいに取った: " % kind["name"])
		),
		"合う道具 (%s) で探し物をかけるときれいに取れ、屋敷から消える (実際: 状態 %d・%s)"
		% [ToolCatalogScript.find_tool(match_tool)["name"], item.condition, str(result)],
	)
	await _stand_in_room(main, spot.room_id)
	_check(not item.is_returned, "取った部屋に居続けても、持ち主の部屋に入るまで探し物は返さない")
	await _stand_in_room(main, spot.owner_room_id)
	main.requests.toggle_panel()
	var rows: PackedStringArray = main.requests.panel.get_row_texts()
	var summary: String = main.requests.panel.get_summary_text()
	main.requests.toggle_panel()
	await _stand_in_room(main, spot.room_id)
	await _stand_in_room(main, spot.owner_room_id)
	var status_with_reward: String = main.notices.room_status_label.text
	var money_before: int = game_state.get_money()
	var added: int = SelfcheckRequestsScript.reward_in_next_payment(game_state)
	await _stand_in_room(main, spot.room_id)
	await _stand_in_room(main, spot.owner_room_id)
	_check(
		status_with_reward.ends_with("次はお礼 +%d 円" % RequestRulesScript.REWARD_CLEAN)
		and not main.notices.room_status_label.text.contains("次はお礼"),
		"返した後に部屋に入ると住人の様子に次のお礼が出て、払った後は出ない (実際: %s → %s)"
		% [status_with_reward, main.notices.room_status_label.text],
	)
	_check(
		item.is_returned and added == RequestRulesScript.REWARD_CLEAN
		and game_state.get_money() > money_before
		and popups.has(
			"%sを返した: 次の掃除代にお礼 +%d 円" % [kind["name"], RequestRulesScript.REWARD_CLEAN]
		)
		and rows[0].contains("返した")
		and summary.begins_with(
			"探し物: 残り %d " % (game_state.current_layout.found_item_spots.size() - 1)
		),
		"持ち主の部屋に入ると探し物を返し、次の掃除代でお礼 %d 円が入ってお金が増え、一覧の残りが 1 件減る (実際: %d 円・%s)"
		% [RequestRulesScript.REWARD_CLEAN, added, rows[0]],
	)
	main.requests.notice_posted.disconnect(on_notice)


## 合わない道具 (探し物を傷める掃除機) で取ると探し物が傷み、返した時のお礼がきれいな時より少ないか
func _verify_rough_tool_damages(main: Node3D, game_state: Node) -> void:
	var spot: MansionLayout.FoundItemSpotDef = game_state.current_layout.found_item_spots[1]
	var item: FoundItemProgress = game_state.requests.find_item(spot.found_item_id)
	pluck_until_revealed(game_state, spot)
	await _stand_in_room(main, spot.room_id)
	var vacuum: StringName = ToolCatalogScript.TOOL_VACUUM
	game_state.purchase(GameStateScript.PURCHASE_TOOL, vacuum)
	main.tools.select_tool(vacuum)
	var result: Dictionary = main.tools.use_selected_tool_at(_target_at(main, spot))
	await _checker.process_frame
	_check(
		item.condition == FoundItemProgressScript.Condition.DAMAGED,
		"掃除機で探し物を吸うと傷む (実際: 状態 %d・%s)" % [item.condition, str(result)],
	)
	await _stand_in_room(main, spot.owner_room_id)
	var paid: int = SelfcheckRequestsScript.reward_in_next_payment(game_state)
	_check(
		item.is_returned and paid == RequestRulesScript.REWARD_DAMAGED
		and paid < RequestRulesScript.REWARD_CLEAN,
		"傷めた探し物を返すと次の掃除代のお礼は %d 円で、きれいな時 (%d 円) より少ない (実際: %d 円)"
		% [RequestRulesScript.REWARD_DAMAGED, RequestRulesScript.REWARD_CLEAN, paid],
	)


## 部屋ごとにかける道具 (吸引車) を部屋で使うと、その部屋のまだ取っていない探し物は傷み、別の部屋の探し物は変わらないか
func _verify_room_tool_damages(main: Node3D, game_state: Node) -> void:
	var layout: MansionLayout = game_state.current_layout
	var target: MansionLayout.FoundItemSpotDef = null
	var other: MansionLayout.FoundItemSpotDef = null
	# 毛の少ない検証用の屋敷は探し物が 2 つで、前の検証で両方取って返しているため、埋もれた状態に戻してから、
	# 今の面の毛の残りで出てくる物を出す (前の検証で毛を半分にした面の探し物は出てきた状態になる)
	for item: FoundItemProgress in game_state.save_data.building_progress.found_items:
		item.condition = FoundItemProgressScript.Condition.HIDDEN
		item.is_returned = false
	game_state.requests.after_hairs_removed()
	for spot: MansionLayout.FoundItemSpotDef in layout.found_item_spots:
		# 前の検証で毛を減らした面の探し物は出てきている (FOUND) ことがあるため、まだ取っていない物を対象にする
		if game_state.requests.find_item(spot.found_item_id).condition not in [
			FoundItemProgressScript.Condition.HIDDEN, FoundItemProgressScript.Condition.FOUND
		]:
			continue
		if target == null:
			target = spot
		elif other == null and spot.room_id != target.room_id:
			other = spot
	var summary: PackedStringArray = PackedStringArray()
	for spot: MansionLayout.FoundItemSpotDef in layout.found_item_spots:
		summary.append("%s@%s=%d" % [
			spot.found_item_id, spot.room_id,
			game_state.requests.find_item(spot.found_item_id).condition,
		])
	_check(
		target != null and other != null,
		"まだ取っていない探し物が 2 つの部屋に残っている (実際: %s)" % ", ".join(summary),
	)
	if target == null or other == null:
		return
	var other_before: FoundItemProgress.Condition = (
		game_state.requests.find_item(other.found_item_id).condition
	)
	var truck: StringName = ToolCatalogScript.TOOL_SUCTION_TRUCK
	# 吸引車 (ToolCatalog の値段) を買っても足りなくならない額
	game_state.save_data.building_progress.money = 20000000
	game_state.purchase(GameStateScript.PURCHASE_TOOL, truck)
	await _stand_in_room(main, target.room_id)
	main.tools.select_tool(truck)
	var result: Dictionary = main.tools.use_selected_tool_at(_target_at(main, target))
	await _checker.process_frame
	_check(
		game_state.requests.find_item(target.found_item_id).condition
		== FoundItemProgressScript.Condition.DAMAGED
		and game_state.requests.find_item(other.found_item_id).condition == other_before,
		"吸引車を部屋で使うと、その部屋のまだ取っていない探し物は傷み、別の部屋の探し物は変わらない (実際: %s・%s・%s)"
		% [
			str(result), str(target.found_item_id),
			game_state.requests.find_item(target.found_item_id).condition,
		],
	)
	main.tools.select_tool(ToolCatalogScript.TOOL_HAND)


## アンドロイドが掃除した部屋の探し物は埋もれていてもきれいに取れ、別の部屋の探し物は変わらないか
func _verify_android_cleans_items(main: Node3D, game_state: Node) -> void:
	var progress: BuildingProgress = game_state.save_data.building_progress
	for item: FoundItemProgress in progress.found_items:
		item.condition = FoundItemProgressScript.Condition.HIDDEN
		item.is_returned = false
	# アンドロイド (値段は ToolCatalog の表) を買える額
	progress.money = 10000000
	game_state.purchase(GameStateScript.PURCHASE_TOOL, ToolCatalogScript.TOOL_ANDROID)
	var spots: Array[MansionLayout.FoundItemSpotDef] = game_state.current_layout.found_item_spots
	var cleaned_room: StringName = &""
	# 掃除する部屋は毛のいちばん多い部屋なので、探し物のある部屋に当たるまで繰り返す (部屋の数より多くは要らない)
	for _attempt: int in range(game_state.current_layout.rooms.size() * 2):
		cleaned_room = main.big_tools.step_android().get("room_id", &"")
		if spots.any(
			func(spot: MansionLayout.FoundItemSpotDef) -> bool: return spot.room_id == cleaned_room
		):
			break
	var in_room_clean: bool = true
	var elsewhere_untouched: bool = true
	for spot: MansionLayout.FoundItemSpotDef in spots:
		var condition: FoundItemProgress.Condition = (
			game_state.requests.find_item(spot.found_item_id).condition
		)
		if spot.room_id == cleaned_room:
			in_room_clean = in_room_clean and condition == FoundItemProgressScript.Condition.CLEAN
		elif condition in [
			FoundItemProgressScript.Condition.CLEAN, FoundItemProgressScript.Condition.DAMAGED
		]:
			elsewhere_untouched = false
	_check(
		cleaned_room != &"" and in_room_clean and elsewhere_untouched,
		"アンドロイドが掃除した部屋 (%s) の探し物は埋もれていてもきれいに取れ、別の部屋の探し物は取らない"
		% cleaned_room,
	)


## 合う道具の 1 回で面の毛が半分になった時は、毛を減らしてから判定するので、埋もれていた探し物がそのままきれいに取れるか
func _verify_same_use_reveal(main: Node3D, game_state: Node) -> void:
	# 前の検証の吸引車とアンドロイドが部屋の毛を取っているため、毛の揃った屋敷に組み直し、狙う所に取れる毛を残す
	var dense_tuning: MansionTuning = game_state.get_tuning().clamped()
	dense_tuning.hair_count = DENSE_HAIR_COUNT
	main.notices.show_request_notice("前の屋敷の知らせ")
	game_state.apply_tuning_and_rebuild(dense_tuning, false)
	await _checker.process_frame
	_check(
		not main.notices.request_label.visible,
		"屋敷を組み直す (次の建物へ進む時も同じ) と、前の屋敷の依頼の知らせが消える",
	)
	var progress: BuildingProgress = game_state.save_data.building_progress
	var spots: Array[MansionLayout.FoundItemSpotDef] = game_state.current_layout.found_item_spots
	# ピンセットは 1 回に 1 本の所しか狙わないため、範囲の広い粘着ローラーが合う探し物 (衣類) を使う
	var spot: MansionLayout.FoundItemSpotDef = spots[0]
	for candidate: MansionLayout.FoundItemSpotDef in spots:
		if (
			RequestRulesScript.kind_for_item_id(candidate.found_item_id)["match_tool"]
			== ToolCatalogScript.TOOL_LINT_ROLLER
		):
			spot = candidate
	var item: FoundItemProgress = game_state.requests.find_item(spot.found_item_id)
	# 道具の 1 回で 1 本以上取れば境目を越える、半分の境目のすぐ上の本数にする (どの色の毛を取っても減るよう 3 色に分ける)
	var just_above: int = floori(
		game_state.automation.get_initial_surface_hairs(spot.surface_id)
		* RequestRulesScript.REVEAL_REMAINING_RATIO
	) + 1
	progress.find_surface_hair(spot.surface_id).hair_counts = {
		SurfaceHair.COLOR_WHITE: just_above - 2 * floori(just_above / 3.0),
		SurfaceHair.COLOR_BLACK: floori(just_above / 3.0),
		SurfaceHair.COLOR_CALICO: floori(just_above / 3.0),
	}
	var match_tool: StringName = RequestRulesScript.kind_for_item_id(spot.found_item_id)["match_tool"]
	# 粘着ローラー (ToolCatalog の値段) を買っても足りなくならない額
	progress.money = 100000
	game_state.purchase(GameStateScript.PURCHASE_TOOL, match_tool)
	main.tools.select_tool(match_tool)
	await _stand_in_room(main, spot.room_id)
	# 道具は取りこぼすことがあるため、1 本以上取れた回まで繰り返す。それまでの回は埋もれたままのはず
	var hidden_before: bool = item.condition == FoundItemProgressScript.Condition.HIDDEN
	var result: Dictionary = {}
	for _attempt: int in range(SAME_USE_MAX_ATTEMPTS):
		hidden_before = item.condition == FoundItemProgressScript.Condition.HIDDEN
		result = main.tools.use_selected_tool_at(_target_at(main, spot))
		if int(result.get("removed", 0)) > 0:
			break
	_check(
		hidden_before and int(result.get("removed", 0)) > 0
		and item.condition == FoundItemProgressScript.Condition.CLEAN,
		"合う道具の 1 回で面の毛が半分になると、埋もれていた探し物がその 1 回できれいに取れる (実際: %s・直前に埋もれていた %s・状態 %d・%s・面の初期 %d 本)"
		% [
			str(result), hidden_before, item.condition, spot.surface_id,
			game_state.automation.get_initial_surface_hairs(spot.surface_id),
		],
	)
	main.tools.select_tool(ToolCatalogScript.TOOL_HAND)


## 出てきた探し物と毛の跡が、1 本ずつ重なる床の毛でも、層の面になる床の毛でも、毛の上に乗り続けるか。
## 高さを下げておき、合わせ直した後に毛の上へ戻ることを見る
func _verify_heights_on_floor_hair(main: Node3D, game_state: Node) -> void:
	# 層の屋敷を先に確かめ、続く検証は毛の少ない屋敷で行う
	for layered: bool in [true, false]:
		# 描く本数を絞って組み立てを速くし、残りを埋もれた毛にする
		main.mansion_world.hair_draw_budget = (
			FEW_HAIR_COUNT if layered else HairFieldScript.DEFAULT_DRAW_BUDGET
		)
		var tuning: MansionTuning = game_state.get_tuning().clamped()
		tuning.hair_count = LAYER_HAIR_COUNT if layered else DENSE_HAIR_COUNT
		game_state.apply_tuning_and_rebuild(tuning, false)
		await _checker.process_frame
		var spot: MansionLayout.FoundItemSpotDef = game_state.current_layout.found_item_spots[0]
		game_state.requests.find_item(spot.found_item_id).condition = (
			FoundItemProgressScript.Condition.FOUND
		)
		# 隠れる部屋に立っていると逃げた直後に抱え、毛の跡が消えてしまうため、持ち主の部屋に立つ
		await _stand_in_room(
			main, RequestRulesScript.runaway_owner_room(game_state.current_layout).room_id
		)
		game_state.advance_time(RequestRulesScript.RUNAWAY_START_SECONDS)
		var item_node: Node3D = main.requests.get_item_node(spot.found_item_id)
		var marks: Array[Node] = main.requests.get_trail_marks()
		_check(not marks.is_empty() and marks.all(func(mark: MeshInstance3D) -> bool:
			return mark.get_aabb().size.y < 0.02
		), "毛の跡は床に沿い、丸く盛り上がらない")
		var floor_material: StandardMaterial3D = main.mansion_world.get_hair_field()._hair_material
		_check(not marks.is_empty() and marks.all(func(mark: MeshInstance3D) -> bool:
			return (
				(mark.get_active_material(0) as StandardMaterial3D).transparency
				== floor_material.transparency
			)
		), "毛の跡は床の毛と同じ透け方で描く (違うと途切れた点の並びに見える)")
		item_node.position.y = -1.0
		for mark: Node3D in marks:
			mark.position.y = -1.0
		# 待つ秒数はフレーム数の上限に響くため、次のフレームで合わせ直させる。SceneTree の process_frame はノードの
		# _process より前に出るため、2 フレーム待つ
		main.requests.refresh()
		await _checker.process_frame
		await _checker.process_frame
		var lowest: float = INF
		var highest: float = -INF
		for mark: Node3D in marks:
			lowest = minf(lowest, mark.position.y)
			highest = maxf(highest, mark.position.y)
		var layer_height: float = main.mansion_world.get_hair_field().floor_height_at(
			(marks[0] as Node3D).position
		)
		_check(
			item_node.position.y >= spot.position.y - 0.001 and lowest >= 0.0 and highest > 0.0
			and (layer_height > 0.0) == layered
			and (not layered or is_equal_approx((marks[0] as Node3D).position.y, layer_height)),
			"探し物と毛の跡は床の毛 (%s) の上に乗る (実際: 探し物 %.3f / 置き場所 %.3f・跡 %.3f〜%.3f・層 %.3f)" % [
				"層の面" if layered else "1 本ずつ", item_node.position.y, spot.position.y, lowest, highest,
				layer_height,
			],
		)


## 描き方を比べる屋敷にいる間は、探し物・毛の跡・知らせを隠して J キーで一覧を開かず、戻ると探し物と毛の跡がまた見えるか
func _verify_hidden_during_comparison(main: Node3D, game_state: Node) -> void:
	var item_node: Node3D = main.requests.get_item_node(
		game_state.current_layout.found_item_spots[0].found_item_id
	)
	var shown_before: bool = (
		item_node.is_visible_in_tree() and main.requests.get_trail_state()["visible"]
	)
	main.notices.show_request_notice("比較の前の知らせ")
	main.open_dev_panel()
	main.dev_tuning_panel.comparison_mode.select(0)
	main.dev_tuning_panel.compare_button.pressed.emit()
	await _checker.process_frame
	var compared: bool = main.comparison != null and not main.dev_tuning_panel.visible
	var hidden: bool = (
		not item_node.is_visible_in_tree() and not main.requests.is_visible_in_tree()
		and not main.notices.request_label.visible
	)
	await _checker._press_physical_key(KEY_J)
	var opened: bool = main.requests.panel.visible
	main.open_dev_panel()
	main.dev_tuning_panel.return_button.pressed.emit()
	await _checker.process_frame
	_check(
		shown_before and compared and hidden and not opened,
		"比較の屋敷では探し物・毛の跡・知らせが隠れ、J キーで一覧が開かない (実際: 前に見えた %s・比較中 %s・隠れた %s・開いた %s)"
		% [shown_before, compared, hidden, opened],
	)
	_check(
		main.comparison == null and item_node.is_visible_in_tree(),
		"比較から戻ると探し物がまた見える",
	)
	# 続く逃げた猫の検証は、逃げる前の屋敷から始める
	game_state.apply_tuning_and_rebuild(game_state.get_tuning(), false)
	await _checker.process_frame


## 猫が逃げると毛の跡が出て、隠れている所へ歩くと抱え、持ち主の部屋に入ると届けて住人がご機嫌になるか
func _verify_runaway_cat(main: Node3D, game_state: Node) -> void:
	var layout: MansionLayout = game_state.current_layout
	var owner_room: MansionLayout.RoomDef = RequestRulesScript.runaway_owner_room(layout)
	# 隠れる部屋に立っていると逃げた直後に抱えてしまうため、毛の跡の始まる持ち主の部屋に立つ
	await _stand_in_room(main, owner_room.room_id)
	var trail_before_escape: bool = main.requests.get_trail_state()["visible"]
	game_state.advance_time(RequestRulesScript.RUNAWAY_START_SECONDS)
	# SceneTree の process_frame はノードの _process より前に出るため、猫の位置を動かす _process を 1 回通すには 2 フレーム待つ
	await _checker.process_frame
	await _checker.process_frame
	var cat_node: Node3D = main.automation.get_cat_node(RequestRulesScript.runaway_cat_id())
	var hiding: Vector3 = RequestRulesScript.runaway_hiding_point(layout)
	_check(
		game_state.requests.runaway_status() == &"escaped"
		and main.requests.get_trail_state()["visible"]
		and int(main.requests.get_trail_state()["count"]) > 0
		and Vector2(cat_node.position.x - hiding.x, cat_node.position.z - hiding.z).length() < 0.01,
		"猫が逃げると、持ち主の部屋から毛の跡が出て、猫は隠れている所にいる (実際: %s・跡 %s・猫 %s / 隠れる所 %s)"
		% [
			game_state.requests.runaway_status(), str(main.requests.get_trail_state()),
			str(cat_node.position), str(hiding),
		],
	)
	var resident: StringName = MansionBuilderScript.resident_id_for_room(owner_room.room_id)
	# 届けた時に最大 (RequestRules.RUNAWAY_RETURN_MOOD) へ上がったと分かるよう、ご機嫌の線 (EconomyRules.HAPPY_MOOD) より下にしておく
	game_state.save_data.building_progress.resident_moods[resident] = 0.2
	_check(_follow_trail(main), "持ち主の部屋から、見えている毛の跡を順にたどって猫を抱えられる")
	for _frame: int in range(SETTLE_FRAMES):
		await _checker.physics_frame
	await _checker.process_frame
	var centers: Dictionary = main.automation.cat_centers()
	_check(
		game_state.requests.runaway_status() == &"carried" and not cat_node.visible
		and not main.requests.get_trail_state()["visible"]
		and not centers.has(RequestRulesScript.runaway_cat_id()) and not centers.is_empty(),
		"隠れている猫に近づくと抱え、猫と毛の跡が消え、抱えた猫はブラシで狙う猫から外れる",
	)
	await _stand_in_room(main, owner_room.room_id)
	_check(
		game_state.requests.runaway_status() == &"returned" and cat_node.visible
		and not trail_before_escape and not main.requests.get_trail_state()["visible"]
		and is_equal_approx(
			float(game_state.save_data.building_progress.resident_moods[resident]),
			RequestRulesScript.RUNAWAY_RETURN_MOOD
		),
		"抱えた猫を持ち主の部屋に届けると、住人がご機嫌になり、猫が通り道に戻る。毛の跡は逃げる前と届けた後には出ない",
	)


## 隠れ場所の座標を使わず、実際に描く跡を目標にプレイヤーの衝突判定を通して進む。
static func _follow_trail(main: Node3D) -> bool:
	var player: CharacterBody3D = main.player
	for mark: MeshInstance3D in main.requests.get_trail_marks():
		var step: Vector3 = (mark.global_position - player.global_position).slide(Vector3.UP)
		if not mark.is_visible_in_tree() or mark.mesh == null or step.length() > 0.25:
			return false
		player.move_and_collide(step)
		if (mark.global_position - player.global_position).slide(Vector3.UP).length() > 0.01:
			return false
		main.requests.interact_at(player.global_position)
		if main.get_game_state().requests.runaway_status() == &"carried":
			return true
	return false


## 探し物 spot の面の毛を、手でつまむ GameState の入口 (pluck_hair) で 1 本ずつ取り、探し物が出てくるまで続ける
## (撮影の scripts/dev/screenshot_requests.gd も使う)
static func pluck_until_revealed(game_state: Node, spot: MansionLayout.FoundItemSpotDef) -> void:
	var item: FoundItemProgress = game_state.requests.find_item(spot.found_item_id)
	var surface: SurfaceHair = game_state.save_data.building_progress.find_surface_hair(
		spot.surface_id
	)
	while item.condition == FoundItemProgressScript.Condition.HIDDEN and surface.total_count() > 0:
		for color_key: Variant in surface.hair_counts.keys():
			if surface.count_for_color(color_key) > 0:
				game_state.pluck_hair(spot.surface_id, color_key)
				break


## 探し物 spot の上を狙った時の狙いの点 (HandController.aim_target の戻り値と同じ形)
static func _target_at(main: Node3D, spot: MansionLayout.FoundItemSpotDef) -> Dictionary:
	var layout: MansionLayout = main.get_game_state().current_layout
	for surface_index: int in range(layout.surfaces.size()):
		if layout.surfaces[surface_index].surface_id == spot.surface_id:
			return {"surface_index": surface_index, "point": spot.position}
	return {}


## プレイヤーを部屋 room_id の中心に立たせ、歩いて起きる操作を待つ
func _stand_in_room(main: Node3D, room_id: StringName) -> void:
	for room: MansionLayout.RoomDef in main.get_game_state().current_layout.rooms:
		if room.room_id == room_id:
			main.player.set_spawn(room.center, 0.0)
	for _frame: int in range(SETTLE_FRAMES):
		await _checker.physics_frame

