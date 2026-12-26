class_name ToolController
extends Node
## 選んで使う道具 (手以外の 7 つと、業務用の吸引車・建物を覆う粘着シート) を選んで使う操作。
## Q で持っている道具を順に持ち替え (道具のメニューからも選べる)、つまむ操作 (左クリック / E) で使う。
## 毛を取る道具は、画面中央で狙った点の周りの毛を 1 本ずつ抽選し、取りこぼした毛はそのまま残す。
## ガムテープは離す時にはがし、手袋と粘着ローラーは押したまま動かした帯を掃除し、掃除機は押したまま吸い続ける。
## 手に持つ道具を選んでいる間は、その道具の姿を画面の右下に出し、毛を取る道具は照準の先の表面に届く範囲の輪を出す。
## 吸引車と粘着シートは狙いではなく今いる部屋の表面 (粘着シートは床とカーペット) にかけ、吸引車を選んでいる間は
## カメラに運転席を重ねて運転席からの眺めにする。
## かけた範囲には跡 (円盤・床一面のシート) を出し、残った割合を数字で出す。本数の正は GameState で、HairField も同じ本数だけ減らす。
## 手が選ばれている間は HandController がつまむ操作を扱い、このノードは何もしない。

## 道具を使った時 (result は use_selected_tool の戻り値)
signal tool_used(result: Dictionary)
## 選んでいる道具が変わった時
signal tool_selected(tool_id: StringName)

## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 手に持って使う道具のルールの計算
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 場面名・出来事名のカタログ
const AudioCatalog := preload("res://scripts/audio/audio_catalog.gd")
## AudioManager の型解決と実行時取得用スクリプト参照
const AudioManagerScript := preload("res://scripts/audio/audio_manager.gd")
## 猫の通り道・ブラッシングの計算 (狙った猫を決める)
const CatRulesScript := preload("res://scripts/automation/cat_rules.gd")

## 見た目の試作の部屋 (部屋の中にいるかの判定を使う)
const LookPrototypeRoomScript := preload("res://scripts/look/look_prototype_room.gd")
## 状態管理 autoload スクリプト (買う物の種類の定数を使う)
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 大型の道具の見た目 (運転席・床一面のシート)
const BigToolModelsScript := preload("res://scripts/tools/big_tool_models.gd")
## 乗り物の運転席の見た目
const CockpitModelsScript := preload("res://scripts/tools/cockpit_models.gd")
## 手元の道具の姿と届く範囲の輪
const HeldToolViewScript := preload("res://scripts/tools/held_tool_view.gd")
## 毛の描画・管理 (埋もれた毛の系統の本数と、その抽選・削除を使う)
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 面ごとの毛データ型スクリプト (HairColorGroup の順の色の名前を使う)
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")

## 持っている道具を次の道具へ持ち替えるキー (左手の指が WASD から届き、ほかの操作に使っていないキー)
const NEXT_TOOL_KEY: Key = KEY_Q
## 跡の円盤の色 (床の照り返しに近い色で、帯が重なっても木目が見える濃さ)
const TRACE_COLOR: Color = Color(0.94, 0.84, 0.68, 0.084)
## 手元の毛を見せる道具の跡。床の色と取りこぼした毛を透かし、吸い口や手元の動きを見やすくする
const CONTACT_TRACE_COLOR: Color = Color(0.85, 0.78, 0.66, 0.042)
## 部屋ごとにかける道具が 1 回に、表面 1 つで 1 本ずつ消す描いている毛の上限。描いている毛は 1 本消すたびに下の毛を
## 描き足す処理が要るため、毛の本数を 9,999,999 本にする前の吸引車が触れていた本数に留める (issue #201)
const MAX_DRAWN_PER_SURFACE: int = 400
## 跡の円盤を表面から浮かせる距離 (m。表面と重なってちらつかないように)
const TRACE_LIFT_M: float = 0.004
## 毛を光らせるライトの色。部屋の暖かい明かりの中で照らした所が見分けられ、白・黒・三毛の毛の色を変えすぎない薄い青白
const GLOW_LIGHT_COLOR: Color = Color(0.7, 0.85, 1.0)
## 毛を光らせるライトの強さ。部屋の明かりの下でも照らした所の毛が周りより明るく見える強さ
const GLOW_LIGHT_ENERGY: float = 6.0
## 毛を光らせるライトの届く距離 (m。手の届く距離より少し遠くまで)
const GLOW_LIGHT_RANGE_M: float = 5.0
## 毛を光らせるライトの広がりの角度 (度)。画面の中央の 3 分の 1 ほどを照らし、狙う所だけが光って見える角度
const GLOW_LIGHT_ANGLE_DEG: float = 28.0
## 転がした道のりが ToolRules.ROLL_STEP_M に届いたとみなす誤差 (m)。0.15 m ずつ足した浮動小数点の道のりは
## 0.15 m の倍数をわずかに下回ることがあり、bot の 0.45 m の 1 回の転がしで 3 回目に取らないことを防ぐ
## (毛の根元の間隔より十分小さい 0.1 mm)
const ROLL_STEP_TOLERANCE_M: float = 0.0001

## 入力を受け付けるか (プレイ中で、画面が開いていない時だけ main が true にする)。
## 変えると運転席と手元の道具の表示も合わせる (タイトル・画面を開いている間は隠す)。受け付け始めた時に押していた
## つまむ操作 (道具のメニューを E で決めて閉じた時の E) は、押し直すまで道具を使わない
var enabled: bool = false:
	set(value):
		if value and not enabled:
			_was_pressed = Input.is_action_pressed(HandController.ACTION_PLUCK)
		if enabled and not value:
			_cancel_use()
		enabled = value
		_sync_held_views()
## マウスを捕捉していなくても使えるようにする (headless の検証用。HandController.allow_uncaptured_pluck と同じ扱い)
var allow_uncaptured_use: bool = false
## 手元の道具の姿と届く範囲の輪 (選んでいる道具を替えると姿を作り直す)
var held_view: HeldToolViewScript = HeldToolViewScript.new()

