extends RefCounted
## 画面の開け閉めと道具の持ち替えの入力統合テスト (scripts/dev/integration.gd から呼ぶ)。
## 画面を閉じるとクリックなしで視点が動くこと、Esc で画面が閉じること、ホイールで両方向に持ち替えられること、
## 道具を買うとその道具に持ち替わり、道具を買う画面の押す場所が動かないことを確かめる。

## 道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 屋敷で売る道具をすべて買える所持金
const PLENTY_OF_MONEY: int = 100000000
## 押す場所が動いていないとみなす誤差 (px)
const POSITION_TOLERANCE_PX: float = 1.0
## 道具を買った後、画面の配置が決まるまで待つフレーム数
const LAYOUT_FRAMES: int = 4

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null


## 画面の開け閉めと持ち替えの検証をすべて実行する (main はプレイ中のメインシーン)。終わったら持ち物とお金を戻す
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_menu.gd").new()
	suite._checker = checker
	var progress: BuildingProgress = game_state.save_data.building_progress
	var tools_before: Array[OwnedTool] = progress.owned_tools.duplicate()
	var money_before: int = progress.money
	progress.owned_tools.clear()
	main.tools.select_tool(ToolCatalogScript.TOOL_HAND)
	await suite._verify_mouse_and_escape(main)
	await suite._verify_buying_keeps_rows(main, game_state)
	await suite._verify_wheel(main)
	MouseCapture.set_mode(Input.MOUSE_MODE_VISIBLE)
	main.tools.select_tool(ToolCatalogScript.TOOL_HAND)
	progress.owned_tools.assign(tools_before)
	progress.money = money_before
	game_state.state_changed.emit()


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## マウスを動かして視点が回ったか
func _look_moves(main: Node3D) -> bool:
	var yaw_before: float = main.player.rotation.y
	await _checker._send_mouse_motion(Vector2(40.0, 0.0))
	return not is_equal_approx(main.player.rotation.y, yaw_before)


## 画面の position の位置で、マウスのボタン button を押して離す
func _click(button: MouseButton, position: Vector2 = Vector2.ZERO) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = position
		event.global_position = position
		Input.parse_input_event(event)
		await _checker.process_frame


## 6 つの画面と開発者調整の画面が、開くとマウスを放し、同じキー (設定は閉じるボタンの操作) でも Esc でも閉じて、
## クリックなしで視点が動くか。画面を開いていない時の Esc はマウスを放すか
func _verify_mouse_and_escape(main: Node3D) -> void:
	await _click(MOUSE_BUTTON_LEFT)
	_check(
		MouseCapture.get_mode() == Input.MOUSE_MODE_CAPTURED and await _look_moves(main),
		"屋敷を左クリックするとマウスが取られ、視点が動く",
	)
	var screens: Array[Array] = [
		["道具を買う", main.tool_shop_panel, KEY_T],
		["道具を持ち替える", main.tool_menu_panel, KEY_TAB],
		["図鑑", main.hair_book_panel, KEY_B],
		["住人の依頼", main.requests.panel, KEY_J],
		["掃除ロボット", main.robot_route_panel, KEY_R],
		["設定", main.settings_panel, KEY_NONE],
		["開発者調整", main.dev_tuning_panel, KEY_F1],
	]
	for screen: Array in screens:
		var panel: Control = screen[1]
		for by_escape: bool in [false, true]:
			await _open(panel, screen[2])
			_check(
				panel.visible and MouseCapture.get_mode() == Input.MOUSE_MODE_VISIBLE
				and not await _look_moves(main),
				"%s の画面を開くとマウスが放され、視点が動かない" % screen[0],
			)
			if by_escape:
				await _checker._press_physical_key(KEY_ESCAPE)
			elif screen[2] == KEY_NONE:
				panel.close()
			else:
				await _checker._press_physical_key(screen[2])
			_check(
				not panel.visible and main.player.controls_enabled
				and MouseCapture.get_mode() == Input.MOUSE_MODE_CAPTURED and await _look_moves(main),
				"%s の画面を%sで閉じると、クリックなしで視点が動く"
				% [screen[0], " Esc " if by_escape else "開いた時と同じ操作"],
			)
	await _checker._press_physical_key(KEY_ESCAPE)
	_check(
		MouseCapture.get_mode() == Input.MOUSE_MODE_VISIBLE and not await _look_moves(main),
		"画面を開いていない時の Esc はマウスを放し、視点が動かなくなる",
	)
	for screen: Array in screens:
		var panel: Control = screen[1]
		await _open(panel, screen[2])
		var opened: bool = panel.visible
		await _checker._press_physical_key(KEY_ESCAPE)
		_check(
			opened and not panel.visible and MouseCapture.get_mode() == Input.MOUSE_MODE_VISIBLE,
			"マウスを放したまま開いた%s の画面は Esc で閉じ、マウスは放されたまま" % screen[0],
		)


