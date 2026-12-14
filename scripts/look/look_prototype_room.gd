class_name LookPrototypeRoom
extends Node3D
## 見た目の方向 (issue #19 の試作を、issue #15 で屋敷の全部の部屋に広げた) を、屋敷に重ねるノード。
## 写実寄りの材質・窓から差す光と影を全部の部屋に付け、光・影・色の環境は屋敷のどこかの部屋の中にいる間だけ切り替える。
## 毛と画面の手は MansionWorld と手で毛を取る操作 (#9) が描く物をそのまま使い、ここでは描かない。
## MansionWorld の子は作り直しのたびに解放されるため、自分の物は自分の子に置き、
## MansionWorld のノードには材質と影の設定だけを上書きする。既製のモデルで描く物 (FurnitureModels) の材質はモデルの物を使う。

## 屋敷の 3D ノード (壁の厚みの単一の正)
const MansionWorldScript := preload("res://scripts/mansion/mansion_world.gd")

## 掃除ロボットの置き物を置く部屋の番号。0 はプレイヤーが最初に立つ部屋 (MansionBuilder の初期位置) で、
## 撮影の初期位置から見えるため
const ROBOT_ROOM_INDEX: int = 0
## 布の写実の素材 (Poly Haven の CC0。出典は assets/CREDITS.md)。どれも色 (Diffuse) と凹凸 (OpenGL の向きの法線) の 1k の写真
## カーペットの色の写真
const CARPET_ALBEDO: Texture2D = preload(
	"res://assets/textures/dirty_carpet/dirty_carpet_diff_1k.jpg"
)
## カーペットの凹凸の写真
const CARPET_NORMAL: Texture2D = preload(
	"res://assets/textures/dirty_carpet/dirty_carpet_nor_gl_1k.jpg"
)
## ニットの掛け布の色の写真
const KNIT_ALBEDO: Texture2D = preload(
	"res://assets/textures/knitted_fleece/knitted_fleece_diff_1k.jpg"
)
## ニットの掛け布の凹凸の写真
const KNIT_NORMAL: Texture2D = preload(
	"res://assets/textures/knitted_fleece/knitted_fleece_nor_gl_1k.jpg"
)
## スーツの生地の色の写真
const SUIT_ALBEDO: Texture2D = preload(
	"res://assets/textures/poly_wool_herringbone/poly_wool_herringbone_diff_1k.jpg"
)
## スーツの生地の凹凸の写真
const SUIT_NORMAL: Texture2D = preload(
	"res://assets/textures/poly_wool_herringbone/poly_wool_herringbone_nor_gl_1k.jpg"
)
## 写真の布の素材が 1 回繰り返す長さ (m)。素材の写真 1 枚が写す実物の大きさで繰り返すと、編み目と毛足が実物の
## 大きさになる。大きさは Poly Haven の API (https://api.polyhaven.com/assets?t=textures) の dimensions (mm。
## 2026-11-27 に取得)。カーペット (dirty_carpet) は 600x600 mm
const CARPET_REPEAT_M: float = 0.6
## ニット (knitted_fleece) の写真の繰り返しの長さ (m)。写真は 266x270 mm
const KNIT_REPEAT_M: float = 0.27
## スーツの生地 (poly_wool_herringbone) の写真の繰り返しの長さ (m)。写真は 270x276 mm
const SUIT_REPEAT_M: float = 0.27
## 自動化の構図で掃除ロボットが毛を取った帯の毛を消す高さの上限 (m)。床 (0.01) とカーペット (0.04) の毛だけを消し、
## 家具の上の毛を残す高さ
const ROBOT_CLEAR_MAX_Y_M: float = 0.1
## 掃除ロボットの半径 (m)。家庭用の円盤型の掃除ロボットの標準 (直径 34 cm)
const ROBOT_RADIUS_M: float = 0.17
## 掃除ロボットの高さ (m)。家具の下に入れる家庭用の標準 (9 cm 前後)
const ROBOT_HEIGHT_M: float = 0.085
## 掃除ロボットが毛を取りながら走った帯 (部屋の幅に対する比率)。z_ratio は帯の Z 位置、end_x_ratio はロボットが今いる X 位置。
## 一人称の初期位置 (部屋の中心から +Z へ 0.36 の比率。MansionBuilder.SPAWN_BACK_OFFSET_RATIO) から少し見下ろした時に、
## 3 台が手前から奥へ重ならずに画面に入る Z と、台ごとに違う進み具合に見える X を選んだ
const ROBOT_LANES: Array[Dictionary] = [
	{"z_ratio": -0.20, "end_x_ratio": -0.05},
	{"z_ratio": 0.0, "end_x_ratio": 0.17},
	{"z_ratio": 0.10, "end_x_ratio": -0.12},
]
## 掃除ロボットが走り始めた壁からの距離 (m)。充電台の前から走り出した見た目にする
const ROBOT_LANE_START_MARGIN_M: float = 0.45
## 窓の幅と高さ (m)。洋館の縦長の窓の標準寸法
const WINDOW_SIZE_M: Vector2 = Vector2(1.5, 1.6)
## 窓の中心の床からの高さ (m)。窓の下端が床から 0.8 m になる高さ
const WINDOW_CENTER_HEIGHT_M: float = 1.6
## 窓の外の昼の光の色。曇りの日の昼の空のやや青い白
const DAYLIGHT_COLOR: Color = Color(0.86, 0.92, 1.0)
## 窓から差す光の強さ。部屋の天井の灯り (MansionWorld.ROOM_LIGHT_ENERGY) より強くし、
## 窓の側から影が落ちる向きを主にする値。7.0 では窓辺の白い猫と白いソファが同じ白に飛んで境が消えたため
## (issue #180 の変更前の撮影 screenshot-held-rubber_glove-selected)、影の向きが残る範囲で下げた
const DAYLIGHT_ENERGY: float = 5.5
## 窓から差す光の到達距離 (部屋の幅に対する倍率)。反対の壁まで届く倍率
const DAYLIGHT_RANGE_RATIO: float = 1.6
## 窓から差す光の広がり (度)。窓 1 枚から床の半分を照らす角度
const DAYLIGHT_SPOT_ANGLE_DEG: float = 55.0
## 窓から差す光を下へ傾ける角度 (rad)。昼過ぎの日差しが床に斜めに落ちる角度 (約 35 度)
const DAYLIGHT_TILT_RAD: float = 0.6
## 木立と空の明暗を残し、空の青が白く飛ばないようにする発光の強さ
const WINDOW_VIEW_ENERGY: float = 0.75
## 試作の部屋の環境光の強さ。既定 (main.tscn の WorldEnvironment) より下げ、窓と灯りの影が見える値 (CI の撮影で影が見えることを目視した)
const PROTOTYPE_AMBIENT_ENERGY: float = 0.45
## 試作の部屋の露出。環境光を下げた分を戻し、暗くなりすぎないための値。1.25 では日なたの白い物と床の毛の明るい色が
## 白く飛んで木目の照り返しと混ざったため (issue #180 の変更前の撮影)、1.15 に下げた
const PROTOTYPE_EXPOSURE: float = 1.15
## 試作の部屋の家具の陰の濃さ (SSAO の強さ)。家具の足元と壁の隅に陰が付く値
const PROTOTYPE_SSAO_INTENSITY: float = 1.6
## 生成するテクスチャ (木目・壁紙・ノイズ) の 1 辺の画素数。木目と壁紙はノイズの画像を同じ画素の位置で読むため
## 全部同じ大きさにする。128 は床の 1 枚の板 (32 画素) が 1280x720 で潰れない最小の解像度
const GENERATED_TEXTURE_SIZE: int = 128
## 1 枚の板の幅 (画素)。テクスチャ 1 枚に 4 枚の板を並べる
const WOOD_PLANK_PX: int = 32
## 床のテクスチャが 1 回繰り返す長さ (m)。1 枚の板の幅を 15 cm (洋館の床板の標準) にする長さ
const FLOOR_TEXTURE_REPEAT_M: float = 0.6
## 布・ニット・カーペットのテクスチャが 1 回繰り返す長さ (m)。毛足の凹凸が 1 cm 前後に見える長さ
const FABRIC_TEXTURE_REPEAT_M: float = 0.25
## 壁紙のテクスチャが 1 回繰り返す長さ (m)。縦の縞が 8 cm 間隔に見える長さ
const WALLPAPER_TEXTURE_REPEAT_M: float = 0.5
## 生成するテクスチャの画素の形式。RGB8 は Vulkan (CI の lavapipe) が受け付けず、読み込みのたびに RGBA8 へ変換して
## WARNING を出す (PR #30 の CI の --verbose の実行で観測) ため、最初から RGBA8 で作る
const TEXTURE_IMAGE_FORMAT: Image.Format = Image.FORMAT_RGBA8

