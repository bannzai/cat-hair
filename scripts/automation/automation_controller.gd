class_name AutomationController
extends Node3D
## 猫と掃除ロボットを屋敷に描き、屋敷で遊んでいる間に GameState の猫と掃除ロボットの時計を進める。
## 本数の正は GameState で、猫が落とした毛と掃除ロボットが取った毛は、その変化 (automation_advanced) と同じ本数だけ
## HairField の毛を足し引きする。猫と掃除ロボットの位置は GameState の時計から毎フレーム求める (このノードは状態を持たない)。

## 猫の通り道・毛を落とす量の計算
const CatRulesScript := preload("res://scripts/automation/cat_rules.gd")
## 掃除ロボットの回る順・毛を取る量の計算
const RobotRulesScript := preload("res://scripts/automation/robot_rules.gd")
## 決まった所を順に回る動きの時刻の計算
const RouteClockScript := preload("res://scripts/automation/route_clock.gd")
## 屋敷の毛の描画 (猫が落とした毛を足す)
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 面ごとの毛の型 (毛の色の id)
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")
## 依頼の計算 (逃げた猫が隠れている所)
const RequestRulesScript := preload("res://scripts/requests/request_rules.gd")
## 猫の名札の字 (日本語の字形を持つ。出典は assets/CREDITS.md)
const FONT: Font = preload("res://assets/fonts/NotoSansJP[wght].ttf")
## 猫が落とした毛を、立ち止まった所から面に沿って散らす半径 (m)。猫の体の大きさほどの範囲
const DROP_SPREAD_M: float = 0.35
## 昼寝している猫の胴を下げる高さ (m。脚をたたんで伏せた形)。CatShape の胴の腹の下端 (床から約 0.08 m) を、
## 毛並みの長さだけ残して床に着ける量
const NAP_LOWER_M: float = 0.075
## 掃除ロボットの半径 (m。見た目の試作の置き物と同じ大きさ)
const ROBOT_RADIUS_M: float = LookPrototypeRoom.ROBOT_RADIUS_M
## 掃除ロボットの高さ (m。見た目の試作の置き物と同じ大きさ)
const ROBOT_HEIGHT_M: float = LookPrototypeRoom.ROBOT_HEIGHT_M
## 取った本数の字を出す、床からの高さ (m)。番号の札 (本体の上 12 cm) のすぐ上
const PICK_POPUP_HEIGHT_M: float = ROBOT_HEIGHT_M + 0.2
## 取った本数の字を出しておく秒数。次に取る 1 秒後より前に消え、字が重なって続かない長さ
const PICK_POPUP_SECONDS: float = 0.9
## 取った本数の字の、加工機の字に対する大きさの倍率。部屋の端 (約 4 m) から見下ろしても読める大きさにする
const PICK_POPUP_SIZE_RATIO: float = 1.5
## 毛を取った時に本体が伸び縮みする秒数
const GULP_SECONDS: float = 0.5
## 毛を取った時に本体が縮む割合 (低い本体でも動いたと分かる大きさ)
const GULP_RATIO: float = 0.22
## 猫の向きを変える最小の移動 (m)。立ち止まっている間に向きがちらつかないため
const TURN_MIN_MOVE_M: float = 0.002

## 屋敷で遊んでいる間に猫と掃除ロボットの時計を進めるか (入力統合テストと撮影は本数を検証で決めた値に保つため false にする)
var auto_advance: bool = true
## 掃除ロボットの吸う動きと字の時間を毎フレーム進めるか (撮影と検証は、決めた時刻の姿を見るため false にして
## advance_effects を呼ぶ)
var auto_advance_effects: bool = true
## タイトルを抜けて屋敷を歩いている間だけ時計を進める (main が設定する)
var playing: bool = false