## 本数とお金の正を持つ GameState
var _game_state: Node = null
## 毛を持つ屋敷
var _world: MansionWorld = null
## 狙いの照会に使う手 (画面中央の光線と遮りの判定を共有する)
var _hand: HandController = null
## ブラシで狙う猫の位置を照会する、猫と掃除ロボットを描くノード (set_automation で受け取る)
var _automation: AutomationController = null
## 画面中央の光線を出し、今いる部屋を求めるカメラ
var _camera: Camera3D = null
## 選んでいる道具
var _selected_tool_id: StringName = ToolCatalogScript.TOOL_HAND
## 取りこぼしの抽選に使う乱数
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## 最後にかけた跡の円盤 (屋敷を作り直すと一緒に消える)
var _trace: MeshInstance3D = null
## 毛を光らせるライト (カメラに付ける)
var _glow_light: SpotLight3D = null
## 業務用の吸引車の運転席 (カメラに付け、吸引車を選んでいる間だけ見せる)
var _cockpit: Node3D = null
## 跡の円盤と帯の材質 (同じ物を使い回す)
var _trace_material: StandardMaterial3D = null
## 粘着ローラーまたはスポンジを表面に沿って動かしているか
var _stroking: bool = false
## 粘着ローラーまたはスポンジが触れている表面の添字
var _stroke_surface: int = -1
## 採取する帯の先端。道具の表示とは独立に、道具ごとの速さで照準へ進む
var _stroke_contact: Vector3 = Vector3.ZERO
## 最後に毛を取った点 (ここから ROLL_STEP_M 転がるたびに、通った帯の毛を取る)
var _stroke_anchor: Vector3 = Vector3.ZERO
## 最後に毛を取ってから転がった道のり (m。行ったり来たりした分も足す)
var _stroke_travel: float = 0.0
## 最後に毛を取ってから、_stroke_anchor からいちばん離れた点 (次に取る帯の終わり。往復しても通った所を帯に入れる)
var _stroke_far: Vector3 = Vector3.ZERO
## 使いかけの紙で、あと何回取れるか (0 なら次に取る時に新しい紙を使う)
var _roll_steps_left: int = 0
## 同じ押下で触れ、まだ床に残っている毛（ID と世代）。別の道具による回収も表示に反映する。
var _stroke_remaining: Dictionary[Vector2i, bool] = {}
## 同じ押下で触れた異なる毛の累計。ID を再利用した毛は新しく数える。
var _stroke_in_range: int = 0
## 今の転がしで取れた本数の合計
var _stroke_removed: int = 0
## 最後に道具を使った結果の文言
var _last_message: String = ""
## 押し当てているテープの位置。離すまで同じ表面の同じ位置にはがす力がかかる
var _tape_target: Dictionary = {}
## 次の吸引までの残り秒。負なら掃除機を止めている
var _vacuum_wait: float = -1.0
## 清掃車の前のフレームの位置。押し始めるまでは無効
var _drive_position := Vector3.INF
## 清掃車の走行距離のうち、次の吸引まで持ち越す端数 (m)
var _driven_m: float = 0.0
## 押している間、直前のフレームで吸い口が表面に向いていたか
var _vacuum_on_surface: bool = false
## 前のフレームでつまむ操作が押されていたか (押した瞬間だけ使うため)
var _was_pressed: bool = false
## 前のフレームでマウスを捕捉していたか (捕捉する最初のクリックで道具を使わないため)
var _was_captured: bool = false


## GameState・屋敷・手・カメラを受け取り、毛を光らせるライトをカメラに付ける
func setup(game_state: Node, world: MansionWorld, hand: HandController, camera: Camera3D) -> void:
	_game_state = game_state
	_world = world
	_hand = hand
	_camera = camera
	if _cockpit == null:
		_cockpit = CockpitModelsScript.build_cockpits()
		_cockpit.visible = false
		camera.add_child(_cockpit)
	if _glow_light == null:
		_glow_light = SpotLight3D.new()
		_glow_light.name = "GlowLight"
		_glow_light.light_color = GLOW_LIGHT_COLOR
		_glow_light.light_energy = GLOW_LIGHT_ENERGY
		_glow_light.spot_range = GLOW_LIGHT_RANGE_M
		_glow_light.spot_angle = GLOW_LIGHT_ANGLE_DEG
		_glow_light.visible = false
		camera.add_child(_glow_light)
	held_view.setup(camera)


## 毎フレーム、つまむ操作の押し始め・長押し・解放を選んでいる道具に渡す。
## 手元の道具の動きと届く範囲の輪も描き直す
func _process(delta: float) -> void:
	var captured: bool = (
		Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED or allow_uncaptured_use
	)
	var action: StringName = HandController.ACTION_PLUCK
	var held: bool = Input.is_action_pressed(action)
	# 押した瞬間は、選んでいる道具や操作できるかに関わらず入力そのものの立ち上がりで見る。
	# 手でつまむ入力を押したまま道具に持ち替えた時に、押し直していないのに道具を使わないため。
	# マウスを捕捉する最初のクリック (前のフレームでは捕捉していない) でも使わない (HandController と同じ)
	if (
		(held or (Input.is_action_just_pressed(action) and Input.is_action_just_released(action)))
		and not _was_pressed
		and _was_captured
		and captured
		and enabled
		and _selected_tool_id != ToolCatalogScript.TOOL_HAND
	):
		var target: Dictionary = _hand.aim_target() if _hand != null else {}
		if _selected_tool_id == ToolCatalogScript.TOOL_PACKING_TAPE and not target.is_empty():
			held_view.start_use()
			_tape_target = target
			_begin_contact(target)
		else:
			use_selected_tool_at(target)
	elif held and captured and enabled and _hand != null:
		_continue_use(delta)
	if not (held and enabled and captured) and (
		_was_pressed or not _tape_target.is_empty() or _stroking
		or _vacuum_wait >= 0.0 or _drive_position.is_finite()
	):
		if not held and enabled and captured and not _tape_target.is_empty():
			if _hand.can_touch(_tape_target["point"]):
				_use_at(_tape_target, Vector3.INF)
		_cancel_use()
	_was_pressed = held
	_was_captured = captured
	_update_aim()
	held_view.animate(delta)


## 表面に接した道具の姿を、狙った位置と表面の法線に合わせる
func _begin_contact(target: Dictionary) -> void:
	held_view.begin_contact(target["point"], _world.get_surface_def(target["surface_index"]).basis.y)