## MansionWorld が付けるノード名 (衝突体付きは StaticBody3D の名前) から、試作の材質の種類への対応
const NODE_MATERIAL_KINDS: Dictionary = {
	"Floor": &"floor",
	"Ceiling": &"ceiling",
	"Panel": &"wall",
	"LeftPanel": &"wall",
	"RightPanel": &"wall",
	"HeaderPanel": &"wall",
	"Baseboard": &"dark_wood",
	"FrameLeft": &"dark_wood",
	"FrameRight": &"dark_wood",
	"FrameTop": &"dark_wood",
	"CarpetBody": &"carpet",
	"CarpetTrim": &"carpet_trim",
	"KnitThrow": &"knit",
	"KnitDrape": &"knit",
	"KnitEdges": &"knit",
	"SuitJacket": &"suit",
	"SuitShoulders": &"suit",
	"SleeveLeft": &"suit",
	"SleeveRight": &"suit",
	"Base": &"metal",
	"Pole": &"metal",
	"Hanger": &"metal",
	"RackBar": &"metal",
	"WallHook": &"metal",
}

## 掃除ロボットの部位の名前 -> メッシュ (_build_robot_meshes。台数に依らず 1 回だけ作って使い回す)
static var _robot_meshes: Dictionary = {}

## 掃除ロボットの置き物を置く部屋 (レイアウトの ROBOT_ROOM_INDEX の部屋。無い時は null)
var _robot_room: MansionLayout.RoomDef = null
## 見た目を重ねたレイアウト (環境を切り替える部屋の範囲。無い時は null)
var _layout: MansionLayout = null
## 部屋の中にいるかを見るプレイヤー
var _player: Node3D = null
## 環境 (光・影・色) を差し替える WorldEnvironment
var _world_environment: WorldEnvironment = null
## main.tscn が持つ既定の環境 (試作の部屋の外で使う)
var _base_environment: Environment = null
## 試作の部屋の中で使う環境
var _prototype_environment: Environment = null
## 試作の部屋の中で試作の見た目を出しているか
var _prototype_active: bool = false
## タイトルを抜けて屋敷を歩いているか (タイトルの画面と起動の録画の明るさを変えないため、歩いている間だけ試作を出す)
var _playing: bool = false
## 窓・光・掃除ロボットの親 (作り直しのたびに入れ替える)
var _content_root: Node3D = null
## 掃除ロボットと充電台の親
var _robots_root: Node3D = null
## 材質の種類 (NODE_MATERIAL_KINDS の値) から試作の材質への対応 (テクスチャの生成は 1 回だけにする)
var _materials: Dictionary = {}
## 窓の外の景色の絵 (_ensure_materials で 1 回だけ作り、全部の部屋の窓で使い回す)
var _outdoor_texture: ImageTexture = null


## 部屋の中にいるかに合わせて、環境を切り替える
func _process(_delta: float) -> void:
	_refresh_active()


## 部屋の中にいるかを見るプレイヤーと、差し替える環境を受け取る。2 回呼んでも試作の環境は作り直さない
func setup(player: FirstPersonPlayer, world_environment: WorldEnvironment) -> void:
	_player = player
	_world_environment = world_environment
	# 試作の見た目を出している間に呼ばれると、今の環境は試作の環境のため、既定の環境として取り込まない
	if _prototype_environment == null or world_environment.environment != _prototype_environment:
		_base_environment = world_environment.environment
		_prototype_environment = build_prototype_environment(_base_environment)
	_refresh_active()


## タイトルを抜けて屋敷を歩いているか (main.gd が画面の切り替えで呼ぶ) を受け取り、試作の見た目の表示を合わせる
func set_playing(playing: bool) -> void:
	_playing = playing
	_refresh_active()


