extends RefCounted
## 住人の依頼の場面の撮影 (scripts/dev/screenshot.gd から呼ぶ)。毛の上に出てきた探し物 4 種類、住人の依頼の一覧の画面、
## 逃げた猫の毛の跡を撮る。探し物と毛の跡は、描く上限を超える本数 (床の毛が層の面になる) の屋敷でも撮り、層に沈まないことを見る。

## 依頼の計算
const RequestRulesScript := preload("res://scripts/requests/request_rules.gd")
## 住人の依頼の入力統合テスト (探し物が出てくるまで毛をつまむ手順)
const IntegrationRequestsScript := preload("res://scripts/dev/integration_requests.gd")
## 全部の毛を 1 本ずつ描く屋敷の本数 (LOOSE_HAIR_COUNT) を使う
const IntegrationDefaultCountScript := preload("res://scripts/dev/integration_default_count.gd")
## 掃除ロボットの決まり (部屋の id から部屋を引く)
const RobotRulesScript := preload("res://scripts/automation/robot_rules.gd")
## 猫と掃除ロボットを描くノード (GameState で減らした毛を描いている毛からも消す手順)
const AutomationControllerScript := preload("res://scripts/automation/automation_controller.gd")
## 見たい所との間に家具を挟まずに立つ所を選ぶ手順
const ViewPointScript := preload("res://scripts/dev/view_point.gd")
## 床に積もった毛の撮影 (描く上限を超える屋敷の毛の本数)
const ScreenshotFloorPilesScript := preload("res://scripts/dev/screenshot_floor_piles.gd")
## 探し物の状態の型
const FoundItemProgressScript := preload("res://scripts/data/found_item_progress.gd")
## 探し物を撮る時に立つ、探し物からの水平距離 (m)。手が届いて、物と名前の札が画面に収まる距離
const STAND_DISTANCE_M: float = 1.1


## 場面を撮る。前の撮影で掃除した屋敷ではなく、毛の積もった屋敷を組み直してから始め、終わったら組み直して戻す。
## 撮れたら空文字、失敗したら最初の失敗の理由を返す
static func capture_all(shooter: SceneTree, main: Node3D) -> String:
	var game_state: Node = main.get_game_state()
	var original_tuning: MansionTuning = game_state.get_tuning()
	# 探し物は毛を 1 本ずつ取って出すため、1 面の毛が少ない本数で撮る。既定の本数では 1 フレームに数十万回取ることになり、
	# Godot のメッセージキューが溢れて落ちる。毛の層のある屋敷での見え方は _capture_on_layer が撮る
	var loose_tuning := MansionTuning.new()
	loose_tuning.hair_count = IntegrationDefaultCountScript.LOOSE_HAIR_COUNT
	game_state.apply_tuning_and_rebuild(loose_tuning, false)
	await shooter.process_frame
	var layout: MansionLayout = game_state.current_layout
	if layout.found_item_spots.size() < RequestRulesScript.ITEM_KINDS.size():
		return "屋敷に探し物の種類の数だけの探し物が無い"
	for index: int in range(RequestRulesScript.ITEM_KINDS.size()):
		var item_error: String = await _capture_item(shooter, main, layout.found_item_spots[index], index)
		if not item_error.is_empty():
			return item_error
	main.requests.toggle_panel()
	if not main.requests.panel.visible:
		return "住人の依頼の一覧が開かない"
	if not await shooter._capture_frozen(main, "tmp/screenshot-requests.png"):
		return "住人の依頼の一覧を保存できない"
	main.requests.toggle_panel()
	var trail_error: String = await _capture_trail(shooter, main, "")
	if trail_error.is_empty():
		trail_error = await _capture_on_layer(shooter, main)
	game_state.apply_tuning_and_rebuild(original_tuning, false)
	await shooter.process_frame
	return trail_error


## 探し物 spot の面の毛を半分にして探し物を出し、手の届く所から見下ろして tmp/screenshot-found-item-<番号>.png に撮る
static func _capture_item(
	shooter: SceneTree, main: Node3D, spot: MansionLayout.FoundItemSpotDef, index: int
) -> String:
	var game_state: Node = main.get_game_state()
	var layout: MansionLayout = game_state.current_layout
	var surface: SurfaceHair = game_state.save_data.building_progress.find_surface_hair(
		spot.surface_id
	)
	var before: Dictionary = surface.hair_counts.duplicate()
	IntegrationRequestsScript.pluck_until_revealed(game_state, spot)
	if (
		game_state.requests.find_item(spot.found_item_id).condition
		!= FoundItemProgressScript.Condition.FOUND
	):
		return "探し物 %s が毛の上に出てこない" % spot.found_item_id
	for color_id: StringName in before:
		AutomationControllerScript.remove_picked_hairs(
			main.mansion_world, layout.surfaces.find(layout.find_surface(spot.surface_id)), color_id,
			int(before[color_id]) - surface.count_for_color(color_id), spot.position
		)
	return await _shoot_item(shooter, main, spot, "tmp/screenshot-found-item-%d.png" % (index + 1))


