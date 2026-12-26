class_name UiTheme
extends RefCounted
## メニューと遊んでいる間の画面の表示で共通に使う見た目の決まり (書体の太さ・文字の大きさの段・色・余白・面) と、
## それを束ねた Theme。方向は documents/ART_STYLE.md「画面の表示」
## (部屋・猫・機械と同じ、丸く可愛い模型調)。面は生成りの明るい色、文字は焦げ茶、縁は木の色、角は丸くする。
## 強い色は青緑の布の色の 1 色だけにし、買う・売るなど品物とお金が動く押せる物と、選んでいる物の印にだけ使う。

## プロジェクト全体の既定フォント (日本語の字形を持つ。出典は assets/CREDITS.md)
const FONT: Font = preload("res://assets/fonts/NotoSansJP[wght].ttf")
## 本文の太さ (wght)。同梱の Noto Sans JP は可変フォントで、wght 軸の既定値が 100 (Thin) のため、
## 指定しないと細く薄く描かれる (2026-12-07 にフォントの fvar 表を読んで確かめた: 最小 100・既定 100・最大 900)
const WEIGHT_BODY: int = 500
## 見出し・数字・押せる物の文字の太さ (wght)。本文より 1 段太くし、大きさの差と合わせて見出しを先に読ませる
const WEIGHT_STRONG: int = 700

## 文字の大きさの段 (px)。1280x720 の画面で読める下限の 15 から、見出しへ向けて段を上げる
const SIZE_SMALL: int = 15
const SIZE_BODY: int = 17
const SIZE_LARGE: int = 20
const SIZE_HEADING: int = 28

## 余白の段 (px)。画面の部品の内側・間隔はこの値だけを使う
const SPACE_XS: int = 4
const SPACE_S: int = 8
const SPACE_M: int = 12
const SPACE_L: int = 16
const SPACE_XL: int = 24

## 角の丸み (px)。メニューの面と、その中の札・押せる物・遊んでいる間の面。内側の物ほど小さくして、角の線を平行に見せる
const PANEL_CORNER_RADIUS: int = 18
const CORNER_RADIUS: int = 12
## 縁の線の太さ (px)。メニューの面は木の枠に見える太さ、札・押せる物・遊んでいる間の面はそれより細くする
const PANEL_BORDER_WIDTH: int = 4
const BORDER_WIDTH: int = 2
## 面の下に見せる厚み (px)。模型の板のように見せ、押した時は無くして沈んで見せる
const PANEL_DEPTH: int = 5
const DEPTH: int = 3

