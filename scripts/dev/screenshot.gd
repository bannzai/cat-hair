extends SceneTree
## 実際の描画で代表画面を撮影する (headless では描画されないため、Makefile の screenshot target が
## --headless なしで起動する)。撮影した PNG は tmp/screenshot-<名前>.png に保存し、失敗したら quit(1) で終わる。
## 全部の撮影を終えたら「screenshot OK」の行を出して quit(0) する (Makefile はこの行と PNG の存在で判定する)。
## 画面や状態を増やす時は _capture_scenes() に撮影を足す。

## AudioManager / GameState 準備・後始末を借りる検証の土台
const HeadlessCheck := preload("res://scripts/dev/headless_check.gd")
## 床・布・買取業者に対する入力と撮影。
const ScreenshotInteractions := preload("res://scripts/dev/screenshot_interactions.gd")
## 撮影するメインシーン
const MAIN_SCENE: PackedScene = preload(HeadlessCheck.MAIN_SCENE_PATH)
## メインシーンのノードパス定数参照用
const MainScript := preload("res://scripts/main.gd")
## 音声管理ノード (AUDIO_RELEASE_TIME_SEC の単一の正と型解決用)
const AudioManagerScript := preload("res://scripts/audio/audio_manager.gd")
## JSON 保存ストレージスクリプト
const SaveStorageScript := preload("res://scripts/state/save_storage.gd")
## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 状態管理 autoload スクリプト (買う物の種類の定数を使う)
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 猫・人物・形を自作した物の寄りの撮影
const ScreenshotProps := preload("res://scripts/dev/screenshot_props.gd")
## 大型の道具の撮影
const ScreenshotBigTools := preload("res://scripts/dev/screenshot_big_tools.gd")
## 住人の依頼の場面の撮影
const ScreenshotRequests := preload("res://scripts/dev/screenshot_requests.gd")
## 手に持つ道具ごとの、選んだ直後と使った直後の撮影
const ScreenshotHeldTools := preload("res://scripts/dev/screenshot_held_tools.gd")
## 撮影で、見たい所との間に家具を挟まずに立つ所を選ぶ手順
const ViewPointScript := preload("res://scripts/dev/view_point.gd")
## 掃除ロボットの部屋の探し方 (猫がいる部屋を引く)
const RobotRulesScript := preload("res://scripts/automation/robot_rules.gd")
## 撮影する猫の胴体の高さ
const CatRulesScript := preload("res://scripts/automation/cat_rules.gd")
## 猫が今立ち止まっている所の添字
const RouteClockScript := preload("res://scripts/automation/route_clock.gd")
## 道具をかけた跡を撮る時の取りこぼしの抽選の乱数のシード (撮る絵を毎回同じにする)
const TOOL_TRACE_RNG_SEED: int = 20261126
## 道具をかけた跡を撮る所に要る、粘着ローラーの半径の中の毛の本数 (取りこぼした毛が跡の中に見える本数)
const TOOL_TRACE_MIN_HAIRS: int = 6
## 掃除ロボットが毛を取った跡を撮る前に時計を進める刻みの秒数 (掃除ロボットの位置に合わせて毛が消えるよう、
## 部屋の中の輪を 1 周する 9 秒より十分細かくする)
const ROBOT_TRACE_STEP_SECONDS: float = 0.25
## 掃除ロボットが毛を取った跡を撮る前に時計を進める回数 (0.25 秒 × 60 = 15 秒。部屋に留まる 20 秒の内に収まり、
## 輪を 1 周以上走った跡が残る長さ)
const ROBOT_TRACE_STEPS: int = 60
## 全部の掃除ロボットが離れて写る時刻を探す秒数の上限。4 台が部屋の中の道順を何周もする長さ
const ALL_ROBOTS_WAIT_SECONDS: int = 600
## 掃除ロボットを撮る時に、掃除ロボットから立つ位置までの水平距離 (m。掃除ロボットと周りの床の毛が画面に収まる距離)
const ROBOT_VIEW_DISTANCE_M: float = 1.3
## 猫を撮る時に、猫から立つ位置までの水平距離 (m。猫の体と名札が画面に収まる距離)
const CAT_VIEW_DISTANCE_M: float = 1.4

## fps と 1 フレームの時間の表示を出してから撮るまで待つ実時間 (ms)。fps は 1 秒ごとにしか更新されない
## (Godot の Performance.TIME_FPS の説明) ため、1 回目の更新と、その後の表示の描き直し
## (PerfOverlay.REFRESH_INTERVAL_SECONDS ごと) が済む長さ
const PERF_OVERLAY_WAIT_MSEC: int = 1500
## 開発者向け調整値データ型スクリプト (見た目の試作の撮影で毛の本数を変える)
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")
## 住人全員をご機嫌にする処理 (次の建物へ進める道具を買う画面を撮る)
const SelfcheckNextBuildingScript := preload("res://scripts/dev/selfcheck_next_building.gd")
## 部屋の毛の本数と住人の機嫌を決めた値にする処理 (住人の機嫌の一覧を撮る)
const IntegrationResidentMoodScript := preload("res://scripts/dev/integration_resident_mood.gd")

## screenshot 専用のセーブパス
const TEST_SAVE_PATH: String = "user://screenshot_save_data.json"
## 部屋に入った直後と自動化の絵で見下ろす角度 (rad)。床と家具の上の毛が画面の下半分を占める角度
const LOOK_OVERVIEW_PITCH: float = -0.45
## 2 部屋目以降を撮る時の見下ろす角度 (rad)。壁の飾り・天井の灯り・床のカーペットが 1 枚に入る角度
const ROOM_VIEW_PITCH: float = -0.12
## 2 部屋目以降を撮る時に、部屋の中心から隅へ寄って立つ距離 (部屋の幅に対する比率)
const ROOM_VIEW_CORNER_RATIO: float = 0.38


## tree の準備が終わってから _run() を始める (シーンの追加は _initialize() の後でないとできない)
func _initialize() -> void:
	_run.call_deferred()


