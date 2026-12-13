class_name UiTheme
extends RefCounted
## メニューと遊んでいる間の画面の表示で共通に使う見た目の決まり (書体の太さ・文字の大きさの段・色・余白・面) と、
## それを束ねた Theme。方向は documents/DIRECTION.md「デザインの方向」(写実寄りで真面目な見た目・控えめな画面の表示)。
## 強い色は琥珀の 1 色だけにし、手に持っている道具の枠と、押せる物の選んでいる印にだけ使う。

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

## 角の丸み (px)。面と押せる物で同じ値にそろえる
const CORNER_RADIUS: int = 4

## 文字の色。暗い面の上で白く浮きすぎない、わずかに暖かい白
const TEXT_COLOR: Color = Color(0.95, 0.93, 0.89)
## 補足の文字の色。本文と見分けられ、暗い面の上でも読める明るさ
const TEXT_MUTED_COLOR: Color = Color(0.76, 0.73, 0.68)
## 押せない物の文字の色
const TEXT_DISABLED_COLOR: Color = Color(0.52, 0.5, 0.47)
## 強い色 (琥珀)。手に持っている道具の枠と、押せる物の選んでいる印 (キーボードで選んだ時の線と、入った状態の線) にだけ使う
const ACCENT_COLOR: Color = Color(0.93, 0.68, 0.3)
## メニューの面の色。屋敷のどの部屋を背景にしても文字が読めるよう、ほぼ不透明の暖かい炭色にする
const SURFACE_COLOR: Color = Color(0.1, 0.09, 0.08, 0.96)
## メニューの面と押せる物の縁の線の色
const BORDER_COLOR: Color = Color(1.0, 1.0, 1.0, 0.12)
## 遊んでいる間の画面に出す知らせの面の色。3D の絵を少しだけ透かし、明るい床の上でも文字が読める濃さ
const HUD_SURFACE_COLOR: Color = Color(0.07, 0.06, 0.05, 0.82)
## 遊んでいる間の画面の、面を持たない文字の縁取りの色と太さ (px)。明るい床・毛の上でも字の形が潰れない最小の太さ
const HUD_OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.85)
const HUD_OUTLINE_SIZE: int = 5
## メニューを開いている間に、後ろの屋敷と遊んでいる間の表示を暗くする幕の色 (issue #148)。明るい壁の部屋でも
## メニューの面の外側が面より明るく浮かず、右上の残り毛本数・在庫の表示とメニューの文字が重なって読めないのを防ぐ濃さ
const SCRIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
## メニューの中で 1 件ずつ区切る札 (道具を買う画面の道具 1 つ分) の面の色。メニューの面より 1 段明るくし、押せる物
## (BUTTON_COLOR) より暗くして、札の中のボタンが札の上で見分けられるようにする
const CARD_COLOR: Color = Color(0.15, 0.135, 0.12)
## 押せる物の面の色 (ふだん・指している・押している・押せない)
const BUTTON_COLOR: Color = Color(0.2, 0.18, 0.16)
const BUTTON_HOVER_COLOR: Color = Color(0.28, 0.26, 0.23)
const BUTTON_PRESSED_COLOR: Color = Color(0.15, 0.14, 0.12)
const BUTTON_DISABLED_COLOR: Color = Color(0.14, 0.13, 0.12)


## 本文の太さの書体
static func body_font() -> FontVariation:
	return _weighted_font(WEIGHT_BODY)


## 見出し・数字・押せる物の太さの書体
static func strong_font() -> FontVariation:
	return _weighted_font(WEIGHT_STRONG)


## 同梱フォントの wght 軸を weight に固定した書体
static func _weighted_font(weight: int) -> FontVariation:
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
	for button_type: StringName in [&"Button", &"CheckButton"]:
		theme.set_font("font", button_type, strong_font())
		theme.set_color("font_color", button_type, TEXT_COLOR)
		theme.set_color("font_hover_color", button_type, TEXT_COLOR)
		theme.set_color("font_pressed_color", button_type, TEXT_COLOR)
		theme.set_color("font_focus_color", button_type, TEXT_COLOR)
		theme.set_color("font_hover_pressed_color", button_type, TEXT_COLOR)
		theme.set_color("font_disabled_color", button_type, TEXT_DISABLED_COLOR)
	var button_states: Dictionary = {
		&"normal": _button_style(BUTTON_COLOR, BORDER_COLOR, 1),
		&"hover": _button_style(BUTTON_HOVER_COLOR, BORDER_COLOR, 1),
		# 入った状態 (掃除ロボットの画面で選んでいる台) は強い色の線で囲み、ほかの行と見分けられるようにする (issue #148)
		&"pressed": _button_style(BUTTON_PRESSED_COLOR, ACCENT_COLOR, 1),
		&"hover_pressed": _button_style(BUTTON_PRESSED_COLOR, ACCENT_COLOR, 1),
		&"disabled": _button_style(BUTTON_DISABLED_COLOR, Color.TRANSPARENT, 1),
	}
	for state: StringName in button_states:
		theme.set_stylebox(state, "Button", button_states[state])
	# 入り切りの切り替え (CheckButton) は Button の面を継がせず、面の無い行にする (右端のスイッチの絵が入り切りを示す)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		# 左右の余白は付けず、同じ列のスライダーの見出しと左端をそろえる
		empty.content_margin_top = SPACE_XS
		empty.content_margin_bottom = SPACE_XS
		theme.set_stylebox(state, "CheckButton", empty)
	# キーボードで選んだ時の印は、面を塗らずに強い色の 2 px の線だけを重ねる
	var focus: StyleBoxFlat = _button_style(Color.TRANSPARENT, ACCENT_COLOR, 2)
	focus.draw_center = false
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("focus", "CheckButton", focus)
	return theme


## メニュー (道具を買う画面・掃除ロボットの画面・図鑑・設定・開発者向け調整画面) の面。
## Theme の PanelContainer の既定にはしない (道具の枠など面を別に持つ PanelContainer にまで大きな余白が付くため)
static func panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = SURFACE_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(SPACE_XL)
	return style


## メニューの中で 1 件ずつ区切る札の面 (道具を買う画面の道具 1 つ分)
static func card_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = CARD_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(CORNER_RADIUS)
	style.content_margin_left = SPACE_M
	style.content_margin_right = SPACE_M
	style.content_margin_top = SPACE_S
	style.content_margin_bottom = SPACE_S
	return style


## 遊んでいる間の画面に出す知らせ・案内の面 (文字の周りだけを囲む)
static func hud_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = HUD_SURFACE_COLOR
	style.set_corner_radius_all(CORNER_RADIUS)
	style.content_margin_left = SPACE_M
	style.content_margin_right = SPACE_M
	style.content_margin_top = SPACE_XS
	style.content_margin_bottom = SPACE_XS
	return style


## label をメニューの見出しにする (太い書体・見出しの大きさ)
static func make_heading(label: Label) -> void:
	label.add_theme_font_override("font", strong_font())
	label.add_theme_font_size_override("font_size", SIZE_HEADING)


## label をメニューの補足の文字にする (小さい段・補足の色)
static func make_muted(label: Label) -> void:
	label.add_theme_font_size_override("font_size", SIZE_SMALL)
	label.add_theme_color_override("font_color", TEXT_MUTED_COLOR)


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


## 押せる物の面。内側の余白は左右 16・上下 8
static func _button_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(CORNER_RADIUS)
	style.content_margin_left = SPACE_L
	style.content_margin_right = SPACE_L
	style.content_margin_top = SPACE_S
	style.content_margin_bottom = SPACE_S
	return style
