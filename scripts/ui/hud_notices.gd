class_name HudNotices
extends Control
## 遊んでいる間の画面に、面付きで短く出す知らせ 3 つ。
## - 道具の知らせ (持っていない道具を選んだ・道具を使った結果): 画面の下の中央。照準 (画面の中央) の周りと、
##   左下の案内の列・右下の道具の行に重ならない高さに置く
## - 部屋に入った時の住人の様子 (機嫌と掃除代): 画面の左上に、入ってから ROOM_STATUS_SECONDS 秒だけ出す。
##   住人の表示を常に出す枠は owner が要らないとした (issue #95) ため、部屋が変わった時だけ知らせる
## - 住人の依頼の出来事 (探し物が出てきた・返した・猫が逃げた等): 画面の上の中央に REQUEST_NOTICE_SECONDS 秒出す。
##   毛を取った「+N 本」の表示と別の所に出し、同じ操作で出る「+N 本」に上書きされないようにする
## 文言は main が渡す。道具の知らせは文言が空の間は面ごと隠す。

## 毛を売る・掃除代の計算 (ご機嫌の線と掃除代を払う間隔)
const EconomyRulesScript := preload("res://scripts/economy/economy_rules.gd")
## 部屋に入った時の住人の様子を出しておく秒数。歩きながら 1 行を読み切れる長さ
const ROOM_STATUS_SECONDS: float = 4.0
## 住人の依頼の知らせを出しておく秒数。住人の様子と同じく 1 行を読み切れる長さ
const REQUEST_NOTICE_SECONDS: float = 4.0
## 住人の依頼の知らせの面の上端の、画面の上端からの高さ (px)。左上の住人の様子・右上の残り本数の行の 1 段下にし、1280 px の
## 画面で左右の枠と重ならず、照準 (画面の中央) の周りの毛も隠さない高さ
const REQUEST_NOTICE_TOP_PX: float = (
	LookPrototypeHud.SCREEN_MARGIN_PX + LookPrototypeHud.LABEL_LINE_HEIGHT_PX
	+ LookPrototypeHud.ROW_GAP_PX
)
## 道具の知らせの面の下端の、画面の下端からの高さ (px)。右下の手に持っている道具の行 (LookPrototypeHud) の 1 段上にし、
## 左下の今やることの案内 (一番下の段) と、照準 (画面の中央) の周りのどちらにも重ならない高さ
const MESSAGE_BOTTOM_PX: float = (
	LookPrototypeHud.SCREEN_MARGIN_PX + LookPrototypeHud.DETAIL_ROW_HEIGHT_PX
	+ LookPrototypeHud.ROW_GAP_PX
)

## 道具の知らせ (持っていない道具・道具を使った結果)
var message_label: Label = null
## 部屋に入った時の住人の様子
var room_status_label: Label = null
## 住人の依頼の出来事の知らせ
var request_label: Label = null
## 住人の様子を消すまでの残り秒数
var _room_status_remaining: float = 0.0
## 住人の依頼の知らせを消すまでの残り秒数
var _request_remaining: float = 0.0


## インスタンス生成時に 3 つの知らせを組み立てる (親の大きさいっぱいに広がる)
func _init() -> void:
	name = "HudNotices"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	message_label = _make_notice("ToolMessage")
	# 下の中央を起点に、文字の幅だけ左右へ、1 行の高さだけ上へ伸ばす
	message_label.anchor_left = 0.5
	message_label.anchor_right = 0.5
	message_label.anchor_top = 1.0
	message_label.anchor_bottom = 1.0
	message_label.offset_top = -MESSAGE_BOTTOM_PX
	message_label.offset_bottom = -MESSAGE_BOTTOM_PX
	message_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(message_label)

	room_status_label = _make_notice("RoomStatus")
	# 左上に、右上の残り本数の枠と同じ余白で置き、幅は文字に合わせて右へ伸ばす (上の中央に置くと、1280 px の画面で
	# 右上の枠に重なった。2026-12-07 の CI の撮影)
	room_status_label.grow_horizontal = Control.GROW_DIRECTION_END
	room_status_label.offset_left = LookPrototypeHud.SCREEN_MARGIN_PX
	room_status_label.offset_right = LookPrototypeHud.SCREEN_MARGIN_PX
	room_status_label.offset_top = LookPrototypeHud.SCREEN_MARGIN_PX
	room_status_label.offset_bottom = LookPrototypeHud.SCREEN_MARGIN_PX
	room_status_label.visible = false
	add_child(room_status_label)

	request_label = _make_notice("RequestNotice")
	request_label.anchor_left = 0.5
	request_label.anchor_right = 0.5
	request_label.offset_top = REQUEST_NOTICE_TOP_PX
	request_label.offset_bottom = REQUEST_NOTICE_TOP_PX
	request_label.visible = false
	add_child(request_label)