## フレームを進めながら撮影するため、同じ実行中に重ねて呼び出さない
func _run() -> void:
	var settings_path: String = ProjectSettings.globalize_path(
		"res://tmp/screenshot-audio-settings.cfg"
	)
	var audio_handle: Dictionary = HeadlessCheck.prepare_audio_manager(self, settings_path)

	var ok: bool = await _capture_scenes()
	(audio_handle["manager"] as AudioManagerScript).stop_all()
	await HeadlessCheck.wait_audio_release(self)
	HeadlessCheck.cleanup_audio_manager(self, audio_handle, settings_path)
	if ok:
		print("screenshot OK")
		quit(0)
	else:
		quit(1)


## 撮影する画面の並び。失敗した撮影は false を返し呼び出し側で後始末して quit(1) する
func _capture_scenes() -> bool:
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)
	var state_handle: Dictionary = HeadlessCheck.acquire_game_state(root, TEST_SAVE_PATH)
	var game_state: Node = state_handle["node"]
	var created_state: bool = state_handle["created"]

	var main: Node3D = MAIN_SCENE.instantiate()
	main.auto_advance_automation = false
	root.add_child(main)
	current_scene = main

	# 最初の撮影だけ、フォントの読み込みと最初の描画を時間で待つ。0.3 秒は bannzai/goki-hunter の撮影から引き継いだ値で、
	# CI の llvmpipe でこの画面が描画し終わることを PR #1 の artifact で確かめた (下限は測っていない)
	await create_timer(0.3).timeout
	if not await _capture("tmp/screenshot-title.png"):
		_cleanup(main, game_state, created_state)
		return false

	# 音声設定画面を開いた状態
	var settings_button: Button = main.get_node_or_null(MainScript.SETTINGS_BUTTON_PATH)
	if settings_button != null:
		settings_button.pressed.emit()
	if not await _capture("tmp/screenshot-settings.png"):
		_cleanup(main, game_state, created_state)
		return false

	if not await _capture_intro(main):
		_cleanup(main, game_state, created_state)
		return false

	# 屋敷の中の一人称プレイ画面・毛を取る前後・図鑑・開発者向け調整画面
	var mansion_error: String = await _capture_mansion_scenes(main)
	if not mansion_error.is_empty():
		push_error("screenshot FAIL: " + mansion_error)
		_cleanup(main, game_state, created_state)
		return false

	# 描画付き環境 (非 headless) でのマウス捕捉・捕捉中視点移動・Esc 解放・F1 解放を検証し、
	# 見た目の試作 (issue #19) の 3 つの状態を撮る (マウスの検証は既定の毛の本数で行うため、本数を増やす撮影を後にする)
	var ok: bool = await _verify_windowed_mouse_capture(main)
	if ok:
		ok = await _capture_look_prototype(main, game_state)
	if ok:
		ok = await _capture_next_building(main, game_state)
	if ok:
		ok = await preload("res://scripts/dev/screenshot_floor_piles.gd").capture(self, main, _capture)
	if ok:
		var error: String = await preload("res://scripts/dev/hair_comparison_check.gd").run(
			self, main, TEST_SAVE_PATH, _capture)
		ok = error.is_empty()
		if not ok:
			push_error("screenshot FAIL: " + error)
	_cleanup(main, game_state, created_state)
	return ok


## 見た目の試作の部屋を、部屋に入った直後・床の毛を取った直後・自動化が進んだ後の 3 つの状態で撮る。
## 毛の本数を新しく始めた屋敷と同じ既定の本数 (MansionTuning の既定値) にして屋敷を作り直す (保存はしない)。撮れたら true
func _capture_look_prototype(main: Node3D, game_state: Node) -> bool:
	# マウスの検証が開いた開発者画面を閉じ、屋敷を歩いている時の画面にする
	main.close_dev_panel()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	game_state.apply_tuning_and_rebuild(MansionTuningScript.new(), false)
	var layout: MansionLayout = game_state.current_layout
	var player: FirstPersonPlayer = main.get_node("Player")
	var look_room: LookPrototypeRoom = main.look_room

	player.set_spawn(layout.spawn_position, layout.spawn_yaw)
	await physics_frame
	set_pitch(player, LOOK_OVERVIEW_PITCH)
	if not await _capture("tmp/screenshot-look-enter.png") or not await _capture_other_rooms(
		main, "tmp/screenshot-look-room"
	):
		return false

	if await HandAim.aim_at_floor_hair(self, main) < 0 or not look_room.is_prototype_active():
		push_error("look prototype FAIL: 試作の部屋の床の毛を狙えない")
		return false
	if main.hand.pluck_at(main.hand.aim_target()) != 1:
		return false
	if not await _capture_frozen(main, "tmp/screenshot-look-picked.png"):
		return false

	player.set_spawn(layout.spawn_position, layout.spawn_yaw)
	await physics_frame
	set_pitch(player, LOOK_OVERVIEW_PITCH)
	if look_room.show_automation_props(main.mansion_world.get_hair_field()) <= 0:
		push_error("look prototype FAIL: 掃除ロボットの帯で毛が 1 本も消えていない")
		return false
	return await _capture("tmp/screenshot-look-automation.png")


## 道具を買う画面の「次の建物へ進む」を押した直後の、ホテル の画面を撮る。
## 撮った後は成績を消して最初の屋敷に戻す (屋敷の組み直しは呼び出し側が行う。どちらも保存はしない)。撮れたら true
func _capture_next_building(main: Node3D, game_state: Node) -> bool:
	var override_before: bool = game_state.launched_with_cmdline_override
	game_state.launched_with_cmdline_override = true
	SelfcheckNextBuildingScript.make_everyone_happy(game_state)
	main.open_tool_shop()
	main.tool_shop_panel.get_advance_button().pressed.emit()
	game_state.launched_with_cmdline_override = override_before
	if game_state.save_data.building_records.size() != 1:
		push_error("screenshot FAIL: 道具を買う画面から次の建物へ進めない")
		return false
	await physics_frame
	set_pitch(main.player, LOOK_OVERVIEW_PITCH)
	await process_frame
	var ok: bool = await _capture_frozen(main, "tmp/screenshot-next-building.png")
	game_state.launched_with_cmdline_override = true
	if ok:
		ok = await _capture_remaining_buildings(main, game_state)
	game_state.launched_with_cmdline_override = override_before
	game_state.save_data.building_records.clear()
	return ok