## レイアウトの全部の部屋に見た目を重ねる。MansionWorld.rebuild の後に毎回呼ぶ (前回の物は消してから作る)。
## layout が null か部屋が無い時は何も重ねない
func apply(layout: MansionLayout, world: MansionWorld) -> void:
	_clear_content()
	_robot_room = null
	_layout = null
	if layout == null or layout.rooms.size() <= ROBOT_ROOM_INDEX:
		_refresh_active()
		return
	_layout = layout
	_robot_room = layout.rooms[ROBOT_ROOM_INDEX]
	_content_root = Node3D.new()
	_content_root.name = "PrototypeContent"
	add_child(_content_root)

	_ensure_materials()
	_override_room_materials(layout, world)
	_prototype_environment = build_prototype_environment(_base_environment)
	if layout.building_id in [&"cat_island", &"city"]:
		_prototype_environment.background_mode = Environment.BG_COLOR
		_prototype_environment.background_color = (
			Color("93d2ef") if layout.building_id == &"cat_island" else Color("eaa486")
		)
		_refresh_active()
		return
	for room_index: int in range(layout.rooms.size()):
		var room_content: Node3D = Node3D.new()
		room_content.name = String(layout.rooms[room_index].room_id)
		_content_root.add_child(room_content)
		_add_window_and_daylight(layout.rooms[room_index], room_content)
		_enable_room_light_shadow(world, room_index)
	_refresh_active()


## 掃除ロボットが部屋を回っている構図にする (掃除ロボットはまだ無いため、形だけの置き物と、走った帯の毛を消した絵)。
## hair_field (MansionWorld の毛) から帯の床とカーペットの毛を消し、消した本数を返す。消した毛は保存データの本数に
## 数えないため、撮影 (scripts/dev/screenshot.gd) の最後の絵にだけ使う。apply の前に呼んだ時は 0
func show_automation_props(hair_field: Node3D) -> int:
	if _robot_room == null or _content_root == null:
		return 0
	if _robots_root != null:
		_content_root.remove_child(_robots_root)
		_robots_root.free()
	_robots_root = Node3D.new()
	_robots_root.name = "Robots"
	_content_root.add_child(_robots_root)

	var lane_start_x: float = (
		_robot_room.center.x - _robot_room.size.x * 0.5 + ROBOT_LANE_START_MARGIN_M
	)
	var removed: int = 0
	for lane_index: int in range(ROBOT_LANES.size()):
		var lane: Dictionary = ROBOT_LANES[lane_index]
		var lane_z: float = _robot_room.center.z + float(lane["z_ratio"]) * _robot_room.size.z
		var robot_x: float = _robot_room.center.x + float(lane["end_x_ratio"]) * _robot_room.size.x
		_add_robot(_robots_root, "Robot%d" % lane_index, Vector3(robot_x, 0.0, lane_z))
		removed += _remove_hairs_in_lane(hair_field, lane_start_x, robot_x, lane_z)
	_add_dock(_robots_root)
	return removed


## 掃除ロボットの置き物を置く部屋の id (見た目を重ねていない時は空)
func get_robot_room_id() -> StringName:
	return _robot_room.room_id if _robot_room != null else &""


## 部屋 room_id の窓のノード (窓を付けなかった時は null)。room_id を省くと掃除ロボットを置く部屋
func get_window_node(room_id: StringName = &"") -> Node3D:
	return _room_content_child(room_id, "Window") as Node3D


## 部屋 room_id の窓から差す光 (窓を付けなかった時は null)。room_id を省くと掃除ロボットを置く部屋
func get_daylight(room_id: StringName = &"") -> SpotLight3D:
	return _room_content_child(room_id, "Daylight") as SpotLight3D


## 部屋 room_id (空なら掃除ロボットを置く部屋) に重ねた物のうち、名前が child_name の物 (無い時は null)
func _room_content_child(room_id: StringName, child_name: String) -> Node:
	if _content_root == null or _robot_room == null:
		return null
	return _content_root.get_node_or_null(
		"%s/%s" % [String(_robot_room.room_id if room_id.is_empty() else room_id), child_name]
	)


## 置いた掃除ロボットの台数
func get_robot_count() -> int:
	if _robots_root == null:
		return 0
	var count: int = 0
	for child: Node in _robots_root.get_children():
		if String(child.name).begins_with("Robot"):
			count += 1
	return count


## 試作の部屋の中で試作の見た目を出しているか
func is_prototype_active() -> bool:
	return _prototype_active


## 試作の材質の種類 (NODE_MATERIAL_KINDS の値) に対応する材質を返す。知らない種類は null
func get_material_for_kind(kind: StringName) -> StandardMaterial3D:
	_ensure_materials()
	return _materials.get(kind, null)


## レイアウト layout の部屋のうち、world_position を床の範囲に含む最初の部屋を返す (どの部屋にも無い時と layout が null の時は null)
static func room_at(layout: MansionLayout, world_position: Vector3) -> MansionLayout.RoomDef:
	if layout == null:
		return null
	for room: MansionLayout.RoomDef in layout.rooms:
		if is_inside_room(room, world_position):
			return room
	return null


## 位置が部屋の床の範囲 (壁の内側。高さは問わない) の中か
static func is_inside_room(room: MansionLayout.RoomDef, world_position: Vector3) -> bool:
	return (
		absf(world_position.x - room.center.x) <= room.size.x * 0.5
		and absf(world_position.z - room.center.z) <= room.size.z * 0.5
	)


## 窓を付ける壁 (ドアの無い壁を西・南・東・北の順に探す)。全部の壁にドアがある時は空
static func window_wall_side(room: MansionLayout.RoomDef) -> StringName:
	if not room.open_west:
		return &"west"
	if not room.open_south:
		return &"south"
	if not room.open_east:
		return &"east"
	if not room.open_north:
		return &"north"
	return &""


## 既定の環境を写して、試作の部屋の環境 (ACES の色調・家具の陰・抑えた環境光) を作る。base が null の時は新しく作る
static func build_prototype_environment(base: Environment) -> Environment:
	var environment: Environment = (
		base.duplicate() as Environment if base != null else Environment.new()
	)
	environment.ambient_light_energy = PROTOTYPE_AMBIENT_ENERGY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = PROTOTYPE_EXPOSURE
	# 日なたの猫とソファの白に階調を残す。写実寄りの照明向けに推奨される下限を使う。
	# https://docs.godotengine.org/en/stable/classes/class_environment.html
	environment.tonemap_white = 6.0
	environment.ssao_enabled = true
	environment.ssao_intensity = PROTOTYPE_SSAO_INTENSITY
	return environment