## 本数と時計の正を持つ GameState
var _game_state: Node = null
## 毛を持つ屋敷
var _world: MansionWorld = null
## 猫のノードの親
var _cats_root: Node3D = null
## 掃除ロボットのノードの親 (買った順に Robot0, Robot1, …)
var _robots_root: Node3D = null
## cat_id -> 猫のノード
var _cat_nodes: Dictionary = {}
## 掃除ロボットごとの、最後に毛を取ってからの秒数 (買った順)
var _gulp_elapsed: Array[float] = []
## 面の id -> HairField の表面の添字 (layout.surfaces の並び)
var _surface_index_by_id: Dictionary = {}
## 猫と掃除ロボットの足元の高さを取る、今の屋敷の床の層。
var _floor_layers: Array[FloorFur] = []
## 猫が落とした毛の置き方の乱数
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## GameState と屋敷を受け取り、猫と掃除ロボットの時計の変化を受け取る
func setup(game_state: Node, world: MansionWorld) -> void:
	_game_state = game_state
	_world = world
	if not _game_state.automation_advanced.is_connected(_on_automation_advanced):
		_game_state.automation_advanced.connect(_on_automation_advanced)


## ツリー離脱時にシグナル接続を外す
func _exit_tree() -> void:
	if (
		_game_state != null
		and is_instance_valid(_game_state)
		and _game_state.automation_advanced.is_connected(_on_automation_advanced)
	):
		_game_state.automation_advanced.disconnect(_on_automation_advanced)


## 屋敷を作り直した後に、今の屋敷の猫と掃除ロボットを置き直す
func rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	_cat_nodes.clear()
	_gulp_elapsed.clear()
	_surface_index_by_id.clear()
	_floor_layers.clear()
	# 猫が落とした毛の置き方を、撮影と録画で毎回同じにする固定の種 (値に意味は無く、作った日付)
	_rng.seed = 20261127
	_cats_root = Node3D.new()
	_cats_root.name = "Cats"
	add_child(_cats_root)
	_robots_root = Node3D.new()
	_robots_root.name = "Robots"
	add_child(_robots_root)
	if _game_state == null or _game_state.current_layout == null:
		return
	var field: Node3D = _world.get_hair_field()
	if field != null:
		for node: Node in field.find_children("*", "MeshInstance3D", true, false):
			if node is FloorFur:
				_floor_layers.append(node)
	var layout: MansionLayout = _game_state.current_layout
	for surface_index: int in range(layout.surfaces.size()):
		_surface_index_by_id[layout.surfaces[surface_index].surface_id] = surface_index
	for route: Dictionary in _game_state.automation.get_cat_routes():
		var cat: Node3D = _build_cat(route)
		_cats_root.add_child(cat)
		_cat_nodes[route["cat_id"]] = cat
	update_positions()


## 屋敷で遊んでいる間は時計を進め、猫と掃除ロボットを今の位置へ動かす
func _process(delta: float) -> void:
	if playing and auto_advance and _game_state != null:
		_game_state.automation.advance(delta)
	update_positions()
	if auto_advance_effects:
		advance_effects(delta)


## 掃除ロボットの吸う動きと字の時間を delta 秒進める
func advance_effects(delta: float) -> void:
	for robot_index: int in range(_gulp_elapsed.size()):
		get_robot_popup(robot_index).advance(delta)
		get_robot_suction(robot_index).advance(delta)
		_gulp_elapsed[robot_index] = minf(GULP_SECONDS, _gulp_elapsed[robot_index] + delta)
		# 縮んでから戻る。底が原点なので床から離れず、縦に縮む分だけ横へふくらむ
		var squash: float = GULP_RATIO * sin(PI * _gulp_elapsed[robot_index] / GULP_SECONDS)
		(get_robot_node(robot_index).get_node("Body") as Node3D).scale = Vector3(
			1.0 + squash * 0.4, 1.0 - squash, 1.0 + squash * 0.4
		)


