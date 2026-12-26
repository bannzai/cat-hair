class_name ConsumableGauge
extends PanelContainer
## 手に持っている道具の消耗品 (粘着ローラーの紙・掃除機のパック・粘着シート) の残りを、大きい数字と目盛りで出す面。
## 目盛りは 1 マスが 1 回分で、買い足し 1 回分より少ない間は、使うたびに右端から空になる。掃除機のパックも「あと何回吸えるか」で数え、
## ほかの 2 つと同じく減るほど空になる向きにそろえる (溜まった量で出すと、増えるほど困る目盛りになり逆に読めるため)。
## 残りが少なくなると、面ごと知らせの色に変えて何をすればよいかを添える。

## 消耗品の数え方・少なくなった境・知らせの文言
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 道具の定義 (買い足し 1 回分の数)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 面の幅の下限 (px)。知らせの文言が 1 行に収まり、残りの多い少ないで面の幅が変わらない幅
const PANEL_WIDTH_PX: float = 248.0
## 目盛りの高さ (px)。文字を読まなくても減り具合が見える太さ
const GAUGE_HEIGHT_PX: float = 14.0
## 目盛りのマスどうしの間隔 (px)。最も多い 25 マスでも 1 マスずつ見分けられる最小の間隔
const SEGMENT_GAP_PX: float = 2.0
## 目盛りのマスの角の丸み (px)。25 マスの時の幅 (約 7 px) でも四角に見える丸み
const SEGMENT_RADIUS_PX: int = 2

## 消耗品の名前 (「紙」「パックの空き」)
var _name_label: Label = null
## 残りの数の前に付ける「あと」。溜まった量ではなく残りだと読ませる
var _prefix_label: Label = null
## 残りの数
var _count_label: Label = null
## 残りの数え方 (「枚」「回」)
var _unit_label: Label = null
## 少なくなった時・尽きた時の知らせ
var _notice_label: Label = null
## 目盛り
var _gauge: Control = null
## 目盛りのマスの数 (買い足し 1 回分)
var _segment_count: int = 1
## 塗ってあるマスの数
var _filled_count: int = 0
## 残りが少ない見た目にしているか
var _low: bool = false


## インスタンス生成時に、上から名前と数・目盛り・知らせの順に組み立てる
func _init() -> void:
	name = "ConsumableGauge"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = PANEL_WIDTH_PX
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 0)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_XS)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(row)
	_name_label = _add_label(row, "ConsumableName", UiTheme.SIZE_BODY)
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prefix_label = _add_label(row, "Prefix", UiTheme.SIZE_BODY)
	_prefix_label.text = "あと"
	_count_label = _add_label(row, "Count", UiTheme.SIZE_HEADING)
	_unit_label = _add_label(row, "Unit", UiTheme.SIZE_BODY)
	_gauge = Control.new()
	_gauge.name = "Gauge"
	_gauge.custom_minimum_size.y = GAUGE_HEIGHT_PX
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.draw.connect(_draw_gauge)
	layout.add_child(_gauge)
	_notice_label = _add_label(layout, "Notice", UiTheme.SIZE_BODY)


## 道具 tool_id の消耗品の残りを、持ち物 owned の値で描き直す。消耗品を使わない道具・持っていない道具では面ごと隠す
func show_tool(tool_id: StringName, owned: OwnedTool) -> void:
	visible = owned != null and ToolRulesScript.uses_consumable(tool_id)
	if not visible:
		return
	var count: int = owned.consumable_count
	_low = ToolRulesScript.is_consumable_low(tool_id, count)
	_segment_count = int(ToolCatalogScript.find_tool(tool_id)["refill_count"])
	# 買い足しを重ねて 1 回分を超えた残りは、目盛りを満タンのままにして数字で読ませる
	_filled_count = clampi(count, 0, _segment_count)
	_name_label.text = ToolRulesScript.consumable_label(tool_id)
	_count_label.text = str(count)
	_unit_label.text = ToolRulesScript.consumable_unit(tool_id)
	_notice_label.text = ToolRulesScript.consumable_low_notice(tool_id, count)
	_notice_label.visible = _low
	add_theme_stylebox_override("panel", UiTheme.hud_alert_style() if _low else UiTheme.hud_style())
	for label: Label in [_name_label, _prefix_label, _count_label, _unit_label, _notice_label]:
		label.add_theme_color_override(
			"font_color", UiTheme.TEXT_ON_ACCENT_COLOR if _low else UiTheme.TEXT_COLOR
		)
	_gauge.queue_redraw()


## 残りが少ない見た目になっているか
func is_low() -> bool:
	return _low


## 塗ってあるマスの数と全部のマスの数 (検証で使う)
func get_segments() -> Vector2i:
	return Vector2i(_filled_count, _segment_count)


## 面に出している文字を、名前・残り・知らせの順につないで返す (検証で使う)
func get_text() -> String:
	return "%s %s %s %s %s" % [
		_name_label.text, _prefix_label.text, _count_label.text, _unit_label.text, _notice_label.text
	]


## 目盛りを、左から残りの数だけ塗ったマスで描く
func _draw_gauge() -> void:
	var filled: StyleBoxFlat = StyleBoxFlat.new()
	filled.bg_color = UiTheme.TEXT_ON_ACCENT_COLOR if _low else UiTheme.ACCENT_COLOR
	filled.set_corner_radius_all(SEGMENT_RADIUS_PX)
	var empty: StyleBoxFlat = filled.duplicate()
	empty.bg_color = UiTheme.ALERT_DEPTH_COLOR if _low else UiTheme.TRACK_COLOR
	var step: float = (_gauge.size.x + SEGMENT_GAP_PX) / float(_segment_count)
	for index: int in range(_segment_count):
		_gauge.draw_style_box(
			filled if index < _filled_count else empty,
			Rect2(step * float(index), 0.0, step - SEGMENT_GAP_PX, _gauge.size.y),
		)


## 太い書体のラベルを parent に足す。大きさの違う文字を 1 行に並べるため、縦は中央でそろえる
static func _add_label(parent: Container, node_name: String, font_size: int) -> Label:
	var label: Label = LookPrototypeHud.make_label(node_name, font_size, HORIZONTAL_ALIGNMENT_LEFT)
	label.add_theme_font_override("font", UiTheme.strong_font())
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label
