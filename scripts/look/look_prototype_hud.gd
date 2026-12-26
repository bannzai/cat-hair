class_name LookPrototypeHud
extends Control
## 遊んでいる間の画面の表示のうち、所持金・手に持っている道具の行・道具の枠・今やることの短い案内。
## 屋敷全体の毛の残り本数は main.tscn の RemainingHairPanel (右上) がそのまま出す。
## 3D の絵を隠さないよう、どれも画面の下の端に寄せる。右下は下から、手に持っている道具の行 (絵と様子)・所持金・
## 消耗品の残り (消耗品を使う道具を持っている間だけ。持ち替えても所持金の位置が動かないよう所持金の上に置く)・
## 道具の枠 (開発者向けの表示を出した時だけ。issue #95) の順に積む。左下は今やることの案内を一番下に置く。
## 所持金と道具は、main が GameState の本物の値 (set_money_digits・set_tools・set_selected_tool) を渡す。
## 毛を取る操作と買取業者に話しかける操作の案内は、main が照準と入力の状態に合わせて、面付きで表示する。

## キーで選ぶ道具の並び (枠の番号) と名前
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 画面の端からの余白 (px)。1280x720 で既存の残り本数の枠 (右上 18 px) と揃える値
const SCREEN_MARGIN_PX: float = 18.0
## 道具の絵と一行の文字が上下に余白を残して収まる高さ
const DETAIL_ROW_HEIGHT_PX: float = 40.0
## 手に持っている道具の行の絵の 1 辺 (px)。行の高さに収まり、線の絵の形が見分けられる大きさ
const SELECTED_ICON_SIZE_PX: float = 32.0
## 手に持っている道具の行の、様子の文字の幅 (px)。1280 px の画面で、左下の今やることの案内の最も長い文言
## (買取業者に話しかける案内。2026-12-07 の CI の撮影で右端が左から約 600 px) に届かない幅
const DETAIL_TEXT_WIDTH_PX: float = 560.0
## 道具の枠 1 つの大きさ (px)。幅は 13 px の字で 7 文字が 1 行に収まる幅。高さは道具の絵 (TOOL_ICON_SIZE_PX) と、13 px の字の 2 行
## (TOOL_SLOT_ONE_LINE_CHARS を超える名前の折り返し) が収まる高さ
const TOOL_SLOT_SIZE_PX: Vector2 = Vector2(100.0, 80.0)
## 道具の枠の中の絵の 1 辺 (px)。枠の高さの半分に近く、線の太さ (48 px 四方で 3 px) が 2 px 前後で見える大きさ
const TOOL_ICON_SIZE_PX: float = 32.0
## 下の端に積む行どうしの間隔 (px)。面の縁と文字の縁取りが重ならない最小の間隔
const ROW_GAP_PX: float = 8.0
## ラベル 1 行の高さ (px)。20 px の文字の行の高さに上下の余白を足し、所持金と案内の両方で使う
const LABEL_LINE_HEIGHT_PX: float = 34.0
## 消耗品の残りの面の下端を、画面の下の余白から持ち上げる高さ (px)。道具の行と所持金の上
const CONSUMABLE_BOTTOM_LIFT_PX: float = (
	DETAIL_ROW_HEIGHT_PX + ROW_GAP_PX + LABEL_LINE_HEIGHT_PX + ROW_GAP_PX
)
## 消耗品の残りの面のために空ける高さ (px)。知らせの行が出た時 (28 px の数字・目盛り・17 px の知らせと上下の余白) が収まる高さ
const CONSUMABLE_MAX_HEIGHT_PX: float = 92.0
## 道具の枠に 15 px の字で 1 行に収まる文字数 (枠の幅 100 px から左右の余白 4 px ずつを引いた幅)
const TOOL_SLOT_ONE_LINE_CHARS: int = 6
## 道具の枠の並びの左端の、画面の左端からの位置 (px)。左下の操作の一覧 (PlayGuideHud。左端 18 px・幅 340 px) の右端から
## 16 px 空けた位置で、道具を全部持って枠が増えても一覧に重ならない (2026-12-07 の別のモデルのレビューの指摘)
const TOOL_BAR_LEFT_PX: float = 374.0
## 道具の枠どうしの間隔 (px)。枠の線が隣の枠の線と重ならず、並んだ枠が 1 つの並びに見える狭さ
const TOOL_SLOT_GAP_PX: int = 6
## 持っていない道具の枠の絵と文字の不透明度。持っている枠と並べた時に、まだ使えない枠だと分かる薄さ
const UNOWNED_SLOT_ALPHA: float = 0.35
## 道具の枠の並びの右上に添える、枠が何かの案内
const TOOL_SLOTS_CAPTION: String = "Q で持ち替え・Tab で道具のメニュー"
## 照準で選んでいる買取業者に話しかける操作の案内
const TALK_GUIDE_TEXT: String = "E / 左クリック: 買取業者に話しかける (毛を売る・道具を買う)"
## 照準で選んでいる毛を取る操作の案内
const PLUCK_GUIDE_TEXT: String = "E / 左クリック: 毛を取る"