## 猫と掃除ロボットを GameState の時計の位置へ動かす (買った掃除ロボットの台数に合わせてノードも足す)
func update_positions() -> void:
	if _game_state == null or _game_state.current_layout == null or _cats_root == null:
		return
	var now: float = _game_state.automation.get_seconds()
	for route: Dictionary in _game_state.automation.get_cat_routes():
		var cat: Node3D = _cat_nodes.get(route["cat_id"])
		if cat == null:
			continue
		# 逃げた猫は隠れている所にじっとし、抱えられている間は見せない
		cat.visible = not (
			route["cat_id"] == RequestRulesScript.runaway_cat_id()
			and _game_state.requests.runaway_status() == &"carried"
		)
		if _game_state.requests.is_cat_away(route["cat_id"]):
			cat.position = _on_floor_fur(
				RequestRulesScript.runaway_hiding_point(_game_state.current_layout)
			)
			continue
		var position_now: Vector3 = RouteClockScript.position_at(route, now)
		var moved: Vector3 = position_now - cat.position
		moved.y = 0.0
		cat.position = _on_floor_fur(position_now)
		if moved.length() > TURN_MIN_MOVE_M:
			cat.rotation.y = atan2(-moved.x, -moved.z)
		var stop_index: int = RouteClockScript.stop_index_at(route, now)
		var napping: bool = (
			stop_index >= 0
			and bool(route["stops"][stop_index]["nap"])
			and RouteClockScript.seconds_in_stop(route, now) >= RouteClockScript.MOVE_SECONDS
		)
		set_nap_pose(cat, napping)
	var robots: Array[OwnedTool] = _game_state.automation.get_robots()
	while _robots_root.get_child_count() < robots.size():
		_robots_root.add_child(_build_robot(_robots_root.get_child_count()))
		_gulp_elapsed.append(GULP_SECONDS)
	var room_sizes: Dictionary = {}
	for room: MansionLayout.RoomDef in _game_state.current_layout.rooms:
		room_sizes[room.room_id] = room.size
	for robot_index: int in range(robots.size()):
		var route: Dictionary = RobotRulesScript.build_route(
			_game_state.current_layout, robots[robot_index].robot_room_ids
		)
		var robot_node: Node3D = _robots_root.get_child(robot_index)
		robot_node.visible = not route["stops"].is_empty()
		var route_position: Vector3 = RobotRulesScript.position_at(
			route, RobotRulesScript.robot_time(robot_index, now), room_sizes
		)
		robot_node.position = _on_floor_fur(route_position)


## 猫のノード cat を、昼寝の姿 (胴を床まで下げて脚を隠し、目を閉じる) か立った姿にする
static func set_nap_pose(cat: Node3D, napping: bool) -> void:
	(cat.get_node("Body") as Node3D).position.y = -NAP_LOWER_M if napping else 0.0
	(cat.get_node("Legs") as Node3D).visible = not napping
	(cat.get_node("Body/Eyes") as Node3D).visible = not napping
	(cat.get_node("Body/ClosedEyes") as Node3D).visible = napping


## 通り道の水平位置は保ち、家具か山肌の高い方に足元を置く。
func _on_floor_fur(point: Vector3) -> Vector3:
	for fur: FloorFur in _floor_layers:
		if fur.visible:
			point.y = maxf(point.y, fur.height_at(point))
	return point


## cat_id -> 猫の体の中心のワールド座標 (ブラシで狙う猫を決める)
func cat_centers() -> Dictionary:
	var centers: Dictionary = {}
	for cat_id: Variant in _cat_nodes.keys():
		var cat: Node3D = _cat_nodes[cat_id]
		if not cat.visible:
			continue
		centers[cat_id] = cat.global_position + Vector3.UP * CatRulesScript.BODY_CENTER_HEIGHT_M
	return centers


## 猫のノードを返す (いない猫は null)
func get_cat_node(cat_id: StringName) -> Node3D:
	return _cat_nodes.get(cat_id)


## 置いた掃除ロボットのノードの数
func get_robot_node_count() -> int:
	return _robots_root.get_child_count() if _robots_root != null else 0


## robot_index 台目の掃除ロボットのノード (無ければ null)
func get_robot_node(robot_index: int) -> Node3D:
	if _robots_root == null or robot_index < 0 or robot_index >= _robots_root.get_child_count():
		return null
	return _robots_root.get_child(robot_index)


## robot_index 台目の掃除ロボットが取った本数の字
func get_robot_popup(robot_index: int) -> WorkPopup:
	return get_robot_node(robot_index).get_node("WorkPopup") as WorkPopup


