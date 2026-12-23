class_name ToolMenuPanel
extends PanelContainer
## 道具のメニュー。Tab で開き、持っている選べる道具 (手を含む) を表の順に、絵 (ToolIcons) と名前と使い方の 1 行で並べる。
## 道具の行をクリックするか、↑↓ で選ぶ行を動かして E / Enter で決めると、その道具に持ち替えて閉じる。
## 選ばずに閉じる時は Tab か「閉じる」を押す。状態 (持っている道具・選んでいる道具) は ToolController が正で、開くたびに描き直す。

## 道具の定義 (並び・名前・使い方の 1 行)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 手でつまむ操作 (決める操作に E を使う)
const HandControllerScript := preload("res://scripts/hand/hand_controller.gd")
## メニューを開く・閉じるキー (左手の指が WASD から届き、ほかの操作に使っていないキー)
const TOGGLE_KEY: Key = KEY_TAB
## 専用の道具を含む最長の行は CI で 778 px。左右に余裕を持たせて中央に置く
const PANEL_WIDTH: float = 800.0
## 行の絵は本文の高さに合わせる
const ROW_ICON_SIZE_PX: int = 24
## 決める行の目印 (行の頭に付ける)
const HIGHLIGHT_MARK: String = "▶ "

## 道具を選ぶ ToolController
var _tools: ToolController = null
## メニューを開いてよいか (プレイ中で、ほかの画面が開いていない時に true を返す。main が渡す)
var _can_open: Callable = Callable()
## 道具の行のボタン (並びは _tool_ids と同じ)
var _buttons: Array[Button] = []
## 行に並べている道具の id
var _tool_ids: Array[StringName] = []
## 決める行の位置
var _highlight: int = 0
## 道具の行を入れる箱
var _list: VBoxContainer = null


## 道具のメニューを作って parent に足し、閉じたまま画面の中央に置いて返す。
## tools は道具を選ぶ ToolController、can_open は開いてよいか (プレイ中で、ほかの画面が開いていない時に true) を返す
static func create(parent: Control, tools: ToolController, can_open: Callable) -> ToolMenuPanel:
	var panel: ToolMenuPanel = ToolMenuPanel.new()
	panel.name = "ToolMenuPanel"
	panel.visible = false
	parent.add_child(panel)
	panel._setup(tools, can_open)
	return panel


## 道具を選ぶ ToolController と、開いてよいかを返す can_open を受け取り、画面の中央に置く
func _setup(tools: ToolController, can_open: Callable) -> void:
	_tools = tools
	_can_open = can_open
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -PANEL_WIDTH * 0.5
	offset_right = PANEL_WIDTH * 0.5
	grow_vertical = Control.GROW_DIRECTION_BOTH
	if _list == null:
		_build()


## Tab で開く・閉じる。開いている間は ↑↓ で決める行を動かし、E / Enter で決める (E は屋敷でつまむ操作に届かせない)。
## 画面のフォーカスの移動より先に受けるため _input で扱い、道具の行のボタンもフォーカスを取らない
func _input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	var pressed_key: bool = key_event != null and key_event.pressed and not key_event.echo
	if pressed_key and key_event.physical_keycode == TOGGLE_KEY:
		if visible:
			close()
			get_viewport().set_input_as_handled()
		elif _can_open.is_valid() and bool(_can_open.call()):
			open()
			get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if not pressed_key:
		return
	if event.is_action_pressed("ui_up"):
		_move_highlight(-1)
	elif event.is_action_pressed("ui_down"):
		_move_highlight(1)
	elif (
		event.is_action_pressed(HandControllerScript.ACTION_PLUCK)
		or event.is_action_pressed("ui_accept")
	):
		choose(_highlight)
	else:
		return
	get_viewport().set_input_as_handled()


