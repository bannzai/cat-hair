class_name FirstPersonPlayer
extends CharacterBody3D
## 屋敷の中を歩く一人称プレイヤー。WASD / 矢印キーで移動し、マウスで視点を回す。

## 6m 部屋を約 1.4 秒で横切る一人称の標準歩行速度 (m/s)
const DEFAULT_MOVE_SPEED: float = 4.2
## 画面幅の半分 (640px) のマウス移動で約 90 度回転する標準感度 (rad/px)
const DEFAULT_MOUSE_SENSITIVITY: float = 0.0025
## 段差落下時に素早く接地させる重力加速度 (m/s^2)
const DEFAULT_GRAVITY: float = 18.0
## 初期ピッチ角 (rad。約 -10 度下向きで床・カーペット・家具が視界中央に収まる角度)
const INITIAL_PITCH_RADIANS: float = -0.18
## 上下視点のクランプ上限 (rad。真下の床まで見渡せ、そこで視点の反転を止める)
const MAX_PITCH_RADIANS: float = PI * 0.5
## 16:9 画面で室内空間を窮屈にせず端の歪みを抑えるカメラ視野角 (度)
const CAMERA_FOV_DEG: float = 72.0
## 拡大の操作を押している間の視野角 (度)。72 度から tan の比で約 2.7 倍に拡大し、0.9 m 先のソファの座面の毛 1 本が
## 見分けられる大きさ (screenshot-sofa-before.png と screenshot-sofa-zoomed.png の比較で決めた)
const ZOOM_FOV_DEG: float = 30.0
## 視野角を拡大と元の広さの間で切り替える所要時間 (秒)。一瞬で切り替えず、狙いを止めずに済む短さ
const ZOOM_TRANSITION_SEC: float = 0.2
## 視野角を 1 フレームで動かす時に使う delta の上限 (秒)。長いフレームが 1 回挟まっても拡大が一瞬で終わらないよう、
## 30 fps の 1 フレームに抑える
const ZOOM_MAX_STEP_SEC: float = 1.0 / 30.0
## 押している間だけ視点を拡大する入力アクション (project.godot。右クリック)
const ACTION_ZOOM: StringName = &"zoom_view"
## 壁際で近接クリッピングしにくいカメラ近平面 (m)
const CAMERA_NEAR_M: float = 0.05
## 最大 4x4 部屋 (64m 四方・対角約 90m) を見渡せるカメラ遠平面 (m)
const CAMERA_FAR_M: float = 120.0
## ドア幅 1.8m を余裕をもって通れるプレイヤー衝突カプセル半径 (m)
const CAPSULE_RADIUS_M: float = 0.35
## 成人の平均身長に相当する衝突カプセル全高 (m)
const CAPSULE_HEIGHT_M: float = 1.7
## 身長 1.7m に対応する一人称カメラの目線高さ (m)
const EYE_HEIGHT_M: float = 1.55
## 移動入力ベクトルの微小な浮動小数点誤差をゼロ扱いするための二乗長しきい値
const MIN_MOVE_INPUT_LENGTH_SQ: float = 0.0001

## 歩行速度 (m/s)
@export var move_speed: float = DEFAULT_MOVE_SPEED
## マウス感度 (rad/px)
@export var mouse_sensitivity: float = DEFAULT_MOUSE_SENSITIVITY
## 重力加速度 (m/s^2)
@export var gravity: float = DEFAULT_GRAVITY
## 入力を受け付けるか (タイトル画面や開発者画面が開いている間は false)
var controls_enabled: bool = false
## テスト等でマウス未捕捉のまま視点イベントを受け取るためのフラグ
var allow_uncaptured_look: bool = false

## 現在のカメラ上下ピッチ角 (ラジアン)
var _pitch: float = INITIAL_PITCH_RADIANS
## 拡大の操作で動かしている今の視野角 (度)。元の広さで止まっている間はカメラの視野角に書かない
## (検証が近くの毛を撮るためにカメラの視野角を直接変えるため)
var _view_fov: float = CAMERA_FOV_DEG
## カメラのピッチ回転を担う頭部ノード
var _head: Node3D = null
## 一人称視点のカメラノード
var _camera: Camera3D = null


## シーンツリー参加時に衝突体とカメラリグを整える
func _ready() -> void:
	_ensure_rig()


## 屋敷内のスポーン位置と向きを設定し、移動速度をリセットする
func set_spawn(spawn_pos: Vector3, spawn_yaw: float) -> void:
	_ensure_rig()
	global_position = spawn_pos
	rotation = Vector3(0.0, spawn_yaw, 0.0)
	_pitch = INITIAL_PITCH_RADIANS
	_head.rotation = Vector3(_pitch, 0.0, 0.0)
	velocity = Vector3.ZERO


## 相対の視点移動量を適用する (テストやマウスイベントから呼ぶ)
## 拡大している間は、画面の上で同じ距離だけ動くよう、視野角に合わせて回る角度を小さくする
func apply_look_delta(relative_delta: Vector2) -> void:
	_ensure_rig()
	var sensitivity: float = mouse_sensitivity * look_scale(_view_fov)
	rotate_y(-relative_delta.x * sensitivity)
	_pitch = clampf(
		_pitch - relative_delta.y * sensitivity,
		-MAX_PITCH_RADIANS,
		MAX_PITCH_RADIANS,
	)
	_head.rotation.x = _pitch


