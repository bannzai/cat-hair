extends RefCounted
## 道具の持ち替え (Q・数字キー・道具のメニュー)、手元の道具の姿と使い方の 1 行、粘着ローラーを押したまま視点を動かして
## 転がす操作の入力統合テスト (scripts/dev/integration_tools.gd が、道具を買った後の流れの中で呼ぶ)。

## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 手元の道具の姿と届く範囲の輪
const HeldToolViewScript := preload("res://scripts/tools/held_tool_view.gd")
## 粘着ローラーが毛を取る間隔 (ROLL_STEP_M)
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 道具をかける所に要る、粘着ローラーの半径の中の毛の本数 (取れた毛と残る毛の両方が出るだけの本数)
const MIN_HAIRS_IN_RANGE: int = 8
## 粘着ローラーを押したまま、狙いの点を動かす距離 (m)。押した所の後に 4 歩 (0.6 m) 転がって 2 枚目の紙を使い切る前に
## 届く長さ (ToolRules.ROLL_STEP_M・ROLL_STEPS_PER_SHEET)
const ROLL_TRAVEL_M: float = 0.7
## 視点をゆっくり動かすマウスの移動 1 回の量 (px。既定の感度で 0.14 度)
const SLOW_LOOK_STEP_PX: float = 1.0
## 視点を速く振るマウスの移動 1 回の量 (px。1 フレームに 30 px 動かすと、転がる点が狙いの点に毎フレーム置いて行かれる)
const FAST_LOOK_STEP_PX: float = 30.0
## 狙いの点を ROLL_TRAVEL_M 動かすまでに流すマウスの移動の回数の上限
const MAX_LOOK_EVENTS: int = 600
## 視点を動かした後、転がっている点が狙いの点に追いつくのを待つ上限 (ゲーム内の秒。ToolRules.ROLL_SPEED_M_S で 0.6 m に要る
## 1.4 秒より長い)
const ROLL_WAIT_SECONDS: float = 4.0
## 離した後に流すマウスの移動の回数
const LOOK_STEPS_AFTER_RELEASE: int = 30

## 検証結果を記録する integration の SceneTree 参照
var checker: SceneTree = null


## Q キー (ToolController.NEXT_TOOL_KEY) を押して tool_id に持ち替える。選べる道具の数だけ押しても替わらなければ
## (持っていない・操作が止まっている) false を返す
static func select_with_q(tree: SceneTree, main: Node3D, tool_id: StringName) -> bool:
	for _press: int in range(ToolCatalogScript.selectable_tool_ids().size()):
		if main.tools.get_selected_tool_id() == tool_id:
			return true
		await tree._press_physical_key(ToolController.NEXT_TOOL_KEY)
	return main.tools.get_selected_tool_id() == tool_id


## 手に持つ道具をすべて持ち、大型の道具を持っていない時に、手から Q を押すたびに持っている道具だけを表の順に 1 つずつ
## 進み、最後の道具の次は手に戻るか (issue #170)
func verify_q_cycle(main: Node3D) -> void:
	var expected: Array[StringName] = []
	for tool_def: Dictionary in ToolCatalogScript.hand_held_tools():
		expected.append(tool_def["id"])
	await select_with_q(checker, main, ToolCatalogScript.TOOL_HAND)
	var visited: Array[StringName] = [main.tools.get_selected_tool_id()]
	for _press: int in range(expected.size()):
		await checker._press_physical_key(ToolController.NEXT_TOOL_KEY)
		visited.append(main.tools.get_selected_tool_id())
	_check(
		visited.slice(0, expected.size()) == expected
		and visited[expected.size()] == ToolCatalogScript.TOOL_HAND,
		"Q を押すたびに持っている道具だけを表の順に進み、最後の道具の次は手に戻る (実際: %s)" % str(visited),
	)


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	checker._check(condition, label)