## 持っている選べる道具を並べ直し、選んでいる道具の行に目印を付けて開く (マウスの捕捉を解く)
func open() -> void:
	_tool_ids.clear()
	for tool_id: StringName in ToolCatalogScript.selectable_tool_ids():
		if _tools.owns_tool(tool_id):
			_tool_ids.append(tool_id)
	for old_button: Button in _buttons:
		_list.remove_child(old_button)
		old_button.free()
	_buttons.clear()
	for index: int in range(_tool_ids.size()):
		var button: Button = Button.new()
		button.name = "Tool_%s" % String(_tool_ids[index])
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = ToolIcons.icon(_tool_ids[index])
		button.add_theme_constant_override("icon_max_width", ROW_ICON_SIZE_PX)
		button.pressed.connect(choose.bind(index))
		_list.add_child(button)
		# 15 行の高さは標準の余白で 861 px。行が多い時だけ上下を 6 px ずつ詰める。
		if _tool_ids.size() > 10:
			for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
				var style := button.get_theme_stylebox(state).duplicate() as StyleBox
				style.content_margin_top = 2
				style.content_margin_bottom = 2
				button.add_theme_stylebox_override(state, style)
		_buttons.append(button)
	_highlight = maxi(0, _tool_ids.find(_tools.get_selected_tool_id()))
	_refresh_rows()
	visible = true
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## 選ばずに閉じる
func close() -> void:
	visible = false


## index 番目の行の道具に持ち替えて閉じる
func choose(index: int) -> void:
	if index >= 0 and index < _tool_ids.size():
		_tools.select_tool(_tool_ids[index])
	close()


## 並べている道具の id を表の順に返す (検証用)
func get_tool_ids() -> Array[StringName]:
	return _tool_ids.duplicate()


## 行の文言を並びの順に返す (検証用)
func get_row_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for button: Button in _buttons:
		texts.append(button.text)
	return texts


## 決める行を step 行動かす (端で反対の端へ回る)
func _move_highlight(step: int) -> void:
	if _tool_ids.is_empty():
		return
	_highlight = posmod(_highlight + step, _tool_ids.size())
	_refresh_rows()


## 行の文言 (目印・名前・使い方の 1 行。手は手でつまむ案内) と、決める行の文字の色を描き直す
func _refresh_rows() -> void:
	for index: int in range(_buttons.size()):
		var tool_id: StringName = _tool_ids[index]
		var usage: String = ToolCatalogScript.usage(tool_id)
		if tool_id == ToolCatalogScript.TOOL_HAND:
			usage = LookPrototypeHud.PLUCK_GUIDE_TEXT
		_buttons[index].text = "%s%s — %s" % [
			HIGHLIGHT_MARK if index == _highlight else "",
			ToolCatalogScript.find_tool(tool_id)["name"],
			usage,
		]
		if index == _highlight:
			_buttons[index].add_theme_color_override("font_color", UiTheme.ACCENT_PRESSED_COLOR)
			_buttons[index].add_theme_color_override("font_hover_color", UiTheme.ACCENT_PRESSED_COLOR)
		else:
			_buttons[index].remove_theme_color_override("font_color")
			_buttons[index].remove_theme_color_override("font_hover_color")


## 見出し・道具の行の箱・操作の案内・閉じるボタンを組み立てる
func _build() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_style())
	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override("separation", UiTheme.SPACE_M)
	add_child(layout)

	var title: Label = Label.new()
	title.name = "Title"
	title.text = "道具を持ち替える"
	UiTheme.make_heading(title)
	layout.add_child(title)

	_list = VBoxContainer.new()
	_list.name = "ToolList"
	# 連続した行の間は余白の段のいちばん小さい値にする
	_list.add_theme_constant_override("separation", UiTheme.SPACE_XS)
	layout.add_child(_list)

	var hint: Label = Label.new()
	hint.name = "Hint"
	hint.text = "クリック・↑↓ と E / Enter で選ぶ。Q でも順に持ち替えられる。道具は T の画面で買う"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.make_muted(hint)
	layout.add_child(hint)

	var close_button: Button = Button.new()
	close_button.name = "CloseButton"
	close_button.text = "閉じる (Tab)"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	layout.add_child(close_button)
