extends RefCounted
## 右クリックを押している間だけ視点を拡大する操作の入力統合テスト (scripts/dev/integration_hand.gd から呼ぶ)。

## 一人称プレイヤー (視野角と拡大の入力アクションの単一の正)
const FirstPersonPlayerScript := preload("res://scripts/player/first_person_player.gd")
## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 手で毛を取る操作の入力統合テスト (E キーの押下を送る手順を使う)
const IntegrationHand := preload("res://scripts/dev/integration_hand.gd")
## 視野角が目標に届くまで待つフレーム数の上限。60 fps で切り替えに 12 フレームかかる所要時間
## (FirstPersonPlayer.ZOOM_TRANSITION_SEC) に、フレームの遅れの余裕を見込んだ数
const MAX_TRANSITION_FRAMES: int = 240
## 拡大の操作を押しても画角が変わらないことを確かめる間に進めるフレーム数 (切り替えが終わるフレーム数より多い)
const BLOCKED_HOLD_FRAMES: int = 20
## 視点の回る角度を比べる時のマウスの横の移動量 (px)
const LOOK_MOTION_PX: float = 40.0

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null


## 拡大の操作の検証をすべて実行する (main はプレイ中のメインシーン)
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_zoom.gd").new()
	suite._checker = checker
	var player: FirstPersonPlayer = main.player
	var look_before: bool = player.allow_uncaptured_look
	player.allow_uncaptured_look = true
	main.hand.allow_uncaptured_pluck = true
	await checker.process_frame
	await suite._verify_zoom_and_pluck(main, game_state)
	await suite._verify_look_slower_while_zoomed(main)
	await suite._verify_panels_block_zoom(main)
	Input.action_release(FirstPersonPlayerScript.ACTION_ZOOM)
	await suite._wait_view_fov(player, FirstPersonPlayerScript.CAMERA_FOV_DEG)
	main.hand.allow_uncaptured_pluck = false
	player.allow_uncaptured_look = look_before
	await checker.process_frame


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 右クリックの押下・解放のイベントを流し、同じフレームで押下状態を更新する
static func _send_right_click(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## 今の視野角 (プレイヤーの値とカメラの値) が target_deg に届くまでフレームを進める。届いたら true
func _wait_view_fov(player: FirstPersonPlayer, target_deg: float) -> bool:
	for _frame: int in range(MAX_TRANSITION_FRAMES):
		if player.get_view_fov() == target_deg and is_equal_approx(player.get_camera().fov, target_deg):
			return true
		await _checker.process_frame
	return false


## カメラの画角が from_deg から変わるまでフレームを進め、変わった時の画角を返す。process_frame はノードの
## _process より先に届くため、押した次のフレームではまだ変わっていないことがある
func _wait_fov_leaves(camera: Camera3D, from_deg: float) -> float:
	for _frame: int in range(MAX_TRANSITION_FRAMES):
		if not is_equal_approx(camera.fov, from_deg):
			break
		await _checker.process_frame
	return camera.fov


## 右クリックを押している間に画角が狭まり (押した直後は中間の値)、拡大したまま照準の毛を 1 本取れて、
## 離すと元の画角に戻るか
func _verify_zoom_and_pluck(main: Node3D, game_state: Node) -> void:
	var player: FirstPersonPlayer = main.player
	var camera: Camera3D = player.get_camera()
	var base_fov: float = FirstPersonPlayerScript.CAMERA_FOV_DEG
	var zoom_fov: float = FirstPersonPlayerScript.ZOOM_FOV_DEG
	var hair: int = await HandAim.aim_at_floor_hair(_checker, main)
	_check(hair >= 0, "拡大の検証で床の毛に照準が合う")
	_check(
		is_equal_approx(camera.fov, base_fov),
		"右クリックを押す前の画角は %.0f 度 (実際: %.2f)" % [base_fov, camera.fov],
	)
	_send_right_click(true)
	var first_fov: float = await _wait_fov_leaves(camera, base_fov)
	_check(
		first_fov < base_fov and first_fov > zoom_fov,
		"右クリックを押して画角が変わり始めた時の値は、押す前と拡大後の間の値 (実際: %.2f)" % first_fov,
	)
	_check(
		await _wait_view_fov(player, zoom_fov),
		"右クリックを押している間に画角が %.0f 度まで狭まる (実際: %.2f)" % [zoom_fov, camera.fov],
	)
	if hair >= 0:
		var total: int = game_state.get_total_remaining_hairs()
		IntegrationHand._send_key(true)
		IntegrationHand._send_key(false)
		await _checker.process_frame
		_check(
			not main.mansion_world.get_hair_field().has_hair(hair)
			and game_state.get_total_remaining_hairs() == total - 1,
			"拡大している間に E を押すと照準の毛が 1 本取れて残り毛本数が 1 減る",
		)
	_check(is_equal_approx(camera.fov, zoom_fov), "毛を取った後も右クリックを押している間は拡大したまま")
	_send_right_click(false)
	var released_fov: float = await _wait_fov_leaves(camera, zoom_fov)
	_check(
		released_fov > zoom_fov and released_fov < base_fov,
		"右クリックを離して画角が変わり始めた時の値は、拡大後と元の間の値 (実際: %.2f)" % released_fov,
	)
	_check(
		await _wait_view_fov(player, base_fov),
		"右クリックを離すと画角が %.0f 度に戻る (実際: %.2f)" % [base_fov, camera.fov],
	)


## 同じマウスの動きで、拡大している間の視点の回る角度が拡大していない時より小さいか
func _verify_look_slower_while_zoomed(main: Node3D) -> void:
	var player: FirstPersonPlayer = main.player
	var normal_turn: float = await _turn_by_motion(player)
	_send_right_click(true)
	await _wait_view_fov(player, FirstPersonPlayerScript.ZOOM_FOV_DEG)
	var zoomed_turn: float = await _turn_by_motion(player)
	_send_right_click(false)
	await _wait_view_fov(player, FirstPersonPlayerScript.CAMERA_FOV_DEG)
	_check(
		normal_turn > 0.0 and zoomed_turn > 0.0 and zoomed_turn < normal_turn,
		"同じマウスの動きで、拡大している間の視点の回る角度が小さい (拡大なし %.4f rad / 拡大中 %.4f rad)"
		% [normal_turn, zoomed_turn],
	)


## マウスを横に LOOK_MOTION_PX だけ動かすイベントを流し、視点が左右に回った角度 (rad の絶対値) を返す
func _turn_by_motion(player: FirstPersonPlayer) -> float:
	var yaw_before: float = player.rotation.y
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(LOOK_MOTION_PX, 0.0)
	Input.parse_input_event(motion)
	await _checker.process_frame
	return absf(angle_difference(yaw_before, player.rotation.y))


## 図鑑・道具を買う画面・開発者向けの画面を開いている間は、右クリックを押しても画角が変わらないか
func _verify_panels_block_zoom(main: Node3D) -> void:
	var player: FirstPersonPlayer = main.player
	var base_fov: float = FirstPersonPlayerScript.CAMERA_FOV_DEG
	var panels: Dictionary = {
		"図鑑": [Callable(main, "open_hair_book"), Callable(main, "close_hair_book")],
		"道具を買う画面": [Callable(main, "open_tool_shop"), Callable(main, "close_tool_shop")],
		"開発者向けの画面": [Callable(main, "open_dev_panel"), Callable(main, "close_dev_panel")],
	}
	for panel_name: String in panels:
		var actions: Array = panels[panel_name]
		(actions[0] as Callable).call()
		await _checker.process_frame
		_send_right_click(true)
		var unchanged: bool = true
		for _frame: int in range(BLOCKED_HOLD_FRAMES):
			await _checker.process_frame
			unchanged = unchanged and is_equal_approx(player.get_camera().fov, base_fov)
		_send_right_click(false)
		(actions[1] as Callable).call()
		await _checker.process_frame
		_check(unchanged, "%sを開いている間は右クリックを押しても画角が変わらない" % panel_name)
