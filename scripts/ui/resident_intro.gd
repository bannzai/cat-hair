extends ColorRect
## 玄関ホールを背景に、屋敷の住人が掃除を頼む場面。

signal finished

## 住人の台詞を二行とも読める長さ。読み終えた人はすぐに進める。
const DURATION_SECONDS: float = 7.0

var _remaining: float = 0.0


func _ready() -> void:
	hide()
	set_process(false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = UiTheme.SCRIM_COLOR

	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -UiTheme.SPACE_XL * 2
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style())

	var lines := VBoxContainer.new()
	panel.add_child(lines)
	lines.add_theme_constant_override("separation", UiTheme.SPACE_L)
	var speaker := Label.new()
	speaker.text = "屋敷の住人"
	speaker.add_theme_font_override("font", UiTheme.strong_font())
	lines.add_child(speaker)
	var request := Label.new()
	request.text = "屋敷じゅう猫の毛だらけで、黒い服まで真っ白です。\nどうか、この毛を片付けていただけませんか？"
	request.add_theme_font_size_override("font_size", UiTheme.SIZE_HEADING)
	lines.add_child(request)
	var hint := Label.new()
	hint.text = "左クリック / Enter / Esc で飛ばす"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.make_muted(hint)
	lines.add_child(hint)


## この場面の間はタイトルと同じく移動や道具の操作を受け付けない
func present() -> void:
	_remaining = DURATION_SECONDS
	show()
	set_process(true)


func _process(delta: float) -> void:
	_remaining -= delta
	if _remaining <= 0.0:
		_finish()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo() and (
		event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
		or event is InputEventKey and event.physical_keycode in [KEY_ENTER, KEY_ESCAPE]
	):
		_finish()


func _finish() -> void:
	set_process(false)
	hide()
	finished.emit()