## 歩いている間にプレイヤーが屋敷のどこかの部屋の中にいる時だけ、試作の環境を出す
func _refresh_active() -> void:
	var active: bool = (
		_playing
		and _layout != null
		and _player != null
		and is_instance_valid(_player)
		and _player.is_inside_tree()
		and room_at(_layout, _player.global_position) != null
	)
	_prototype_active = active
	var wanted_environment: Environment = _prototype_environment if active else _base_environment
	# 毎フレーム呼ばれるため、変わった時だけ差し替える
	if is_instance_valid(_world_environment) and _world_environment.environment != wanted_environment:
		_world_environment.environment = wanted_environment


## 前回作った窓・光・掃除ロボットを解放する
func _clear_content() -> void:
	if _content_root != null:
		remove_child(_content_root)
		_content_root.free()
	_content_root = null
	_robots_root = null


## 全部の部屋の床・壁・天井と、部屋に置いた物のメッシュに試作の材質を上書きする
func _override_room_materials(layout: MansionLayout, world: MansionWorld) -> void:
	if world == null:
		return
	for room: MansionLayout.RoomDef in layout.rooms:
		var room_node: Node = world.get_node_or_null("RoomsRoot/%s" % String(room.room_id))
		if room_node != null:
			_override_meshes_under(room_node)
	var objects_root: Node = world.get_node_or_null("ObjectsRoot")
	if objects_root == null:
		return
	for obj: MansionLayout.ObjectDef in layout.objects:
		var object_node: Node = objects_root.get_node_or_null(String(obj.object_id))
		if object_node != null:
			_override_meshes_under(object_node)


## node の下の MeshInstance3D のうち、NODE_MATERIAL_KINDS にある名前のものに試作の材質を付ける。
## 既製のモデル (FurnitureModels が置く "Model") の中はモデルの材質のまま残す
func _override_meshes_under(node: Node) -> void:
	for child: Node in node.get_children():
		if String(child.name) == "Model":
			continue
		if child is MeshInstance3D:
			var mesh_node_name: String = String(
				child.get_parent().name if child.get_parent() is StaticBody3D else child.name
			)
			if NODE_MATERIAL_KINDS.has(mesh_node_name):
				(child as MeshInstance3D).material_override = _materials[
					NODE_MATERIAL_KINDS[mesh_node_name]
				]
		_override_meshes_under(child)


## 部屋 room のドアの無い壁に、外の光で明るい窓と、窓から部屋へ差す影付きの光を、room_content の子に置く
func _add_window_and_daylight(room: MansionLayout.RoomDef, room_content: Node3D) -> void:
	var side: StringName = window_wall_side(room)
	if side.is_empty():
		return
	# 窓から部屋の内側へ向かう向きと、壁の内側の面の位置
	var inward: Vector3 = {
		&"west": Vector3.RIGHT,
		&"east": Vector3.LEFT,
		&"south": Vector3.FORWARD,
		&"north": Vector3.BACK,
	}[side]
	var wall_face: Vector3 = (
		room.center
		- inward * (
			(room.size.x if side == &"west" or side == &"east" else room.size.z) * 0.5
			- MansionWorldScript.WALL_THICKNESS_M
		)
		+ Vector3(0.0, WINDOW_CENTER_HEIGHT_M, 0.0)
	)
	var window_root: Node3D = Node3D.new()
	window_root.name = "Window"
	window_root.transform = Transform3D(Basis.looking_at(inward), wall_face)
	room_content.add_child(window_root)
	_build_window(window_root)

	var daylight: SpotLight3D = SpotLight3D.new()
	daylight.name = "Daylight"
	daylight.light_color = DAYLIGHT_COLOR
	daylight.light_energy = DAYLIGHT_ENERGY
	daylight.spot_range = maxf(room.size.x, room.size.z) * DAYLIGHT_RANGE_RATIO
	daylight.spot_angle = DAYLIGHT_SPOT_ANGLE_DEG
	daylight.shadow_enabled = true
	# 窓の面より 5 cm 内側から、部屋の内側へ向けて下へ傾ける (SpotLight3D は -Z を照らす)
	daylight.transform = Transform3D(
		Basis.looking_at(inward * cos(DAYLIGHT_TILT_RAD) + Vector3.DOWN * sin(DAYLIGHT_TILT_RAD)),
		wall_face + inward * 0.05,
	)
	room_content.add_child(daylight)


## 窓ガラス (外の光で光る面) と木の窓枠・桟をローカルの XY 面に組み立てる
func _build_window(window_root: Node3D) -> void:
	# ガラスは外の景色 (空・木立・芝生) の絵だけを光らせ、部屋の灯りを照り返さない (albedo を黒にする)
	var glass: StandardMaterial3D = make_material(Color.BLACK, 1.0)
	glass.emission_enabled = true
	# 既定の足し算 (EMISSION_OP_ADD) は emission の色に絵を足して白く飛ばすため、掛け算にして絵の色だけを光らせる
	# (Godot 4.7.2 の scene/resources/material.cpp: ADD は (emission + 絵)・MULTIPLY は (emission * 絵))
	glass.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	glass.emission = Color.WHITE
	glass.emission_texture = _outdoor_texture
	glass.emission_energy_multiplier = WINDOW_VIEW_ENERGY
	# 窓の部品は壁の内側の面 (z = 0) から部屋の内側 (-z) へ少し出して置く。ガラスを 5 mm、枠と桟を 1.5〜3 cm 出し、
	# 壁の面と重なってちらつかない最小の差にする。窓の下の枠は窓台として幅を 20 cm 広く・奥行を 9 cm にした。
	# ガラスは絵を 1 枚そのまま貼るため、面ごとに絵を分ける箱でなく板 (QuadMesh) にする。QuadMesh は +Z を向くため、
	# Y 軸で 180 度回して部屋の内側 (-Z) へ向ける
	var quad: QuadMesh = QuadMesh.new()
	quad.size = WINDOW_SIZE_M
	var glass_instance: MeshInstance3D = MeshInstance3D.new()
	glass_instance.name = "Glass"
	glass_instance.mesh = quad
	glass_instance.material_override = glass
	glass_instance.position = Vector3(0.0, 0.0, -0.005)
	glass_instance.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	window_root.add_child(glass_instance)
	var frame_material: StandardMaterial3D = _materials[&"dark_wood"]
	# 窓枠の太さ 7 cm・桟の太さ 4 cm (洋館の木製の窓の標準)
	var frame_width: float = 0.07
	var bar_width: float = 0.04
	var half: Vector2 = WINDOW_SIZE_M * 0.5
	for frame_def: Array in [
		[
			"FrameTop",
			Vector3(0.0, half.y, -0.02),
			Vector3(WINDOW_SIZE_M.x + frame_width, frame_width, 0.05),
		],
		["FrameBottom", Vector3(0.0, -half.y, -0.03), Vector3(WINDOW_SIZE_M.x + 0.2, frame_width, 0.09)],
		["FrameLeft", Vector3(-half.x, 0.0, -0.02), Vector3(frame_width, WINDOW_SIZE_M.y, 0.05)],
		["FrameRight", Vector3(half.x, 0.0, -0.02), Vector3(frame_width, WINDOW_SIZE_M.y, 0.05)],
		["BarVertical", Vector3(0.0, 0.0, -0.015), Vector3(bar_width, WINDOW_SIZE_M.y, 0.03)],
		# 横の桟は窓の中心より 1 割上 (上下の窓の高さが 4:6 の、洋館の上げ下げ窓の比率)
		["BarHorizontal", Vector3(0.0, half.y * 0.2, -0.015), Vector3(WINDOW_SIZE_M.x, bar_width, 0.03)],
	]:
		_add_box(window_root, frame_def[0], frame_def[1], frame_def[2], frame_material)


