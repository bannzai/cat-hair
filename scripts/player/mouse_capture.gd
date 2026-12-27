class_name MouseCapture
extends RefCounted
## マウスがゲームに取られているか (視点を動かせる) の読み書き。
## headless の DisplayServer はマウスを持たず Input のマウスモードを変えられないため、headless では値だけを持つ
## (入力統合テストが、取る・放す・取り直すを実際の画面と同じ経路で確かめられるようにする)

## headless の時のマウスモード
static var _headless_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
## 画面を開いた時にマウスを放したか (閉じて遊びに戻る時に取り直す)
static var _recapture: bool = false


## 今のマウスモードを返す
static func get_mode() -> Input.MouseMode:
	return _headless_mode if _is_headless() else Input.get_mouse_mode()


## マウスモードを変える
static func set_mode(mode: Input.MouseMode) -> void:
	if _is_headless():
		_headless_mode = mode
	else:
		Input.set_mouse_mode(mode)


## 画面を開いている間はマウスを放し、閉じて遊びに戻った時に、開く前にマウスが取られていたなら取り直す
static func follow_screen(screen_open: bool, playing: bool) -> void:
	if screen_open:
		if get_mode() == Input.MOUSE_MODE_CAPTURED:
			_recapture = true
			set_mode(Input.MOUSE_MODE_VISIBLE)
	elif _recapture and playing:
		_recapture = false
		set_mode(Input.MOUSE_MODE_CAPTURED)


## マウスを持たない DisplayServer で動いているか
static func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"
