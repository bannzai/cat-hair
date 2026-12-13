extends RefCounted
## 住人の依頼の場面の撮影 (scripts/dev/screenshot.gd から呼ぶ)。毛の上に出てきた探し物 4 種類、住人の依頼の一覧の画面、
## 逃げた猫の毛の跡を撮る。

## 依頼の計算
const RequestRulesScript := preload("res://scripts/requests/request_rules.gd")
## 住人の依頼の入力統合テスト (探し物が出てくるまで毛をつまむ手順)
const IntegrationRequestsScript := preload("res://scripts/dev/integration_requests.gd")
## 掃除ロボットの決まり (部屋の id から部屋を引く)
const RobotRulesScript := preload("res://scripts/automation/robot_rules.gd")
## 猫と掃除ロボットを描くノード (GameState で減らした毛を描いている毛からも消す手順)
const AutomationControllerScript := preload("res://scripts/automation/automation_controller.gd")
## 見たい所との間に家具を挟まずに立つ所を選ぶ手順
const ViewPointScript := preload("res://scripts/dev/view_point.gd")
## 探し物の状態の型
const FoundItemProgressScript := preload("res://scripts/data/found_item_progress.gd")
## 探し物を撮る時に立つ、探し物からの水平距離 (m)。手が届いて、物と名前の札が画面に収まる距離
const STAND_DISTANCE_M: float = 1.1


## 場面を撮る。前の撮影で掃除した屋敷ではなく、毛の積もった屋敷を組み直してから始め、終わったら組み直して戻す。
## 撮れたら空文字、失敗したら最初の失敗の理由を返す
static func capture_all(shooter: SceneTree, main: Node3D) -> String:
	var game_state: Node = main.get_game_state()
	game_state.apply_tuning_and_rebuild(game_state.get_tuning(), false)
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
	var trail_error: String = await _capture_trail(shooter, main)
	game_state.apply_tuning_and_rebuild(game_state.get_tuning(), false)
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
	main.player.look_at_point(main.requests.get_item_node(spot.found_item_id).global_position)
	# 探し物の高さを床の毛に合わせる処理と、部屋に入った時の知らせを 1 回ずつ通す
	await shooter.process_frame
	await shooter.process_frame
	if not await shooter._capture_frozen(main, "tmp/screenshot-found-item-%d.png" % (index + 1)):
		return "毛の上に出てきた探し物 %s を保存できない" % spot.found_item_id
	return ""


## 猫が逃げた後、持ち主の部屋の中心から隠れた部屋へ続く毛の跡を撮る
static func _capture_trail(shooter: SceneTree, main: Node3D) -> String:
	var layout: MansionLayout = main.get_game_state().current_layout
	main.get_game_state().advance_time(RequestRulesScript.RUNAWAY_START_SECONDS)
	main.player.set_spawn(RequestRulesScript.runaway_owner_room(layout).center, 0.0)
	await shooter.physics_frame
	var trail: Array[Vector3] = RequestRulesScript.trail_points(layout)
	if trail.size() < 2 or not main.requests.get_trail_state()["visible"]:
		return "逃げた猫の毛の跡が出ない"
	# 持ち主の部屋の中心から 4 つ目 (約 2.4 m 先) の塊を見ると、手前の塊と隣の部屋へ続く先の両方が画面に入る
	main.player.look_at_point(trail[mini(3, trail.size() - 1)])
	await shooter.process_frame
	await shooter.process_frame
	if not await shooter._capture_frozen(main, "tmp/screenshot-runaway-trail.png"):
		return "逃げた猫の毛の跡を保存できない"
	return ""
