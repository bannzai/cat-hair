extends Control
## ビルの屋上で眠る毛糸の三毛猫。画面の比率が違っても一枚の構図を保つ。

## 調整画面で街を作り直しても、読み込んだセーブが同じ間は一度だけ見せる。
var _shown_save_id: int = 0
var _main: Node3D


func _ready() -> void:
	name = "Ending"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


## 今の街で最初に全員がご機嫌になった時だけ、時計と道具を止めて絵を見せる
func present(main: Node3D) -> bool:
	var save_id: int = main.get_game_state().save_data.get_instance_id()
	if save_id == _shown_save_id:
		return false
	_shown_save_id = save_id
	_main = main
	main._set_title_mode()
	main.title_overlay.visible = false
	move_to_front()
	visible = true
	return true


## 絵を閉じると同じ街で遊び続けられる
func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo() and (
		event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
		or event is InputEventKey and event.physical_keycode in [KEY_ESCAPE, KEY_ENTER]
	):
		visible = false
		_main.enter_mansion()


func _draw() -> void:
	var ratio: float = minf(size.x / 1280.0, size.y / 720.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color("101728"))
	draw_set_transform(size * 0.5 - Vector2(640, 360) * ratio, 0, Vector2.ONE * ratio)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for y: int in range(600):
		var sky: Color = Color("111b39").lerp(Color("f09270"), pow(y / 600.0, 1.65))
		draw_rect(Rect2(0, y, 1280, 1.5), sky)
	for i: int in range(170):
		draw_circle(Vector2(rng.randf() * 1280, rng.randf() * 280), rng.randf() + 0.3, Color.WHEAT)
	for r: int in range(154, 75, -2):
		draw_circle(Vector2(1030, 162), r, Color(1, 0.8, 0.6, 0.012))
	draw_circle(Vector2(1030, 162), 76, Color("ffedc4"), true, -1, true)
	for layer: int in range(3):
		var x: int = 0
		while x < 1280:
			var w: int = rng.randi_range(34, 89)
			var y: int = rng.randi_range(240, 430) + layer * 76
			var ink: Color = Color("704e66").lerp(Color("171e36"), layer * 0.48)
			draw_rect(Rect2(x, y, w, 720 - y), ink)
			draw_rect(Rect2(x + 8, y - 14, w * 0.4, 14), ink)
			for row: int in range(y + 9, 609, 17):
				for col: int in range(x + 7, x + w - 6, 13):
					if rng.randf() < 0.4:
						draw_rect(Rect2(col, row, 5, 8), Color("ffcb8d"))
			x += w + 2
	draw_rect(Rect2(0, 588, 1280, 132), Color("151a2d"))
	draw_rect(Rect2(0, 588, 1280, 6), Color("b16750"))
	var cream := Color("f4ddbb")
	var ginger := Color("d87936")
	var dark := Color("40364a")
	_yarn(Vector2(747, 390), Vector2(311, 202), cream)
	_yarn(Vector2(738, 271), Vector2(140, 86), ginger)
	_yarn(Vector2(938, 360), Vector2(115, 117), dark)
	for side: int in [-1, 1]:
		var tip := Vector2(437 + side * 150, 222)
		var base := Vector2(437 + side * 100, 390)
		for i: int in range(65):
			var t: float = i / 64.0
			draw_circle(tip.lerp(base, t), 9 + t * 73, dark if side < 0 else ginger)
			draw_circle(tip.lerp(base, t) + Vector2(0, 26), 4 + t * 45, Color("ca8277"))
	_yarn(Vector2(437, 437), Vector2(198, 148), cream)
	_yarn(Vector2(356, 373), Vector2(78, 69), dark)
	_yarn(Vector2(526, 361), Vector2(69, 58), ginger)
	for side: int in [-1, 1]:
		var eye := Vector2(437 + side * 85, 437)
		draw_arc(eye, 36, 0.58, PI - 0.58, 27, dark, 10, true)
		draw_arc(Vector2(437 + side * 16, 491), 16, 0, PI, 20, dark, 5, true)
		for i: int in range(3):
			draw_line(eye + Vector2(20 * side, 55 + i * 9),
				eye + Vector2(153 * side, 30 + i * 33), Color("ffeccd"), 3, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(417, 477), Vector2(457, 477), Vector2(437, 496)
	]), Color("ac5d56"))
	_yarn(Vector2(375, 565), Vector2(81, 35), cream)
	_yarn(Vector2(508, 565), Vector2(72, 35), cream)
	_yarn(Vector2(816, 538), Vector2(251, 64), ginger)
	_yarn(Vector2(642, 541), Vector2(86, 60), dark)
	# 屋上の糸玉から編み目まで、一本の糸でつなぐ。
	draw_polyline(PackedVector2Array([
		Vector2(620, 578), Vector2(590, 611), Vector2(535, 630), Vector2(285, 640),
		Vector2(235, 628), Vector2(199, 602)
	]), cream, 5, true)
	_yarn(Vector2(193, 590), Vector2(51, 51), cream)
	_buyer()


## 編み目の陰と光を楕円の端へ向けて圧縮する
func _yarn(center: Vector2, radii: Vector2, wool: Color) -> void:
	var rows: int = ceili(radii.y / 5.0)
	for row: int in range(rows, -rows - 1, -1):
		var t: float = float(row) / rows
		var width: float = radii.x * sqrt(maxf(0, 1 - t * t))
		var start: Vector2 = center + Vector2(-width, t * radii.y)
		var tone: Color = wool.darkened(0.14 + t * 0.14)
		draw_line(start, start + Vector2(2 * width, 0), tone.darkened(0.22), 8, true)
		var count: int = maxi(1, roundi(width / 5))
		var step: float = 2 * width / count
		for stitch: int in range(count):
			var a := start + Vector2(step * stitch, -2)
			var b := a + Vector2(step * 0.5, 4)
			draw_line(a, b, tone.lightened(0.13), 3, true)
			draw_line(b, a + Vector2(step, 0), tone, 3, true)


## 編み棒を手に絵を見上げる買取業者の後ろ姿
func _buyer() -> void:
	var shadow := Color("201b2c")
	for dx: int in [-1, 1]:
		draw_line(Vector2(135, 562), Vector2(161 + dx * 23, 463), Color("db9947"), 4, true)
		draw_line(Vector2(113, 580), Vector2(113 + dx * 10, 633), shadow, 11)
	draw_colored_polygon(PackedVector2Array([
		Vector2(98, 514), Vector2(127, 514), Vector2(149, 605), Vector2(77, 605)
	]), Color("48324a"))
	draw_circle(Vector2(113, 504), 18, shadow)
	draw_rect(Rect2(91, 460, 44, 36), shadow)
	draw_rect(Rect2(91, 484, 44, 7), Color("d89342"))
	draw_line(Vector2(70, 496), Vector2(156, 496), shadow, 9)
