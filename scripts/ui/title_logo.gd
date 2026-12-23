class_name TitleLogo
extends Label
## 題名の画面の題字と猫の絵。題名の文字列 (text) を 1 字ずつ上下にずらして傾け、生成りの字に焦げ茶の太い縁と厚みを付けて描き、
## その上に三毛猫が寝そべる。猫はこのプロジェクトで描いた絵の SVG (外から持ってきた素材ではない) で、道具の絵 (ToolIcons) と
## 同じく実行時に画像にする。

## 題字の太さ (wght)。同梱の書体の最大
const LETTER_WEIGHT: int = 900
## 題字の大きさ (px)。1280x720 の画面で、題名を最初に読ませる大きさ
const LETTER_SIZE_PX: int = 112
## 題字の縁の太さ (px) と、下に見せる厚み (px)
const LETTER_OUTLINE_PX: int = 26
const LETTER_DEPTH_PX: float = 8.0
## 1 字ごとの上下のずれ (px) と傾き (度)。字の並びの順に繰り返し、手で並べた木の文字のように見せる
const LETTER_OFFSETS_PX: Array[float] = [0.0, -7.0, 0.0, 5.0, -4.0, 0.0, 4.0, -5.0, 2.0, -3.0]
const LETTER_TILTS_DEG: Array[float] = [-5.0, 4.0, 0.0, -3.0, 4.0, 0.0, -4.0, 3.0, -3.0, 7.0]
## 題字と猫を入れる大きさ (px)
const LOGO_SIZE_PX: Vector2 = Vector2(760.0, 300.0)
## 題字の下の線の高さ (px)
const BASELINE_PX: float = 270.0
## 猫の絵の大きさ (px。SVG の描く範囲と同じ縦横の比) と、題字の中央から見た左端・上端。前足が題字の上の縁に掛かる位置
const CAT_SIZE_PX: Vector2 = Vector2(290.0, 190.3)
const CAT_LEFT_PX: float = -150.0
const CAT_TOP_PX: float = 8.0
## 画像にする倍率。拡大した画面でも線がにじまないよう、出す大きさのおよそ 2 倍の画素にする
const CAT_RASTER_SCALE: float = 2.0
## 三毛猫の絵 (320 x 210)
const CAT_SVG: String = (
	'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 210" stroke="#5c3018" '
	+ 'stroke-width="6" stroke-linecap="round" stroke-linejoin="round" fill="none">'
	+ '<path d="M246 150C300 158 312 112 290 92C276 80 262 92 270 104C280 118 268 130 240 122" '
	+ 'fill="#e0913f"/>'
	+ '<path d="M62 172C48 104 104 78 168 82C236 84 272 116 262 172Z" fill="#fbf0dc"/>'
	+ '<path d="M186 84C236 88 268 116 263 168C232 170 206 134 186 84Z" fill="#e0913f" '
	+ 'stroke="none"/>'
	+ '<path d="M164 84C182 84 200 86 214 91C212 116 188 124 172 112C160 104 158 92 164 84Z" '
	+ 'fill="#4c3a38" stroke="none"/>'
	+ '<path d="M62 172C48 104 104 78 168 82C236 84 272 116 262 172Z"/>'
	+ '<path d="M44 66L42 16C42 9 49 7 54 11L88 38Z" fill="#e0913f"/>'
	+ '<path d="M166 66L170 16C170 9 163 7 158 11L124 38Z" fill="#4c3a38"/>'
	+ '<path d="M53 46L53 27L70 40Z" fill="#f0a79a" stroke="none"/><path d="M158 46L159 27L142 '
	+ '40Z" fill="#f0a79a" stroke="none"/>'
	+ '<path d="M106 30C152 30 182 58 182 98C182 138 150 160 106 160C62 160 30 138 30 98C30 58 '
	+ '60 30 106 30Z" fill="#fbf0dc"/>'
	+ '<path d="M90 31C56 36 31 62 30 96C52 100 84 82 90 31Z" fill="#e0913f" stroke="none"/>'
	+ '<path d="M122 31C156 36 181 62 182 96C160 100 128 82 122 31Z" fill="#4c3a38" '
	+ 'stroke="none"/>'
	+ '<path d="M106 30C152 30 182 58 182 98C182 138 150 160 106 160C62 160 30 138 30 98C30 58 '
	+ '60 30 106 30Z"/>'
	+ '<g stroke="none"><ellipse cx="72" cy="102" rx="11" ry="14" fill="#3a2320"/><ellipse '
	+ 'cx="140" cy="102" rx="11" ry="14" fill="#3a2320"/>'
	+ '<circle cx="76" cy="96" r="4.5" fill="#fff"/><circle cx="144" cy="96" r="4.5" '
	+ 'fill="#fff"/>'
	+ '<ellipse cx="52" cy="124" rx="11" ry="7" fill="#f4b5a4"/><ellipse cx="160" cy="124" '
	+ 'rx="11" ry="7" fill="#f4b5a4"/>'
	+ '<path d="M98 114H114C117 114 118 117 116 119L109 125C107 127 105 127 103 125L96 119C94 '
	+ '117 95 114 98 114Z" fill="#d9705f"/></g>'
	+ '<path d="M106 127C106 137 92 139 88 131M106 127C106 137 120 139 124 131" '
	+ 'stroke-width="4.5"/>'
	+ '<path d="M18 108L36 112M16 126L36 124M194 108L176 112M196 126L176 124" '
	+ 'stroke-width="3.5"/>'
	+ '<path d="M62 158C62 146 92 146 92 158V182C92 200 62 200 62 182Z" fill="#fbf0dc"/><path '
	+ 'd="M120 158C120 146 150 146 150 158V182C150 200 120 200 120 182Z" fill="#e0913f"/>'
	+ '<path d="M73 184V191M82 184V191M131 184V191M140 184V191" stroke-width="3.5"/>'
	+ '</svg>'
)