## robot_index 台目の掃除ロボットに吸い寄せられる毛
func get_robot_suction(robot_index: int) -> RobotSuction:
	return get_robot_node(robot_index).get_node("Suction") as RobotSuction


## GameState の本数の変化と同じ本数だけ、猫が落とした毛を立ち止まった所の周りに足し、
## 掃除ロボットが取った毛をロボットに近い順に消す
func _on_automation_advanced(changes: Dictionary) -> void:
	if _world == null or _world.get_hair_field() == null:
		return
	var hair_field: Node3D = _world.get_hair_field()
	# 時計を進めた後の位置で、掃除ロボットに近い毛を消す
	update_positions()
	var routes_by_cat: Dictionary = {}
	for route: Dictionary in _game_state.automation.get_cat_routes():
		routes_by_cat[route["cat_id"]] = route
	for drop: Dictionary in changes["drops"]:
		var surface_index: int = int(_surface_index_by_id.get(drop["surface_id"], -1))
		var stop: Dictionary = CatRulesScript.stop_on_surface(
			routes_by_cat.get(drop["cat_id"], {"stops": []}), drop["surface_id"]
		)
		if surface_index < 0 or stop.is_empty():
			continue
		var group: int = SurfaceHairScript.STANDARD_COLORS.find(drop["color"])
		for _i: int in range(int(drop["count"])):
			HairFieldScript.add_hair(
				hair_field, surface_index, stop["point"], DROP_SPREAD_M, group, _rng
			)
	# 1 回の変化に同じ台の取った分が 2 つ以上あることがあるため、台ごとの合計を 1 つの字で出す
	var picked_by_robot: Dictionary = {}
	for pick: Dictionary in changes["picks"]:
		var robot_index: int = int(pick["robot_index"])
		var robot_node: Node3D = get_robot_node(robot_index)
		if robot_node != null:
			if not picked_by_robot.has(robot_index):
				get_robot_suction(robot_index).restart()
			picked_by_robot[robot_index] = (
				int(picked_by_robot.get(robot_index, 0)) + int(pick["count"])
			)
		var surface_index: int = int(_surface_index_by_id.get(pick["surface_id"], -1))
		if surface_index < 0:
			continue
		remove_picked_hairs(
			_world,
			surface_index,
			pick["color"],
			int(pick["count"]),
			robot_node.position if robot_node != null else Vector3.ZERO,
			get_robot_suction(robot_index) if robot_node != null else null,
		)
	for robot_index: int in picked_by_robot:
		get_robot_popup(robot_index).pop(
			"+%s 本" % NumberText.grouped(int(picked_by_robot[robot_index]))
		)
		_gulp_elapsed[robot_index] = 0.0


## world の表面 surface_index から、色 color_id の毛を count 本、near_point に近い描いている毛から消す (掃除ロボットが取った毛)。
## 描いている同じ色の毛が足りない分は埋もれた毛から消し、GameState と同じ本数を減らす。
## 描いている毛を消すと埋もれた毛から描き足すため、埋もれた毛を先に消す。
## suction を渡すと、消す毛の一部を near_point へ吸い寄せて見せる
static func remove_picked_hairs(
	world: MansionWorld, surface_index: int, color_id: StringName, count: int, near_point: Vector3,
	suction: RobotSuction = null,
) -> void:
	var hair_field: Node3D = world.get_hair_field()
	var group: int = SurfaceHairScript.STANDARD_COLORS.find(color_id)
	if group < 0:
		return
	var picked_ids: PackedInt32Array = hair_field.find_hairs_near(
		surface_index, near_point, INF, count, true, group
	)
	if suction != null:
		suction.add_hairs(hair_field, picked_ids, near_point)
	HairFieldScript.remove_buried_hairs(
		hair_field, surface_index, group, count - picked_ids.size(), near_point,
	)
	for hair_id: int in picked_ids:
		hair_field.remove_hair(hair_id)