## 押したままの視点の移動と吸引の経過時間を道具に反映する
func _continue_use(delta: float) -> void:
	if _drive_position.is_finite():
		# 停車中に吸い続けず、道路を 1 m 進むごとに今いる区画の道路を掃く。
		_driven_m += (_camera.global_position - _drive_position).slide(Vector3.UP).length()
		_drive_position = _camera.global_position
		while _driven_m >= 1.0:
			_driven_m -= 1.0
			_use_at({}, Vector3.INF)
	elif _stroking:
		stroke_toward(_hand.aim_target(), ToolRulesScript.stroke_speed(_selected_tool_id) * delta)
	elif _vacuum_wait >= 0.0:
		var target: Dictionary = _hand.aim_target()
		_vacuum_wait = maxf(0.0, _vacuum_wait - delta)
		if target.is_empty():
			if _vacuum_on_surface:
				held_view.end_contact()
			_vacuum_on_surface = false
			return
		if not _vacuum_on_surface:
			_vacuum_on_surface = true
			_begin_contact(target)
		else:
			held_view.move_contact(
				target["point"], _world.get_surface_def(target["surface_index"]).basis.y
			)
		if _vacuum_wait <= 0.0:
			var result: Dictionary = _use_at(target, Vector3.INF)
			_vacuum_wait = ToolRulesScript.VACUUM_INTERVAL_SECONDS if result["used"] else -1.0
			if _vacuum_wait < 0.0:
				held_view.end_contact()


## 入力を離した・操作できなくなった時に接触を終える。途中の貼り付けは採取せずに解除できる
func _cancel_use() -> void:
	_drive_position = Vector3.INF
	_driven_m = 0.0
	_tape_target = {}
	_stroking = false
	_vacuum_wait = -1.0
	_vacuum_on_surface = false
	held_view.end_contact()


## Q キーで、持っている道具を次の道具へ持ち替える
func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event
	if key_event.pressed and not key_event.echo and key_event.physical_keycode == NEXT_TOOL_KEY:
		_select_next_tool()
		get_viewport().set_input_as_handled()


## 持っている選べる道具 (手を含む) のうち、表で今の道具の次の道具に持ち替える (最後の道具の次は手)
func _select_next_tool() -> void:
	var owned_ids: Array[StringName] = []
	for tool_id: StringName in ToolCatalogScript.selectable_tool_ids():
		if owns_tool(tool_id):
			owned_ids.append(tool_id)
	select_tool(owned_ids[(owned_ids.find(_selected_tool_id) + 1) % owned_ids.size()])


## 道具を選ぶ。選ばずに働く道具 (アンドロイド・加工機・ダンプカー) と持っていない道具は選ばずに false
## (持っていない道具は文言で買う画面を案内する)
func select_tool(tool_id: StringName) -> bool:
	if not ToolCatalogScript.selectable_tool_ids().has(tool_id):
		return false
	if not owns_tool(tool_id):
		_last_message = "%s はまだ持っていない (T で買う画面を開く)" % _tool_name(tool_id)
		tool_selected.emit(_selected_tool_id)
		return false
	_cancel_use()
	if _selected_tool_id != tool_id or held_view.get_model() == null:
		held_view.rebuild(tool_id)
	_selected_tool_id = tool_id
	_last_message = ""
	_sync_held_views()
	tool_selected.emit(_selected_tool_id)
	return true


## 進行を作り直した時 (はじめから・屋敷の作り直し) に、最初から持っている手に持ち替え、毛を光らせるライトを消す。
## 作り直した進行には前の道具が無く、点けたライトを選び直して消す手段が無くなるため。運転席も手に持ち替えると隠れる
func reset_for_new_progress() -> void:
	select_tool(ToolCatalogScript.TOOL_HAND)
	if _glow_light != null:
		_glow_light.visible = false


## 運転席からの眺めになっているか (乗り物を選んでいて、操作を受け付けている時)
func is_in_driver_seat() -> bool:
	return _cockpit != null and _cockpit.visible


## 運転席は乗り物を選んでいる時、手元の道具は手に持つ道具を選んでいる時の、どちらも操作を受け付けている時だけ見せる
func _sync_held_views() -> void:
	if _cockpit != null:
		_cockpit.visible = enabled and _selected_tool_id in [
			ToolCatalogScript.TOOL_SUCTION_TRUCK, ToolCatalogScript.TOOL_SWEEPER,
			ToolCatalogScript.TOOL_BOAT, ToolCatalogScript.TOOL_SKY_ROLLER
		]
		for part: Node3D in _cockpit.get_children():
			part.visible = part.name == _selected_tool_id
	held_view.set_model_visible(enabled)


## 採取で毛の高さが変わった後の照準に、道具の先と輪を一緒に合わせる。貼ったテープだけは押した位置に残す。
func _update_aim() -> void:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(_selected_tool_id)
	var target: Dictionary = {}
	if (
		enabled
		and _hand != null
		and _world != null
		and tool_def.get("kind", &"") == ToolCatalogScript.KIND_SWEEP
	):
		target = _hand.aim_target() if _tape_target.is_empty() else _tape_target
	if target.is_empty():
		if _stroking:
			held_view.end_contact()
		held_view.place_ring(Basis.IDENTITY, Vector3.ZERO, 0.0)
		return
	var surface: Basis = _world.get_surface_def(target["surface_index"]).basis
	if _stroking:
		held_view.move_contact(target["point"], surface.y)
	held_view.place_ring(surface, target["point"], float(tool_def["radius_m"]))


## 道具を使える状態で持っているか (手は最初から持っている)
func owns_tool(tool_id: StringName) -> bool:
	return (
		tool_id == ToolCatalogScript.TOOL_HAND
		or (_game_state != null and _game_state.find_owned_tool(tool_id) != null)
	)


## 選んでいる道具の id を返す
func get_selected_tool_id() -> StringName:
	return _selected_tool_id


## 最後に道具を使った結果の文言を返す
func get_last_message() -> String:
	return _last_message


## 最後にかけた跡の円盤を返す (まだかけていない・屋敷を作り直した後は null)。転がした帯の跡は円盤の子に並ぶ
func get_trace() -> MeshInstance3D:
	return _trace if _trace != null and is_instance_valid(_trace) else null


## 毛を光らせるライトが点いているか
func is_glow_light_on() -> bool:
	return _glow_light != null and _glow_light.visible


## 取りこぼしの抽選の乱数のシードを設定する (検証で結果を固定するため)
func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value