## 題字の書体
var _letter_font: FontVariation = null
## 画像にした猫の絵
var _cat: Texture2D = null


## 題字の書体と猫の絵を用意する。Label が自分で描く文字は隠し、_draw の題字だけを見せる
func _ready() -> void:
	custom_minimum_size = LOGO_SIZE_PX
	visible_characters = 0
	_letter_font = UiTheme.weighted_font(LETTER_WEIGHT)
	_cat = UiTheme.svg_texture(CAT_SVG, CAT_RASTER_SCALE)


## 厚み・縁・字の順に全部の字を重ね (隣の字の縁が字の面に掛からないように)、最後に猫を描く
func _draw() -> void:
	var text_width: float = _letter_font.get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER_SIZE_PX
	).x
	var left: float = (size.x - text_width) * 0.5
	for layer: int in range(3):
		var pen_x: float = left
		for index: int in range(text.length()):
			var letter: String = text[index]
			var advance: float = _letter_font.get_string_size(
				letter, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER_SIZE_PX
			).x
			var lift: float = LETTER_OFFSETS_PX[index % LETTER_OFFSETS_PX.size()]
			if layer == 0:
				lift += LETTER_DEPTH_PX
			draw_set_transform(
				Vector2(pen_x + advance * 0.5, BASELINE_PX + lift),
				deg_to_rad(LETTER_TILTS_DEG[index % LETTER_TILTS_DEG.size()]),
			)
			var origin: Vector2 = Vector2(-advance * 0.5, 0.0)
			if layer == 2:
				draw_char(_letter_font, origin, letter, LETTER_SIZE_PX, UiTheme.FLOATING_TEXT_COLOR)
			else:
				draw_char_outline(
					_letter_font, origin, letter, LETTER_SIZE_PX, LETTER_OUTLINE_PX,
					UiTheme.DEPTH_COLOR if layer == 0 else UiTheme.FLOATING_OUTLINE_COLOR,
				)
			pen_x += advance
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(
		_cat, Rect2(Vector2(size.x * 0.5 + CAT_LEFT_PX, CAT_TOP_PX), CAT_SIZE_PX), false
	)