## 猫 1 匹の形 (体・毛並み・顔・脚と、頭の上の名札) を作る。足元が原点で、-Z が顔の向き
func _build_cat(route: Dictionary) -> Node3D:
	var cat: Node3D = Node3D.new()
	cat.name = "Cat_%s" % String(route["cat_id"])
	var color: StringName = route["color"]
	var body: Node3D = Node3D.new()
	body.name = "Body"
	cat.add_child(body)
	var body_part: MeshInstance3D = MeshInstance3D.new()
	body_part.name = "Shape"
	body_part.mesh = CatShape.body_mesh(color)
	body.add_child(body_part)
	body.add_child(FurShells.build(CatShape.body_mesh(color)))
	body.add_child(CatShape.build_face(color))
	body.add_child(CatShape.build_eyes(color))
	body.add_child(CatShape.build_closed_eyes(color))
	var legs: MeshInstance3D = MeshInstance3D.new()
	legs.name = "Legs"
	legs.mesh = CatShape.leg_mesh(color)
	legs.add_child(FurShells.build(CatShape.leg_mesh(color)))
	cat.add_child(legs)
	set_nap_pose(cat, false)
	var name_label: Label3D = Label3D.new()
	name_label.name = "NameTag"
	name_label.text = str(route["name"])
	name_label.font = FONT
	# 名札の字の大きさと縁取りは、撮影 (1280x720) で 1.5 m ほど離れて読め、猫の体より大きく見えない値
	name_label.font_size = 40
	name_label.outline_size = 10
	name_label.pixel_size = 0.0022
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# 名札は耳の先 (床から 0.45 m ほど) より上の 0.56 m に浮かせ、頭と重ならない高さにする
	name_label.position = Vector3(0.0, 0.56, 0.0)
	body.add_child(name_label)
	return cat


## robot_index 台目の掃除ロボットの形 (円盤の本体・上蓋・前の緑の灯・番号の札) を作る。床に置く底が原点
func _build_robot(robot_index: int) -> Node3D:
	var robot: Node3D = Node3D.new()
	robot.name = "Robot%d" % robot_index
	# 形は見た目の置き物と同じ (LookPrototypeRoom.add_robot_body)。体の前 (+X) を、走る向きの局所の -Z へ回す
	var body: Node3D = Node3D.new()
	body.name = "Body"
	body.rotation.y = PI * 0.5
	robot.add_child(body)
	LookPrototypeRoom.add_robot_body(body)
	# 前の小さな緑の灯で動いていると分かるようにする。灯は本体の 1 割ほどの大きさで、上から見て前の向きが分かる位置に置く
	var lamp: SphereMesh = SphereMesh.new()
	lamp.radius = 0.02
	lamp.height = 0.03
	_add_part(
		robot, lamp, Vector3(0.0, ROBOT_HEIGHT_M * 1.05, -ROBOT_RADIUS_M * 0.5), Vector3.ZERO,
		Color(0.3, 0.9, 0.5)
	)
	var tag: Label3D = Label3D.new()
	tag.name = "NumberTag"
	tag.text = "%d" % (robot_index + 1)
	tag.font = FONT
	# 番号の札は猫の名札と同じ大きさの字で、掃除ロボットの小ささに合わせて少し小さく描く
	tag.font_size = 40
	tag.outline_size = 10
	tag.pixel_size = 0.002
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# 番号の札は本体の上 12 cm に浮かせ、猫の名札より低くして、どちらの札か見分けられる高さにする
	tag.position = Vector3(0.0, ROBOT_HEIGHT_M + 0.12, 0.0)
	robot.add_child(tag)
	var popup: WorkPopup = WorkPopup.create(Vector3.UP * PICK_POPUP_HEIGHT_M, PICK_POPUP_SECONDS)
	popup.pixel_size *= PICK_POPUP_SIZE_RATIO
	robot.add_child(popup)
	robot.add_child(RobotSuction.create())
	return robot


## 形を 1 つ足す (衝突体は付けない。歩く邪魔をしないため)。rotation_deg は度
func _add_part(
	parent_node: Node3D, mesh: Mesh, part_position: Vector3, rotation_deg: Vector3, color: Color
) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	# 掃除ロボットの樹脂の艶の無さに合わせた粗さ
	material.roughness = 0.85
	part.material_override = material
	part.position = part_position
	part.rotation_degrees = rotation_deg
	parent_node.add_child(part)