## 文字の色 (焦げ茶)。生成りの面の上で本文が読める濃さ
const TEXT_COLOR: Color = Color(0.29, 0.16, 0.09)
## 補足の文字の色。本文と見分けられ、生成りの面の上でも読める濃さ
const TEXT_MUTED_COLOR: Color = Color(0.45, 0.30, 0.20)
## 押せない物の文字の色
const TEXT_DISABLED_COLOR: Color = Color(0.50, 0.39, 0.30)
## 失敗の知らせの文字の色
const TEXT_ERROR_COLOR: Color = Color(0.70, 0.17, 0.10)
## 尽きる前の知らせの面 (消耗品の残りが少ない時) の下に見せる厚みと、その面の上のゲージの溝の色。面は TEXT_ERROR_COLOR
const ALERT_DEPTH_COLOR: Color = Color(0.42, 0.08, 0.05)
## 強い色 (青緑の布)。品物とお金が動く押せる物の面と、選んでいる物の印 (手に持っている道具の絵と枠、入った状態の線) に使う
const ACCENT_COLOR: Color = Color(0.05, 0.44, 0.41)
const ACCENT_HOVER_COLOR: Color = Color(0.07, 0.49, 0.455)
const ACCENT_PRESSED_COLOR: Color = Color(0.03, 0.36, 0.34)
## 強い色の面の下に見せる厚みの色
const ACCENT_DEPTH_COLOR: Color = Color(0.02, 0.25, 0.24)
## 強い色の面の上の文字の色 (生成り)
const TEXT_ON_ACCENT_COLOR: Color = Color(1.0, 0.97, 0.90)
## メニューの面の色 (生成り)
const SURFACE_COLOR: Color = Color(0.98, 0.94, 0.85)
## 縁の線の色 (蜂蜜色の木) と、面の下に見せる厚みの色 (影になった木)
const BORDER_COLOR: Color = Color(0.78, 0.50, 0.27)
const DEPTH_COLOR: Color = Color(0.55, 0.31, 0.15)
## 遊んでいる間の画面に出す面の色。3D の絵をわずかに透かし、暗い部屋・夕方の空・茶と白の毛のどれの上でも文字が読める濃さ
const HUD_SURFACE_COLOR: Color = Color(0.98, 0.94, 0.85, 0.94)
## 面を持たずに 3D の絵の上へ出す文字の色 (生成り) と、縁取りの色 (焦げ茶)・太さ (px)。明るい床・毛の上でも字の形が潰れない最小の太さ
const FLOATING_TEXT_COLOR: Color = Color(1.0, 0.96, 0.86)
const FLOATING_OUTLINE_COLOR: Color = Color(0.29, 0.15, 0.07)
const FLOATING_OUTLINE_SIZE: int = 6
## メニューを開いている間に、後ろの屋敷と遊んでいる間の表示を暗くする幕の色 (issue #148)。後ろの面と文字がメニューより
## 前に見えない濃さの焦げ茶にする
const SCRIM_COLOR: Color = Color(0.16, 0.09, 0.05, 0.5)
## メニューの中で 1 件ずつ区切る札 (道具を買う画面の道具 1 つ分) の面の色。メニューの面より 1 段明るくする
const CARD_COLOR: Color = Color(1.0, 0.985, 0.95)
## 押せる物の面の色 (ふだん・指している・押している・押せない)。メニューの面より 1 段濃い木の色にして、押せる物だと見分けさせる
const BUTTON_COLOR: Color = Color(0.96, 0.85, 0.66)
const BUTTON_HOVER_COLOR: Color = Color(1.0, 0.91, 0.74)
const BUTTON_PRESSED_COLOR: Color = Color(0.91, 0.78, 0.58)
const BUTTON_DISABLED_COLOR: Color = Color(0.92, 0.87, 0.78)
## 押せない物の縁の線の色
const BORDER_DISABLED_COLOR: Color = Color(0.80, 0.71, 0.60)
## ゲージ・スライダー・スクロールバーの溝の色
const TRACK_COLOR: Color = Color(0.86, 0.75, 0.60)

## 強い色の押せる物 (make_action) の Theme の型の名前
const ACTION_BUTTON: StringName = &"ActionButton"
## 入り切りのスイッチの絵 (52 x 30)。{track} は溝の色、{x} はつまみの中心の横の位置
const SWITCH_SVG: String = (
	'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 52 30">'
	+ '<rect x="2" y="2" width="48" height="26" rx="13" fill="#{track}" stroke="#{line}"'
	+ ' stroke-width="2"/><circle cx="{x}" cy="15" r="9" fill="#{knob}" stroke="#{line}"'
	+ ' stroke-width="2"/></svg>'
)
## スライダーのつまみの絵 (24 x 24)
const GRABBER_SVG: String = (
	'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
	+ '<circle cx="12" cy="12" r="10" fill="#{fill}" stroke="#{line}" stroke-width="2"/></svg>'
)


## 本文の太さの書体
static func body_font() -> FontVariation:
	return weighted_font(WEIGHT_BODY)


## 見出し・数字・押せる物の太さの書体
static func strong_font() -> FontVariation:
	return weighted_font(WEIGHT_STRONG)


## 同梱フォントの wght 軸を weight に固定した書体
static func weighted_font(weight: int) -> FontVariation:
	var font: FontVariation = FontVariation.new()
	font.base_font = FONT
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return font


