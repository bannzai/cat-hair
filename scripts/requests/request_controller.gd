class_name RequestController
extends Node3D
## 住人の依頼の見た目と、歩いて起きる操作。毛の上に出てきた探し物を屋敷に置き、逃げた猫の毛の跡を床に並べる。
## プレイヤーが隠れている逃げた猫に近づくと抱え、持ち主の部屋に入ると取った探し物を返し、抱えた猫を届ける。
## 状態は GameState の依頼の状態 (RequestState) が持ち、このノードは描くだけにする。

## 知らせ (探し物が出てきた・返した等) を画面に出した時 (text は出した文言)
signal notice_posted(text: String)

## 依頼の計算 (探し物の種類・猫の隠れる所・毛の跡)
const RequestRulesScript := preload("res://scripts/requests/request_rules.gd")
## 依頼の状態の出来事の種類
const RequestStateScript := preload("res://scripts/state/request_state.gd")
## 探し物の状態の型 (Condition の定数)
const FoundItemProgressScript := preload("res://scripts/data/found_item_progress.gd")
## 道具の定義 (合う道具の名前)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 猫の通り道の計算 (猫の名前と毛の色)
const CatRulesScript := preload("res://scripts/automation/cat_rules.gd")
## 部屋の判定 (今いる部屋)
const LookPrototypeRoomScript := preload("res://scripts/look/look_prototype_room.gd")
## 猫の毛の見た目 (毛の跡の毛束に、屋敷の毛と同じ形と素材を使う)
const HairLook := preload("res://scripts/hair_look.gd")
## 依頼の一覧を開閉するキー (ほかの画面のキーと重ならず、移動の WASD から手を離さずに届くキー)
const TOGGLE_KEY: Key = KEY_J
## 探し物の名前の札の、物の上の高さ (m)。札が物に重ならず、物と一緒に視界に入る高さ
const ITEM_LABEL_LIFT_M: float = 0.22
## 毛の跡の塊 1 つの表面に寝かせる毛束の本数。芯の面が毛羽立って見え、輪郭から毛先が飛び出す本数
const TRAIL_STRANDS: int = 90
## 毛の跡の塊の半径 (m)。立った目線から床の毛と見分けられ、猫 1 匹の抜け毛の塊に見える大きさ
const TRAIL_CLUMP_RADIUS_M: float = 0.08
## 毛の跡の塊の高さ (m)。平たい円盤に見えず、床の毛から盛り上がって見える高さ
const TRAIL_CLUMP_HEIGHT_M: float = 0.045
## 毛の跡の塊の芯の、1 周の区切りの数と、中心から縁までの区切りの数。半径 8 cm の塊の輪郭が、見下ろす距離で角張って見えない数
const TRAIL_CORE_SEGMENTS: Vector2i = Vector2i(20, 6)
## 毛の跡の毛の色 (逃げる猫の白い毛。床の白い毛より明るくして跡をたどれるようにする)
const TRAIL_COLOR: Color = Color(1.0, 0.99, 0.96)
## 毛の跡の塊の形を決める乱数の種。撮影で毎回同じ形にするための固定値 (値に意味は無く、作った日付)
const TRAIL_SEED: int = 20261213
## 隠れている逃げた猫を抱えられる、プレイヤーの足元からの水平距離 (m)。手の届く距離 (HandController.REACH_M) より短い、
## しゃがんで手を伸ばす距離
const CARRY_RANGE_M: float = 1.5
## 探し物と毛の跡の高さを床の毛に合わせ直す間隔 (秒)。床の毛は取るたびに下がるが、毎フレーム測り直すほどは変わらない
const HEIGHT_REFRESH_SECONDS: float = 0.25
## 床の毛が 1 本ずつ重なる屋敷 (層の面を作らない本数) で、物の下にある毛とみなす水平の半径 (m)。探し物の大きさの半分ほど
const LOOSE_HAIR_RADIUS_M: float = 0.1