## 描く上限を超える本数の屋敷で、敷物の上の探し物と毛の跡を撮る
static func _capture_on_layer(shooter: SceneTree, main: Node3D) -> String:
	var game_state: Node = main.get_game_state()
	var layer_tuning: MansionTuning = game_state.get_tuning().clamped()
	layer_tuning.hair_count = ScreenshotFloorPilesScript.LAYER_HAIR_COUNT
	game_state.apply_tuning_and_rebuild(layer_tuning, false)
	await shooter.process_frame
	var spot: MansionLayout.FoundItemSpotDef = game_state.current_layout.found_item_spots[0]
	# 面の毛は数十万本あり 1 本ずつ取ると時間がかかるため、見え方だけを撮れるよう、出てきた状態を直接作る
	game_state.requests.find_item(spot.found_item_id).condition = (
		FoundItemProgressScript.Condition.FOUND
	)
	main.requests.refresh()
	var item_error: String = await _shoot_item(
		shooter, main, spot, "tmp/screenshot-found-item-layer.png"
	)
	return item_error if not item_error.is_empty() else await _capture_trail(shooter, main, "-layer")


## 出てきた探し物 spot を、手の届く所から見下ろして path に撮る
static func _shoot_item(
	shooter: SceneTree, main: Node3D, spot: MansionLayout.FoundItemSpotDef, path: String
) -> String:
	var layout: MansionLayout = main.get_game_state().current_layout
	var room: MansionLayout.RoomDef = RobotRulesScript.find_room(layout, spot.room_id)
	# 縦の面 (上着の前身頃) に埋めた探し物は、面の前から見る
	var outward: Vector3 = layout.find_surface(spot.surface_id).basis.y
	var toward: Vector3 = room.center - spot.position
	if absf(outward.y) < 0.5:
		toward = outward
	main.player.set_spawn(
		ViewPointScript.clear_spot(layout, room, spot.position, STAND_DISTANCE_M, toward), 0.0
	)
	await shooter.physics_frame
	# 探し物の高さを床の毛に合わせる処理と、部屋に入った時の知らせを 1 回ずつ通してから、合わせた高さの探し物を見る
	await shooter.process_frame
	await shooter.process_frame
	main.player.look_at_point(main.requests.get_item_node(spot.found_item_id).global_position)
	# 通りかかった猫が探し物を隠すことがあるため、撮る間だけ猫と掃除ロボットを隠す
	main.automation.hide()
	var saved: bool = await shooter._capture_frozen(main, path)
	main.automation.show()
	if not saved:
		return "毛の上に出てきた探し物 %s を保存できない" % spot.found_item_id
	return ""


## 猫が逃げた後、持ち主の部屋の中心から隠れた部屋へ続く毛の跡を、名前の末尾 suffix を付けて撮る
static func _capture_trail(shooter: SceneTree, main: Node3D, suffix: String) -> String:
	var layout: MansionLayout = main.get_game_state().current_layout
	main.get_game_state().advance_time(RequestRulesScript.RUNAWAY_START_SECONDS)
	main.player.set_spawn(RequestRulesScript.runaway_owner_room(layout).center, 0.0)
	await shooter.physics_frame
	var trail: Array[Vector3] = RequestRulesScript.trail_points(layout)
	if trail.size() < 2 or not main.requests.get_trail_state()["visible"]:
		return "逃げた猫の毛の跡が出ない"
	var direction: Vector3 = trail[0].direction_to(trail[1])
	main.player.look_at_point(trail[0] + direction * 2.4)
	await shooter.process_frame
	await shooter.process_frame
	if not await shooter._capture_frozen(main, "tmp/screenshot-runaway-trail%s.png" % suffix):
		return "逃げた猫の毛の跡を保存できない"
	# しゃがむ操作はないため、撮影中だけ腰の高さから最初の一歩を見下ろす。
	var head: Node3D = main.player.get_node("Head")
	var standing: float = head.position.y
	head.position.y = 0.85
	main.player.look_at_point(trail[0] + direction * 0.8)
	var saved: bool = await shooter._capture_frozen(
		main, "tmp/screenshot-runaway-trail-close%s.png" % suffix
	)
	head.position.y = standing
	if not saved:
		return "逃げた猫の毛の跡を近くから保存できない"
	return ""