## 目線 (カメラ) が target を向くようにヨーとピッチを設定する (撮影と検証で狙う毛へ向けるため)
func look_at_point(target: Vector3) -> void:
	_ensure_rig()
	var to_target: Vector3 = target - _camera.global_position
	var horizontal: float = Vector2(to_target.x, to_target.z).length()
	rotation = Vector3(0.0, atan2(-to_target.x, -to_target.z), 0.0)
	_pitch = clampf(atan2(to_target.y, horizontal), -MAX_PITCH_RADIANS, MAX_PITCH_RADIANS)
	_head.rotation = Vector3(_pitch, 0.0, 0.0)


## 視野角 fov_deg の時に、元の視野角の時と比べて視点の回る角度に掛ける倍率を返す (純粋計算。元の広さで 1)
static func look_scale(fov_deg: float) -> float:
	return tan(deg_to_rad(fov_deg) * 0.5) / tan(deg_to_rad(CAMERA_FOV_DEG) * 0.5)


## 視野角を current_deg から target_deg へ delta 秒分だけ近づけた値を返す (純粋計算)
static func next_view_fov(current_deg: float, target_deg: float, delta: float) -> float:
	var speed: float = (CAMERA_FOV_DEG - ZOOM_FOV_DEG) / ZOOM_TRANSITION_SEC
	return move_toward(current_deg, target_deg, speed * minf(delta, ZOOM_MAX_STEP_SEC))


## 拡大の操作を受け付けて押しているか (操作を受け付けない間と、マウスで視点を動かせない間は拡大しない)
func is_zoom_held() -> bool:
	return (
		controls_enabled
		and should_apply_mouse_motion(Input.get_mouse_mode(), allow_uncaptured_look)
		and Input.is_action_pressed(ACTION_ZOOM)
	)


## 拡大の操作で動かしている今の視野角 (度) を返す
func get_view_fov() -> float:
	return _view_fov


## 現在のピッチ角 (ラジアン) を返す
func get_pitch() -> float:
	return _pitch


## 一人称カメラを返す
func get_camera() -> Camera3D:
	_ensure_rig()
	return _camera


## 入力イベントがマウス捕捉を開始すべき左クリック押下かを判定する (純粋判定)
static func should_capture_mouse(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton):
		return false
	var mouse_button_event: InputEventMouseButton = event
	return mouse_button_event.button_index == MOUSE_BUTTON_LEFT and mouse_button_event.pressed


## 現在のマウスモードと許可フラグから視点回転を適用すべきかを判定する (純粋判定)
static func should_apply_mouse_motion(
	mouse_mode: Input.MouseMode,
	allow_uncaptured: bool,
) -> bool:
	return mouse_mode == Input.MOUSE_MODE_CAPTURED or allow_uncaptured


## 入力イベントがマウス捕捉を解放すべき操作かを判定する (純粋判定)
static func should_release_mouse(event: InputEvent) -> bool:
	return event.is_action_pressed("release_mouse")


## プレイ中のマウス捕捉・視点回転・Esc 解放を処理する
func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if should_capture_mouse(event):
		if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mouse_motion_event: InputEventMouseMotion = event
		if should_apply_mouse_motion(Input.get_mouse_mode(), allow_uncaptured_look):
			apply_look_delta(mouse_motion_event.relative)
	elif should_release_mouse(event):
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## 拡大の操作の押下に合わせて、視野角を拡大と元の広さの間でなめらかに動かす
func _process(delta: float) -> void:
	var target: float = ZOOM_FOV_DEG if is_zoom_held() else CAMERA_FOV_DEG
	if _view_fov == target:
		return
	_ensure_rig()
	_view_fov = next_view_fov(_view_fov, target, delta)
	_camera.fov = _view_fov


## 重力と WASD / 矢印キー入力から移動ベクトルを更新し衝突付きで移動する
func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if controls_enabled:
		var input_vec: Vector2 = Input.get_vector(
			"move_left",
			"move_right",
			"move_forward",
			"move_back",
		)
		var move_direction: Vector3 = transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)
		move_direction.y = 0.0
		if move_direction.length_squared() > MIN_MOVE_INPUT_LENGTH_SQ:
			move_direction = move_direction.normalized()
			velocity.x = move_direction.x * move_speed
			velocity.z = move_direction.z * move_speed
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()


## 衝突カプセル・頭部ノード・カメラが未生成なら組み立てる
func _ensure_rig() -> void:
	if _head != null and _camera != null:
		return
	if get_node_or_null("CollisionShape3D") == null:
		var capsule_shape: CapsuleShape3D = CapsuleShape3D.new()
		capsule_shape.radius = CAPSULE_RADIUS_M
		capsule_shape.height = CAPSULE_HEIGHT_M
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.name = "CollisionShape3D"
		collider.shape = capsule_shape
		collider.position = Vector3(0.0, CAPSULE_HEIGHT_M * 0.5, 0.0)
		add_child(collider)

	_head = get_node_or_null("Head")
	if _head == null:
		_head = Node3D.new()
		_head.name = "Head"
		_head.position = Vector3(0.0, EYE_HEIGHT_M, 0.0)
		add_child(_head)

	_camera = _head.get_node_or_null("Camera3D")
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_camera.fov = CAMERA_FOV_DEG
		_camera.near = CAMERA_NEAR_M
		_camera.far = CAMERA_FAR_M
		_camera.current = true
		_head.add_child(_camera)