## 消耗品の残りの面
var consumable_gauge: ConsumableGauge = null
## 手に持っている道具の行の面 (幅は様子の文字に合わせて変える)
var _detail_surface: Panel = null
## 所持金のラベル
var _money_label: Label = null
## 今やることの案内のラベル
var _guide_label: Label = null
## 手に持っている道具の様子 (名前とレベル) のラベル
var _detail_label: Label = null
## 手に持っている道具の絵
var _selected_icon: TextureRect = null
## 道具の枠の並びと、その右上の案内をまとめた列 (F3 で出し入れする単位)
var _tool_bar: VBoxContainer = null
## 道具の枠の並び (入り切らない枠は上の段へ折り返す)
var _tool_row: HFlowContainer = null


## インスタンス生成時に所持金・道具の行と枠・案内のノードを組み立てる (親の大きさいっぱいに広がる)
func _init() -> void:
	name = "LookPrototypeHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 右下の一番下: 手に持っている道具の絵 (右端) と、その左に右寄せの様子の文字。後ろに 2 つをまとめて囲む面を敷く
	_detail_surface = Panel.new()
	_detail_surface.name = "ToolDetailSurface"
	_detail_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_surface.add_theme_stylebox_override("panel", UiTheme.hud_style())
	_anchor_bottom_right(_detail_surface, Vector2(0.0, DETAIL_ROW_HEIGHT_PX), 0.0)
	add_child(_detail_surface)
	_selected_icon = ToolIcons.make_icon_rect(&"", SELECTED_ICON_SIZE_PX)
	_selected_icon.name = "SelectedToolIcon"
	_selected_icon.modulate = UiTheme.ACCENT_COLOR
	_anchor_bottom_right(_selected_icon, Vector2(SELECTED_ICON_SIZE_PX, DETAIL_ROW_HEIGHT_PX), 0.0)
	_selected_icon.offset_left -= UiTheme.SPACE_M
	_selected_icon.offset_right -= UiTheme.SPACE_M
	add_child(_selected_icon)
	_detail_label = make_label("ToolDetail", UiTheme.SIZE_BODY, HORIZONTAL_ALIGNMENT_RIGHT)
	_detail_label.add_theme_font_override("font", UiTheme.body_font())
	_detail_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.max_lines_visible = 1
	_anchor_bottom_right(_detail_label, Vector2(DETAIL_TEXT_WIDTH_PX, DETAIL_ROW_HEIGHT_PX), 0.0)
	_detail_label.offset_left -= UiTheme.SPACE_M + SELECTED_ICON_SIZE_PX + ROW_GAP_PX
	_detail_label.offset_right -= UiTheme.SPACE_M + SELECTED_ICON_SIZE_PX + ROW_GAP_PX
	add_child(_detail_label)

	# その上: 所持金 (道具を買うためのお金なので道具の行に添える)。面の幅は文字に合わせて左へ伸ばす
	_money_label = make_label("MoneyLabel", UiTheme.SIZE_LARGE, HORIZONTAL_ALIGNMENT_RIGHT)
	_money_label.add_theme_font_override("font", UiTheme.strong_font())
	_money_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_money_label.add_theme_stylebox_override("normal", UiTheme.hud_style())
	_anchor_bottom_right(
		_money_label, Vector2(0.0, LABEL_LINE_HEIGHT_PX), DETAIL_ROW_HEIGHT_PX + ROW_GAP_PX
	)
	_money_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_money_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_money_label)

	# その上: 消耗品の残り。知らせの行が増えた分は上へ伸ばす
	consumable_gauge = ConsumableGauge.new()
	_anchor_bottom_right(consumable_gauge, Vector2.ZERO, CONSUMABLE_BOTTOM_LIFT_PX)
	consumable_gauge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	consumable_gauge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(consumable_gauge)

	# さらに上: 道具の枠の並び (開発者向けの表示を出した時だけ)。TOOL_BAR_LEFT_PX から右端までの幅に右寄せで並べ、
	# 入り切らない枠は上の段へ折り返す (持っている道具の数で幅が変わるため)。並びの右上に枠が何かの案内を添える
	_tool_bar = VBoxContainer.new()
	_tool_bar.name = "ToolSlots"
	_tool_bar.add_theme_constant_override("separation", UiTheme.SPACE_XS)
	_tool_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_bottom_right(
		_tool_bar, TOOL_SLOT_SIZE_PX,
		CONSUMABLE_BOTTOM_LIFT_PX + CONSUMABLE_MAX_HEIGHT_PX + ROW_GAP_PX,
	)
	_tool_bar.anchor_left = 0.0
	_tool_bar.offset_left = TOOL_BAR_LEFT_PX
	_tool_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_tool_bar)
	var caption: Label = make_label("Caption", UiTheme.SIZE_SMALL, HORIZONTAL_ALIGNMENT_RIGHT)
	caption.text = TOOL_SLOTS_CAPTION
	UiTheme.make_floating(caption)
	_tool_bar.add_child(caption)
	_tool_row = HFlowContainer.new()
	_tool_row.name = "Row"
	_tool_row.alignment = FlowContainer.ALIGNMENT_END
	_tool_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tool_row.add_theme_constant_override("h_separation", TOOL_SLOT_GAP_PX)
	_tool_row.add_theme_constant_override("v_separation", TOOL_SLOT_GAP_PX)
	_tool_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tool_bar.add_child(_tool_row)

	# 左下の一番下: 今やることの案内。毛や人の上でも読めるよう面を付け、幅は文字に合わせて右へ伸ばす
	_guide_label = make_label("GuideLabel", UiTheme.SIZE_LARGE, HORIZONTAL_ALIGNMENT_LEFT)
	_guide_label.add_theme_font_override("font", UiTheme.strong_font())
	_guide_label.add_theme_stylebox_override("normal", UiTheme.hud_style())
	_guide_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_guide_label.visible = false
	_guide_label.anchor_top = 1.0
	_guide_label.anchor_bottom = 1.0
	_guide_label.offset_left = SCREEN_MARGIN_PX
	_guide_label.offset_right = SCREEN_MARGIN_PX
	_guide_label.offset_top = -SCREEN_MARGIN_PX - LABEL_LINE_HEIGHT_PX
	_guide_label.offset_bottom = -SCREEN_MARGIN_PX
	add_child(_guide_label)