## 住人の依頼の一覧の画面 (create で作り、ui_root に足す)
var panel: RequestListPanel = null
## 参照中の GameState
var _game_state: Node = null
## 探し物 id -> 屋敷に置いた探し物のノード
var _item_nodes: Dictionary = {}
## 毛の跡の毛の塊の親
var _trail_root: Node3D = null
## 依頼の出来事を出す画面の知らせ
var _notices: HudNotices = null
## 床の毛の層の高さを取る屋敷
var _world: MansionWorld = null
## 一覧を開閉してよいか (プレイ中で、ほかの画面が開いていない時に true を返す。main が渡す)
var _can_toggle: Callable = Callable()
## 床の面 (扉の開口の床を含む) の HairField の添字
var _floor_indices: Array[int] = []
## 探し物と毛の跡の高さを次に合わせ直すまでの残り秒数
var _height_remaining: float = 0.0


## 依頼のノードを作って host (メインシーン) に足し、閉じたままの一覧の画面を ui_root の中央に置いて返す。
## can_toggle は一覧を開閉してよいか (プレイ中で、ほかの画面が開いていない時に true) を返す
static func create(
	host: Node, game_state: Node, world: MansionWorld, notices: HudNotices, ui_root: Control,
	can_toggle: Callable
) -> RequestController:
	var controller: RequestController = RequestController.new()
	controller.name = "Requests"
	controller._game_state = game_state
	controller._world = world
	controller._notices = notices
	controller._can_toggle = can_toggle
	host.add_child(controller)
	controller.panel = RequestListPanel.new()
	controller.panel.name = "RequestListPanel"
	controller.panel.visible = false
	# 1280x720 の画面で、探し物 5 行・スーツ・猫 1 行が折り返さずに収まる大きさ (CI の撮影で確かめた)
	controller.panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	controller.panel.offset_left = -440.0
	controller.panel.offset_right = 440.0
	controller.panel.offset_top = -300.0
	controller.panel.offset_bottom = 300.0
	ui_root.add_child(controller.panel)
	controller.panel.close_requested.connect(controller.toggle_panel)
	game_state.request_event.connect(controller._on_request_event)
	game_state.state_changed.connect(controller.refresh)
	return controller


## ツリー離脱時にシグナル接続を外す
func _exit_tree() -> void:
	if _game_state != null and is_instance_valid(_game_state):
		if _game_state.request_event.is_connected(_on_request_event):
			_game_state.request_event.disconnect(_on_request_event)
			_game_state.state_changed.disconnect(refresh)


## J キーで一覧を開閉する (開いている間は main が歩く・つまむ・道具を使う操作を止める)
func _unhandled_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if (
		key_event != null and key_event.pressed and not key_event.echo
		and key_event.physical_keycode == TOGGLE_KEY and bool(_can_toggle.call())
	):
		toggle_panel()
		get_viewport().set_input_as_handled()


## 一覧の開閉を切り替える (開く時はマウスの捕捉を解く。headless ではマウスモードを変えない)
func toggle_panel() -> void:
	if not panel.visible:
		panel.refresh(_game_state)
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	panel.visible = not panel.visible


## 屋敷を組み直した時に、探し物と毛の跡のノードを作り直す
func rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	_item_nodes.clear()
	_trail_root = Node3D.new()
	_trail_root.name = "RunawayTrail"
	add_child(_trail_root)
	var layout: MansionLayout = _game_state.current_layout if _game_state != null else null
	if layout == null:
		return
	_floor_indices.clear()
	for surface_index: int in range(layout.surfaces.size()):
		if layout.surfaces[surface_index].surface_type == MansionLayout.SURFACE_FLOOR:
			_floor_indices.append(surface_index)
	for spot: MansionLayout.FoundItemSpotDef in layout.found_item_spots:
		var item: Node3D = _build_item(spot)
		add_child(item)
		_item_nodes[spot.found_item_id] = item
	var core: ArrayMesh = _build_trail_core()
	var strands: MultiMesh = _build_trail_strands()
	var strand_material: StandardMaterial3D = HairLook.build_material()
	for point: Vector3 in RequestRulesScript.trail_points(layout):
		var clump: MeshInstance3D = MeshInstance3D.new()
		clump.mesh = core
		clump.position = point
		# 同じ形の塊が並んで見えないよう、場所ごとに回す
		clump.rotation.y = point.x * 2.3 + point.z * 3.1
		_trail_root.add_child(clump)
		var fluff: MultiMeshInstance3D = MultiMeshInstance3D.new()
		fluff.multimesh = strands
		fluff.material_override = strand_material
		fluff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		clump.add_child(fluff)
	refresh()


