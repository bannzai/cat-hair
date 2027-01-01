class_name WorkPopup
extends Label3D
## 自動で働く物 (掃除ロボット・毛の加工機) の上に、働いた結果の数を浮かせて出す字。数は出す側がゲームの状態から渡す。
## 時間は自分で進めず、持ち主が advance を呼ぶ (撮影と検証で、出た直後の姿を止めて見るため)

## 猫の名札・掃除ロボットの番号の札と同じ書体 (出典は assets/CREDITS.md)
const FONT: Font = preload("res://assets/fonts/NotoSansJP[wght].ttf")
## 出てから消えるまでに浮き上がる高さ (m)。掃除ロボットの番号の札の字の高さほど
const RISE_M: float = 0.12
## 消え始める時の、出ている秒数に対する割合。半分を過ぎるまでは濃いまま見せて、数を読めるようにする
const FADE_START_RATIO: float = 0.6

## 出てから消えるまでの秒数
var _seconds: float = 1.0
## 出てからの秒数
var _elapsed: float = 0.0
## 出た時の位置 (親から見た位置)
var _base: Vector3 = Vector3.ZERO


## 親から見た base の位置に、1 回につき seconds 秒出す字を作る
static func create(base: Vector3, seconds: float) -> WorkPopup:
	var popup: WorkPopup = WorkPopup.new()
	popup.name = "WorkPopup"
	popup._base = base
	popup._seconds = seconds
	popup.font = FONT
	# 字の大きさは猫の名札と同じ。縁取りは、名札と同じ 10 では床の毛の上で字が読めなかった (CI の撮影で確かめた) ため太くする
	popup.font_size = 40
	popup.outline_size = 20
	popup.pixel_size = 0.0022
	popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# 行が増えても下の物に重ならないよう、下端をそろえて上へ伸ばす
	popup.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	popup.modulate = UiTheme.FLOATING_TEXT_COLOR
	popup.outline_modulate = UiTheme.FLOATING_OUTLINE_COLOR
	popup.visible = false
	return popup


## message を出し直す。前の字が残っていれば置き換えるため、1 つの物の上に字が重ならない
func pop(message: String) -> void:
	text = message
	_elapsed = 0.0
	visible = true
	_apply()


## 時間を delta 秒進め、浮き上がらせて消す
func advance(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	if _elapsed >= _seconds:
		visible = false
		return
	_apply()


## 出てからの秒数に合わせて、高さと濃さを決める
func _apply() -> void:
	var ratio: float = _elapsed / _seconds
	position = _base + Vector3.UP * RISE_M * ease(ratio, 0.4)
	var alpha: float = 1.0 - smoothstep(FADE_START_RATIO, 1.0, ratio)
	modulate.a = alpha
	outline_modulate.a = alpha