## 実際に次の建物へ進んで、入り口と専用の道具と結末を撮る
func _capture_remaining_buildings(main: Node3D, state: Node) -> bool:
	main.play_guide.set_controls_guide_open(false)
	# 到着の知らせは直前の撮影に残し、別の場所の景色には重ねない。
	main._process(MainScript.ADVANCE_POPUP_SECONDS)
	for id: StringName in [&"hotel", &"cat_island", &"city"]:
		if id != &"hotel":
			SelfcheckNextBuildingScript.make_everyone_happy(state)
			if state.next_building.advance() == null:
				return false
		if (
			not await _capture_local_objects(main, state.current_layout)
			or id == &"hotel" and not await _capture_resident_moods(main, state)
		):
			return false
		state.save_data.building_progress.money = SelfcheckNextBuildingScript.PLENTY_OF_MONEY
		main.open_tool_shop()
		await process_frame
		var last: StringName = &""
		for tool: Dictionary in ToolCatalogScript.TOOLS:
			if tool.get("building", &"") == id:
				last = tool["id"]
				main.tool_shop_panel.get_tool_button(last).pressed.emit()
		await process_frame
		main.tool_shop_panel.scroll_to_tool(last)
		if not await _capture("tmp/screenshot-%s-shop.png" % id):
			return false
		main.close_tool_shop()
		if not await _capture_local_tools(main, id):
			return false
	SelfcheckNextBuildingScript.make_everyone_happy(state)
	await process_frame
	await process_frame
	if not main.ending.visible or not await _capture("tmp/screenshot-ending.png"):
		return false
	var close := InputEventKey.new()
	close.physical_keycode = KEY_ESCAPE
	close.pressed = true
	Input.parse_input_event(close)
	await process_frame
	close = close.duplicate()
	close.pressed = false
	Input.parse_input_event(close)
	await process_frame
	return not main.ending.visible


## ホテルの 6 部屋を、ご機嫌・待てばご機嫌・片付け不足の 3 つの状態に 2 部屋ずつ分け、部屋に入った知らせが消えた後の
## 住人の機嫌の一覧と、道具を買う画面を撮る。撮った後は毛と機嫌を元に戻す。撮れたら true
func _capture_resident_moods(main: Node3D, state: Node) -> bool:
	var progress: BuildingProgress = state.save_data.building_progress
	var moods_before: Dictionary = progress.resident_moods.duplicate()
	var hairs_before: Dictionary = {}
	for surface: SurfaceHair in progress.surface_hairs:
		hairs_before[surface] = surface.hair_counts.duplicate()
	var rooms: Array[MansionLayout.RoomDef] = state.current_layout.rooms
	for index: int in range(rooms.size()):
		var initial: int = state.get_room_status(rooms[index].room_id)["initial_hair_count"]
		# 残りの毛の割合と機嫌: 待てばご機嫌・片付け不足・ご機嫌の順に繰り返す
		IntegrationResidentMoodScript.set_room(
			state, rooms[index].room_id,
			roundi(initial * [0.05, 0.6, 0.02][index % 3]), [0.62, 0.45, 0.93][index % 3]
		)
	main._rebuild_world_from_state()
	main.resident_mood_panel.is_open = true
	await physics_frame
	set_pitch(main.player, LOOK_OVERVIEW_PITCH)
	await process_frame
	await process_frame
	main.notices._process(HudNotices.ROOM_STATUS_SECONDS)
	var ok: bool = await _capture_frozen(main, "tmp/screenshot-hotel-resident-mood.png")
	if ok:
		main.open_tool_shop()
		ok = await _capture("tmp/screenshot-hotel-resident-mood-shop.png")
		main.close_tool_shop()
	main.resident_mood_panel.is_open = false
	for surface: SurfaceHair in hairs_before:
		surface.hair_counts = hairs_before[surface]
	progress.resident_moods = moods_before
	main._rebuild_world_from_state()
	return ok


## 入口で見える三つの物を、毛と輪郭を一緒に見られる斜め前から撮る。
func _capture_local_objects(main: Node3D, layout: MansionLayout) -> bool:
	var player: FirstPersonPlayer = main.player
	await physics_frame
	set_pitch(player, -0.15)
	await process_frame
	if not await _capture_frozen(main, "tmp/screenshot-%s.png" % layout.building_id):
		return false
	main.requests.toggle_panel()
	var ok: bool = main.requests.panel.visible and await _capture_frozen(
		main, "tmp/screenshot-%s-requests.png" % layout.building_id)
	main.requests.toggle_panel()
	if not ok:
		return false
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.room_id != layout.rooms[0].room_id:
			continue
		var offset: Vector3
		match obj.object_kind:
			MansionLayout.OBJECT_SOFA: offset = Vector3(0.65, 0, 1.45)
			MansionLayout.OBJECT_TABLE: offset = Vector3(-0.48, 0, 1.35)
			MansionLayout.OBJECT_SUIT_RACK: offset = Vector3(-0.4, 0, 1.15)
			_: continue
		player.set_spawn(obj.position * Vector3(1, 0, 1)
			+ offset.rotated(Vector3.UP, obj.rotation_y), 0.0)
		await physics_frame
		player.look_at_point(obj.position + Vector3.UP * obj.size.y * 0.66)
		var path: String = "tmp/screenshot-%s-%s.png" % [layout.building_id, obj.object_kind]
		if not await _capture_frozen(main, path):
			return false
	if layout.building_id == &"hotel":
		if not await _capture_other_rooms(main, "tmp/screenshot-hotel-room"):
			return false
	else:
		# 入った時に見えない背中側の遠景
		player.set_spawn(layout.rooms[0].center, layout.spawn_yaw + PI)
		await physics_frame
		set_pitch(player, 0.12)
		if not await _capture_frozen(main, "tmp/screenshot-%s-scenery.png" % layout.building_id):
			return false
	player.set_spawn(layout.spawn_position, layout.spawn_yaw)
	set_pitch(player, -0.15)
	return true