## 道具の知らせの文言が空の間は面ごと隠し、住人の様子と依頼の知らせを、出してから決まった秒数で消す
func _process(delta: float) -> void:
	message_label.visible = not message_label.text.is_empty()
	if _request_remaining > 0.0:
		_request_remaining -= delta
		if _request_remaining <= 0.0:
			request_label.visible = false
	if _room_status_remaining <= 0.0:
		return
	_room_status_remaining -= delta
	if _room_status_remaining <= 0.0:
		room_status_label.visible = false


## 住人の依頼の知らせ text を REQUEST_NOTICE_SECONDS 秒出す (前の知らせが残っていれば置き換える)
func show_request_notice(text: String) -> void:
	request_label.text = text
	request_label.visible = true
	_request_remaining = REQUEST_NOTICE_SECONDS


## 住人の依頼の知らせを消す (描き方を比べる屋敷へ移る時と、屋敷を組み直した時)
func hide_request_notice() -> void:
	request_label.visible = false
	_request_remaining = 0.0


## 住人の様子 (room_name の住人の機嫌 mood と、次に払う掃除代 cleaning_fee と、それに上乗せするお礼 pending_reward) を
## ROOM_STATUS_SECONDS 秒出す
func show_room_status(
	room_name: String, mood: float, cleaning_fee: int, pending_reward: int
) -> void:
	room_status_label.text = room_status_text(room_name, mood, cleaning_fee, pending_reward)
	room_status_label.visible = true
	_room_status_remaining = ROOM_STATUS_SECONDS


## 住人の様子を消す (タイトルへ戻る・画面を開いた時)
func hide_room_status() -> void:
	room_status_label.visible = false
	_room_status_remaining = 0.0


## 住人の様子の文言。機嫌はご機嫌の線と並べた百分率、掃除代は払う間隔と並べる。依頼のお礼がある時は次の上乗せを添える
static func room_status_text(
	room_name: String, mood: float, cleaning_fee: int, pending_reward: int
) -> String:
	var text: String = "%s の住人   機嫌 %d%% (%d%% でご機嫌)   掃除代 %d 円 / %d 秒ごと" % [
		room_name,
		roundi(100.0 * mood),
		roundi(100.0 * EconomyRulesScript.HAPPY_MOOD),
		cleaning_fee,
		int(EconomyRulesScript.PAYMENT_INTERVAL_SECONDS),
	]
	return text if pending_reward <= 0 else "%s   次はお礼 +%d 円" % [text, pending_reward]


## 面付きの 1 行の知らせ (中央寄せ。幅は文字に合わせて左右へ伸びる)
static func _make_notice(node_name: String) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UiTheme.strong_font())
	# 本文の大きさにする。20 px では、1280 px の画面で操作の一覧を開いた時に道具の知らせが一覧の枠に重なった
	# (2026-12-07 の CI の撮影)
	label.add_theme_font_size_override("font_size", UiTheme.SIZE_BODY)
	label.add_theme_color_override("font_color", UiTheme.TEXT_COLOR)
	label.add_theme_stylebox_override("normal", UiTheme.hud_style())
	return label