## MansionWorld が置いた room_index 番目の部屋の天井の灯りに影を付ける (光の当たり方だけを変え、灯りの数と位置は変えない)
func _enable_room_light_shadow(world: MansionWorld, room_index: int) -> void:
	if world == null:
		return
	var room_light: OmniLight3D = world.get_node_or_null(
		"LightsRoot/RoomLight_%d" % room_index
	) as OmniLight3D
	if room_light != null:
		room_light.shadow_enabled = true


## 掃除ロボットが走った帯 (X は lane_start_x〜robot_x、Z は lane_z ± ロボットの半径) にある床とカーペットの毛を
## hair_field から消し、消した本数を返す
static func _remove_hairs_in_lane(
	hair_field: Node3D, lane_start_x: float, robot_x: float, lane_z: float
) -> int:
	if hair_field == null:
		return 0
	# 消すと同じ表面の最後の毛が空いた位置へ移るため、消す毛を先に集めてから消す
	var lane_hair_ids: PackedInt32Array = PackedInt32Array()
	for surface_index: int in range(hair_field.get_surface_count()):
		for slot: int in range(hair_field.get_surface_visible_instance_count(surface_index)):
			var hair_id: int = hair_field.get_hair_id_at_slot(surface_index, slot)
			var origin: Vector3 = hair_field.get_hair_transform(hair_id).origin
			if (
				origin.y <= ROBOT_CLEAR_MAX_Y_M
				and origin.x >= minf(lane_start_x, robot_x)
				and origin.x <= maxf(lane_start_x, robot_x)
				and absf(origin.z - lane_z) <= ROBOT_RADIUS_M
			):
				lane_hair_ids.append(hair_id)
	var removed: int = 0
	for hair_id: int in lane_hair_ids:
		if hair_field.remove_hair(hair_id):
			removed += 1
	return removed




## 円盤型の掃除ロボット 1 台を形だけ置く。衝突体は付けない (歩く邪魔をしないため)
func _add_robot(parent_node: Node3D, robot_name: String, floor_position: Vector3) -> void:
	var robot: Node3D = Node3D.new()
	robot.name = robot_name
	robot.position = floor_position
	parent_node.add_child(robot)
	add_robot_body(robot)


## 円盤型の掃除ロボットの体 (本体・上蓋・前の緩衝材・後ろのセンサー・床との隙間の黒い縁) を、底の中心を原点に、
## 前 (緩衝材の側) を +X に向けて robot の子に置く。置き物の掃除ロボットと、自動化で走る掃除ロボット
## (AutomationController) の両方の形の単一情報源。既製の CC0 のモデルが無いため形は自作し (issue #15 で決めた)、
## 材質を写実に寄せる。各部の比率は、家庭用の円盤型の掃除ロボットの一般的な形 (本体の上に一回り小さい蓋、後ろ寄りの
## 小さなセンサーの突起、前の縁の緩衝材) を本体の半径と高さに対する割合で置いたもの。実在の製品の配色と意匠を避けた無地
static func add_robot_body(robot: Node3D) -> void:
	# 本体: 艶のある濃い灰色の樹脂。上塗り (clearcoat) で窓の光の映り込みを出す
	var body_material: StandardMaterial3D = make_material(Color(0.12, 0.12, 0.13), 0.35)
	body_material.clearcoat_enabled = true
	# 上塗りの強さ 0.6・粗さ 0.2 は、家電の樹脂の照りが見え、鏡のように映り込まない値
	body_material.clearcoat = 0.6
	body_material.clearcoat_roughness = 0.2
	# 緩衝材と床との隙間: 光をほぼ返さない黒いゴム
	var rubber_material: StandardMaterial3D = make_material(Color(0.03, 0.03, 0.03), 0.95)
	if _robot_meshes.is_empty():
		_robot_meshes = _build_robot_meshes()
	# 本体は下の縁を内へ丸めた円盤 (床との隙間の黒い縁は本体より内側の影に見せる)、上蓋は本体より一回り小さい
	# 丸い蓋で蓋の段差を見せる。センサーは上蓋から突き出す丸い塔で後ろ寄りに置き、緩衝材は前 (+X) の弧を覆う帯にする。
	# 上蓋の上端を ROBOT_HEIGHT_M にそろえる (形の寸法は _build_robot_meshes)
	_add_robot_part(robot, "Skirt", _robot_meshes["skirt"], rubber_material)
	_add_robot_part(robot, "Body", _robot_meshes["body"], body_material)
	# 上蓋: つや消しの明るい灰色の樹脂。本体との艶の差で蓋の継ぎ目を見せる
	_add_robot_part(robot, "Lid", _robot_meshes["lid"], make_material(Color(0.42, 0.43, 0.44), 0.6))
	_add_robot_part(robot, "Sensor", _robot_meshes["sensor"], body_material)
	_add_robot_part(robot, "Bumper", _robot_meshes["bumper"], rubber_material)
	# 緩衝材のノードの原点は前の弧の真ん中 (体の前の縁) に置き、ノードの位置で前の向きが分かるようにする
	(robot.get_node("Bumper") as Node3D).position = Vector3(ROBOT_RADIUS_M, 0.0, 0.0)
	# 前の左右の下に付いた回転ブラシ: 毛先の明るい灰色
	_add_robot_part(
		robot, "SideBrushes", _robot_meshes["brushes"], make_material(Color(0.55, 0.55, 0.52), 0.9)
	)