## 専用の道具の手元や運転席、ホテルでは買取業者のそばの機械とワゴン、街ではヘリで吊る巨大な粘着ローラーを使った直後も撮る
func _capture_local_tools(main: Node3D, id: StringName) -> bool:
	if id == &"city":
		var state: Node = main.get_game_state()
		for tool_id: StringName in ToolCatalogScript.selectable_tool_ids():
			if ToolCatalogScript.available(ToolCatalogScript.find_tool(tool_id), id):
				if not main.tools.owns_tool(tool_id):
					state.purchase(GameStateScript.PURCHASE_TOOL, tool_id)
		main.tool_menu_panel.open()
		if not await _capture("tmp/screenshot-city-menu.png"):
			return false
		main.tool_menu_panel.close()
	for tool: Dictionary in ToolCatalogScript.TOOLS:
		if tool.get("building", &"") != id or tool["kind"] == ToolCatalogScript.KIND_TRANSPORT:
			continue
		if not main.tools.select_tool(tool["id"]):
			return false
		if id == &"hotel":
			var laundry: Node3D = main.big_tools.get_models_root().get_node("Laundry")
			var center: Vector3 = laundry.global_position + Vector3(0, 0, -0.55)
			main.player.set_spawn(center + Vector3.RIGHT * 2.5, 0.0)
			await physics_frame
			main.player.look_at_point(center + Vector3.UP * 0.77)
		if not await _capture("tmp/screenshot-%s-%s.png" % [id, tool["id"]]):
			return false
		if tool["id"] == ToolCatalogScript.TOOL_SKY_ROLLER:
			main.tools.set_rng_seed(TOOL_TRACE_RNG_SEED)
			if (
				int(main.tools.use_selected_tool()["removed"]) <= 0
				or not await _capture("tmp/screenshot-%s-%s-used.png" % [id, tool["id"]])
			):
				return false
	if id == &"city":
		var failure: String = await ScreenshotBigTools.capture_dump_trucks(self, main)
		if not failure.is_empty():
			printerr("ダンプカーの撮影に失敗: ", failure)
			return false
	return true


## 2 部屋目以降を、窓と主役の飾りの壁が両方見える隅から <prefix>-<番号>.png に撮る (見た目を全部の部屋に
## 重ねたことを確かめる)。部屋の中で見た目の環境が切り替わらない時と、保存できない時は false
func _capture_other_rooms(main: Node3D, prefix: String) -> bool:
	var layout: MansionLayout = main.get_game_state().current_layout
	var player: FirstPersonPlayer = main.get_node("Player")
	for room_index: int in range(1, layout.rooms.size()):
		var room: MansionLayout.RoomDef = layout.rooms[room_index]
		var corner: Vector3 = _room_view_direction(room, main.look_room) * room.size.x
		player.set_spawn(room.center + corner * ROOM_VIEW_CORNER_RATIO, 0.0)
		await physics_frame
		player.look_at_point(room.center)
		set_pitch(player, ROOM_VIEW_PITCH)
		await process_frame
		if not main.look_room.is_prototype_active():
			push_error("look FAIL: %d 部屋目の中で見た目の環境が切り替わらない" % (room_index + 1))
			return false
		if not await _capture("%s-%d.png" % [prefix, room_index + 1]):
			return false
	return true


## 部屋 room の中心から、窓の壁と主役の飾りの壁の両方の反対側の隅へ向かう向き (成分は -1 か 1)
static func _room_view_direction(room: MansionLayout.RoomDef, look_room: Node3D) -> Vector3:
	var window_inward: Vector3 = MansionDecor.INWARD[LookPrototypeRoom.window_wall_side(room)]
	var content: Node = look_room.get_node("PrototypeContent/%s" % String(room.room_id))
	var feature: Node3D = content.find_children("Feature", "MeshInstance3D", true, false)[0]
	return window_inward + feature.global_basis.z


## プレイヤーの見下ろす角度を pitch (rad) にする
static func set_pitch(player: FirstPersonPlayer, pitch: float) -> void:
	player.apply_look_delta(Vector2(0.0, (player.get_pitch() - pitch) / player.mouse_sensitivity))


## 非 headless 描画環境で左クリック捕捉 → 捕捉中マウス移動 → Esc 解放 → 開発者画面解放を検証する
func _verify_windowed_mouse_capture(main: Node3D) -> bool:
	main.close_dev_panel()
	await process_frame

	var player: FirstPersonPlayer = main.get_node("Player")
	player.allow_uncaptured_look = false
	var click_event: InputEventMouseButton = InputEventMouseButton.new()
	click_event.button_index = MOUSE_BUTTON_LEFT
	click_event.pressed = true
	Input.parse_input_event(click_event)
	await process_frame

	if not await _verify_captured_and_capture_hint(main):
		return false

	var yaw_before: float = player.rotation.y
	var motion_event: InputEventMouseMotion = InputEventMouseMotion.new()
	motion_event.relative = Vector2(36.0, -18.0)
	Input.parse_input_event(motion_event)
	await process_frame

	if is_equal_approx(player.rotation.y, yaw_before):
		push_error("windowed mouse check FAIL: マウス捕捉中の視点移動でヨー角が変わらない")
		return false

	var esc_event: InputEventKey = InputEventKey.new()
	esc_event.physical_keycode = KEY_ESCAPE
	esc_event.pressed = true
	Input.parse_input_event(esc_event)
	await process_frame

	if Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
		push_error("windowed mouse check FAIL: Esc キーで MOUSE_MODE_VISIBLE に戻らない")
		return false

	# 再度捕捉した状態から開発者調整画面を開くと MOUSE_MODE_VISIBLE に解放されることも検証
	Input.parse_input_event(click_event)
	await process_frame
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		push_error("windowed mouse check FAIL: 再クリックで MOUSE_MODE_CAPTURED にならない")
		return false
	main.open_dev_panel()
	await process_frame
	if Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
		push_error("windowed mouse check FAIL: 開発者画面を開いても MOUSE_MODE_VISIBLE に戻らない")
		return false
	return true