## 手を持っている時に、数字キー (1 から 9 と 0) を押しても道具を持ち替えないか (持ち替えは Q と道具のメニューだけ。issue #170)
func verify_number_keys_do_not_switch(main: Node3D) -> void:
	var selected_before: StringName = main.tools.get_selected_tool_id()
	var changed: Array[Key] = []
	var number_keys: Array[Key] = [
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0
	]
	for key: Key in number_keys:
		await checker._press_physical_key(key)
		if main.tools.get_selected_tool_id() != selected_before:
			changed.append(key)
	_check(
		changed.is_empty() and main.tools.get_selected_tool_id() == selected_before,
		"粘着ローラーを持っていても、数字キー (1 から 9 と 0) では道具を持ち替えない (持ち替わったキー: %s)" % str(changed),
	)


## Tab で道具のメニューが開き、持っている道具 expected_ids だけが並び、↑↓ と E / Enter・行のクリックで持ち替えて閉じ、
## Tab・閉じるボタンでは選ばずに閉じるか。expected_ids は手と粘着ローラーの 2 つで、粘着ローラーを選んだ状態で終える
func verify_tool_menu(main: Node3D, expected_ids: Array[StringName]) -> void:
	var tools: ToolController = main.tools
	var menu: ToolMenuPanel = main.tool_menu_panel
	var game_state: Node = main.get_game_state()
	main.open_tool_shop()
	await checker._press_physical_key(ToolMenuPanel.TOGGLE_KEY)
	_check(not menu.visible, "道具を買う画面を開いている間は Tab で道具のメニューが開かない")
	main.close_tool_shop()
	await checker._press_physical_key(ToolMenuPanel.TOGGLE_KEY)
	var rows: PackedStringArray = menu.get_row_texts()
	_check(
		menu.visible and menu.get_tool_ids() == expected_ids
		and not main.player.controls_enabled and not main.hand.enabled and not tools.enabled,
		"Tab で道具のメニューが開き、持っている道具 %s だけが並び、歩く・つまむ・道具を使う操作が止まる (実際: %s)"
		% [str(expected_ids), str(menu.get_tool_ids())],
	)
	var icons_match: bool = true
	for tool_id: StringName in expected_ids:
		var row_button: Button = menu.get_node_or_null("Layout/ToolList/Tool_%s" % String(tool_id))
		icons_match = (
			icons_match and row_button != null and row_button.icon != null
			and row_button.icon == ToolIcons.icon(tool_id)
		)
	_check(icons_match, "道具のメニューの各行の頭に、その道具の絵 (道具を買う画面と同じ絵) が出る")
	_check(
		rows.size() == 2 and rows[0].begins_with(ToolMenuPanel.HIGHLIGHT_MARK + "手")
		and rows[1].contains(ToolCatalogScript.usage(expected_ids[1]))
		and (menu.get_node("Layout/Hint") as Label).text.contains("T の画面で買う"),
		"メニューは手に持っている道具の行に印を付け、道具ごとに使い方の 1 行を並べ、道具を買う所 (T) を案内する (実際: %s)"
		% str(rows),
	)
	await checker._press_physical_key(ToolMenuPanel.TOGGLE_KEY)
	_check(
		not menu.visible and tools.get_selected_tool_id() == expected_ids[0]
		and main.player.controls_enabled and main.hand.enabled,
		"開いている時に Tab を押すと、選ばずに閉じて操作が戻る",
	)
	await checker._press_physical_key(ToolMenuPanel.TOGGLE_KEY)
	await _press_key(KEY_DOWN)
	_check(
		menu.get_row_texts()[1].begins_with(ToolMenuPanel.HIGHLIGHT_MARK)
		and not menu.get_row_texts()[0].begins_with(ToolMenuPanel.HIGHLIGHT_MARK),
		"↓ で印が次の道具の行に動く (実際: %s)" % str(menu.get_row_texts()),
	)
	var hairs_before: int = game_state.get_total_remaining_hairs()
	await checker._press_physical_key(KEY_E)
	await checker.process_frame
	_check(
		not menu.visible and tools.get_selected_tool_id() == expected_ids[1]
		and game_state.get_total_remaining_hairs() == hairs_before,
		"E で決めると印の付いた道具に持ち替えて閉じ、その E で毛をつまんだり道具を使ったりしない",
	)
	await checker._press_physical_key(ToolMenuPanel.TOGGLE_KEY)
	await _press_key(KEY_DOWN)
	await _press_key(KEY_ENTER)
	_check(
		not menu.visible and tools.get_selected_tool_id() == expected_ids[0],
		"最後の行で ↓ を押すと先頭の行に回り、Enter でも決められる",
	)
	await checker._press_physical_key(ToolMenuPanel.TOGGLE_KEY)
	(menu.get_node("Layout/CloseButton") as Button).pressed.emit()
	await checker.process_frame
	_check(
		not menu.visible and tools.get_selected_tool_id() == expected_ids[0],
		"閉じるボタンでも選ばずに閉じる",
	)
	await checker._press_physical_key(ToolMenuPanel.TOGGLE_KEY)
	(menu.get_node("Layout/ToolList/Tool_%s" % String(expected_ids[1])) as Button).pressed.emit()
	await checker.process_frame
	_check(
		not menu.visible and tools.get_selected_tool_id() == expected_ids[1],
		"道具の行をクリックすると、その道具に持ち替えて閉じる",
	)