## 選んでいる道具を 1 回使う。戻り値は {"used": 使えたか, "tool_id", "message": 画面に出す文言,
## "in_range": かけた範囲の本数, "removed": 取れた本数, "missed": 取りこぼした本数}。
## 毛を範囲で取る道具は "hair_ids" (かけた範囲の毛の id) も入り、転がしている間は "stroke_in_range"
## (押してから転がした所の毛の本数。同じ毛は 1 本) と "stroke_removed" (押してから取れた本数) も入る
func use_selected_tool() -> Dictionary:
	return use_selected_tool_at(_hand.aim_target() if _hand != null else {})


## use_selected_tool と同じく選んでいる道具を 1 回使い、手に持つ毛を取る道具は画面中央の狙いの代わりに
## target ({"surface_index", "point"}。HandController.aim_target の戻り値と同じ形) にかける。
## 自動テストプレイの bot は、狙う毛の根元を渡す。
## 転がす道具 (粘着ローラー) は押し付けた所で 1 回取り (新しい紙を 1 枚使う)、取れた時は転がし始める。
## 手袋と粘着ローラーは押した所から stroke_toward で表面に沿って動かせる。テープは貼る・はがす 1 往復を行う
func use_selected_tool_at(target: Dictionary) -> Dictionary:
	held_view.start_use()
	_stroking = ToolRulesScript.sweeps_along_path(_selected_tool_id)
	if not target.is_empty() and _selected_tool_id in [
		ToolCatalogScript.TOOL_PACKING_TAPE,
		ToolCatalogScript.TOOL_VACUUM, ToolCatalogScript.TOOL_TWEEZERS,
	]:
		_begin_contact(target)
	_roll_steps_left = 0
	_stroke_remaining.clear()
	_stroke_in_range = 0
	_stroke_removed = 0
	var result: Dictionary = _use_at(target, Vector3.INF)
	_stroking = _stroking and bool(result["used"])
	if _selected_tool_id == ToolCatalogScript.TOOL_SWEEPER and _camera != null:
		_drive_position = _camera.global_position
		_driven_m = 0.0
	elif _selected_tool_id == ToolCatalogScript.TOOL_VACUUM:
		_vacuum_on_surface = result["used"]
		if result["used"]:
			_vacuum_wait = ToolRulesScript.VACUUM_INTERVAL_SECONDS
		else:
			held_view.end_contact()
			_vacuum_wait = 0.0 if target.is_empty() else -1.0
	elif _selected_tool_id == ToolCatalogScript.TOOL_PACKING_TAPE or not result["used"]:
		held_view.end_contact()
	if _stroking:
		_begin_contact(target)
		_restart_stroke(target["surface_index"], target["point"])
	return result


## 押したまま道具を照準の先へ最大 max_move_m 進め、通った帯の毛を取る。bot は INF で照準まで動かす。
## 表面が変わった時と前の帯の端に届かなくなった時は、新しい面の照準から始める。粘着ローラーは対象が無い間その場で待ち、
## 紙が尽きると止まる。スポンジは対象が無い間は手元へ戻り、次の表面へそれまで集めた毛を持っていく
func stroke_toward(target: Dictionary, max_move_m: float) -> void:
	if not _stroking:
		return
	if target.is_empty():
		if _selected_tool_id == ToolCatalogScript.TOOL_RUBBER_GLOVE:
			_stroke_surface = -1
		return
	var point: Vector3 = target["point"]
	if int(target["surface_index"]) != _stroke_surface:
		_restart_stroke(target["surface_index"], point)
		return
	var to_target: Vector3 = point - _stroke_contact
	var move: float = minf(to_target.length(), max_move_m)
	if move <= 0.0:
		return
	var direction: Vector3 = to_target.normalized()
	var remaining: float = move
	while _stroking and remaining > 0.0:
		var advance: float = minf(
			remaining, maxf(ToolRulesScript.ROLL_STEP_M - _stroke_travel, 0.0)
		)
		_stroke_contact += direction * advance
		_stroke_travel += advance
		remaining -= advance
		if _stroke_anchor.distance_to(_stroke_contact) > _stroke_anchor.distance_to(_stroke_far):
			_stroke_far = _stroke_contact
		if _stroke_travel < ToolRulesScript.ROLL_STEP_M - ROLL_STEP_TOLERANCE_M:
			continue
		if _hand != null and not (_hand.can_touch(_stroke_anchor) and _hand.can_touch(_stroke_far)):
			_restart_stroke(_stroke_surface, point)
			return
		var step_from: Vector3 = _stroke_anchor
		var result: Dictionary = _use_at(
			{"surface_index": _stroke_surface, "point": _stroke_far}, step_from
		)
		_stroke_anchor = _stroke_contact
		_stroke_far = _stroke_contact
		_stroke_travel = 0.0
		if not bool(result["used"]):
			_stroking = false
			held_view.end_contact()


## 表面 surface_index の点 point から転がし直す (前に取ってからの道のりを捨てる)
func _restart_stroke(surface_index: int, point: Vector3) -> void:
	_stroke_surface = surface_index
	_stroke_contact = point
	_stroke_anchor = point
	_stroke_far = point
	_stroke_travel = 0.0


