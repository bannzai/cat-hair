class_name Crosshair
extends Control
## 画面中央の照準の十字の線。親の大きさいっぱいに広がり、見せるかは持ち主 (main) が visible で切り替える。

## 照準の線の長さと太さ (px)。線の交点が画面のちょうど中央 (狙いの光線の向き) に来る
const LINE_SIZE: Vector2 = Vector2(16.0, 2.0)
## 照準の線の色
const LINE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.85)


## インスタンス生成時に横と縦の線を中央に置く (最初は隠しておく)
func _init() -> void:
	name = "Crosshair"
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line_size: Vector2 in [LINE_SIZE, Vector2(LINE_SIZE.y, LINE_SIZE.x)]:
		var line: ColorRect = ColorRect.new()
		line.color = LINE_COLOR
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.anchor_left = 0.5
		line.anchor_right = 0.5
		line.anchor_top = 0.5
		line.anchor_bottom = 0.5
		line.offset_left = -line_size.x * 0.5
		line.offset_right = line_size.x * 0.5
		line.offset_top = -line_size.y * 0.5
		line.offset_bottom = line_size.y * 0.5
		add_child(line)