## 選べる道具をすべて持った時に、道具のメニューが画面の中に収まり、全部の行と「閉じる」が見えるか。
## 足りない道具は持たせて確かめ、終わったら持っている道具を元に戻す
func verify_tool_menu_fits_with_every_tool(main: Node3D) -> void:
	var progress: BuildingProgress = main.get_game_state().save_data.building_progress
	var owned_before: Array[OwnedTool] = progress.owned_tools.duplicate()
	for tool_id: StringName in ToolCatalogScript.selectable_tool_ids():
		if not main.tools.owns_tool(tool_id):
			var owned: OwnedTool = OwnedTool.new()
			owned.tool_id = tool_id
			progress.owned_tools.append(owned)
	var menu: ToolMenuPanel = main.tool_menu_panel
	await checker._press_physical_key(ToolMenuPanel.TOGGLE_KEY)
	# 行を足した後の大きさは、コンテナが次のフレームで並べ直してから決まる
	await checker.process_frame
	await checker.process_frame
	var screen: Rect2 = menu.get_viewport_rect()
	var close_button: Button = menu.get_node("Layout/CloseButton")
	_check(
		menu.visible
		and menu.get_tool_ids() == ToolCatalogScript.selectable_tool_ids()
		and screen.encloses(menu.get_global_rect())
		and screen.encloses(close_button.get_global_rect()),
		"選べる道具 %d 個をすべて持っても、道具のメニュー (%s) と「閉じる」が画面 (%s) の中に収まる"
		% [menu.get_tool_ids().size(), str(menu.get_global_rect()), str(screen)],
	)
	await checker._press_physical_key(ToolMenuPanel.TOGGLE_KEY)
	progress.owned_tools.assign(owned_before)


## 道具 tool_id を選んでいる時に、手元の姿 (手に持つ道具だけ) がカメラに付いて見え、使い方の 1 行が出るか
func verify_held_view(main: Node3D, tool_id: StringName) -> void:
	var model: Node3D = main.tools.held_view.get_model()
	var guide: Label = main.look_hud.get_node("GuideLabel")
	var usage: String = ToolCatalogScript.usage(tool_id)
	await _verify_consumable_gauge(main, tool_id)
	if tool_id == ToolCatalogScript.TOOL_HAND:
		_check(model == null, "手を選んでいる時は手元に道具の姿を出さない")
		return
	if model != null:
		var hand: Node3D = model.get_node_or_null("Hand")
		var colors: Array[Color] = []
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if part is ToolController.HeldToolViewScript.CaughtHair:
				continue
			if hand != null and hand.is_ancestor_of(part):
				continue
			for surface: int in range(part.mesh.get_surface_count()):
				var material: StandardMaterial3D = part.get_active_material(surface) as StandardMaterial3D
				if part.is_visible_in_tree() and not colors.has(material.albedo_color):
					colors.append(material.albedo_color)
		_check(
			hand != null and hand.is_visible_in_tree()
			and hand.find_child("Glove", true, false) != null
			and hand.find_child("Cuff", true, false) != null and colors.size() >= 2,
			"%s に手袋と袖口があり、道具自体に複数の色が見える" % tool_id,
		)
		_verify_drawn_over_walls(model, tool_id)
		_check(main.tool_detail_label.get_line_count() == 1, "%s の右下の表示が一行に収まる" % tool_id)
	_check(
		model != null and model.is_visible_in_tree()
		and model.get_parent() == main.player.get_camera()
		and guide.is_visible_in_tree() and guide.text == usage
		and not main.tool_detail_label.text.contains("取りこぼし"),
		"%s を選ぶと手元に道具の姿が見え、使い方の 1 行「%s」が出て、右下の行は取りこぼしの割合を出さない"
		% [ToolCatalogScript.find_tool(tool_id)["name"], usage]
		+ " (実際: %s / %s)" % [guide.text, main.tool_detail_label.text],
	)