## 選んでいる道具を target にかける (use_selected_tool_at・stroke_toward の中身)。roll_from が有限の時は、
## 転がしている道具が roll_from から target の点まで転がった帯の毛を取る
func _use_at(target: Dictionary, roll_from: Vector3) -> Dictionary:
	var result: Dictionary = {
		"used": false,
		"tool_id": _selected_tool_id,
		"message": "",
		"in_range": 0,
		"removed": 0,
		"missed": 0,
	}
	var tool_def: Dictionary = ToolCatalogScript.find_tool(_selected_tool_id)
	if tool_def.is_empty() or not owns_tool(_selected_tool_id):
		result["message"] = "道具を持っていない"
	else:
		match tool_def["kind"]:
			ToolCatalogScript.KIND_SWEEP:
				_use_sweep_tool(tool_def, target, result, roll_from)
			ToolCatalogScript.KIND_ROOM, ToolCatalogScript.KIND_SHEET:
				_use_room_tool(tool_def, result)
			ToolCatalogScript.KIND_LIGHT:
				_glow_light.visible = not _glow_light.visible
				result["used"] = true
				result["message"] = (
					"毛を光らせるライトを点けた" if _glow_light.visible else "毛を光らせるライトを消した"
				)
			ToolCatalogScript.KIND_CAT:
				result.merge(brush_cat(aimed_cat_id()), true)
			_:
				result["message"] = "手はつまむ操作で使う"
	if bool(result["used"]) and not roll_from.is_finite() and (
		tool_def["kind"] != ToolCatalogScript.KIND_SWEEP
		or _selected_tool_id == ToolCatalogScript.TOOL_NET
	):
		held_view.jab()
	if _stroking and bool(result["used"]):
		# 知らせは 1 回ずつでなく、押してから今までに転がした所の毛 (同じ毛は 1 本) と取れた本数の合計を出す
		_stroke_removed += int(result["removed"])
		result["stroke_in_range"] = _stroke_in_range
		result["stroke_removed"] = _stroke_removed
		result["message"] = ToolRulesScript.sweep_message(
			str(tool_def["name"]),
			"転がした所" if ToolRulesScript.rolls(_selected_tool_id) else "こすった所",
			_stroke_in_range, _stroke_removed, _stroke_remaining.size()
		)
	if bool(result["used"]):
		result["message"] = ToolRulesScript.with_ran_out_notice(_selected_tool_id,
			_game_state.find_owned_tool(_selected_tool_id).consumable_count, result["message"])
	_last_message = str(result["message"])
	tool_used.emit(result)
	return result


## ブラシで猫 cat_id をブラッシングし、落ちる前の毛を在庫に入れる。cat_id が空 (狙いの先に猫がいない) か、
## 猫がブラッシングの後で休んでいる時は何も変えずに使えなかった結果を返す
func brush_cat(cat_id: StringName) -> Dictionary:
	if cat_id == &"":
		return {"used": false, "message": "ブラシをかける猫がいない (猫に近づいて狙う)"}
	var route: Dictionary = _cat_route(cat_id)
	var cat_name: String = str(route.get("name", cat_id))
	var taken: int = _game_state.automation.brush_cat(cat_id)
	if taken <= 0:
		return {"used": false, "message": "%s はブラッシングの後で休んでいる" % cat_name}
	held_view.brush_hairs(taken, SurfaceHairScript.STANDARD_COLORS.find(route["color"]))
	_play_sfx(AudioCatalog.SFX_PLUCK_HAIR)
	return {
		"used": true,
		"removed": taken,
		"message": "%s をブラッシングした: 落ちる前の毛 %d 本を在庫に入れた" % [cat_name, taken],
	}


## 猫と掃除ロボットを描くノードを受け取る (ブラシで狙う猫の位置を照会する)
func set_automation(automation: AutomationController) -> void:
	_automation = automation


## 画面中央の光線の先、手の届く距離 (HandController.REACH_M) にいて、壁・家具に遮られない猫の id (いなければ空)
func aimed_cat_id() -> StringName:
	if _automation == null or _camera == null:
		return &""
	var centers: Dictionary = _automation.cat_centers()
	var cat_id: StringName = CatRulesScript.cat_on_ray(
		centers, _camera.global_position, -_camera.global_basis.z, HandController.REACH_M
	)
	# 壁・家具の向こうの猫にはブラシが届かない (手で毛を狙う時と同じ遮りの判定)
	if cat_id != &"" and _hand != null and _hand.is_view_blocked(centers[cat_id]):
		return &""
	return cat_id


## ブラシをかける猫の名前と毛色を持つ通り道
func _cat_route(cat_id: StringName) -> Dictionary:
	for route: Dictionary in _game_state.automation.get_cat_routes():
		if route["cat_id"] == cat_id:
			return route
	return {}


## 手に持つ毛を取る道具を使う。狙いの先に毛の付く表面が無い時は、何もせずに文言だけを入れる。
## パックの道具 (掃除機) のパックが一杯で、アンドロイドを持っている時は先に交換させ、文言の先頭に交換したことを出す。
## ただし範囲に取れる毛 (ToolRules.touchable_count が 1 本以上) が無い時は交換させない (交換の値段だけ減って何も吸えないため)。
## 消耗品が尽きている時は使わずに、尽きた理由 (アンドロイドがいてもお金が足りない時はそのこと) を文言に入れる
## roll_from が有限の時は、転がしている道具が roll_from から target の点まで通った帯の毛を取り、使いかけの紙があればその紙で取る
func _use_sweep_tool(
	tool_def: Dictionary, target: Dictionary, result: Dictionary, roll_from: Vector3
) -> void:
	var tool_id: StringName = tool_def["id"]
	var owned: OwnedTool = _game_state.find_owned_tool(tool_id)
	if target.is_empty():
		result["message"] = "狙いの先に毛の付く表面が無い"
		return
	var hair_ids: PackedInt32Array = _hairs_in_reach(tool_def, target, roll_from)
	var new_consumable: bool = not _stroking or _roll_steps_left <= 0
	var has_touchable: bool = (
		ToolRulesScript.touchable_count(hair_ids.size(), int(tool_def["max_hairs"])) > 0
	)
	var exchanged: bool = (
		has_touchable
		and new_consumable
		and _game_state.purchase(GameStateScript.PURCHASE_ANDROID_PACK_EXCHANGE, tool_id)
	)
	if new_consumable and not ToolRulesScript.can_use(tool_id, owned.consumable_count):
		result["message"] = _pack_not_exchanged_message(tool_def, has_touchable)
		return
	_use_sweep_tool_on_target(
		tool_def, owned, target, hair_ids, result, new_consumable, roll_from.is_finite()
	)
	if bool(result["used"]) and ToolRulesScript.rolls(tool_id):
		_roll_steps_left = (
			ToolRulesScript.ROLL_STEPS_PER_SHEET - 1 if new_consumable else _roll_steps_left - 1
		)
	if bool(result["used"]) and roll_from.is_finite():
		_add_trace_band(roll_from, target["point"], target["surface_index"], tool_def)
	if exchanged:
		result["exchanged"] = true
		result["message"] = "アンドロイドが%sを交換した。%s" % [
			tool_def["consumable_name"], result["message"]
		]