## UI 全体の Theme (既定の書体と大きさ、文字・押せる物・面の見た目)。メインシーンの UI のルートに設定し、子の全部に効かせる
static func build_theme() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font = body_font()
	theme.default_font_size = SIZE_BODY
	theme.set_color("font_color", "Label", TEXT_COLOR)
	theme.set_type_variation(ACTION_BUTTON, &"Button")
	for button_type: StringName in [&"Button", &"CheckButton", ACTION_BUTTON]:
		var text_color: Color = TEXT_ON_ACCENT_COLOR if button_type == ACTION_BUTTON else TEXT_COLOR
		theme.set_font("font", button_type, strong_font())
		for color_name: StringName in [
			&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color",
			&"font_hover_pressed_color",
		]:
			theme.set_color(color_name, button_type, text_color)
		theme.set_color("font_disabled_color", button_type, TEXT_DISABLED_COLOR)
	# 道具のメニューの行の絵 (白で描いた ToolIcons) は、行の文字と同じ色で出す
	for color_name: StringName in [
		&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_hover_pressed_color",
		&"icon_focus_color",
	]:
		theme.set_color(color_name, "Button", TEXT_COLOR)
	var disabled: StyleBoxFlat = _button_style(
		BUTTON_DISABLED_COLOR, BORDER_DISABLED_COLOR, Color.TRANSPARENT
	)
	var button_states: Dictionary = {
		&"normal": _button_style(BUTTON_COLOR, BORDER_COLOR, DEPTH_COLOR),
		&"hover": _button_style(BUTTON_HOVER_COLOR, BORDER_COLOR, DEPTH_COLOR),
		# 入った状態 (掃除ロボットの画面で選んでいる台) は強い色の線で囲み、ほかの行と見分けられるようにする (issue #148)
		&"pressed": _button_style(BUTTON_PRESSED_COLOR, ACCENT_COLOR, Color.TRANSPARENT),
		&"hover_pressed": _button_style(BUTTON_PRESSED_COLOR, ACCENT_COLOR, Color.TRANSPARENT),
		&"disabled": disabled,
	}
	var action_states: Dictionary = {
		&"normal": _button_style(ACCENT_COLOR, ACCENT_DEPTH_COLOR, ACCENT_DEPTH_COLOR),
		&"hover": _button_style(ACCENT_HOVER_COLOR, ACCENT_DEPTH_COLOR, ACCENT_DEPTH_COLOR),
		&"pressed": _button_style(ACCENT_PRESSED_COLOR, ACCENT_DEPTH_COLOR, Color.TRANSPARENT),
		&"hover_pressed": _button_style(ACCENT_PRESSED_COLOR, ACCENT_DEPTH_COLOR, Color.TRANSPARENT),
		&"disabled": disabled,
	}
	for state: StringName in button_states:
		theme.set_stylebox(state, "Button", button_states[state])
		theme.set_stylebox(state, ACTION_BUTTON, action_states[state])
		# 入り切りの切り替え (CheckButton) は Button の面を継がせず、面の無い行にする (右端のスイッチの絵が入り切りを示す)
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		# 左右の余白は付けず、同じ列のスライダーの見出しと左端をそろえる
		empty.content_margin_top = SPACE_XS
		empty.content_margin_bottom = SPACE_XS
		theme.set_stylebox(state, "CheckButton", empty)
	# キーボードで選んだ時の印は、強い色の面の上でも木の色の面の上でも見える焦げ茶の線を、押せる物の外側に重ねる
	var focus: StyleBoxFlat = _flat_style(Color.TRANSPARENT, CORNER_RADIUS + BORDER_WIDTH)
	focus.draw_center = false
	focus.border_color = TEXT_COLOR
	focus.set_border_width_all(BORDER_WIDTH)
	focus.set_expand_margin_all(BORDER_WIDTH)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("focus", "CheckButton", focus)
	_style_inputs(theme)
	return theme