## 画面 panel を key で開く (key が KEY_NONE の設定画面は、タイトルのボタンと同じ open で開く)
func _open(panel: Control, key: Key) -> void:
	if key == KEY_NONE:
		panel.open()
		await _checker.process_frame
	else:
		await _checker._press_physical_key(key)


## 屋敷で売る道具を 1 つずつ買うたびに、どの道具のボタンも買う前と同じ位置に残り、選んで使う道具ならその道具に持ち替わるか
func _verify_buying_keeps_rows(main: Node3D, game_state: Node) -> void:
	var shop: ToolShopPanel = main.tool_shop_panel
	game_state.save_data.building_progress.money = PLENTY_OF_MONEY
	main.open_tool_shop()
	await _wait_layout()
	var ids: Array[StringName] = []
	for tool_def: Dictionary in ToolCatalogScript.TOOLS:
		var button: Button = shop.get_tool_button(tool_def["id"])
		if button != null and button.is_visible_in_tree():
			ids.append(tool_def["id"])
	_check(ids.size() >= 2, "屋敷の道具を買う画面に道具が 2 つ以上並ぶ (%d 個)" % ids.size())
	for id: StringName in ids:
		shop.scroll_to_tool(id)
		await _wait_layout()
		var before: Array[Rect2] = _button_rects(shop, ids)
		var selected_before: StringName = main.tools.get_selected_tool_id()
		shop.get_tool_button(id).pressed.emit()
		await _wait_layout()
		var after: Array[Rect2] = _button_rects(shop, ids)
		var moved: PackedStringArray = PackedStringArray()
		for index: int in range(ids.size()):
			if (
				before[index].position.distance_to(after[index].position) > POSITION_TOLERANCE_PX
				or before[index].size.distance_to(after[index].size) > POSITION_TOLERANCE_PX
			):
				moved.append("%s %s → %s" % [ids[index], before[index], after[index]])
		_check(
			game_state.find_owned_tool(id) != null and moved.is_empty(),
			"%s を買っても、どの道具のボタンの位置も大きさも変わらない (動いたボタン: %s)" % [id, moved],
		)
		var selectable: bool = ToolCatalogScript.selectable_tool_ids().has(id)
		_check(
			main.tools.get_selected_tool_id() == (id if selectable else selected_before),
			"%s を買うと、選んで使う道具だけその道具に持ち替わる (実際: %s)"
			% [id, main.tools.get_selected_tool_id()],
		)
	var selected: StringName = main.tools.get_selected_tool_id()
	var scroll: ScrollContainer = shop.find_child("Scroll", true, false)
	scroll.scroll_vertical = 0
	await _wait_layout()
	# 送り込む位置はウィンドウの座標で、画面の部品の座標とは拡大率が違うことがある
	var list_center: Vector2 = (
		shop.get_viewport().get_final_transform() * scroll.get_global_rect().get_center()
	)
	await _click(MOUSE_BUTTON_WHEEL_DOWN, list_center)
	_check(
		scroll.scroll_vertical > 0 and main.tools.get_selected_tool_id() == selected,
		"道具を買う画面を開いている間のホイールは一覧を送り、道具を持ち替えない (一覧の位置: 0 → %d、一覧の高さ: %s、表示の高さ: %s)"
		% [scroll.scroll_vertical, scroll.get_v_scroll_bar().max_value, scroll.size.y],
	)
	main.close_tool_shop()


## ホイールの下で次の道具、上で前の道具に持ち替わり、端で反対の端へ回るか (屋敷の道具をすべて持った状態で呼ぶ)
func _verify_wheel(main: Node3D) -> void:
	var owned: Array[StringName] = []
	for id: StringName in ToolCatalogScript.selectable_tool_ids():
		if main.tools.owns_tool(id):
			owned.append(id)
	main.tools.select_tool(owned[0])
	var visited: Array[StringName] = []
	for button: MouseButton in [
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP,
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
	]:
		await _click(button)
		visited.append(main.tools.get_selected_tool_id())
	var expected: Array[StringName] = [owned[1], owned[2], owned[1], owned[0], owned[-1], owned[0]]
	_check(
		visited == expected,
		"ホイールの下で次、上で前の道具に持ち替わり、端で反対の端へ回る (期待: %s、実際: %s)" % [expected, visited],
	)


## 道具 ids のボタンの画面の中の位置と大きさ
func _button_rects(shop: ToolShopPanel, ids: Array[StringName]) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for id: StringName in ids:
		rects.append(shop.get_tool_button(id).get_global_rect())
	return rects


## 画面の配置が決まるまで待つ
func _wait_layout() -> void:
	for _frame: int in range(LAYOUT_FRAMES):
		await _checker.process_frame