## 探し物の見え方 (毛の上に出てきた物だけを置く) と毛の跡 (猫が隠れている間だけ) を状態に合わせ、開いている一覧を描き直す
func refresh() -> void:
	if _game_state == null:
		return
	for found_item_id: Variant in _item_nodes.keys():
		var item: FoundItemProgress = _game_state.requests.find_item(found_item_id)
		(_item_nodes[found_item_id] as Node3D).visible = (
			item != null and item.condition == FoundItemProgressScript.Condition.FOUND
		)
	if _trail_root != null:
		_trail_root.visible = _game_state.requests.runaway_status() == &"escaped"
	# 見えるようになった物が、次に高さを合わせ直すまで床の毛の下に沈んで見えないよう、次のフレームで合わせる
	_height_remaining = 0.0
	if panel != null and panel.visible:
		panel.refresh(_game_state)


## 見えている探し物と毛の跡を、床の毛の今の高さに乗せる (床の毛は取ると下がり、猫が落とすと上がる)
func _process(delta: float) -> void:
	_height_remaining -= delta
	if _height_remaining > 0.0 or _world == null or _world.get_hair_field() == null:
		return
	_height_remaining = HEIGHT_REFRESH_SECONDS
	for found_item_id: Variant in _item_nodes.keys():
		var item: Node3D = _item_nodes[found_item_id]
		if item.visible:
			item.position.y = maxf(
				_game_state.requests.find_spot(found_item_id).position.y, floor_hair_top(item.position)
			)
	if _trail_root != null and _trail_root.visible:
		for clump: Node3D in _trail_root.get_children():
			clump.position.y = floor_hair_top(clump.position)


## 点 point の真上の、床の毛の上端の高さ (m)。層の面がある屋敷は層の高さ、1 本ずつ重なる屋敷は近くの毛の根元のいちばん高い所
func floor_hair_top(point: Vector3) -> float:
	var field: Node3D = _world.get_hair_field()
	var top: float = field.floor_height_at(point)
	if top > 0.0:
		return top
	# 照会は根元までの直線の距離で行うため、重なる毛の層の真ん中の高さから探す
	var center: Vector3 = Vector3(point.x, LooseHairPiles.LAYER_HEIGHT_M * 0.5, point.z)
	for surface_index: int in _floor_indices:
		for hair_id: int in field.find_hairs_near(
			surface_index, center, LOOSE_HAIR_RADIUS_M, field.get_surface_remaining_count(surface_index),
			false
		):
			top = maxf(top, field.get_hair_transform(hair_id).origin.y)
	return top


## 探し物のノードを返す (無い探し物は null。検証用)
func get_item_node(found_item_id: StringName) -> Node3D:
	return _item_nodes.get(found_item_id)


## 毛の跡の毛の塊の数と、見えているかを返す ({"count", "visible"}。検証用)
func get_trail_state() -> Dictionary:
	if _trail_root == null:
		return {"count": 0, "visible": false}
	return {"count": _trail_root.get_child_count(), "visible": _trail_root.visible}