## スイッチ・スライダー・ゲージ・スクロールバー・数の入力欄・選ぶ一覧の見た目を theme に足す
static func _style_inputs(theme: Theme) -> void:
	theme.set_icon("checked", "CheckButton", svg_texture(SWITCH_SVG.format({
		"track": ACCENT_COLOR.to_html(false), "line": ACCENT_DEPTH_COLOR.to_html(false),
		"knob": TEXT_ON_ACCENT_COLOR.to_html(false), "x": 37,
	})))
	theme.set_icon("unchecked", "CheckButton", svg_texture(SWITCH_SVG.format({
		"track": TRACK_COLOR.to_html(false), "line": DEPTH_COLOR.to_html(false),
		"knob": CARD_COLOR.to_html(false), "x": 15,
	})))
	var grabber: Texture2D = svg_texture(GRABBER_SVG.format({
		"fill": BUTTON_COLOR.to_html(false), "line": DEPTH_COLOR.to_html(false),
	}))
	for icon_name: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		theme.set_icon(icon_name, "HSlider", grabber)
	theme.set_stylebox("slider", "HSlider", _bar_style(TRACK_COLOR))
	theme.set_stylebox("grabber_area", "HSlider", _bar_style(ACCENT_COLOR))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _bar_style(ACCENT_COLOR))
	theme.set_stylebox("scroll", "VScrollBar", _bar_style(TRACK_COLOR))
	theme.set_stylebox("grabber", "VScrollBar", _bar_style(BORDER_COLOR))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _bar_style(DEPTH_COLOR))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _bar_style(DEPTH_COLOR))
	theme.set_stylebox("background", "ProgressBar", _flat_style(TRACK_COLOR, SPACE_S))
	theme.set_stylebox("fill", "ProgressBar", _flat_style(BUTTON_COLOR, SPACE_S))
	theme.set_color("font_color", "ProgressBar", TEXT_COLOR)
	theme.set_stylebox("normal", "LineEdit", card_style())
	theme.set_color("font_color", "LineEdit", TEXT_COLOR)
	theme.set_color("caret_color", "LineEdit", TEXT_COLOR)
	for color_name: StringName in [
		&"up_icon_modulate", &"down_icon_modulate", &"up_hover_icon_modulate",
		&"down_hover_icon_modulate", &"up_pressed_icon_modulate", &"down_pressed_icon_modulate",
	]:
		theme.set_color(color_name, "SpinBox", TEXT_COLOR)
	# 選ぶ一覧の右端の矢印を、文字と同じ色で出す
	theme.set_constant("modulate_arrow", "OptionButton", 1)
	theme.set_stylebox("panel", "PopupMenu", card_style())
	theme.set_stylebox("hover", "PopupMenu", _flat_style(BUTTON_COLOR, SPACE_XS))
	theme.set_color("font_color", "PopupMenu", TEXT_COLOR)
	theme.set_color("font_hover_color", "PopupMenu", TEXT_COLOR)


## メニュー (道具を買う画面・掃除ロボットの画面・図鑑・設定・開発者向け調整画面) の面。
## Theme の PanelContainer の既定にはしない (道具の枠など面を別に持つ PanelContainer にまで大きな余白が付くため)
static func panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = _flat_style(SURFACE_COLOR, PANEL_CORNER_RADIUS)
	style.border_color = BORDER_COLOR
	style.set_border_width_all(PANEL_BORDER_WIDTH)
	_add_depth(style, DEPTH_COLOR, PANEL_DEPTH)
	style.set_content_margin_all(SPACE_XL)
	return style


## メニューの中で 1 件ずつ区切る札の面 (道具を買う画面の道具 1 つ分)
static func card_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = _flat_style(CARD_COLOR, CORNER_RADIUS)
	style.border_color = TRACK_COLOR
	style.set_border_width_all(BORDER_WIDTH)
	_set_margins(style, SPACE_M, SPACE_S)
	return style


## 遊んでいる間の画面に出す知らせ・案内の面 (文字の周りだけを囲む)
static func hud_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = _flat_style(HUD_SURFACE_COLOR, CORNER_RADIUS)
	style.border_color = BORDER_COLOR
	style.set_border_width_all(BORDER_WIDTH)
	_add_depth(style, DEPTH_COLOR, DEPTH)
	_set_margins(style, SPACE_M, SPACE_XS)
	return style