## 掃除ロボットの部位の名前 -> メッシュ。体の前は +X、床に置く底が原点
static func _build_robot_meshes() -> Dictionary:
	var meshes: Dictionary = {}
	var white: Callable = func(_point: Vector3) -> Color: return Color.WHITE
	var radius: float = ROBOT_RADIUS_M
	var height: float = ROBOT_HEIGHT_M
	var profiles: Dictionary = {
		"skirt": [Vector2(0.0, 0.0), Vector2(0.001, radius * 0.9), Vector2(height * 0.14, radius * 0.94),
			Vector2(height * 0.15, 0.0)],
		"body": [Vector2(height * 0.10, 0.0), Vector2(height * 0.11, radius * 0.93),
			Vector2(height * 0.20, radius), Vector2(height * 0.72, radius),
			Vector2(height * 0.80, radius * 0.97),
			Vector2(height * 0.84, radius * 0.9), Vector2(height * 0.85, 0.0)],
		"lid": [Vector2(height * 0.80, 0.0), Vector2(height * 0.81, radius * 0.87),
			Vector2(height * 0.95, radius * 0.85), Vector2(height * 0.99, radius * 0.78),
			Vector2(height * 1.0, 0.0)],
		"sensor": [Vector2(height * 0.9, 0.0), Vector2(height * 0.91, radius * 0.21),
			Vector2(height * 1.16, radius * 0.21), Vector2(height * 1.2, radius * 0.17),
			Vector2(height * 1.21, 0.0)],
	}
	for part: String in profiles:
		var tool: SurfaceTool = SweptMesh.begin()
		var profile: Array[Vector2] = []
		profile.assign(profiles[part])
		# センサーは後ろ寄り (中心から半径の 0.45 倍後ろ)
		SweptMesh.lathe(
			tool, Vector3(-radius * 0.45, 0.0, 0.0) if part == "sensor" else Vector3.ZERO, profile, white
		)
		meshes[part] = SweptMesh.finish(tool, SweptMesh.OVERRIDDEN_ROUGHNESS)
	# 緩衝材 (原点は体の前の縁。add_robot_body が前の縁に置く): 前の弧 (前から左右 75 度ずつ) を本体の側面の外に沿って覆う、縦長の楕円の断面の帯。両端は細くして閉じる
	var bumper: SurfaceTool = SweptMesh.begin()
	var centers: Array[Vector3] = []
	var radii: Array[Vector2] = []
	# 区切りの数は、150 度の弧が撮影で折れ線に見えない数
	var steps: int = 16
	for step: int in range(steps + 1):
		var angle: float = deg_to_rad(lerpf(-75.0, 75.0, float(step) / float(steps)))
		centers.append(
			Vector3(cos(angle), 0.0, sin(angle)) * (radius + 0.004) + Vector3.UP * height * 0.45
			- Vector3(radius, 0.0, 0.0)
		)
		# 断面の横 (基準の上向き) を帯の高さ、縦を厚みにする。両端は半径 0 で閉じる
		radii.append(
			Vector2(height * 0.22, 0.006) * (0.0 if step == 0 or step == steps else 1.0)
		)
	SweptMesh.sweep(bumper, centers, radii, white, Vector3.UP)
	meshes["bumper"] = SweptMesh.finish(bumper, SweptMesh.OVERRIDDEN_ROUGHNESS)
	# 回転ブラシ: 前の左右の縁の下に、床に沿って 3 本の毛を 120 度おきに張り出す
	var brushes: SurfaceTool = SweptMesh.begin()
	for side: float in [-1.0, 1.0]:
		var hub: Vector3 = Vector3(radius * 0.62, height * 0.06, side * radius * 0.6)
		for bristle: int in range(3):
			var angle: float = deg_to_rad(120.0 * bristle + 20.0 * side)
			var reach: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * radius * 0.42
			SweptMesh.sweep(
				brushes,
				[hub, hub + reach * 0.5, hub + reach + Vector3.DOWN * 0.004] as Array[Vector3],
				[Vector2(0.004, 0.004), Vector2(0.003, 0.003), Vector2.ZERO] as Array[Vector2],
				white,
				Vector3.UP,
			)
	meshes["brushes"] = SweptMesh.finish(brushes, SweptMesh.OVERRIDDEN_ROUGHNESS)
	return meshes


## 掃除ロボットの部位 mesh を、名前 node_name・材質 surface_material で robot の子に置く
static func _add_robot_part(
	robot: Node3D, node_name: String, mesh: Mesh, surface_material: Material
) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = node_name
	part.mesh = mesh
	part.material_override = surface_material
	robot.add_child(part)


## 掃除ロボットが走り始めた壁際に、形だけの充電台を置く
func _add_dock(parent_node: Node3D) -> void:
	# 充電台は幅 32 cm・高さ 12 cm・奥行 14 cm (家庭用の標準)。帯の始まりの壁 (-X) に付ける
	_add_box(
		parent_node,
		"Dock",
		Vector3(
			_robot_room.center.x - _robot_room.size.x * 0.5 + MansionWorldScript.WALL_THICKNESS_M + 0.07,
			0.06,
			_robot_room.center.z + float(ROBOT_LANES[1]["z_ratio"]) * _robot_room.size.z,
		),
		Vector3(0.14, 0.12, 0.32),
		# 色はロボットの本体と同じ系統の濃い灰色で、本体より 1 段明るくして形の境目を見せる。粗さは本体と同じ艶消し
		make_material(Color(0.18, 0.18, 0.19), 0.6),
	)


## 直方体メッシュのノードを parent_node の子に置く
static func _add_box(
	parent_node: Node3D,
	node_name: String,
	box_position: Vector3,
	box_size: Vector3,
	surface_material: Material,
) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = box_size
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.mesh = box
	mesh_instance.material_override = surface_material
	mesh_instance.position = box_position
	parent_node.add_child(mesh_instance)