## 道具 tool_def が target ({"surface_index", "point"}) で届く毛の id を、近い順に返す。roll_from が有限の時は、
## roll_from から target の点までの線分に沿った帯 (線分の両端の間で、線分からの距離が道具の半径以内) の毛を返す
func _hairs_in_reach(
	tool_def: Dictionary, target: Dictionary, roll_from: Vector3
) -> PackedInt32Array:
	var hair_field: Node3D = _world.get_hair_field()
	var radius: float = float(tool_def["radius_m"])
	var point: Vector3 = target["point"]
	if not roll_from.is_finite():
		# 範囲の毛を近い順に全部取る (触れる本数は ToolRules.touchable_count で後から絞る)
		return hair_field.find_hairs_near(
			target["surface_index"], point, radius, hair_field.get_remaining_count()
		)
	var segment: Vector3 = point - roll_from
	var length_sq: float = maxf(segment.length_squared(), 1e-9)
	var nearby: PackedInt32Array = hair_field.find_hairs_near(
		target["surface_index"], (roll_from + point) * 0.5, segment.length() * 0.5 + radius,
		hair_field.get_remaining_count()
	)
	var in_band: PackedInt32Array = PackedInt32Array()
	for hair_id: int in nearby:
		var root: Vector3 = hair_field.get_hair_transform(hair_id).origin
		var along: float = (root - roll_from).dot(segment) / length_sq
		if along >= 0.0 and along <= 1.0 and root.distance_to(roll_from + segment * along) <= radius:
			in_band.append(hair_id)
	return in_band


## 消耗品が尽きていて道具を使えない時の文言を返す。パックの道具で、アンドロイドを持っている時は交換しなかった理由
## (範囲に取れる毛が無い・交換のお金が足りない) を出し、それ以外は ToolRules.consumable_empty_message の文言。
## has_touchable は狙った範囲に取れる毛があったか (無い時はアンドロイドに交換させていない)
func _pack_not_exchanged_message(tool_def: Dictionary, has_touchable: bool) -> String:
	var tool_id: StringName = tool_def["id"]
	if (
		not ToolRulesScript.refill_replaces(tool_id)
		or _game_state.find_owned_tool(ToolCatalogScript.TOOL_ANDROID) == null
	):
		return ToolRulesScript.consumable_empty_message(tool_id)
	if not has_touchable:
		return "%s の%sが一杯。範囲に取れる毛が無いので、アンドロイドは交換しなかった" % [
			tool_def["name"], tool_def["consumable_name"]
		]
	return "%s の%sが一杯。アンドロイドが交換する %d 円が足りない" % [
		tool_def["name"], tool_def["consumable_name"], int(tool_def["refill_price"])
	]


## 毛を取る道具を狙った点 target (HandController.aim_target の戻り値。空でないこと) の周りの毛 hair_ids
## (近い順) から、ToolRules.touchable_count の本数 (触れる上限まで、最後の 1 本は残す) を 1 本ずつ抽選して
## 取りこぼし以外を取る (狙いと消耗品の確認の後に呼ぶ)。触れなかった毛も範囲に残った毛なので、
## 取りこぼしの表示の分母は範囲の全部の本数にする
func _use_sweep_tool_on_target(
	tool_def: Dictionary,
	owned: OwnedTool,
	target: Dictionary,
	hair_ids: PackedInt32Array,
	result: Dictionary,
	new_consumable: bool,
	rolled_band: bool,
) -> void:
	var tool_id: StringName = tool_def["id"]
	var surface_def: MansionLayout.SurfaceDef = _world.get_surface_def(target["surface_index"])
	var hair_field: Node3D = _world.get_hair_field()
	var ratio: float = ToolRulesScript.miss_ratio(tool_id, owned.level, surface_def.surface_type)
	var counts_by_color: Dictionary = {}
	var removed_ids: PackedInt32Array = PackedInt32Array()
	for hair_id: int in hair_ids.slice(
		0, ToolRulesScript.touchable_count(hair_ids.size(), int(tool_def["max_hairs"]))
	):
		if ToolRulesScript.is_missed(_rng.randf(), ratio):
			continue
		var color_id: StringName = _world.get_hair_color_id(hair_id)
		counts_by_color[color_id] = int(counts_by_color.get(color_id, 0)) + 1
		removed_ids.append(hair_id)
	var removed: int = _game_state.apply_tool_sweep(
		tool_id, {surface_def.surface_id: counts_by_color}, new_consumable
	)
	if removed < 0:
		result["message"] = "%s をかけられない" % tool_def["name"]
		return
	if _stroking:
		for hair_id: int in hair_ids:
			var key := HairFieldScript.hair_key(hair_field, hair_id)
			if not _stroke_remaining.has(key):
				_stroke_remaining[key] = true
				_stroke_in_range += 1
	var points: PackedVector3Array = []
	var colors: PackedColorArray = []
	var sizes: PackedVector2Array = []
	for hair_id: int in removed_ids:
		var hair: Transform3D = hair_field.get_hair_transform(hair_id)
		points.append(hair.origin)
		sizes.append(Vector2(hair.basis.x.length(), hair.basis.z.length()))
		colors.append(hair_field.get_hair_color(hair_id))
		hair_field.remove_hair(hair_id)
	_game_state.requests.apply_tool(
		tool_id,
		_game_state.requests.items_in_reach(target["point"], float(tool_def["radius_m"])),
	)
	if _stroking:
		for key: Vector2i in _stroke_remaining.keys():
			if not hair_field.has_hair(key.x) or HairFieldScript.hair_key(hair_field, key.x) != key:
				_stroke_remaining.erase(key)
	held_view.collect_hairs(points, colors, new_consumable and ToolRulesScript.rolls(tool_id), sizes)
	if not rolled_band:
		_show_trace(target["point"], surface_def, float(tool_def["radius_m"]))
	_finish_result(tool_def, result, hair_ids.size(), removed, "")
	result["hair_ids"] = hair_ids