## 手元の姿 model の部品と付いた毛が、壁際でも隠れないよう、すべて同じ倍率で壁より手前の奥行きに描かれるか (issue #264)。
## 倍率がそろわない部品は、前後の順が入れ替わって道具や手に隠れる
func _verify_drawn_over_walls(model: Node3D, tool_id: StringName) -> void:
	var behind: Array[String] = []
	var depth_scale: float = HeldToolViewScript.HandToolModelsScript.DEPTH_SCALE
	var parts: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	for part: MeshInstance3D in parts:
		for surface: int in range(part.mesh.get_surface_count()):
			var material: StandardMaterial3D = part.get_active_material(surface) as StandardMaterial3D
			# カメラの手前の端から倍率の分だけ離れた所が、手元の物の最も奥の奥行きになる
			var farthest: float = FirstPersonPlayer.CAMERA_NEAR_M / maxf(1.0 - material.z_clip_scale, 0.001)
			if (
				not material.use_z_clip_scale or farthest > FirstPersonPlayer.CAPSULE_RADIUS_M * 0.5
				or not is_equal_approx(material.z_clip_scale, depth_scale)
			):
				behind.append(String(part.name))
	_check(
		not parts.is_empty() and behind.is_empty(),
		"%s の手・袖・道具・付いた毛がすべて壁より手前に描かれる (隠れ得る部品: %s)" % [tool_id, behind],
	)


## 消耗品を使う道具を持っている間だけ、残りの数が所持金・道具の知らせに重ならずに画面の中に出るか。
## 残りを少なくした時の、知らせの行が増えた最も高い形でも確かめる
func _verify_consumable_gauge(main: Node3D, tool_id: StringName) -> void:
	var gauge: ConsumableGauge = main.look_hud.consumable_gauge
	if not ToolRulesScript.uses_consumable(tool_id):
		_check(not gauge.visible, "%s を持っている間は消耗品の残りを出さない" % tool_id)
		return
	var owned: OwnedTool = main.get_game_state().find_owned_tool(tool_id)
	var count_before: int = owned.consumable_count
	var shown: bool = gauge.is_visible_in_tree() and gauge.get_text().contains(
		"あと %d " % count_before
	)
	owned.consumable_count = 1
	main._refresh_hud()
	# 消耗品を使い切った回の、2 行の知らせで確かめる
	main.tool_message_label.text = ToolRulesScript.with_ran_out_notice(
		ToolCatalogScript.TOOL_ADHESIVE_SHEET, 0, ToolRulesScript.sweep_message(9999999, 9999999)
	)
	# 知らせの行が増えた後の並べ直しを待つ
	await checker.process_frame
	await checker.process_frame
	var rect: Rect2 = gauge.get_global_rect()
	var money_rect: Rect2 = main.look_hud.get_node("MoneyLabel").get_global_rect()
	_check(
		shown and gauge.is_low() and not rect.intersects(money_rect)
		and main.get_viewport().get_visible_rect().encloses(rect)
		and not rect.intersects(main.tool_message_label.get_global_rect())
		and rect.size.y <= LookPrototypeHud.CONSUMABLE_MAX_HEIGHT_PX,
		"%s を持っている間は消耗品の残りが出て、少なくなった形でも所持金・道具の知らせに重ならず空けた高さに収まる (実際: %s / %s)"
		% [tool_id, gauge.get_text(), rect],
	)
	owned.consumable_count = count_before
	main.tool_message_label.text = ""
	main._refresh_hud()