## プレイヤーが足元 player_position にいる時の操作を行う: 隠れている逃げた猫に近ければ抱え、持ち主の部屋にいれば
## 抱えた猫を届け、その部屋の住人の取った探し物を返す。プレイ中に毎フレーム呼ぶ
func interact_at(player_position: Vector3) -> void:
	if _game_state == null or _game_state.current_layout == null:
		return
	var layout: MansionLayout = _game_state.current_layout
	var requests: RefCounted = _game_state.requests
	if requests.runaway_status() == &"escaped":
		if can_carry(player_position, RequestRulesScript.runaway_hiding_point(layout)):
			requests.carry_runaway_cat()
	var room: MansionLayout.RoomDef = LookPrototypeRoomScript.room_at(layout, player_position)
	if room == null:
		return
	requests.deliver_runaway_cat(room.room_id)
	for spot: MansionLayout.FoundItemSpotDef in layout.found_item_spots:
		if spot.room_id == room.room_id:
			requests.return_item(spot.found_item_id, room.room_id)


## 足元 player_position から、隠れている所 hiding まで抱えられる距離か (水平の距離が CARRY_RANGE_M 以内)
static func can_carry(player_position: Vector3, hiding: Vector3) -> bool:
	return (
		Vector2(player_position.x - hiding.x, player_position.z - hiding.z).length()
		<= CARRY_RANGE_M
	)


## 毛の跡の塊の芯。縁の不揃いな低い山で、毛束の隙間から床が透けて点の集まりに見えるのを防ぐ
static func _build_trail_core() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in range(TRAIL_CORE_SEGMENTS.y):
		for segment: int in range(TRAIL_CORE_SEGMENTS.x):
			# 1 つの四角を三角形 2 枚にする (x が 1 周の向き、y が中心から縁の向きの番号)
			for corner: Vector2i in [
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1),
				Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1),
			]:
				var angle: float = TAU * float(segment + corner.x) / float(TRAIL_CORE_SEGMENTS.x)
				var from_center: float = float(ring + corner.y) / float(TRAIL_CORE_SEGMENTS.y)
				# 縁ほど床の影を受けて暗く見えるよう、縁に向けて 2 割まで暗くする
				tool.set_color(TRAIL_COLOR.darkened(0.2 * from_center * from_center))
				tool.add_vertex(_trail_surface(angle, from_center))
	tool.index()
	tool.generate_normals()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	# 毛の塊は光を返さないので、つやを出さない
	material.roughness = 1.0
	tool.set_material(material)
	return tool.commit()


## 毛の跡の塊の芯の表面の点。向き angle、中心から縁までの割合 from_center (0〜1) の所の、塊の中の座標
static func _trail_surface(angle: float, from_center: float) -> Vector3:
	# 周期の違う 2 つの波を足し、丸い円盤に見えない不揃いな縁にする (1 周で元に戻るよう、波の数は整数)
	var outline: float = 1.0 + 0.16 * sin(angle * 3.0 + 0.7) + 0.09 * sin(angle * 7.0 + 2.0)
	return (
		Vector3.RIGHT.rotated(Vector3.UP, angle) * from_center * outline * TRAIL_CLUMP_RADIUS_M
		+ Vector3.UP * (1.0 - from_center * from_center) * TRAIL_CLUMP_HEIGHT_M
	)


## 毛の跡の塊の表面に寝かせる毛束 (屋敷の毛と同じ形)。中心から外へ流し、山の傾きに沿わせる
static func _build_trail_strands() -> MultiMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = TRAIL_SEED
	var strands: MultiMesh = MultiMesh.new()
	strands.transform_format = MultiMesh.TRANSFORM_3D
	strands.use_colors = true
	strands.mesh = HairLook.build_mesh()
	strands.instance_count = TRAIL_STRANDS
	for strand: int in range(TRAIL_STRANDS):
		var angle: float = rng.randf() * TAU
		# 平方根を取ると円の中に一様に散る。縁の 8 割までに根元を置き、毛先だけが輪郭から出るようにする
		var from_center: float = sqrt(rng.randf()) * 0.8
		# 毛束は +Z に伸びるため、外向きに揃えるには向きに 90 度を足す。左右に 1 rad まで散らして放射状に見せない
		var basis: Basis = Basis.from_euler(Vector3(
			atan(2.0 * from_center * TRAIL_CLUMP_HEIGHT_M / TRAIL_CLUMP_RADIUS_M),
			angle + PI * 0.5 + rng.randf_range(-1.0, 1.0), 0.0
		))
		# 芯の面と重なってちらつかないよう、3 mm 浮かせる
		strands.set_instance_transform(
			strand, Transform3D(basis, _trail_surface(angle, from_center) + Vector3.UP * 0.003)
		)
		strands.set_instance_color(strand, TRAIL_COLOR.darkened(rng.randf() * 0.12))
	return strands