## 遊んでいる間の画面で、放っておくと道具が使えなくなることを知らせる面。照準を見ていても視界の端で気付けるよう、
## hud_style と同じ形のまま面の色を変える。上の文字は TEXT_ON_ACCENT_COLOR で出す
static func hud_alert_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = hud_style()
	style.bg_color = TEXT_ERROR_COLOR
	style.border_color = ALERT_DEPTH_COLOR
	style.shadow_color = ALERT_DEPTH_COLOR
	return style


## label をメニューの見出しにする (太い書体・見出しの大きさ)
static func make_heading(label: Label) -> void:
	label.add_theme_font_override("font", strong_font())
	label.add_theme_font_size_override("font_size", SIZE_HEADING)


## label をメニューの補足の文字にする (小さい段・補足の色)
static func make_muted(label: Label) -> void:
	label.add_theme_font_size_override("font_size", SIZE_SMALL)
	label.add_theme_color_override("font_color", TEXT_MUTED_COLOR)


## label を、面を持たずに 3D の絵の上へ出す文字にする (生成りの字に焦げ茶の縁取り)
static func make_floating(label: Label) -> void:
	label.add_theme_color_override("font_color", FLOATING_TEXT_COLOR)
	label.add_theme_color_override("font_outline_color", FLOATING_OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", FLOATING_OUTLINE_SIZE)


## button を、品物とお金が動く押せる物 (買う・売る・レベルを上げる・次の建物へ進む) の強い色の面にする
static func make_action(button: Button) -> void:
	button.theme_type_variation = ACTION_BUTTON


## 見出しと 0〜100 のゲージの行を足し、ゲージを返す
static func add_gauge(parent: VBoxContainer, caption: String, bar_name: String) -> ProgressBar:
	var caption_label: Label = Label.new()
	caption_label.text = caption
	caption_label.add_theme_font_size_override("font_size", 14)
	parent.add_child(caption_label)
	var bar: ProgressBar = ProgressBar.new()
	bar.name = bar_name
	bar.min_value = 0.0
	bar.max_value = 100.0
	# 既定の刻み 1 だと 1% 未満の変化が丸められ、きれいさ・機嫌の値とゲージがずれるため刻みを無くす
	bar.step = 0.0
	bar.custom_minimum_size = Vector2(240.0, 16.0)
	parent.add_child(bar)
	return bar


## 押せる物の面。内側の余白は左右 16・上下 8。depth_color が透明なら厚みを付けない
static func _button_style(bg: Color, border: Color, depth_color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = _flat_style(bg, CORNER_RADIUS)
	style.border_color = border
	style.set_border_width_all(BORDER_WIDTH)
	if depth_color.a > 0.0:
		_add_depth(style, depth_color, DEPTH)
	_set_margins(style, SPACE_L, SPACE_S)
	return style


## 角を radius だけ丸めた、線の無い面
static func _flat_style(bg: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	return style


## スライダーとスクロールバーの溝・つまみの棒 (太さは内側の余白の 2 倍)
static func _bar_style(bg: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = _flat_style(bg, SPACE_XS)
	style.set_content_margin_all(SPACE_XS)
	return style


## 面の下へ depth px はみ出す厚みを付ける。影として描くので、面の大きさと中身の位置は変わらない。
## Godot は影の大きさ (shadow_size) が 0 だと影を描かないため、最小の 1 にする
static func _add_depth(style: StyleBoxFlat, color: Color, depth: int) -> void:
	style.shadow_color = color
	style.shadow_size = 1
	style.shadow_offset = Vector2(0.0, depth)


## 面の内側の余白を左右 horizontal・上下 vertical にする
static func _set_margins(style: StyleBoxFlat, horizontal: int, vertical: int) -> void:
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical


## SVG の文字列 svg を、描く範囲の svg_scale 倍の画素数の絵にする
static func svg_texture(svg: String, svg_scale: float = 1.0) -> Texture2D:
	var image: Image = Image.new()
	var error: Error = image.load_svg_from_string(svg, svg_scale)
	if error != OK:
		push_error("画面の部品の絵の SVG を読めない (%s)" % error_string(error))
		return null
	return ImageTexture.create_from_image(image)