## 作ったばかりの輪を、TorusMesh の内側の既定の半径と同じ大きさ・次に置く輪の内側と同じ大きさへ変えても、輪の形を作れるか
## (作れないとエンジンのエラーがログに残り、ログの検査で落ちる)
func verify_ring_resizes(main: Node3D) -> void:
	var view: RefCounted = HeldToolViewScript.new()
	view.setup(main.player.get_camera())
	var inner_default: float = (view.get_ring().mesh as TorusMesh).inner_radius
	for radius: float in [
		inner_default, inner_default - HeldToolViewScript.RING_WIDTH_M, inner_default
	]:
		view.place_ring(Basis.IDENTITY, Vector3.ZERO, radius)
		var ring_mesh: TorusMesh = view.get_ring().mesh
		_check(
			is_equal_approx(ring_mesh.outer_radius, radius)
			and is_equal_approx(ring_mesh.inner_radius, radius - HeldToolViewScript.RING_WIDTH_M)
			and ring_mesh.get_surface_count() == 1,
			"届く範囲の輪を半径 %.3f m に変えられる" % radius,
		)
	view.get_ring().queue_free()
	await checker.process_frame


## 粘着ローラーを床の毛に押し付け、押したまま視点を動かすと、通った所の毛が減り続けて紙が減り、転がした帯に毛が残り、
## 知らせが押してから取れた本数と触れた本数の合計を出し、手元の筒が回るか。離した後に視点を動かしても毛は減らない (issue #171)。
## look_step_px は視点を動かすマウスの移動 1 回の量 (px)
func verify_roller_rolls(main: Node3D, game_state: Node, look_step_px: float) -> void:
	var tools: ToolController = main.tools
	var roller: StringName = ToolCatalogScript.TOOL_LINT_ROLLER
	var radius: float = float(ToolCatalogScript.find_tool(roller)["radius_m"])
	var owned: OwnedTool = game_state.find_owned_tool(roller)
	owned.consumable_count = 20
	await select_with_q(checker, main, roller)
	var aimed: int = await HandAim.aim_at_floor_hairs(checker, main, radius, MIN_HAIRS_IN_RANGE)
	if aimed < 0:
		_check(false, "粘着ローラーを転がす床の毛を狙える")
		return
	await HandAim.wait_for_ring(checker)
	var ring: MeshInstance3D = tools.held_view.get_ring()
	var start: Dictionary = main.hand.aim_target()
	_check(
		ring.visible and ring.global_position.distance_to(start["point"]) < 0.05
		and is_equal_approx((ring.mesh as TorusMesh).outer_radius, radius),
		"粘着ローラーで床の毛を狙うと、狙いの点に届く半径 %.2f m の輪が出る" % radius,
	)
	var results: Array[Dictionary] = []
	var on_used: Callable = func(result: Dictionary) -> void: results.append(result)
	tools.tool_used.connect(on_used)
	var total_before: int = game_state.get_total_remaining_hairs()
	var paper_before: int = owned.consumable_count
	var roll_node: Node3D = tools.held_view.get_model().find_child("Roll", true, false)
	main.player.allow_uncaptured_look = true
	Input.action_press(HandController.ACTION_PLUCK)
	await checker.process_frame
	await checker.process_frame
	var after_press: int = game_state.get_total_remaining_hairs()
	var paper_hairs: Node3D = roll_node.get_node_or_null("Hairs")
	_check(paper_hairs != null and paper_hairs.get_child_count() > 0,
		"粘着ローラーで取った毛は紙と一緒に回る位置に付く")
	_verify_drawn_over_walls(tools.held_view.get_model(), roller)
	var first_sheet: Array[int] = []
	if paper_hairs != null:
		for hair: Node in paper_hairs.get_children():
			first_sheet.append(hair.get_instance_id())
	# 視点を横へ動かし、狙いの点を床の上で横へ ROLL_TRAVEL_M 動かす (下へ動かすと足元に届く前に止まる)
	for _motion: int in range(MAX_LOOK_EVENTS):
		var aim: Dictionary = main.hand.aim_target()
		if aim.is_empty() or aim["point"].distance_to(start["point"]) >= ROLL_TRAVEL_M:
			break
		await checker._send_mouse_motion(Vector2(look_step_px, 0.0))
	var moved_to: Dictionary = main.hand.aim_target()
	var roll_timer: SceneTreeTimer = checker.create_timer(ROLL_WAIT_SECONDS)
	while (
		roll_timer.time_left > 0.0
		and owned.consumable_count > paper_before - 2
	):
		await checker.process_frame
	var trace: MeshInstance3D = tools.get_trace()
	var held_message: String = tools.get_last_message()
	var roll_angle: float = roll_node.rotation.x
	Input.action_release(HandController.ACTION_PLUCK)
	await checker.process_frame
	await checker.process_frame
	tools.tool_used.disconnect(on_used)
	var removed: int = 0
	var touched: int = 0
	var touched_ids: Dictionary = {}
	for result: Dictionary in results:
		removed += int(result["removed"])
		touched += int(result["touched"])
		for hair_id: int in result.get("hair_ids", PackedInt32Array()):
			touched_ids[hair_id] = true
	var hair_field: Node3D = main.mansion_world.get_hair_field()
	var left_in_stroke: int = 0
	for hair_id: int in touched_ids:
		if hair_field.has_hair(hair_id):
			left_in_stroke += 1
	_check(
		not moved_to.is_empty() and int(moved_to["surface_index"]) == int(start["surface_index"])
		and moved_to["point"].distance_to(start["point"]) >= ROLL_TRAVEL_M,
		"押したまま視点を 1 回 %.0f px ずつ横へ動かすと、狙いの点が同じ床の上を %.2f m 動く (押した所: %s・動いた先: %s)"
		% [look_step_px, ROLL_TRAVEL_M, str(start), str(moved_to)],
	)
	_check(
		total_before - after_press > 0 and after_press - game_state.get_total_remaining_hairs() > 0
		and results.size() >= 3 and total_before - game_state.get_total_remaining_hairs() == removed,
		(
			"押した所で毛が取れ、押したまま視点を 1 回 %.0f px ずつ動かすと通った所の毛が減り続ける"
			+ " (押した時 %d 本・転がして %d 本・%d 回)"
		)
		% [
			look_step_px,
			total_before - after_press,
			after_press - game_state.get_total_remaining_hairs(),
			results.size(),
		],
	)
	_check(
		owned.consumable_count <= paper_before - 2 and left_in_stroke > 0,
		"転がすと紙が減り (%d → %d 枚)、転がした所に毛が残る (%d 本のうち %d 本取れ、%d 本残った)"
		% [paper_before, owned.consumable_count, touched_ids.size(), removed, left_in_stroke],
	)
	_check(not first_sheet.is_empty() and paper_hairs.get_children().all(func(hair: Node) -> bool:
		return not first_sheet.has(hair.get_instance_id())
	), "紙を替えると前の紙に付いた毛は残らない")
	# 割合の分母を道具を買う画面と同じにするため、取り逃した毛に次の 1 歩でまた触れたら、もう 1 回触れたと数える
	_check(
		touched > removed
		and held_message == ToolRulesScript.sweep_message(removed, touched, "", true),
		"知らせは押してから取れた本数と触れた本数の合計を出す (取れた %d 本・触れた のべ %d 本。実際: %s)"
		% [removed, touched, held_message],
	)
	_check(
		trace != null and trace.get_child_count() >= 2 and not is_zero_approx(roll_angle),
		"転がした所に帯の跡が並び (%d 本)、手元の粘着ローラーの筒が回る (%.2f rad)"
		% [trace.get_child_count() if trace != null else 0, roll_angle],
	)
	var released_total: int = game_state.get_total_remaining_hairs()
	var released_paper: int = owned.consumable_count
	for _motion: int in range(LOOK_STEPS_AFTER_RELEASE):
		await checker._send_mouse_motion(Vector2(-SLOW_LOOK_STEP_PX, 0.0))
	_check(
		game_state.get_total_remaining_hairs() == released_total
		and owned.consumable_count == released_paper,
		"離した後に視点を動かしても、毛も紙も減らない",
	)
	main.player.allow_uncaptured_look = false


