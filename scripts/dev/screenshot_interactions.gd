extends RefCounted
## 同じ屋敷・立ち位置で、床、上着、ソファに落ちた毛と買取業者を実際に操作した前後を撮る。

## 同じ毛を狙って、操作の前後を同じ構図で撮るための手順。
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 買取業者を真横から撮る時の、買取業者からの距離 (m。頭の上の札と体が画面に収まる距離)
const TRADER_SIDE_DISTANCE_M: float = 1.8


## 入力が届いた瞬間の毛と HUD を残すため、フレームを保存する間だけ屋敷の時間を止める。
static func capture(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	var mouse_mode: Input.MouseMode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	var ok: bool = await _capture_picking(tree, main, snapshot)
	if ok:
		ok = await _capture_trader(tree, main, snapshot)
	Input.set_mouse_mode(mouse_mode)
	return ok


## カメラが狙う毛を 1 回押し、離した直後までの絵を残す。
static func _capture_picking(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	for surface: StringName in [
		MansionLayout.SURFACE_FLOOR, MansionLayout.SURFACE_SUIT, MansionLayout.SURFACE_SOFA,
	]:
		if not main.get_pluck_popup_text().is_empty():
			await tree.create_timer(main.PLUCK_POPUP_SECONDS).timeout
		if await HandAim.aim_at_first_room_hair(tree, main, surface) < 0:
			push_error("撮影する %s の毛を狙えない" % surface)
			return false
		await tree.process_frame
		await tree.process_frame
		if not await snapshot.call(main, "tmp/screenshot-%s-before.png" % surface):
			return false
		if surface == MansionLayout.SURFACE_SOFA and not await _capture_zoomed(tree, main, snapshot):
			return false
		await tap(tree, false)
		if not await snapshot.call(main, "tmp/screenshot-%s-after.png" % surface):
			return false
		if surface == MansionLayout.SURFACE_FLOOR and not await _capture_first_stock(main, snapshot):
			return false
	return true


## 初めて毛を取った直後の画面を、遊び始めと同じく操作の一覧を開いた状態で撮る (売る案内が一覧や知らせに重ならないことを見る)
static func _capture_first_stock(main: Node3D, snapshot: Callable) -> bool:
	if not main.play_guide.sell_guide.is_visible_in_tree():
		push_error("初めて毛を取っても売る案内が出ない")
		return false
	var was_open: bool = main.play_guide.is_controls_guide_open()
	main.play_guide.set_controls_guide_open(true)
	var ok: bool = await snapshot.call(main, "tmp/screenshot-first-stock.png")
	main.play_guide.set_controls_guide_open(was_open)
	return ok


## 拡大していない画面 (screenshot-sofa-before.png) と同じ立ち位置・照準で、右クリックを押して拡大し終えた画面を撮り、
## 離して元の画角に戻す (以後の撮影を拡大していない画角で撮るため)
static func _capture_zoomed(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	var player: FirstPersonPlayer = main.player
	var look_before: bool = player.allow_uncaptured_look
	# マウスを取れない環境でも拡大の操作を受け付けさせる (取れている時は変わらない)
	player.allow_uncaptured_look = true
	Input.action_press(FirstPersonPlayer.ACTION_ZOOM)
	var zoomed: bool = await _wait_view_fov(tree, player, FirstPersonPlayer.ZOOM_FOV_DEG)
	var ok: bool = zoomed and await snapshot.call(main, "tmp/screenshot-sofa-zoomed.png")
	Input.action_release(FirstPersonPlayer.ACTION_ZOOM)
	var restored: bool = await _wait_view_fov(tree, player, FirstPersonPlayer.CAMERA_FOV_DEG)
	player.allow_uncaptured_look = look_before
	if not (zoomed and restored):
		push_error("右クリックの拡大の画角に届かない、または元の画角に戻らない")
	return ok and restored


## プレイヤーの視野角が target_deg に届くまでフレームを進める (切り替えの 0.2 秒に余裕を見て 240 フレームまで)。届いたら true
static func _wait_view_fov(tree: SceneTree, player: FirstPersonPlayer, target_deg: float) -> bool:
	for _frame: int in range(240):
		if player.get_view_fov() == target_deg:
			return true
		await tree.process_frame
	return false


## 買取業者の前で、毛の無い空間への入力と、胸を狙った会話の入力を順に撮る。
static func _capture_trader(tree: SceneTree, main: Node3D, snapshot: Callable) -> bool:
	var trader: Vector3 = main.mansion_world.get_trader_position()
	if not await capture_trader_views(tree, main, snapshot, "tmp/screenshot-trader-from"):
		return false
	main.player.set_spawn(trader + Vector3(1.2, 0.0, -1.3), 0.0)
	await tree.physics_frame
	await tree.physics_frame
	main.player.look_at_point(main.player.get_camera().global_position + Vector3.UP)
	await tap(tree, false)
	if not await snapshot.call(main, "tmp/screenshot-empty-after.png"):
		return false
	main.player.look_at_point(trader + Vector3.UP * 1.1)
	await tree.process_frame
	await tree.process_frame
	if not await snapshot.call(main, "tmp/screenshot-trader-before.png"):
		return false
	await tap(tree, true)
	var ok: bool = await snapshot.call(main, "tmp/screenshot-trader-after.png")
	if main.tool_shop_panel.visible:
		main.close_tool_shop()
	return ok


## 最初の部屋に入った位置・部屋の中央・買取業者の真横から買取業者を見て、札が読めるかを <prefix>-<場所>.png に撮る。
static func capture_trader_views(
	tree: SceneTree, main: Node3D, snapshot: Callable, prefix: String
) -> bool:
	var trader: Vector3 = main.mansion_world.get_trader_position()
	var layout: MansionLayout = main.get_game_state().current_layout
	var stands: Dictionary = {
		"entrance": layout.spawn_position,
		"center": layout.rooms[0].center,
		"side": trader + Vector3.RIGHT * TRADER_SIDE_DISTANCE_M,
	}
	# 直前に取った毛の「+N 本」が札に重なるため、消えるまで待つ
	if not main.get_pluck_popup_text().is_empty():
		await tree.create_timer(main.PLUCK_POPUP_SECONDS).timeout
	for place: String in stands:
		main.player.set_spawn(stands[place], 0.0)
		await tree.physics_frame
		await tree.physics_frame
		main.player.look_at_point(trader + Vector3.UP * 1.3)
		await tree.process_frame
		await tree.process_frame
		if not await snapshot.call(main, "%s-%s.png" % [prefix, place]):
			return false
	return true


## 実際の左クリックまたは E 入力を送り、ゲームが 1 フレームだけ押下を観測できるようにする。
static func tap(tree: SceneTree, talk: bool) -> void:
	for pressed: bool in [true, false]:
		var event: InputEvent
		if talk:
			var key := InputEventKey.new()
			key.physical_keycode = KEY_E
			key.pressed = pressed
			event = key
		else:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = pressed
			event = mouse
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await tree.process_frame