## 所持金の表示を 3 桁区切りの数字の文字列 (main.gd の format_hair_count で整形した物) で更新する
func set_money_digits(digits: String) -> void:
	_money_label.text = "所持金 %s 円" % digits


## 所持金のラベルの文字列
func get_money_text() -> String:
	return _money_label.text


## 照準で選んでいる買取業者か毛に対して、押すキーと起きることを案内する。手以外の道具を選んでいる間は、
## 道具の使い方の 1 行 tool_usage (ToolCatalog.usage。手は空) を出す。買取業者に話しかけられる時はその案内を先に出す
func set_interaction_guide(can_pluck: bool, can_talk: bool, tool_usage: String = "") -> void:
	_guide_label.visible = can_pluck or can_talk or not tool_usage.is_empty()
	if can_talk:
		_guide_label.text = TALK_GUIDE_TEXT
	elif not tool_usage.is_empty():
		_guide_label.text = tool_usage
	elif can_pluck:
		_guide_label.text = PLUCK_GUIDE_TEXT

## 所持金と操作案内はそのままに、道具の枠の並び (枠と右上の案内) だけを出し入れする
func set_tool_slots_visible(shown: bool) -> void:
	_tool_bar.visible = shown


## 道具の枠の数
func get_tool_slot_count() -> int:
	return _tool_row.get_child_count()


## 道具の枠の並びを、左から tool_ids (キーで選ぶ道具の id) の枠で作り直す。selected_tool_id の枠を手に持っている枠にし、
## owned_ids に無い道具の枠は持っていない枠 (絵と文字を薄く) にする
func set_tools(
	tool_ids: Array[StringName], owned_ids: Array[StringName], selected_tool_id: StringName
) -> void:
	for old_slot: Node in _tool_row.get_children():
		_tool_row.remove_child(old_slot)
		old_slot.free()
	for tool_id: StringName in tool_ids:
		_tool_row.add_child(
			_make_tool_slot(tool_id, owned_ids.has(tool_id), tool_id == selected_tool_id)
		)


## 道具の枠の文字 (道具の名前) を左から順に返す
func get_tool_slot_texts() -> Array[String]:
	var texts: Array[String] = []
	for slot: Node in _tool_row.get_children():
		texts.append((slot.get_node("Layout/ToolName") as Label).text)
	return texts