## 粘着ローラーを押した後、転がる点を行ったり来たりさせても転がした道のりで毛を取り、1 回で 3 歩 (0.45 m) 転がすと
## 3 回取り、取る帯の端に手が届かない (カメラから HandController.REACH_M より遠い) 時は取らずに紙も使わないか
## (issue #171 のレビュー)。押したままの判定 (_process) が次のフレームで転がすのを終えるため、同じフレームの中で
## ToolController.stroke_toward を直接呼ぶ
func verify_roller_travel_and_reach(main: Node3D, game_state: Node) -> void:
	var tools: ToolController = main.tools
	var roller: StringName = ToolCatalogScript.TOOL_LINT_ROLLER
	var radius: float = float(ToolCatalogScript.find_tool(roller)["radius_m"])
	var owned: OwnedTool = game_state.find_owned_tool(roller)
	owned.consumable_count = 20
	await select_with_q(checker, main, roller)
	if await HandAim.aim_at_floor_hairs(checker, main, radius, MIN_HAIRS_IN_RANGE) < 0:
		_check(false, "粘着ローラーを行ったり来たりさせる床の毛を狙える")
		return
	await checker.process_frame
	var start: Dictionary = main.hand.aim_target()
	var surface_index: int = start["surface_index"]
	var origin: Vector3 = start["point"]
	# 床の上でカメラへ近づく向きに転がす (家具に遮られにくく、届く距離の中に収まる)
	var normal: Vector3 = main.mansion_world.get_surface_def(surface_index).basis.y.normalized()
	var to_camera: Vector3 = main.player.get_camera().global_position - origin
	var side: Vector3 = (to_camera - normal * to_camera.dot(normal)).normalized()
	var at: Callable = func(distance: float) -> Dictionary:
		return {"surface_index": surface_index, "point": origin + side * distance}
	var steps: Array[int] = [0]
	var on_used: Callable = func(_result: Dictionary) -> void: steps[0] += 1
	tools.use_selected_tool_at(start)
	tools.held_view.animate(0.01)
	var contact: Node3D = tools.held_view.get_model().get_node("Contact")
	var press_gap: float = contact.global_position.distance_to(origin)
	tools.tool_used.connect(on_used)
	# 0.10 m 進んで戻ると、始めの点からは離れていないが 0.20 m 転がっている
	tools.stroke_toward(at.call(0.10), INF)
	var after_forward: int = steps[0]
	tools.stroke_toward(at.call(0.0), INF)
	var after_back: int = steps[0]
	# 押し直して 1 回で 0.45 m (ToolRules.ROLL_STEP_M の 3 倍) 転がす
	tools.use_selected_tool_at(start)
	steps[0] = 0
	tools.stroke_toward(at.call(3.0 * ToolRulesScript.ROLL_STEP_M), INF)
	var straight: int = steps[0]
	# 押し直してから、カメラを届く距離より遠くへ動かして転がす
	tools.use_selected_tool_at(start)
	steps[0] = 0
	var paper_before_far: int = owned.consumable_count
	var player_position: Vector3 = main.player.global_position
	main.player.global_position = origin + side * (HandController.REACH_M * 2.0)
	tools.stroke_toward(at.call(-0.3), INF)
	var far_steps: int = steps[0]
	var far_paper: int = owned.consumable_count
	main.player.global_position = player_position
	tools.tool_used.disconnect(on_used)
	await checker.process_frame
	_check(
		after_forward == 0 and after_back == 1,
		(
			"粘着ローラーを 0.10 m 進めて戻すと、戻る途中で転がした道のりが 0.15 m に届いて 1 回取る"
			+ " (進んだ後 %d 回・戻った後 %d 回)"
		)
		% [after_forward, after_back],
	)
	_check(
		press_gap < 0.001,
		"粘着ローラーを押したフレームで、筒の底が狙った点に届く",
	)
	_check(
		straight == 3,
		"押し直して 1 回で 0.45 m 転がすと、0.15 m ごとに 3 回取る (実際 %d 回)" % straight,
	)
	_check(
		far_steps == 0 and far_paper == paper_before_far,
		"カメラが届く距離より遠い時に転がしても、取らずに紙も使わない (取った回数 %d・紙 %d → %d 枚)"
		% [far_steps, paper_before_far, far_paper],
	)


## キーの文字 (keycode) と物理キー (physical_keycode) の両方を key にした押下・解放を流し、1 フレームずつ進める
## (ui_up・ui_accept のような Godot の組み込みの操作は、キーの文字の側で照合するため)
func _press_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await checker.process_frame