## 左クリックでマウスが取られたことを確かめ、取られている間の左下のマウスを放すキーの案内を撮る
## (PlayGuideHud が毎フレームマウスの状態に合わせるため、メインシーンの処理を止めずに撮る)。どれもできたら true
func _verify_captured_and_capture_hint(main: Node3D) -> bool:
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		push_error("windowed mouse check FAIL: 左クリックで MOUSE_MODE_CAPTURED にならない")
		return false
	if not await _capture("tmp/screenshot-mouse-captured.png"):
		return false
	if main.play_guide.get_mouse_hint_text() != PlayGuideHud.mouse_hint_text(true):
		push_error("windowed mouse check FAIL: マウスを取られている間に Esc で放す案内が出ない")
		return false
	return true


## 操作の案内の一覧を H キーと同じ切り替えで閉じた画面と、もう一度開いた (後から見直す) 画面を撮る。
## 撮れたら空文字、失敗したら理由を返す
func _capture_guide_toggle(main: Node3D) -> String:
	main.play_guide.toggle_controls_guide()
	if not await _capture("tmp/screenshot-guide-closed.png"):
		return "操作の案内を閉じた画面を保存できない"
	main.play_guide.toggle_controls_guide()
	if not await _capture("tmp/screenshot-guide-reopened.png"):
		return "操作の案内を開き直した画面を保存できない"
	return ""


## まだ持っていない道具 (ゴム手袋とスポンジ) を選ぼうとした時の知らせを撮り、知らせを消して戻す。
## 続けて、開発者向けの表示 (F3) の道具の枠を 2 つの見せ方 (持っている道具だけ / 持っていない枠も薄く並べる) で撮り比べ、
## 道具の絵の一覧を撮る。撮れたら空文字、失敗したら理由を返す
func _capture_tool_not_owned(main: Node3D) -> String:
	if main.tools.select_tool(ToolCatalogScript.TOOL_RUBBER_GLOVE):
		return "まだ買っていないゴム手袋とスポンジを選べてしまう"
	var ok: bool = await _capture("tmp/screenshot-tool-not-owned.png")
	# 知らせを出したまま、開発者向けの表示と操作の一覧を開いた画面でも、知らせが重ならないことを撮る
	main.set_debug_hud_visible(true)
	main.play_guide.set_controls_guide_open(true)
	var owned_ok: bool = await _capture("tmp/screenshot-tool-slots-owned.png")
	main.tool_message_label.text = ""
	var owned_ids: Array[StringName] = [ToolCatalogScript.TOOL_HAND]
	main.look_hud.set_tools(
		ToolCatalogScript.selectable_tool_ids(), owned_ids, ToolCatalogScript.TOOL_HAND
	)
	var all_ok: bool = await _capture("tmp/screenshot-tool-slots-all.png")
	main.set_debug_hud_visible(false)
	main.play_guide.set_controls_guide_open(false)
	main._refresh_hud()
	var icons_ok: bool = await _capture_tool_icon_sheet(main)
	if not (ok and owned_ok and all_ok and icons_ok):
		return "持っていない道具を選んだ時の画面か道具の枠・絵の一覧を保存できない"
	return ""


## 全道具の絵と名前を 1 枚に並べて撮る (道具を買う画面はスクロールで全部が写らないため)。撮れたら true
func _capture_tool_icon_sheet(main: Node3D) -> bool:
	var sheet: PanelContainer = PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiTheme.panel_style())
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sheet.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	var grid: GridContainer = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", UiTheme.SPACE_XL)
	grid.add_theme_constant_override("v_separation", UiTheme.SPACE_L)
	sheet.add_child(grid)
	for tool_def: Dictionary in ToolCatalogScript.TOOLS:
		var cell: VBoxContainer = VBoxContainer.new()
		cell.custom_minimum_size = Vector2(150.0, 0.0)
		var icon_rect: TextureRect = ToolIcons.make_icon_rect(tool_def["id"], 64.0)
		icon_rect.modulate = UiTheme.TEXT_COLOR
		cell.add_child(icon_rect)
		var label: Label = Label.new()
		label.text = str(tool_def["name"])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL)
		cell.add_child(label)
		grid.add_child(cell)
	main.ui_root.add_child(sheet)
	var ok: bool = await _capture("tmp/screenshot-tool-icons.png")
	sheet.queue_free()
	await process_frame
	return ok


## 歩行中の目線と真下まで見た時の床を撮る
func _capture_player_views(main: Node3D) -> bool:
	Input.action_press("move_forward")
	await physics_frame
	await physics_frame
	var walking_ok: bool = await _capture("tmp/screenshot-walking.png")
	Input.action_release("move_forward")
	set_pitch(main.player, -FirstPersonPlayer.MAX_PITCH_RADIANS)
	var down_ok: bool = await _capture("tmp/screenshot-looking-down.png")
	set_pitch(main.player, FirstPersonPlayer.INITIAL_PITCH_RADIANS)
	return walking_ok and down_ok


## タイトルの設定を閉じて住人の依頼を撮り、Enter で屋敷の操作へ進む
func _capture_intro(main: Node3D) -> bool:
	main.settings_panel.close()
	main.start_button.pressed.emit()
	if not main.intro.visible or not await _capture_frozen(main, "tmp/screenshot-intro.png"):
		return false
	var skip := InputEventKey.new()
	skip.physical_keycode = KEY_ENTER
	skip.pressed = true
	root.push_input(skip)
	return main.player.controls_enabled