## 試作の材質を 1 回だけ作る (テクスチャの画素を GDScript で埋めるため、作り直しのたびには作らない)
func _ensure_materials() -> void:
	if not _materials.is_empty():
		return
	# ノイズの周波数は、1 画素あたりの変化の速さ。0.32 は毛足の細かい凹凸 (数画素で変わる) に見える値。
	# 種はテクスチャごとに違う模様にするための任意の値
	var wood_height: Image = _make_wood_height_image()
	var fine_noise: Image = _make_noise_image(0.32, 7)

	# 粗さ (roughness) は物の表面の艶で決めた。塗装した木の床 0.62・濃い木 0.55 は窓の光を鈍く返す艶、
	# 壁紙 0.9・スーツ 0.9 は光を返さない紙と布、毛足のある物 (カーペット 0.98・縁 0.95・ニット 0.97) は
	# ほぼ光を返さない値
	# 凹凸の強さ (bump_map_to_normal_map の倍率) は、CI の撮影で凹凸が見え、照明で白く飛ばない範囲から材質ごとに選んだ
	# 床: 中くらいの茶の木の床板。板ごとの明るさの差・木目・板の継ぎ目の溝
	_materials[&"floor"] = _make_textured_material(
		Color(0.50, 0.33, 0.20), 0.62, wood_height, wood_height, 1.2, FLOOR_TEXTURE_REPEAT_M
	)
	# 濃い木 (巾木・窓枠・ドア枠): 床より暗くして、床と壁の境目と枠の輪郭が見える色
	_materials[&"dark_wood"] = make_material(Color(0.22, 0.14, 0.09), 0.55)
	# 壁: くすんだ緑灰の壁紙 (縦の細い縞)。窓の光の色を受けて写実寄りに見える彩度の低い色
	_materials[&"wall"] = _make_textured_material(
		Color(0.52, 0.56, 0.50), 0.9, _make_wallpaper_image(), null, 0.0, WALLPAPER_TEXTURE_REPEAT_M
	)
	# 天井: 漆喰のわずかに暖かい白。灯りを照り返さないよう粗さを高くする
	_materials[&"ceiling"] = make_material(Color(0.82, 0.81, 0.78), 0.95)
	# カーペット・ニット・スーツは写真の布の素材 (形は既製のモデルが無いため基本の形)。色の掛け合わせは写真の色を
	# 部屋の色に寄せる割合で、カーペットは臙脂、ニットはからし色、スーツは紺に寄せる (猫の毛が付くと目立つ色を保つ)。
	# 写真の平均の色 (sRGB の値。測り方は
	# `magick <diff の jpg> -resize 1x1! -format "%[fx:r] %[fx:g] %[fx:b]" info:`) は
	# カーペット (0.21, 0.18, 0.14)・ニット (0.33, 0.30, 0.25)・スーツ (0.47, 0.46, 0.44) で、どれも赤・緑・青の差が
	# 小さい茶灰のため、寄せる色の成分を残し、ほかの成分を下げる。スーツは写真がほかより明るいため、全体も下げる。
	# 粗さは布が光をほぼ散らす値で、毛足の長いカーペットとニットより、織りの詰まったスーツの生地をわずかに低くして
	# 生地の照りを残す
	_materials[&"carpet"] = _make_photo_material(
		CARPET_ALBEDO, CARPET_NORMAL, Color(0.95, 0.55, 0.55), 0.98, CARPET_REPEAT_M
	)
	_materials[&"knit"] = _make_photo_material(
		KNIT_ALBEDO, KNIT_NORMAL, Color(1.0, 0.78, 0.45), 0.97, KNIT_REPEAT_M
	)
	_materials[&"suit"] = _make_photo_material(
		SUIT_ALBEDO, SUIT_NORMAL, Color(0.35, 0.38, 0.5), 0.9, SUIT_REPEAT_M
	)
	# カーペットの縁: くすんだ金茶の房。臙脂の本体との明暗差でカーペットの輪郭が見える色
	_materials[&"carpet_trim"] = _make_textured_material(
		Color(0.58, 0.46, 0.24), 0.95, fine_noise, fine_noise, 1.5, FABRIC_TEXTURE_REPEAT_M
	)
	# 金属: ハンガーラックの柱。鏡面の艶は避け、つや消しの鉄にする
	var metal: StandardMaterial3D = make_material(Color(0.40, 0.40, 0.42), 0.6)
	# 0.6 は鉄の色が出て、鏡のように部屋を映さない金属らしさ
	metal.metallic = 0.6
	_materials[&"metal"] = metal
	var outdoor: Image = make_outdoor_image()
	outdoor.generate_mipmaps()
	_outdoor_texture = ImageTexture.create_from_image(outdoor)


## 木の床板の高さの画像 (明るいほど高い)。4 枚の板・板ごとの明るさの差・木目の縞・継ぎ目の溝を描く
static func _make_wood_height_image() -> Image:
	# 木目の縞の揺らぎ。0.06 は板 1 枚 (32 画素) の中でゆっくり曲がる周波数。種は任意
	var grain: Image = _make_noise_image(0.06, 3)
	var image: Image = Image.create(
		GENERATED_TEXTURE_SIZE, GENERATED_TEXTURE_SIZE, false, TEXTURE_IMAGE_FORMAT
	)
	for y: int in range(GENERATED_TEXTURE_SIZE):
		var plank: int = floori(float(y) / float(WOOD_PLANK_PX))
		# 板ごとの明るさの差 (0.82〜1.0)。板の番号から決まる擬似乱数 (12.9898 と 43758.5453 は、シェーダーで広く使われる
		# sin を使った擬似乱数の係数で、隣り合う番号で値が大きく変わる)
		var plank_tint: float = 0.82 + 0.18 * fposmod(sin(float(plank) * 12.9898) * 43758.5453, 1.0)
		# 板の端の継ぎ目の X 位置。隣の板と揃わないよう板ごとにずらす (53 は 128 と互いに素な素数で、4 枚の板の継ぎ目が
		# 重ならない。17 は最初の板の継ぎ目をテクスチャの端から離す任意のずれ)
		var joint_x: int = (plank * 53 + 17) % GENERATED_TEXTURE_SIZE
		for x: int in range(GENERATED_TEXTURE_SIZE):
			# 木目は板の長さの方向 (X) に流れる細い縞。板の幅 (Y) の中で 5 本並べ、ノイズで縞を波打たせる。
			# 揺らぎの 2.5 rad は縞が隣の縞に届かない (半周期 π 未満) 曲がり方。縞の明暗差は板の明るさの 20% で、
			# 18% の板ごとの差と同じくらいにして、どちらかだけが目立たないようにする
			var shade: float = plank_tint * (
				0.80
				+ 0.20 * (
					0.5
					+ 0.5 * sin(
						TAU * float(y % WOOD_PLANK_PX) / float(WOOD_PLANK_PX) * 5.0
						+ grain.get_pixel(x, y).r * 2.5
					)
				)
			)
			# 継ぎ目の溝は板の明るさの 35%。1280x720 で 1 画素の線として見える暗さ
			if y % WOOD_PLANK_PX == 0 or x == joint_x:
				shade *= 0.35
			image.set_pixel(x, y, Color(shade, shade, shade))
	return image