## 部屋ごとにかける道具 (吸引車・粘着シート) を今いる部屋にかける。粘着シートは床一面にシートを敷いた跡を残す
func _use_room_tool(tool_def: Dictionary, result: Dictionary) -> void:
	var tool_id: StringName = tool_def["id"]
	var owned: OwnedTool = _game_state.find_owned_tool(tool_id)
	if not ToolRulesScript.can_use(tool_id, owned.consumable_count):
		result["message"] = ToolRulesScript.consumable_empty_message(tool_id)
		return
	var room: MansionLayout.RoomDef = current_room()
	if room == null:
		result["message"] = "%s は部屋の中で使う" % tool_def["name"]
		return
	var collect_linen: bool = (
		tool_id == ToolCatalogScript.TOOL_LINEN_MACHINE
		and _game_state.find_owned_tool(ToolCatalogScript.TOOL_WAGON) != null
	)
	var plan: Dictionary = plan_room_removal(
		_world, room.room_id, tool_id, owned.level, _rng, collect_linen
	)
	var removed: int = _game_state.apply_tool_sweep(tool_id, plan["counts_by_surface"])
	if removed < 0:
		result["message"] = "%s をかけられない" % tool_def["name"]
		return
	apply_room_removal(_world, plan)
	_game_state.requests.apply_tool(
		tool_id, _game_state.requests.items_on_surfaces(plan["counts_by_surface"].keys())
	)
	if tool_def["kind"] == ToolCatalogScript.KIND_SHEET:
		_show_sheet_trace(room)
	_finish_result(tool_def, result, int(plan["in_range"]), removed,
		"全客室" if collect_linen else room.display_name)


## 道具を使えた結果と文言を result に入れる。動作音を持つ道具は空振りでも鳴り、ほかの道具は取れた時だけ鳴る
func _finish_result(
	tool_def: Dictionary, result: Dictionary, in_range: int, removed: int, room_name: String
) -> void:
	result["used"] = true
	result["in_range"] = in_range
	result["removed"] = removed
	result["missed"] = in_range - removed
	result["message"] = ToolRulesScript.sweep_message(
		(
			"%s (%s)" % [tool_def["name"], room_name]
			if not room_name.is_empty()
			else str(tool_def["name"])
		),
		"範囲",
		in_range,
		removed,
		in_range - removed,
	)
	match tool_def["id"]:
		ToolCatalogScript.TOOL_TWEEZERS:
			_play_sfx(AudioCatalog.SFX_PINCH)
		ToolCatalogScript.TOOL_PACKING_TAPE:
			_play_sfx(AudioCatalog.SFX_PEEL)
		ToolCatalogScript.TOOL_RUBBER_GLOVE:
			_play_sfx(AudioCatalog.SFX_SCRUB)
		ToolCatalogScript.TOOL_VACUUM:
			_play_sfx(AudioCatalog.SFX_SUCTION)
		_:
			if removed > 0:
				_play_sfx(AudioCatalog.SFX_PLUCK_HAIR)


## 指定した出来事の効果音を鳴らす
func _play_sfx(event: String) -> void:
	var audio_manager: AudioManagerScript = (
		AudioManagerScript.resolve(get_tree()) as AudioManagerScript
	)
	if audio_manager != null:
		audio_manager.play_sfx(event)


## カメラがいる部屋を返す (どの部屋の中にもいなければ null)
func current_room() -> MansionLayout.RoomDef:
	if _game_state == null or _camera == null:
		return null
	return LookPrototypeRoomScript.room_at(_game_state.current_layout, _camera.global_position)


## 部屋ごとにかける道具 (吸引車・粘着シート・アンドロイド) を部屋 room_id に 1 回かけた時に取る毛を、HairField から抽選する。
## 道具がかかる表面 (ToolRules.covers_surface) ごとに、ToolRules.touchable_count の本数 (表面 1 つあたり max_hairs まで、
## 最後の 1 本は残す) を取りこぼしの割合で抽選する。描いている毛から先に MAX_DRAWN_PER_SURFACE 本まで取り、
## 残りを埋もれた毛 (系統は埋もれた毛の本数に比例した抽選) から取る。HairField と GameState は変えない。
## 戻り値は {"counts_by_surface": surface_id -> {color -> 本数}, "removed_ids": 取る描いている毛 ID,
## "buried_by_surface": 表面の添字 -> 取る埋もれた毛の HairColorGroup ごとの本数, "in_range": かかった表面の本数}。
## HairField へは apply_room_removal で反映する
static func plan_room_removal(
	world: MansionWorld,
	room_id: StringName,
	tool_id: StringName,
	level: int,
	rng: RandomNumberGenerator,
	collect_linen: bool = false,
) -> Dictionary:
	var counts_by_surface: Dictionary = {}
	var removed_ids: PackedInt32Array = PackedInt32Array()
	var buried_by_surface: Dictionary = {}
	var in_range: int = 0
	var hair_field: Node3D = world.get_hair_field()
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	if hair_field == null or tool_def.is_empty():
		return {
			"counts_by_surface": counts_by_surface,
			"removed_ids": removed_ids,
			"buried_by_surface": buried_by_surface,
			"in_range": 0,
		}
	for surface_index: int in range(hair_field.get_surface_count()):
		var surface_def: MansionLayout.SurfaceDef = world.get_surface_def(surface_index)
		if (
			surface_def == null
			or (surface_def.room_id != room_id and not collect_linen)
			or not ToolRulesScript.covers_surface(tool_id, surface_def.surface_type)
		):
			continue
		var on_surface: int = hair_field.get_surface_remaining_count(surface_index)
		in_range += on_surface
		var ratio: float = ToolRulesScript.miss_ratio(tool_id, level, surface_def.surface_type)
		var counts_by_color: Dictionary = {}
		var surface_drawn_count: int = hair_field.get_surface_visible_instance_count(surface_index)
		var buried_left: PackedInt32Array = HairFieldScript.buried_group_counts(hair_field, surface_index)
		var touched: int = ToolRulesScript.touchable_count(on_surface, int(tool_def["max_hairs"]))
		# 1 本ずつ消す描いている毛は MAX_DRAWN_PER_SURFACE 本までにし、残りは埋もれた毛から取る。埋もれた毛で足りない分は
		# 描いている毛から取る
		var drawn_touched: int = mini(touched, maxi(
			mini(surface_drawn_count, MAX_DRAWN_PER_SURFACE), touched - (on_surface - surface_drawn_count)
		))
		for slot: int in range(drawn_touched):
			if ToolRulesScript.is_missed(rng.randf(), ratio):
				continue
			var hair_id: int = hair_field.get_hair_id_at_slot(surface_index, slot)
			var color_id: StringName = world.get_hair_color_id(hair_id)
			counts_by_color[color_id] = int(counts_by_color.get(color_id, 0)) + 1
			removed_ids.append(hair_id)
		var buried_taken: PackedInt32Array = ToolRulesScript.split_by_group(
			buried_left, ToolRulesScript.roll_count(touched - drawn_touched, 1.0 - ratio, rng), rng
		)
		for group: int in range(buried_taken.size()):
			if buried_taken[group] > 0:
				var buried_color: StringName = SurfaceHairScript.STANDARD_COLORS[group]
				counts_by_color[buried_color] = (
					int(counts_by_color.get(buried_color, 0)) + buried_taken[group]
				)
		counts_by_surface[surface_def.surface_id] = counts_by_color
		buried_by_surface[surface_index] = buried_taken
	return {
		"counts_by_surface": counts_by_surface,
		"removed_ids": removed_ids,
		"buried_by_surface": buried_by_surface,
		"in_range": in_range,
	}