## 屋敷に入った一人称プレイ画面 (部屋・家具・布・毛・照準・残り本数と在庫・遊び始めの操作の案内の HUD)、
## 操作の案内の開閉、毛を取る場面、図鑑、開発者向け調整画面を順に撮る。撮れたら空文字、失敗したら理由を返す
func _capture_mansion_scenes(main: Node3D) -> String:
	if not await _capture("tmp/screenshot-mansion.png"):
		return "屋敷の画面を保存できない"
	var capture_error: String = ""
	if not await _capture_player_views(main):
		capture_error = "歩行中または真下を見た画面を保存できない"
	if capture_error.is_empty():
		capture_error = await _capture_perf_overlay(main)
	if capture_error.is_empty():
		capture_error = await _capture_guide_toggle(main)
	if capture_error.is_empty():
		capture_error = await _capture_tool_not_owned(main)
	if capture_error.is_empty():
		capture_error = await _capture_distant_hair(main)
	if capture_error.is_empty():
		if not await ScreenshotInteractions.capture(self, main, _capture_frozen):
			capture_error = "毛を取る操作と買取業者の操作を保存できない"
	if not capture_error.is_empty():
		return capture_error
	main.open_hair_book()
	var book_ok: bool = await _capture("tmp/screenshot-hair-book.png")
	main.close_hair_book()
	if not book_ok:
		return "図鑑を保存できない"
	var tool_error: String = await _capture_tool_scenes(main)
	if not tool_error.is_empty():
		return tool_error
	var request_error: String = await ScreenshotRequests.capture_all(self, main)
	if not request_error.is_empty():
		return request_error
	main.open_dev_panel()
	return "" if await _capture("tmp/screenshot-dev-panel.png") else "開発者向け調整画面を保存できない"


## F3 で fps と 1 フレームの時間の表示を出した屋敷の画面を撮り、表示を隠して戻す。撮れたら空文字、失敗したら理由を返す
func _capture_perf_overlay(main: Node3D) -> String:
	var key_event: InputEventKey = InputEventKey.new()
	key_event.physical_keycode = MainScript.TOGGLE_PERF_KEY
	key_event.pressed = true
	Input.parse_input_event(key_event)
	await process_frame
	var release_event: InputEventKey = key_event.duplicate()
	release_event.pressed = false
	Input.parse_input_event(release_event)
	if not main.perf_overlay.visible:
		return "F3 で fps と 1 フレームの時間の表示が出ない"
	var deadline_msec: int = Time.get_ticks_msec() + PERF_OVERLAY_WAIT_MSEC
	while Time.get_ticks_msec() < deadline_msec:
		await process_frame
	var ok: bool = await _capture("tmp/screenshot-perf-overlay.png")
	print("screenshot perf overlay: %s" % main.perf_overlay.text)
	main.set_debug_hud_visible(false)
	return "" if ok else "fps と 1 フレームの時間の表示を保存できない"


## 道具 (手に持つ道具)・猫と掃除ロボット・大型の道具の場面を順に撮る。撮れたら空文字、失敗したら最初の失敗の理由を返す
func _capture_tool_scenes(main: Node3D) -> String:
	var tool_error: String = await _capture_tools(main)
	if not tool_error.is_empty():
		return tool_error
	var held_error: String = await ScreenshotHeldTools.capture_all(self, main)
	if not held_error.is_empty():
		return held_error
	var automation_error: String = await _capture_automation(main)
	if not automation_error.is_empty():
		return automation_error
	var props_error: String = await ScreenshotProps.capture(main, _capture_frozen)
	if not props_error.is_empty():
		return props_error
	return await ScreenshotBigTools.capture_all(self, main)


## 通常プレイと同じくマウスを捕捉して、同じ床の毛を届く位置と届かない位置から撮る。
func _capture_distant_hair(main: Node3D) -> String:
	var player: FirstPersonPlayer = main.player
	var position_before: Vector3 = player.global_position
	var yaw_before: float = player.rotation.y
	var pitch_before: float = player.get_pitch()
	var velocity_before: Vector3 = player.velocity
	var mouse_before: Input.MouseMode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	await process_frame
	var result: String = await _capture_hair_reach(main)
	Input.set_mouse_mode(mouse_before)
	player.set_spawn(position_before, yaw_before)
	set_pitch(player, pitch_before)
	player.velocity = velocity_before
	return result


## 撮影した各フレームで、実際のつまみ判定・照準・操作案内を照合する。
func _capture_hair_reach(main: Node3D) -> String:
	var id: int = await HandAim.aim_at_first_room_hair(self, main, MansionLayout.SURFACE_FLOOR)
	if id < 0:
		return "近くと遠くから狙う床の毛が見つからない"
	var guide: Label = main.look_hud.get_node("GuideLabel")
	var hand: HandController = main.hand
	if not await _capture("tmp/screenshot-reachable-hair.png"):
		return "届く毛を狙った画面を保存できない"
	if not (
		hand.can_pluck() and main.crosshair.is_visible_in_tree() and guide.is_visible_in_tree()
	):
		return "届く毛を狙った画面に照準と操作案内が出ていない"
	var target: Vector3 = main.mansion_world.get_hair_field().get_hair_transform(id).origin
	var player: FirstPersonPlayer = main.player
	for side: int in range(8):
		var offset: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * side / 8.0)
		player.set_spawn(target + offset * (HandController.REACH_M + 0.1), 0.0)
		await physics_frame
		await physics_frame
		player.look_at_point(target)
		if hand.is_view_blocked(target) or not hand.aim_target().is_empty():
			continue
		return await _capture_out_of_reach(main, guide)
	return "遠くの床の毛が見通せる撮影位置が見つからない"


## 手の届かない毛を押す前と押した後に撮り、どちらのフレームにも操作案内が出ていないことを確かめる。
func _capture_out_of_reach(main: Node3D, guide: Label) -> String:
	var hand: HandController = main.hand
	if not await _capture("tmp/screenshot-distant-hair.png"):
		return "届かない毛を狙った画面を保存できない"
	if hand.can_pluck() or main.crosshair.is_visible_in_tree() or guide.is_visible_in_tree():
		return "届かない毛を狙った画面に照準または操作案内が出ている"
	await ScreenshotInteractions.tap(self, false)
	if not await _capture("tmp/screenshot-distant-click.png"):
		return "届かない毛を押した直後の画面を保存できない"
	if hand.can_pluck() or not main.tool_message_label.text.is_empty():
		return "届かない毛をつまんだか、届かない位置で押した後にメッセージが残った"
	if main.crosshair.is_visible_in_tree() or guide.is_visible_in_tree():
		return "届かない位置で押した後に照準または操作案内が出ている"
	return ""