## 探し物 1 つの見た目 (種類の形と名前の札) を、埋めた面の向きに合わせて作る
func _build_item(spot: MansionLayout.FoundItemSpotDef) -> Node3D:
	var kind: Dictionary = RequestRulesScript.kind_for_item_id(spot.found_item_id)
	var root: Node3D = Node3D.new()
	root.name = "FoundItem_%s" % String(spot.found_item_id)
	root.position = spot.position
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = FoundItemShapes.mesh(kind["id"])
	body.basis = _game_state.current_layout.find_surface(spot.surface_id).basis.orthonormalized()
	root.add_child(body)
	var label: Label3D = Label3D.new()
	label.name = "NameLabel"
	label.text = str(kind["name"])
	label.font = UiTheme.FONT
	# 文字の大きさ・縁取り・表示の大きさは猫の名前の札 (AutomationController) とそろえる
	label.font_size = 40
	label.pixel_size = 0.0022
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# 毛や家具の縁に隠れた小さな物の場所が分かるよう、札は手前の物を透かして見せる
	label.no_depth_test = true
	label.position = Vector3.UP * ITEM_LABEL_LIFT_M
	root.add_child(label)
	return root


## 依頼の出来事を受け取り、見え方を描き直して知らせの文言を出す
func _on_request_event(event: Dictionary) -> void:
	refresh()
	var text: String = notice_text(event)
	if text.is_empty():
		return
	_notices.show_request_notice(text)
	notice_posted.emit(text)


## 依頼の出来事 event (RequestState の request_event の辞書) の知らせの文言。出さない出来事は空
static func notice_text(event: Dictionary) -> String:
	match event.get("kind"):
		RequestStateScript.EVENT_REVEALED:
			var kind: Dictionary = RequestRulesScript.kind_for_item_id(event["found_item_id"])
			return "探し物が出てきた: %s (%sで丁寧に取る)" % [
				kind["name"], ToolCatalogScript.find_tool(kind["match_tool"]).get("name", "")
			]
		RequestStateScript.EVENT_TAKEN:
			return "%sを%s取った" % [
				RequestRulesScript.kind_for_item_id(event["found_item_id"])["name"],
				"きれいに" if event["condition"] == FoundItemProgressScript.Condition.CLEAN else "傷めて",
			]
		RequestStateScript.EVENT_RETURNED:
			return "%sを返した: 次の掃除代にお礼 +%d 円" % [
				RequestRulesScript.kind_for_item_id(event["found_item_id"])["name"], int(event["reward"])
			]
		RequestStateScript.EVENT_SUIT_CLEARED:
			return "黒いスーツの毛を取り切った: 次の掃除代に +%d 円" % int(event["reward"])
		RequestStateScript.EVENT_CAT_ESCAPED:
			return "%sが逃げた: 毛の跡をたどって探す" % _runaway_cat_name()
		RequestStateScript.EVENT_CAT_CARRIED:
			return "%sを抱えた: 持ち主の部屋に届ける" % _runaway_cat_name()
		RequestStateScript.EVENT_CAT_RETURNED:
			return "%sを届けた: 住人がご機嫌になった" % _runaway_cat_name()
	return ""


## 逃げる猫の名前
static func _runaway_cat_name() -> String:
	return str(CatRulesScript.CATS[RequestRulesScript.RUNAWAY_CAT_INDEX]["name"])