## 窓の外の景色の絵 (上から空・木立・芝生)。空は上ほど濃い青から地平の白っぽい青へ、木立は上端をノイズで波打たせた
## 暗い緑、芝生は木立より明るい緑にし、窓の外に明るい所と暗い所があると分かるようにする
static func make_outdoor_image() -> Image:
	# 木立の上端の波打ち。0.05 は 1 枚の中に木の頭が 6〜7 個並ぶ周波数。種は任意
	var treeline: Image = _make_noise_image(0.05, 11)
	var image: Image = Image.create(
		GENERATED_TEXTURE_SIZE, GENERATED_TEXTURE_SIZE, false, TEXTURE_IMAGE_FORMAT
	)
	var image_size: float = float(GENERATED_TEXTURE_SIZE)
	# 地平 (木立の根元) と芝生の始まりの高さ (絵の上からの割合)。窓の下端が床から 0.8 m・目の高さが 1.6 m のため、
	# 地平を窓の中ほどより少し下にして、立って見た時に空が窓の半分以上を占める
	var horizon: float = 0.58
	var lawn_top: float = 0.74
	for x: int in range(GENERATED_TEXTURE_SIZE):
		# 木の頭の高さは地平から絵の高さの 12〜26% 上
		var tree_top: float = horizon - 0.12 - 0.14 * treeline.get_pixel(x, 0).r
		for y: int in range(GENERATED_TEXTURE_SIZE):
			var v: float = float(y) / image_size
			var color: Color
			if v < tree_top:
				# 空: 上の濃い青から地平の白っぽい青へ
				color = Color(0.52, 0.68, 0.88).lerp(Color(0.82, 0.87, 0.93), v / horizon)
			elif v < lawn_top:
				# 木立: 暗い緑。葉のむらを縦横のノイズで明るさの 25% まで付ける
				var leaf: float = 0.75 + 0.25 * treeline.get_pixel(x, y).r
				color = Color(0.17, 0.27, 0.15) * leaf
			else:
				# 芝生: 木立より明るい緑。手前 (下) ほどわずかに明るい
				color = Color(0.33, 0.47, 0.24).lerp(Color(0.40, 0.55, 0.29), (v - lawn_top) / (1.0 - lawn_top))
			color.a = 1.0
			image.set_pixel(x, y, color)
	return image


## 縦の細い縞の壁紙の明るさの画像
static func _make_wallpaper_image() -> Image:
	# 壁紙の紙の細かいむら。0.2 は数画素で変わる周波数。種は任意
	var noise: Image = _make_noise_image(0.2, 5)
	var image: Image = Image.create(
		GENERATED_TEXTURE_SIZE, GENERATED_TEXTURE_SIZE, false, TEXTURE_IMAGE_FORMAT
	)
	for y: int in range(GENERATED_TEXTURE_SIZE):
		for x: int in range(GENERATED_TEXTURE_SIZE):
			# 1 枚に 6 本の縞 (0.5 m で繰り返すため 8 cm 間隔)。縞の明暗差は 8% に抑えて目立たせすぎない
			# 紙のむらは明るさの 6% に抑え、縞より目立たせない
			var shade: float = (
				(1.0 if fposmod(float(x) / float(GENERATED_TEXTURE_SIZE) * 6.0, 1.0) >= 0.5 else 0.92)
				* (0.94 + 0.06 * noise.get_pixel(x, y).r)
			)
			image.set_pixel(x, y, Color(shade, shade, shade))
	return image


## 端で繋がる (タイルにしても継ぎ目が出ない) ノイズの明るさの画像 (GENERATED_TEXTURE_SIZE 四方)
static func _make_noise_image(frequency: float, noise_seed: int) -> Image:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = frequency
	var image: Image = noise.get_seamless_image(GENERATED_TEXTURE_SIZE, GENERATED_TEXTURE_SIZE)
	image.convert(TEXTURE_IMAGE_FORMAT)
	return image


## 明るさの画像を色に掛けた albedo と、高さの画像から作った凹凸 (normal map) を持つ材質を作る。
## テクスチャはワールド座標の 3 方向から投影し (triplanar)、repeat_m ごとに繰り返す (箱の大きさに依らず同じ密度にするため)
static func _make_textured_material(
	albedo_color: Color,
	roughness_value: float,
	albedo_image: Image,
	height_image: Image,
	normal_strength: float,
	repeat_m: float,
) -> StandardMaterial3D:
	var surface_material: StandardMaterial3D = make_material(
		albedo_color, roughness_value
	)
	surface_material.uv1_triplanar = true
	surface_material.uv1_world_triplanar = true
	surface_material.uv1_scale = Vector3.ONE / repeat_m
	surface_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if albedo_image != null:
		var albedo: Image = albedo_image.duplicate() as Image
		albedo.generate_mipmaps()
		surface_material.albedo_texture = ImageTexture.create_from_image(albedo)
	if height_image != null and normal_strength > 0.0:
		var normal: Image = height_image.duplicate() as Image
		normal.bump_map_to_normal_map(normal_strength)
		normal.generate_mipmaps()
		surface_material.normal_enabled = true
		surface_material.normal_texture = ImageTexture.create_from_image(normal)
	return surface_material


## 写真の素材 (色 albedo と OpenGL の向きの法線 normal) に色 tint を掛け、粗さ roughness_value の材質を作る。
## テクスチャはワールド座標の 3 方向から投影し (triplanar)、repeat_m (m) ごとに繰り返す
static func _make_photo_material(
	albedo: Texture2D, normal: Texture2D, tint: Color, roughness_value: float, repeat_m: float
) -> StandardMaterial3D:
	var surface_material: StandardMaterial3D = make_material(tint, roughness_value)
	surface_material.albedo_texture = albedo
	surface_material.normal_enabled = true
	surface_material.normal_texture = normal
	surface_material.uv1_triplanar = true
	surface_material.uv1_world_triplanar = true
	surface_material.uv1_scale = Vector3.ONE / repeat_m
	surface_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return surface_material


## 指定色と粗さの StandardMaterial3D を生成する
static func make_material(albedo_color: Color, roughness_value: float) -> StandardMaterial3D:
	var surface_material: StandardMaterial3D = StandardMaterial3D.new()
	surface_material.albedo_color = albedo_color
	surface_material.roughness = roughness_value
	return surface_material