## 粘着ローラーを床の毛にかけた直後 (跡の円盤・取りこぼした毛・取りこぼしの割合) と、
## 道具を買う画面を撮る。撮れたら空文字、失敗したら理由を返す
func _capture_tools(main: Node3D) -> String:
	var game_state: Node = main.get_game_state()
	var roller: StringName = ToolCatalogScript.TOOL_LINT_ROLLER
	# 手に持つ道具をそろえ、その中から粘着ローラーを選んで使う。
	# 所持金は 7 つの道具の値段の合計に足りる額で、HUD に 5 桁の所持金が出る見え方も撮れる額にする
	game_state.save_data.building_progress.money = 100000
	for tool_def: Dictionary in ToolCatalogScript.hand_held_tools():
		if tool_def["id"] != ToolCatalogScript.TOOL_HAND:
			game_state.purchase(GameStateScript.PURCHASE_TOOL, tool_def["id"])
	if game_state.find_owned_tool(roller) == null:
		return "粘着ローラーを買えない"
	if not main.tools.select_tool(roller):
		return "粘着ローラーを選べない"
	main.tools.set_rng_seed(TOOL_TRACE_RNG_SEED)
	if (
		await HandAim.aim_at_floor_hairs(
			self, main, float(ToolCatalogScript.find_tool(roller)["radius_m"]), TOOL_TRACE_MIN_HAIRS
		)
		< 0
	):
		return "粘着ローラーをかける床の毛を狙える位置が見つからない"
	var result: Dictionary = main.tools.use_selected_tool()
	if not bool(result["used"]) or int(result["removed"]) <= 0 or int(result["left"]) <= 0:
		return (
			"粘着ローラーで取れた毛と取りこぼした毛の両方が出ない (%s)" % str(result)
		)
	if not await _capture_frozen(main, "tmp/screenshot-tool-trace.png"):
		return "道具をかけた跡を保存できない"
	return await _capture_trader_and_shop(main)


## 裏口の買取業者 (人型と札の字) と、その近くで開いた道具を買う画面 (毛を売るボタンが押せる) と、
## 住人全員がご機嫌の時の道具を買う画面 (次の建物へ進むボタンが押せる) を撮る。
## 撮れたら空文字、失敗したら理由を返す
func _capture_trader_and_shop(main: Node3D) -> String:
	var trader: Vector3 = main.mansion_world.get_trader_position()
	# 買取業者に毛を売れる距離 (main.TRADER_RANGE_M) の内側に立ち、続けて撮る道具を買う画面で売るボタンが押せるようにする
	main.player.set_spawn(trader + Vector3(1.2, 0.0, -1.3), 0.0)
	await physics_frame
	main.player.look_at_point(trader + Vector3(0.0, 1.2, 0.0))
	if not main.is_near_trader():
		return "撮る位置が買取業者に毛を売れる距離の外にある"
	if not await _capture_frozen(main, "tmp/screenshot-trader.png"):
		return "買取業者を保存できない"
	main.open_tool_shop()
	var shop_ok: bool = await _capture("tmp/screenshot-tool-shop.png")
	main.close_tool_shop()
	if not shop_ok:
		return "道具を買う画面を保存できない"
	# 住人全員がご機嫌の時の、次の建物へ進むボタンが押せる道具を買う画面 (撮ったら機嫌を戻す)
	var moods: Dictionary = main.get_game_state().save_data.building_progress.resident_moods
	var moods_before: Dictionary = moods.duplicate()
	SelfcheckNextBuildingScript.make_everyone_happy(main.get_game_state())
	main.open_tool_shop()
	var advance_ok: bool = await _capture("tmp/screenshot-tool-shop-advance.png")
	main.close_tool_shop()
	moods.merge(moods_before, true)
	return "" if advance_ok else "次の建物へ進める道具を買う画面を保存できない"


## 掃除ロボットの回る順を決める画面 (2 台を買い、1 台目に部屋を 2 つ並べた所)、掃除ロボットが部屋を走って毛を取った跡、
## 猫が部屋に立ち止まっている所を撮る。猫と掃除ロボットの時計は撮る前に進める。撮れたら空文字、失敗したら理由を返す
func _capture_automation(main: Node3D) -> String:
	var game_state: Node = main.get_game_state()
	var automation: RefCounted = game_state.automation
	var layout: MansionLayout = game_state.current_layout
	var room: MansionLayout.RoomDef = layout.rooms[0]
	for _robot: int in range(2):
		if not automation.buy_robot(room.room_id):
			return "掃除ロボットを買えない"
	var route_ids: Array[StringName] = [room.room_id, layout.rooms[1].room_id]
	if not automation.set_robot_route(0, route_ids):
		return "掃除ロボットの回る順を決められない"
	main.open_robot_route()
	var panel_ok: bool = await _capture("tmp/screenshot-robot-route.png")
	main.close_robot_route()
	if not panel_ok:
		return "掃除ロボットの回る順の画面を保存できない"

	# 2 台目 (最初の部屋だけを回る) が部屋を走りながら毛を取る跡が残るよう、時計を細かく刻んで進める
	for _step: int in range(ROBOT_TRACE_STEPS):
		automation.advance(ROBOT_TRACE_STEP_SECONDS)
	await process_frame
	# 前の撮影の道具の結果の文字を消し、掃除ロボットを部屋の中心の側から見下ろす (家具を間に挟まない)
	main.tool_message_label.text = ""
	var robot_node: Node3D = main.automation.get_robot_node(1)
	main.player.set_spawn(
		ViewPointScript.clear_spot(
			layout, room, robot_node.position, ROBOT_VIEW_DISTANCE_M,
			room.center - robot_node.position
		),
		0.0,
	)
	await physics_frame
	main.player.look_at_point(robot_node.position)
	if (
		not await _capture_frozen(main, "tmp/screenshot-robot-room.png")
		or not await _capture_robot_working(main, robot_node)
		or not await _capture_all_robots_working(main, room)
	):
		return "掃除ロボットが動いている部屋を保存できない"

	var cat_route: Dictionary = automation.get_cat_routes()[0]
	var cat: Node3D = main.automation.get_cat_node(cat_route["cat_id"])
	var cat_room: MansionLayout.RoomDef = RobotRulesScript.find_room(
		layout,
		cat_route["stops"][RouteClockScript.stop_index_at(cat_route, automation.get_seconds())][
			"room_id"
		],
	)
	main.player.set_spawn(
		ViewPointScript.clear_spot(
			layout, cat_room, cat.global_position, CAT_VIEW_DISTANCE_M,
			cat_room.center - cat.global_position
		),
		0.0,
	)
	await physics_frame
	main.player.look_at_point(cat.global_position)
	if not await _capture_frozen(main, "tmp/screenshot-cat-room.png"):
		return "猫がいる部屋を保存できない"
	# 猫の目の高さに撮影用カメラを置き、足元の陰に隠れる尻尾の付け根も記録する。
	var camera: Camera3D = Camera3D.new()
	main.add_child(camera)
	camera.make_current()
	main.player.hide()
	var center: Vector3 = cat.global_position + Vector3.UP * CatRulesScript.BODY_CENTER_HEIGHT_M
	var views: Dictionary = {"side": Vector3.RIGHT, "front": Vector3.FORWARD, "back": Vector3.BACK}
	var captured: bool = true
	for view: String in views:
		camera.global_position = center + cat.global_basis * views[view] * 0.85 + Vector3.UP * 0.22
		camera.look_at(center)
		if not await _capture_frozen(main, "tmp/screenshot-cat-%s.png" % view):
			captured = false
			break
	camera.free()
	main.player.show()
	main.player.get_camera().make_current()
	return "" if captured else "猫の向きを変えて撮影できない"