## plan_room_removal の結果 plan の毛 (描いている毛と埋もれた毛) を world の HairField から消す
## (GameState に同じ本数を反映した後に呼ぶ)
static func apply_room_removal(world: MansionWorld, plan: Dictionary) -> void:
	var hair_field: Node3D = world.get_hair_field()
	# 埋もれた毛を先に消す (描いている毛を先に消すと、描き足しが計画した埋もれた毛を使ってしまい、消し切れずに残るため)
	var buried_by_surface: Dictionary = plan["buried_by_surface"]
	for surface_index: int in buried_by_surface:
		var taken: PackedInt32Array = buried_by_surface[surface_index]
		for group: int in range(taken.size()):
			HairFieldScript.remove_buried_hairs(hair_field, surface_index, group, taken[group])
	for hair_id: int in plan["removed_ids"]:
		hair_field.remove_hair(hair_id)


## 道具をかけた表面に半透明の跡を残す。テープは押し当てた長方形、ほかの道具は円で範囲を示す
func _show_trace(point: Vector3, surface_def: MansionLayout.SurfaceDef, radius: float) -> void:
	if get_trace() != null:
		_trace.queue_free()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	# 厚みは浮かせる距離 (TRACE_LIFT_M) より薄くし、跡が毛の根元を隠さない。分割数は半径 0.5 m (掃除機) でも
	# 縁の角が目立たない数
	disc.height = 0.002
	disc.radial_segments = 32
	disc.material = _get_trace_material()
	_trace = MeshInstance3D.new()
	_trace.name = "ToolTrace"
	if _selected_tool_id == ToolCatalogScript.TOOL_PACKING_TAPE:
		var imprint: BoxMesh = BoxMesh.new()
		imprint.size = Vector3(radius * 1.3, disc.height, radius * 1.5)
		imprint.material = disc.material
		_trace.mesh = imprint
	else:
		_trace.mesh = disc
	_trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(_trace)
	var basis: Basis = surface_def.basis.orthonormalized()
	_trace.global_transform = Transform3D(basis, point + basis.y * TRACE_LIFT_M)


## 転がした帯 (from から to まで、道具の半径の 2 倍の幅) の跡を、押し始めの跡の円盤の子に足す。
## 1 回の転がしの跡は 1 つの円盤の下にまとめ、次に道具をかけた時にまとめて消える
func _add_trace_band(from: Vector3, to: Vector3, surface_index: int, tool_def: Dictionary) -> void:
	if get_trace() == null or from.distance_to(to) <= 0.0:
		return
	var normal: Vector3 = _world.get_surface_def(surface_index).basis.orthonormalized().y
	var along: Vector3 = (to - from).normalized()
	var band_mesh: PlaneMesh = PlaneMesh.new()
	band_mesh.size = Vector2(float(tool_def["radius_m"]) * 2.0, from.distance_to(to))
	band_mesh.material = _get_trace_material()
	var band: MeshInstance3D = MeshInstance3D.new()
	band.name = "TraceBand"
	band.mesh = band_mesh
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trace.add_child(band)
	band.global_transform = Transform3D(
		Basis(normal.cross(along), normal, along), (from + to) * 0.5 + normal * TRACE_LIFT_M
	)


## 跡の円盤と帯の材質を返す
func _get_trace_material() -> StandardMaterial3D:
	if _trace_material == null:
		_trace_material = _make_unshaded_material(TRACE_COLOR)
		_trace_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trace_material.albedo_color = (
		TRACE_COLOR if ToolRulesScript.rolls(_selected_tool_id) else CONTACT_TRACE_COLOR
	)
	return _trace_material


## 明かりに左右されない、裏からも見える色 color の材質
static func _make_unshaded_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## 粘着シートを敷いた部屋の床一面に、半透明のシートを出す (前の跡は消す)。取りこぼした毛はシートの上に残って見える。
## シートの形は次のフレームに組み立て、毛を取る処理と同じフレームに重ねて画面の止まる時間を延ばさない
func _show_sheet_trace(room: MansionLayout.RoomDef) -> void:
	if get_trace() != null:
		_trace.queue_free()
	var trace: MeshInstance3D = MeshInstance3D.new()
	trace.name = "AdhesiveSheet"
	trace.position = room.center
	_trace = trace
	_world.add_child(trace)
	await get_tree().process_frame
	# 待つ間に、別の道具の跡や建物の作り直しで消えていることがある
	if not is_instance_valid(trace) or trace.is_queued_for_deletion():
		return
	var size: Vector2 = Vector2(room.size.x, room.size.z)
	var area: Rect2 = Rect2(Vector2(room.center.x, room.center.z) - size * 0.5, size)
	# 屋敷の全部の面を頂点ごとにたどらないよう、部屋に掛かる毛の層だけを先に選ぶ
	var layers: Array[FloorFur] = []
	for fur: Node in _world.get_hair_field().find_children("*", "MeshInstance3D", true, false):
		if fur is FloorFur and fur.visible and fur.overlaps(area):
			layers.append(fur)
	trace.add_child(BigToolModelsScript.build_floor_sheet(room, _highest_layer.bind(layers)))


## 粘着シートの格子の頂点 point (ワールド座標) に接する四角の中で、床の毛の層 layers がいちばん高い所の高さ (m)。
## どの層も無い所は 0
static func _highest_layer(point: Vector3, layers: Array[FloorFur]) -> float:
	var height: float = 0.0
	for layer: FloorFur in layers:
		height = maxf(height, layer.highest_within(point, BigToolModelsScript.SHEET_GRID_M))
	return height


## 道具の表示名を返す
static func _tool_name(tool_id: StringName) -> String:
	return str(ToolCatalogScript.find_tool(tool_id).get("name", ""))