## 手に持っている道具の枠の位置を返す (無ければ -1)
func get_selected_tool_slot_index() -> int:
	for slot: Node in _tool_row.get_children():
		if bool(slot.get_meta("selected", false)):
			return slot.get_index()
	return -1


## 道具の枠の並び (検証・撮影で中の枠を調べる)
func get_tool_slot_row() -> HFlowContainer:
	return _tool_row


## 手に持っている道具の行を、道具 tool_id の絵と様子の文字 detail で描き直す
func set_selected_tool(tool_id: StringName, detail: String) -> void:
	_selected_icon.texture = ToolIcons.icon(tool_id)
	_detail_label.text = detail
	var text_width: float = _detail_label.get_theme_font("font").get_string_size(
		detail, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.SIZE_BODY
	).x
	_detail_surface.offset_left = _detail_label.offset_right - text_width - UiTheme.SPACE_M


## 手に持っている道具の様子のラベル
func get_tool_detail_label() -> Label:
	return _detail_label


## 手に持っている道具の行の絵
func get_selected_tool_icon() -> TextureRect:
	return _selected_icon


## 道具の枠の文字 (道具の名前)
static func tool_slot_text(tool_id: StringName) -> String:
	return str(ToolCatalogScript.find_tool(tool_id)["name"])


## 道具の枠 1 つ (面と線の四角、上に道具の絵、下に名前) を作る
func _make_tool_slot(tool_id: StringName, owned: bool, selected: bool) -> PanelContainer:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = UiTheme.HUD_SURFACE_COLOR
	style.border_color = UiTheme.ACCENT_COLOR if selected else UiTheme.BORDER_COLOR
	# 手に持っている枠だけ線を 2 px にして、色の差だけに頼らず見分けられるようにする
	style.set_border_width_all(2 if selected else 1)
	style.set_corner_radius_all(UiTheme.CORNER_RADIUS)
	style.content_margin_left = UiTheme.SPACE_XS
	style.content_margin_right = UiTheme.SPACE_XS
	style.content_margin_top = UiTheme.SPACE_S
	style.content_margin_bottom = UiTheme.SPACE_XS
	var slot: PanelContainer = PanelContainer.new()
	slot.name = "ToolSlot_%s" % String(tool_id)
	slot.custom_minimum_size = TOOL_SLOT_SIZE_PX
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_theme_stylebox_override("panel", style)
	slot.set_meta("selected", selected)
	slot.set_meta("owned", owned)
	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override("separation", UiTheme.SPACE_XS)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(layout)
	var icon_rect: TextureRect = ToolIcons.make_icon_rect(tool_id, TOOL_ICON_SIZE_PX)
	icon_rect.modulate = UiTheme.ACCENT_COLOR if selected else UiTheme.TEXT_COLOR
	layout.add_child(icon_rect)
	var slot_text: String = tool_slot_text(tool_id)
	var label: Label = make_label("ToolName", UiTheme.SIZE_SMALL, HORIZONTAL_ALIGNMENT_CENTER)
	label.text = slot_text
	# 枠の幅に 1 行で収まらない名前 (「4 ゴム手袋とスポンジ」など) は、字を小さくして枠の中で 2 行に折り返す
	if slot_text.length() > TOOL_SLOT_ONE_LINE_CHARS:
		label.add_theme_font_size_override("font_size", 13)
		label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		label.add_theme_constant_override("line_spacing", -3)
	layout.add_child(label)
	if not owned:
		layout.modulate.a = UNOWNED_SLOT_ALPHA
	return slot


## 遊んでいる間の面の上に出す文字のラベルを作る (面を持たずに出す時は UiTheme.make_floating で縁取りを付ける)
static func make_label(
	node_name: String, font_size: int, alignment: HorizontalAlignment
) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.horizontal_alignment = alignment
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", UiTheme.TEXT_COLOR)
	return label


## control を画面の右下の角に、size_px の大きさで、下の余白から lift_px 上げて置く
static func _anchor_bottom_right(control: Control, size_px: Vector2, lift_px: float) -> void:
	control.anchor_left = 1.0
	control.anchor_right = 1.0
	control.anchor_top = 1.0
	control.anchor_bottom = 1.0
	control.offset_right = -SCREEN_MARGIN_PX
	control.offset_left = -SCREEN_MARGIN_PX - size_px.x
	control.offset_bottom = -SCREEN_MARGIN_PX - lift_px
	control.offset_top = -SCREEN_MARGIN_PX - lift_px - size_px.y