## 毛を取った直後の、毛が吸い寄せられて取った本数の字が出ている掃除ロボットを撮る。保存できたら true
func _capture_robot_working(main: Node3D, robot_node: Node3D) -> bool:
	main.automation.auto_advance_effects = false
	# 毛は 1 秒ごとに取るため、1 秒進めて必ず取った直後にする
	main.get_game_state().automation.advance(1.0)
	main.automation.update_positions()
	main.automation.advance_effects(RobotSuction.FLIGHT_SECONDS * 0.6)
	main.player.look_at_point(robot_node.position)
	var ok: bool = await _capture_frozen(main, "tmp/screenshot-robot-working.png")
	main.automation.auto_advance_effects = true
	return ok


## 掃除ロボットを持てる上限まで room に置き、全部の台が毛を取った直後を部屋の端から撮る (数の字が画面を埋めないかを見る)。
## 保存できたら true
func _capture_all_robots_working(main: Node3D, room: MansionLayout.RoomDef) -> bool:
	var automation: RefCounted = main.get_game_state().automation
	var progress: BuildingProgress = main.get_game_state().save_data.building_progress
	var money_before: int = progress.money
	progress.money = RobotRulesScript.ROBOT_PRICE * RobotRulesScript.MAX_ROBOTS
	while automation.get_robots().size() < RobotRulesScript.MAX_ROBOTS:
		if not automation.buy_robot(room.room_id):
			push_error("掃除ロボットを上限まで買えない")
			return false
	progress.money = money_before
	main.player.set_spawn(
		ViewPointScript.clear_spot(
			main.get_game_state().current_layout, room, room.center,
			minf(room.size.x, room.size.z) * 0.35, Vector3(1.0, 0.0, 1.0)
		),
		0.0,
	)
	await physics_frame
	main.automation.auto_advance_effects = false
	main.player.look_at_point(room.center)
	# 毛は 1 秒ごとに取るため、全部の台が毛を取って離れて写る時刻まで 1 秒ずつ進める
	var ready: bool = false
	for _second: int in range(ALL_ROBOTS_WAIT_SECONDS):
		main.automation.advance_effects(AutomationController.PICK_POPUP_SECONDS)
		automation.advance(1.0)
		main.automation.update_positions()
		ready = _all_robots_in_view(main)
		if ready:
			break
	if not ready:
		push_error("全部の掃除ロボットが離れて写る時刻が無い")
		return false
	main.automation.advance_effects(RobotSuction.FLIGHT_SECONDS * 0.6)
	var ok: bool = await _capture_frozen(main, "tmp/screenshot-robots-all-working.png")
	main.automation.auto_advance_effects = true
	return ok


## 全部の掃除ロボットが、毛を取った直後で、互いに離れて画面に入っているか
func _all_robots_in_view(main: Node3D) -> bool:
	for index: int in range(RobotRulesScript.MAX_ROBOTS):
		var position: Vector3 = main.automation.get_robot_node(index).global_position
		if (
			not main.automation.get_robot_popup(index).visible
			or not root.get_camera_3d().is_position_in_frustum(position)
		):
			return false
		for other: int in range(index):
			if position.distance_to(main.automation.get_robot_node(other).global_position) < 0.5:
				return false
	return true


## メインシーンの処理を止めたまま現在の画面を path に保存する。保存できたら true
func _capture_frozen(main: Node3D, path: String) -> bool:
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var ok: bool = await _capture(path)
	main.process_mode = Node.PROCESS_MODE_INHERIT
	return ok


## 撮影に使ったメインシーン・自前生成 GameState・一時セーブファイルを片付ける
func _cleanup(main: Node3D, game_state: Node, created_state: bool) -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if current_scene == main:
		current_scene = null
	if is_instance_valid(main) and main.get_parent() != null:
		main.get_parent().remove_child(main)
		main.free()
	if created_state and is_instance_valid(game_state) and game_state.get_parent() != null:
		game_state.get_parent().remove_child(game_state)
		game_state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## フレームを数フレーム進めて描画を安定させてから、現在の画面を path に保存する。保存できたら true
func _capture(path: String) -> bool:
	# 4 フレームは bannzai/goki-hunter の撮影から引き継いだ値 (レイアウトの確定と描画の反映に数フレームかかるため、
	# 1 フレームでは足りない。下限は測っていない)。Makefile の SCRIPT_FRAME_LIMIT の見積もりはこの値を前提にしている
	for _i: int in range(4):
		await process_frame
	var status: Error = root.get_viewport().get_texture().get_image().save_png(path)
	if status != OK:
		push_error("スクリーンショット保存失敗: %s (%s)" % [path, error_string(status)])
		return false
	print("screenshot: " + path)
	return true
