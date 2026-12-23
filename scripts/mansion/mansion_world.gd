class_name MansionWorld
extends Node3D
## MansionLayout と BuildingProgress を受け取り、屋敷 1 階の 3D 空間と、表面ごとの毛 (HairField) を構築する。

## 開発者調整画面で見比べる買取業者の姿。
enum TraderLook { HAT, CAT_HOOD, CAT_MASK, PEDDLER }

## 屋敷レイアウト型スクリプト
const Scenery := preload("res://scripts/building/scenery.gd")
const LocalObjects := preload("res://scripts/building/local_objects.gd")
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 屋敷ビルダーロジックスクリプト
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 面ごとの毛データ型スクリプト
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")
## 物の毛の面の決まり (ニット椅子の座面の横の面の位置)
const ObjectFaceRules := preload("res://scripts/mansion/object_face_rules.gd")
## 毛を 1 本ずつ持って描くノードのスクリプト
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 物の種別ごとの家具の形と、物の箱に合わせて置く関数
const FurnitureModels := preload("res://scripts/mansion/furniture_models.gd")
## 裏口に置くモデル。正面はいずれも glTF の +Z。
const TRADER_SCENES: Dictionary[TraderLook, PackedScene] = {
	TraderLook.HAT: preload("res://assets/models/buyer.glb"),
	TraderLook.CAT_HOOD: preload("res://assets/models/buyer_cat_hood.glb"),
	TraderLook.CAT_MASK: preload("res://assets/models/buyer_cat_mask.glb"),
	TraderLook.PEDDLER: preload("res://assets/models/buyer_peddler.glb"),
}

## 室内補助ライト (OmniLight3D) を置く部屋数の上限。
## 出典 (Godot 4 公式ドキュメント「OpenGL 3 / GL Compatibility レンダラーの制限」):
## GL Compatibility では 1 メッシュあたり同時適用できる Omni/Spot ライト数の既定上限が 8
## (rendering/limits/opengl/max_lights_per_object = 8、DirectionalLight3D は別枠)。
## 隣室のライトが境界メッシュへ重なっても上限 8 を超えない安全余裕として 6 灯に制限する。
const MAX_ROOM_LIGHTS: int = 6
## 室内補助ライトの強度 (環境光と平行光に重ねて床と家具の立体感を出す値)
const ROOM_LIGHT_ENERGY: float = 1.6
## 室内補助ライトの到達距離倍率 (部屋幅の対角距離 sqrt(2) ≈ 1.41 まで届く値)
const ROOM_LIGHT_RANGE_MULTIPLIER: float = 1.4
## 室内補助ライトを天井面から下げて照明シェードと重ならない位置に置く距離 (m)
const ROOM_LIGHT_CEILING_OFFSET_M: float = 0.35
## 部屋の壁の厚み (m)。隣接部屋との Z-fighting を防ぐ内側オフセットの単一情報源
const WALL_THICKNESS_M: float = 0.14
## 隣接部屋の壁どうしが重ならないよう各部屋の壁を内側へ寄せる距離 (壁厚の半分)
const WALL_HALF_THICKNESS_M: float = WALL_THICKNESS_M * 0.5
## ドア開口の両脇に最低 0.3m ずつの壁柱を残すための最小合計余白 (m)
const DOOR_SIDE_WALL_MIN_TOTAL_M: float = 0.6
## ドア開口の上側にまぐさ壁を残すための最小天井余白 (m)
const DOOR_HEADER_MIN_CLEARANCE_M: float = 0.3
## ドア両脇の壁柱メッシュが潰れない最小幅 (m)
const DOOR_SIDE_MIN_WIDTH_M: float = 0.15
## ドア上のまぐさ壁メッシュが潰れない最小高さ (m)
const DOOR_HEADER_MIN_HEIGHT_M: float = 0.2
## 室内壁の下端に付ける洋館巾木の高さ (m。床と壁の境目を視認しやすくする標準寸法)
const BASEBOARD_HEIGHT_M: float = 0.18
## 巾木を壁面からわずかに張り出して立体感を出す厚み加算 (m)
const BASEBOARD_DEPTH_EXTRA_M: float = 0.03
## ドア開口を縁取る木枠の太さ (m。隣室への入口を遠目でも視認しやすい幅)
const DOOR_FRAME_WIDTH_M: float = 0.08
## ドア枠を壁面からわずかに張り出して Z-fighting を防ぐ厚み加算 (m)
const DOOR_FRAME_DEPTH_EXTRA_M: float = 0.04
## スーツのラックの柱の太さ (m)。家庭用の金属のハンガーラックの柱 (径 2.5〜3 cm) の見当
const SUIT_RACK_POLE_WIDTH_M: float = 0.03
## 上着の身頃と袖の角の丸みの半径 (m)。角の近くの毛が 1 cm より浮かない上限
const SUIT_CORNER_RADIUS_M: float = 0.035
## 買取業者の札の字 (Label3D は UI の theme のフォントを引かないため、日本語の字形を持つフォントを渡す)
const SIGN_FONT: Font = preload("res://assets/fonts/NotoSansJP[wght].ttf")
## 買取業者を立たせる所の、最初の部屋の西の壁からの距離 (m)
const TRADER_WEST_OFFSET_M: float = 0.8
## 買取業者を立たせる所の、最初の部屋の南の壁 (屋敷の外に面した裏口の側) からの距離 (m)。
const TRADER_SOUTH_OFFSET_M: float = 0.22
## 買取業者の背の高さ (m。頭の上まで。帽子は含めない)。人の背の高さの見当で、札がプレイヤーの目線より少し上に来る高さ。
## 買取業者のモデルは、帽子を除いた全身の範囲の高さがこの値になるよう縦横の釣り合いを保って縮める
const TRADER_HEIGHT_M: float = 1.6
## 買取業者のモデルの帽子のノードの名前 (scripts/assets/convert_models.py の HAT_OBJECT_NAME)。背の高さと立つ位置の
## 合わせから外す (帽子の分で体が縮まず、つばの分で体が後ろへずれないため。issue #154)
const TRADER_HAT_NODE: String = "Hat"
## 帽子姿の GLB のメッシュ範囲をノードの変換後に測ると、身長 1.6 m でつばを含む上端は 1.618957 m。
## 以前の照準の上端 (帽子の上 1 cm) を mm に丸め、見た目を選び直しても同じ所を狙えるようにする。
const TRADER_AIM_HEIGHT_M: float = 1.629

## 開発者調整画面に出す見た目ごとの名前 (並びは選ぶ欄の並び。先頭が既定の見た目)
const TRADER_LOOK_CAPTIONS: Dictionary[TraderLook, String] = {
	TraderLook.HAT: "帽子をかぶせた見た目",
	TraderLook.CAT_HOOD: "猫耳のフード",
	TraderLook.CAT_MASK: "猫の面",
	TraderLook.PEDDLER: "大帽子の行商人",
}

## 買取業者を狙える範囲と足元に毛を置かない範囲の半幅 (m)。
const TRADER_HALF_SIZE := Vector2(0.28, 0.16)

## 屋敷全体で 1 本ずつ描く毛の本数の上限 (HairField.draw_budget に渡す。rebuild の前に変えると次の作り直しから効く。
## 計測で上限を変えて比べる scenebench が変える)
var hair_draw_budget: int = HairFieldScript.DEFAULT_DRAW_BUDGET
## 部屋ノード群の親コンテナ
var _rooms_root: Node3D = null
## 家具・布ノード群の親コンテナ
var _objects_root: Node3D = null
## 表面ごとの毛を 1 本ずつ持って描くノード (表面の並びは layout.surfaces と同じ)
var _hair_field: Node3D = null
## 室内照明ノード群の親コンテナ
var _lights_root: Node3D = null
## 構築に使ったレイアウト (毛の表面の添字から表面の定義を引く)
var _layout: MansionLayout = null
## 裏口に来る買取業者 (物の数・毛の除外範囲に数えないよう、物とは別の親に置く。衝突体は持たない)
var _trader: Node3D = null
## 買取業者の見た目 (TraderLook)。保存せず、起動するたびに帽子の見た目から始める (見比べるための開発者向けの
## 切り替えで、保存データの形を変えないため)。屋敷を作り直しても選んだ見た目のまま置く
var _trader_look: TraderLook = TraderLook.HAT

## 床メッシュ用マテリアル (フローリング調)
var _material_floor: StandardMaterial3D = null
## 内壁メッシュ用マテリアル (淡い生成り色)
var _material_wall: StandardMaterial3D = null
## 巾木メッシュ用マテリアル (濃い木色)
var _material_baseboard: StandardMaterial3D = null
## 天井メッシュ用マテリアル (白漆喰調)
var _material_ceiling: StandardMaterial3D = null
## ドア枠メッシュ用マテリアル (濃い木枠)
var _material_door_frame: StandardMaterial3D = null
## 天井照明シェード用マテリアル (温白色発光)
var _material_lamp: StandardMaterial3D = null
## カーペット本体用マテリアル (臙脂色)
var _material_carpet: StandardMaterial3D = null
## カーペット縁取り用マテリアル (金色系)
var _material_carpet_trim: StandardMaterial3D = null
## 住人のスーツ用マテリアル (黒地で白い毛が見えやすい色)
var _material_suit: StandardMaterial3D = null
## ハンガーラック支柱用マテリアル (金属調)
var _material_metal: StandardMaterial3D = null
## ニット布地用マテリアル (マスタード系)
var _material_knit: StandardMaterial3D = null
## 上着の襟の縁取り・前の合わせ・ボタン用マテリアル (紺の前身頃より濃い、艶のある黒)
var _material_suit_trim: StandardMaterial3D = null
## シャツの襟用マテリアル (白)
var _material_shirt: StandardMaterial3D = null
## カーペットとニットの房用マテリアル (生成りの糸。臙脂のカーペットとからし色のニットの上で輪郭が見え、白く光りすぎない明るさ)
var _material_fringe: StandardMaterial3D = null


## インスタンス生成時に部屋と物のマテリアルを初期化する
func _init() -> void:
	_init_materials()


## 既存の屋敷ノードをすべて破棄し、指定されたレイアウトと進行状態から再構築する
func rebuild(layout: MansionLayout, progress: BuildingProgress) -> void:
	_clear_children()
	if layout == null:
		return
	_rooms_root = Node3D.new()
	_rooms_root.name = "RoomsRoot"
	add_child(_rooms_root)

	_objects_root = Node3D.new()
	_objects_root.name = "ObjectsRoot"
	add_child(_objects_root)

	_hair_field = HairFieldScript.new()
	_hair_field.name = "HairField"
	_hair_field.draw_budget = hair_draw_budget
	add_child(_hair_field)

	_lights_root = Node3D.new()
	_lights_root.name = "LightsRoot"
	add_child(_lights_root)

	_layout = layout
	for room_idx: int in range(layout.rooms.size()):
		_build_room_node(layout.rooms[room_idx], room_idx)

	var models: Dictionary = {}
	for obj: MansionLayout.ObjectDef in layout.objects:
		_build_object_node(obj, models)

	# 人物 (買取業者) は毛を置いた後に、毛の層の上に立たせる (issue #133)。毛は買取業者の足元を layout から決まる位置で避ける
	_build_hairs(layout, progress)
	_build_trader(layout)


## 買取業者が立っている所 (足元) を返す。部屋が無い屋敷では原点
func get_trader_position() -> Vector3:
	return _trader.global_position if _trader != null else Vector3.ZERO


## 買取業者を歩行の障害物にせず、肩幅と靴から帽子までを含む範囲で照準との交点を返す。外れたら null。
func intersect_trader(from: Vector3, direction: Vector3) -> Variant:
	if _trader == null:
		return null
	var bounds: AABB = AABB(
		_trader.global_position - Vector3(TRADER_HALF_SIZE.x, 0.0, TRADER_HALF_SIZE.y),
		Vector3(TRADER_HALF_SIZE.x * 2, TRADER_AIM_HEIGHT_M, TRADER_HALF_SIZE.y * 2)
	)
	return bounds.intersects_ray(from, direction)


## 買取業者を、足元の毛の層の今の高さに立たせ続ける。層は毛を取ると下がり (取り切ると消え)、下げる処理が次のフレームに
## 回ることもあるため、毎フレーム高さを合わせる
func _process(_delta: float) -> void:
	if _trader != null and _hair_field != null:
		_trader.position.y = _hair_field.floor_height_at(_trader.position)


## 買取業者を立たせる床の位置 (最初の部屋の南西の隅。裏口の側)。部屋が無い屋敷では原点
static func trader_spot(layout: MansionLayout) -> Vector3:
	if layout.rooms.is_empty():
		return Vector3.ZERO
	var room: MansionLayout.RoomDef = layout.rooms[0]
	return room.center + Vector3(
		-room.size.x * 0.5 + TRADER_WEST_OFFSET_M, 0.0, room.size.z * 0.5 - TRADER_SOUTH_OFFSET_M
	)


## trader_spot に買取業者を、足元の毛の層の上に立たせる
func _build_trader(layout: MansionLayout) -> void:
	if layout.rooms.is_empty():
		return
	_trader = Node3D.new()
	_trader.name = "Trader"
	add_child(_trader)
	_trader.position = trader_spot(layout)
	_trader.position.y = _hair_field.floor_height_at(_trader.position)
	var sign_label: Label3D = Label3D.new()
	sign_label.name = "Sign"
	sign_label.text = "買取業者 (裏口)"
	sign_label.font = SIGN_FONT
	# 札は南の壁と平行に、部屋の中 (北) へ向けて立てる。カメラへ向ける札は南の壁のすぐ前で斜めになり、
	# 片側が壁にめり込んで字が欠けたため。幅 (約 1.1 m) の半分は西の壁までの距離に収まる
	sign_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign_label.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	sign_label.pixel_size = 0.0025
	# 字の大きさは pixel_size と合わせて字の高さ約 12 cm (部屋の反対側からも読める大きさ)。縁取りは字の 4 分の 1 の太さで、
	# 明るい壁紙の前でも白い字が埋もれない
	sign_label.font_size = 48
	sign_label.outline_size = 12
	_trader.add_child(sign_label)
	_build_trader_body(_trader)


## 今の買取業者の見た目 (TraderLook) を返す
func get_trader_look() -> TraderLook:
	return _trader_look


## 買取業者の見た目を look にし、買取業者が屋敷にいればその場で体を置き換える
func set_trader_look(look: TraderLook) -> void:
	if _trader_look == look:
		return
	_trader_look = look
	if _trader == null:
		return
	var old_body: Node = _trader.get_node("Body")
	_trader.remove_child(old_body)
	old_body.free()
	_build_trader_body(_trader)


## 選んだモデルを足元に置き、顔を部屋の中へ向け、かぶり物の上に札を置く。
func _build_trader_body(trader: Node3D) -> void:
	var body: Node3D = Node3D.new()
	body.name = "Body"
	trader.add_child(body)
	var model: Node3D = TRADER_SCENES[_trader_look].instantiate() as Node3D
	body.add_child(model)
	body.rotation.y = PI
	var top: float = TRADER_HEIGHT_M
	if _trader_look == TraderLook.HAT:
		var bounds: AABB = FurnitureModels.merged_mesh_aabb(model, TRADER_HAT_NODE)
		model.position = -FurnitureModels.bottom_center(bounds)
		body.scale = Vector3.ONE * (TRADER_HEIGHT_M / bounds.size.y)
	else:
		# 新しい候補は実寸で足の間を原点にしてある。耳やつばの高さも含めて札を離す。
		top = FurnitureModels.merged_mesh_aabb(model).end.y
	var sign_label: Label3D = trader.get_node("Sign")
	# 札は頭の上 25 cm に置き、体と重ならない。位置は字の中心で、下の端は字の高さの半分 (約 6 cm) と縁取り (約 3 cm) の
	# 分だけ下にある。top は帽子の姿では帽子を除いた身長 (帽子の上端は TRADER_AIM_HEIGHT_M の 1 cm 下)、ほかの姿では
	# かぶり物を含む上端のため、かぶり物との間は帽子の姿で約 14 cm、ほかの姿で約 16 cm 空く
	sign_label.position.y = top + 0.25


## 構築済みの部屋ノード数を返す
func get_room_node_count() -> int:
	return _rooms_root.get_child_count() if _rooms_root != null else 0


## 構築済みの物ノード数を返す
func get_object_node_count() -> int:
	return _objects_root.get_child_count() if _objects_root != null else 0


## 構築済みの室内補助ライト数を返す
func get_room_light_count() -> int:
	return _lights_root.get_child_count() if _lights_root != null else 0


## 表面ごとの毛を持つ HairField を返す (未構築なら null)
func get_hair_field() -> Node3D:
	return _hair_field


## HairField の表面の添字に対応する表面の定義を返す (範囲外は null)
func get_surface_def(surface_index: int) -> MansionLayout.SurfaceDef:
	if _layout == null or surface_index < 0 or surface_index >= _layout.surfaces.size():
		return null
	return _layout.surfaces[surface_index]


## 指定した毛の色 (SurfaceHair の色) を返す (存在しない毛は空)
func get_hair_color_id(hair_id: int) -> StringName:
	if _hair_field == null or not _hair_field.has_hair(hair_id):
		return &""
	return SurfaceHairScript.STANDARD_COLORS[
		HairFieldScript.classify_hair_color(_hair_field.get_hair_color(hair_id))
	]


## 既存の子ノードを即時解放し、再構築時に古いノードが残らないようにする
func _clear_children() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	_rooms_root = null
	_objects_root = null
	_hair_field = null
	_lights_root = null
	_trader = null
	_layout = null


## 床・壁・家具・布の共有マテリアルを初期化する
func _init_materials() -> void:
	_material_floor = _make_material(Color(0.54, 0.39, 0.25), 0.72)
	_material_wall = _make_material(Color(0.85, 0.81, 0.74), 0.9)
	_material_baseboard = _make_material(Color(0.32, 0.22, 0.14), 0.65)
	_material_ceiling = _make_material(Color(0.92, 0.90, 0.85), 0.95)
	_material_door_frame = _make_material(Color(0.36, 0.24, 0.15), 0.6)
	_material_lamp = _make_material(Color(1.0, 0.96, 0.84), 0.3)
	_material_lamp.emission_enabled = true
	_material_lamp.emission = Color(1.0, 0.95, 0.80)
	_material_lamp.emission_energy_multiplier = 1.4

	_material_carpet = _make_material(Color(0.56, 0.16, 0.18), 0.95)
	_material_carpet_trim = _make_material(Color(0.76, 0.62, 0.30), 0.85)
	_material_suit = _make_material(Color(0.11, 0.12, 0.15), 0.88)
	_material_metal = _make_material(Color(0.62, 0.64, 0.68), 0.35)
	_material_knit = _make_material(Color(0.76, 0.56, 0.28), 0.96)
	_material_suit_trim = _make_material(Color(0.03, 0.03, 0.04), 0.45)
	_material_shirt = _make_material(Color(0.92, 0.92, 0.9), 0.8)
	_material_fringe = _make_material(Color(0.74, 0.67, 0.52), 0.95)


## 指定色と粗さの StandardMaterial3D を生成する
static func _make_material(albedo_color: Color, roughness_value: float) -> StandardMaterial3D:
	var surface_material: StandardMaterial3D = StandardMaterial3D.new()
	surface_material.albedo_color = albedo_color
	surface_material.roughness = roughness_value
	return surface_material


## 1 部屋分の床・天井・照明・4 方向の壁ノードを生成する
func _build_room_node(room: MansionLayout.RoomDef, room_idx: int) -> void:
	var room_node: Node3D = Node3D.new()
	room_node.name = String(room.room_id)
	room_node.position = room.center
	_rooms_root.add_child(room_node)

	if _layout.building_id in [&"cat_island", &"city"]:
		Scenery.outdoors(self, room_node, _layout, room_idx)
		return
	var room_width: float = room.size.x
	var room_height: float = room.size.y
	var room_depth: float = room.size.z

	_add_static_box(
		room_node,
		"Floor",
		Vector3(0.0, -0.05, 0.0),
		Vector3(room_width, 0.1, room_depth),
		_material_floor,
		true,
	)
	_add_static_box(
		room_node,
		"Ceiling",
		Vector3(0.0, room_height + 0.05, 0.0),
		Vector3(room_width, 0.1, room_depth),
		_material_ceiling,
		false,
	)
	_add_static_box(
		room_node,
		"CeilingLamp",
		Vector3(0.0, room_height - 0.08, 0.0),
		Vector3(0.55, 0.10, 0.55),
		_material_lamp,
		false,
	)

	if room_idx < MAX_ROOM_LIGHTS:
		var room_light: OmniLight3D = OmniLight3D.new()
		room_light.name = "RoomLight_%d" % room_idx
		room_light.position = (
			room.center + Vector3(0.0, room_height - ROOM_LIGHT_CEILING_OFFSET_M, 0.0)
		)
		room_light.light_color = Color(1.0, 0.94, 0.84)
		room_light.light_energy = ROOM_LIGHT_ENERGY
		room_light.omni_range = maxf(room_width, room_depth) * ROOM_LIGHT_RANGE_MULTIPLIER
		room_light.shadow_enabled = false
		_lights_root.add_child(room_light)

	_build_wall(
		room_node,
		"WallNorth",
		Vector3(0.0, 0.0, -room_depth * 0.5 + WALL_HALF_THICKNESS_M),
		room_width,
		room_height,
		true,
		room.open_north,
	)
	_build_wall(
		room_node,
		"WallSouth",
		Vector3(0.0, 0.0, room_depth * 0.5 - WALL_HALF_THICKNESS_M),
		room_width,
		room_height,
		true,
		room.open_south,
	)
	_build_wall(
		room_node,
		"WallWest",
		Vector3(-room_width * 0.5 + WALL_HALF_THICKNESS_M, 0.0, 0.0),
		room_depth,
		room_height,
		false,
		room.open_west,
	)
	_build_wall(
		room_node,
		"WallEast",
		Vector3(room_width * 0.5 - WALL_HALF_THICKNESS_M, 0.0, 0.0),
		room_depth,
		room_height,
		false,
		room.open_east,
	)
	if _layout.building_id == &"hotel":
		Scenery.hotel(room_node, room, 101 + room_idx)


## 長さ wall_span の壁に開ける扉の開口の幅 (m)。両脇の壁の幅を残せる範囲で DOOR_WIDTH_M にする。
## MansionBuilder の開口の床の面の幅も同じ値にする
static func door_opening_width(wall_span: float) -> float:
	return minf(MansionLayoutScript.DOOR_WIDTH_M, wall_span - DOOR_SIDE_WALL_MIN_TOTAL_M)


## 1 面分の壁 (閉壁またはドア開口付きの分割壁) を生成する
func _build_wall(
	parent_node: Node3D,
	wall_name: String,
	wall_position: Vector3,
	wall_span: float,
	wall_height: float,
	along_x_axis: bool,
	has_door: bool,
) -> void:
	var wall_root: Node3D = Node3D.new()
	wall_root.name = wall_name
	wall_root.position = wall_position
	if not along_x_axis:
		wall_root.rotation.y = PI * 0.5
	parent_node.add_child(wall_root)

	if not has_door:
		_add_static_box(
			wall_root,
			"Panel",
			Vector3(0.0, wall_height * 0.5, 0.0),
			Vector3(wall_span, wall_height, WALL_THICKNESS_M),
			_material_wall,
			true,
		)
		_add_static_box(
			wall_root,
			"Baseboard",
			Vector3(0.0, BASEBOARD_HEIGHT_M * 0.5, 0.0),
			Vector3(wall_span, BASEBOARD_HEIGHT_M, WALL_THICKNESS_M + BASEBOARD_DEPTH_EXTRA_M),
			_material_baseboard,
			false,
		)
		return

	var door_width: float = door_opening_width(wall_span)
	var door_height: float = minf(
		MansionLayoutScript.DOOR_HEIGHT_M,
		wall_height - DOOR_HEADER_MIN_CLEARANCE_M,
	)
	var side_width: float = maxf(DOOR_SIDE_MIN_WIDTH_M, (wall_span - door_width) * 0.5)
	var side_offset: float = (door_width + side_width) * 0.5

	_add_static_box(
		wall_root,
		"LeftPanel",
		Vector3(-side_offset, wall_height * 0.5, 0.0),
		Vector3(side_width, wall_height, WALL_THICKNESS_M),
		_material_wall,
		true,
	)
	_add_static_box(
		wall_root,
		"RightPanel",
		Vector3(side_offset, wall_height * 0.5, 0.0),
		Vector3(side_width, wall_height, WALL_THICKNESS_M),
		_material_wall,
		true,
	)
	var header_height: float = maxf(DOOR_HEADER_MIN_HEIGHT_M, wall_height - door_height)
	_add_static_box(
		wall_root,
		"HeaderPanel",
		Vector3(0.0, door_height + header_height * 0.5, 0.0),
		Vector3(door_width, header_height, WALL_THICKNESS_M),
		_material_wall,
		true,
	)
	_add_static_box(
		wall_root,
		"FrameLeft",
		Vector3(-door_width * 0.5, door_height * 0.5, 0.0),
		Vector3(DOOR_FRAME_WIDTH_M, door_height, WALL_THICKNESS_M + DOOR_FRAME_DEPTH_EXTRA_M),
		_material_door_frame,
		false,
	)
	_add_static_box(
		wall_root,
		"FrameRight",
		Vector3(door_width * 0.5, door_height * 0.5, 0.0),
		Vector3(DOOR_FRAME_WIDTH_M, door_height, WALL_THICKNESS_M + DOOR_FRAME_DEPTH_EXTRA_M),
		_material_door_frame,
		false,
	)
	_add_static_box(
		wall_root,
		"FrameTop",
		Vector3(0.0, door_height, 0.0),
		Vector3(
			door_width + DOOR_FRAME_WIDTH_M,
			DOOR_FRAME_WIDTH_M,
			WALL_THICKNESS_M + DOOR_FRAME_DEPTH_EXTRA_M,
		),
		_material_door_frame,
		false,
	)


## 保存済みの物と面の組を保ち、建物別のモデルも同じ衝突体に合わせる。
func _build_object_node(obj: MansionLayout.ObjectDef, models: Dictionary) -> void:
	var object_root: Node3D = Node3D.new()
	object_root.name = String(obj.object_id)
	object_root.position = obj.position
	object_root.rotation.y = obj.rotation_y
	_objects_root.add_child(object_root)

	var object_width: float = obj.size.x
	var object_height: float = obj.size.y
	var object_depth: float = obj.size.z
	var local: bool = _layout.building_id in [&"hotel", &"cat_island", &"city"]
	if local:
		object_root.add_child(LocalObjects.new().model(_layout.building_id, obj, models))
	elif FurnitureModels.has_model(obj.object_kind):
		object_root.add_child(FurnitureModels.instantiate_fitted(obj.object_kind, obj.size))

	if obj.object_kind == MansionLayoutScript.OBJECT_CARPET:
		if local:
			return
		_add_static_box(
			object_root,
			"CarpetTrim",
			Vector3(0.0, object_height * 0.4, 0.0),
			Vector3(object_width, object_height * 0.8, object_depth),
			_material_carpet_trim,
			false,
			0.01,
		)
		_add_static_box(
			object_root,
			"CarpetBody",
			Vector3(0.0, object_height * 0.65, 0.0),
			Vector3(object_width * 0.92, object_height * 0.7, object_depth * 0.90),
			_material_carpet,
			false,
			0.01,
		)
		_add_shape(
			object_root, "CarpetFringe", ObjectShapes.SHAPE_CARPET_FRINGE, obj.size,
			_material_fringe,
		)
	elif obj.object_kind == MansionLayoutScript.OBJECT_SOFA:
		# 座面より上を手前から見通せるよう、衝突体は座面 (毛の面) の高さまでの台と、背もたれの前端より後ろの板にする
		var seat_height: float = object_height * MansionBuilderScript.SOFA_SEAT_HEIGHT_RATIO
		_add_collision_box(
			object_root,
			"Seat",
			# 前の端は座面の前の毛の面にそろえる (ObjectFaceRules.SOFA_FRONT_Z_RATIO)
			Vector3(0.0, seat_height * 0.5, object_depth * (ObjectFaceRules.SOFA_FRONT_Z_RATIO - 0.5) * 0.5),
			Vector3(
				object_width, seat_height, object_depth * (0.5 + ObjectFaceRules.SOFA_FRONT_Z_RATIO)
			),
		)
		_add_collision_box(
			object_root,
			"Backrest",
			Vector3(
				0.0, object_height * 0.5, object_depth * MansionBuilderScript.SOFA_BACKREST_OFFSET_RATIO
			),
			Vector3(
				object_width, object_height, object_depth * MansionBuilderScript.SOFA_BACKREST_DEPTH_RATIO
			),
		)
	elif obj.object_kind == MansionLayoutScript.OBJECT_SUIT_RACK:
		if local:
			_add_collision_box(object_root, "Body", MansionBuilderScript.SUIT_JACKET_CENTER_RATIO
				* obj.size, MansionBuilderScript.SUIT_JACKET_SIZE_RATIO * obj.size)
			if not obj.wall_mounted:
				var height: float = MansionBuilderScript.SUIT_RACK_BASE_HEIGHT_M
				_add_collision_box(object_root, "Base", Vector3.UP * height * 0.5,
					Vector3(object_width, height,
						object_depth * MansionBuilderScript.SUIT_RACK_BASE_DEPTH_RATIO))
				_add_collision_box(object_root, "Pole", Vector3.UP * object_height * 0.5,
					Vector3(SUIT_RACK_POLE_WIDTH_M, object_height, SUIT_RACK_POLE_WIDTH_M))
			return
		if obj.wall_mounted:
			# 玄関の北壁から上着の中心まで届く長さ。家具の縮尺と壁際の余白の両方を含む。
			var entrance: MansionLayout.RoomDef = _layout.rooms[0]
			var hook_depth: float = obj.position.z - (entrance.center.z - entrance.size.z * 0.5)
			_add_static_box(
				object_root,
				"WallHook",
				# ハンガーのフックが巻く高さに付ける
				Vector3(0.0, ObjectShapes.hook_bar_height(obj.size), -hook_depth * 0.5),
				# 太さはフックの曲がり (内の径 3 cm 弱) に収まる 2 cm
				Vector3(0.02, 0.02, hook_depth),
				_material_metal,
				false,
			)
		else:
			var base_height: float = MansionBuilderScript.SUIT_RACK_BASE_HEIGHT_M
			_add_static_box(
				object_root,
				"Base",
				Vector3(0.0, base_height * 0.5, 0.0),
				Vector3(
					object_width,
					base_height,
					object_depth * MansionBuilderScript.SUIT_RACK_BASE_DEPTH_RATIO,
				),
				_material_metal,
				true,
				0.02,
			)
			_add_static_box(
				object_root,
				"Pole",
				Vector3(0.0, object_height * 0.5, 0.0),
				Vector3(SUIT_RACK_POLE_WIDTH_M, object_height, SUIT_RACK_POLE_WIDTH_M),
				_material_metal,
				true,
				SUIT_RACK_POLE_WIDTH_M * 0.5,
			)
			_add_shape(object_root, "RackBar", ObjectShapes.SHAPE_RACK_BAR, obj.size, _material_metal)
		_add_static_box(
			object_root,
			"SuitJacket",
			MansionBuilderScript.SUIT_JACKET_CENTER_RATIO * obj.size,
			MansionBuilderScript.SUIT_JACKET_SIZE_RATIO * obj.size,
			_material_suit,
			true,
			SUIT_CORNER_RADIUS_M,
		)
		# 肩の丸み・襟の縁と前の合わせとボタン (濃い色の縁取り)・シャツの襟 (白)・ハンガーは、前身頃と袖 (毛の面) の外か、
		# 毛の根元を隠さない浅さに足す
		# (ObjectShapes)。袖は前身頃の左右の外に置き、前の毛を遮らない。袖の太さ・長さ・上げ幅・奥行は
		# MansionBuilder の SUIT_SLEEVE_* (袖の毛の面と同じ値)
		_add_shape(
			object_root, "SuitShoulders", ObjectShapes.SHAPE_SUIT_SHOULDERS, obj.size, _material_suit
		)
		_add_shape(
			object_root, "SuitFront", ObjectShapes.SHAPE_SUIT_FRONT, obj.size, _material_suit_trim
		)
		_add_shape(
			object_root, "ShirtCollar", ObjectShapes.SHAPE_SHIRT_COLLAR, obj.size, _material_shirt
		)
		_add_shape(object_root, "Hanger", ObjectShapes.SHAPE_SUIT_HANGER, obj.size, _material_metal)
		var jacket_size: Vector3 = MansionBuilderScript.SUIT_JACKET_SIZE_RATIO * obj.size
		var sleeve_width: float = MansionBuilderScript.SUIT_SLEEVE_WIDTH_M
		for side: float in [-1.0, 1.0]:
			_add_static_box(
				object_root,
				"SleeveLeft" if side < 0.0 else "SleeveRight",
				Vector3(
					side * (jacket_size.x * 0.5 + sleeve_width * 0.5),
					MansionBuilderScript.SUIT_JACKET_CENTER_RATIO.y * object_height
					+ jacket_size.y * MansionBuilderScript.SUIT_SLEEVE_LIFT_RATIO,
					0.0,
				),
				Vector3(
					sleeve_width,
					jacket_size.y * MansionBuilderScript.SUIT_SLEEVE_LENGTH_RATIO,
					jacket_size.z * MansionBuilderScript.SUIT_SLEEVE_DEPTH_RATIO,
				),
				_material_suit,
				false,
				SUIT_CORNER_RADIUS_M,
			)
	elif obj.object_kind == MansionLayoutScript.OBJECT_KNIT_CHAIR:
		var throw_center: Vector3 = MansionBuilderScript.KNIT_THROW_CENTER_RATIO * obj.size
		var throw_size: Vector3 = MansionBuilderScript.KNIT_THROW_SIZE_RATIO * obj.size
		# 衝突体は掛け布の下面までの台 (座面) と、背もたれの板にする。掛け布の上面の毛を手前から遮らない
		var seat_top: float = throw_center.y - throw_size.y * 0.5
		_add_collision_box(
			object_root,
			"ChairSeat",
			Vector3(0.0, seat_top * 0.5, 0.0),
			Vector3(
				object_width * ObjectFaceRules.KNIT_CHAIR_SIDE_BACK_X_RATIO * 2.0, seat_top, object_depth
			),
		)
		_add_collision_box(
			object_root,
			"ChairBack",
			MansionBuilderScript.CHAIR_BACK_CENTER_RATIO * obj.size,
			MansionBuilderScript.CHAIR_BACK_SIZE_RATIO * obj.size,
		)
		if local:
			return
		_add_static_box(object_root, "KnitThrow", throw_center, throw_size, _material_knit, false, 0.01)
		# 座面の前の縁から下へ垂らした掛け布の端
		var drape_length: float = object_height * MansionBuilderScript.KNIT_DRAPE_LENGTH_RATIO
		_add_static_box(
			object_root,
			"KnitDrape",
			Vector3(
				0.0,
				throw_center.y + throw_size.y * 0.5 - drape_length * 0.5,
				throw_center.z + throw_size.z * 0.5 + throw_size.y * 0.5,
			),
			Vector3(throw_size.x, drape_length, throw_size.y),
			_material_knit,
			false,
		)
		# 座面の前の縁で折れる角の丸みと裾の丸み (掛け布の色) と、房 (生成りの糸の色)
		_add_shape(object_root, "KnitEdges", ObjectShapes.SHAPE_KNIT_EDGES, obj.size, _material_knit)
		_add_shape(
			object_root, "KnitTassels", ObjectShapes.SHAPE_KNIT_TASSELS, obj.size, _material_fringe
		)
	elif MansionBuilderScript.SOLID_BOX_RATIOS.has(obj.object_kind):
		# 衝突体は縦の毛の面と同じ箱を天板の上面まで伸ばし、面の毛を衝突体が遮らない
		var box: Array = MansionBuilderScript.SOLID_BOX_RATIOS[obj.object_kind]
		var box_min: Vector3 = (box[0] as Vector3) * obj.size
		var box_max: Vector3 = (box[1] as Vector3) * obj.size
		box_max.y = object_height
		_add_collision_box(object_root, "Cabinet", (box_min + box_max) * 0.5, box_max - box_min)
	else:
		_add_collision_box(
			object_root,
			"TableTop",
			Vector3(0.0, object_height - MansionBuilderScript.TABLE_TOP_THICKNESS_M * 0.5, 0.0),
			Vector3(object_width, MansionBuilderScript.TABLE_TOP_THICKNESS_M, object_depth),
		)


## 大きさ size の物の、形 shape (ObjectShapes) のメッシュを、名前 node_name・材質 surface_material で親ノードへ追加する
## (衝突体は付けない。毛の面と歩く邪魔をする範囲は箱の形が持つ)
func _add_shape(
	parent_node: Node3D, node_name: String, shape: StringName, size: Vector3,
	surface_material: Material,
) -> void:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.mesh = ObjectShapes.mesh(shape, size)
	mesh_instance.material_override = surface_material
	parent_node.add_child(mesh_instance)


## 見えない直方体の衝突体 (StaticBody3D) を親ノードへ追加する (モデルで描く物の、歩く・見通す邪魔をする範囲)
func _add_collision_box(
	parent_node: Node3D, node_name: String, box_position: Vector3, box_size: Vector3
) -> void:
	var static_body: StaticBody3D = StaticBody3D.new()
	static_body.name = node_name
	static_body.position = box_position
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = box_size
	var collision_shape: CollisionShape3D = CollisionShape3D.new()
	collision_shape.shape = box_shape
	static_body.add_child(collision_shape)
	parent_node.add_child(static_body)


## 直方体メッシュ (必要に応じて StaticBody3D 衝突体付き) を親ノードへ追加する。corner_radius_m は見た目の角の丸みの半径 (m)
func _add_static_box(
	parent_node: Node3D,
	node_name: String,
	box_position: Vector3,
	box_size: Vector3,
	surface_material: Material,
	with_collision: bool,
	corner_radius_m: float = 0.0,
) -> void:
	var mesh_instance: MeshInstance3D
	if corner_radius_m > 0.0:
		var builder: ModelBuilder = ModelBuilder.new()
		builder.box(surface_material, Vector3.ZERO, box_size, corner_radius_m)
		mesh_instance = builder.build(node_name)
	else:
		var box_mesh: BoxMesh = BoxMesh.new()
		box_mesh.size = box_size
		mesh_instance = MeshInstance3D.new()
		mesh_instance.mesh = box_mesh
	mesh_instance.material_override = surface_material

	if with_collision:
		var static_body: StaticBody3D = StaticBody3D.new()
		static_body.name = node_name
		static_body.position = box_position
		var box_shape: BoxShape3D = BoxShape3D.new()
		box_shape.size = box_size
		var collision_shape: CollisionShape3D = CollisionShape3D.new()
		collision_shape.shape = box_shape
		static_body.add_child(collision_shape)
		static_body.add_child(mesh_instance)
		parent_node.add_child(static_body)
	else:
		mesh_instance.name = node_name
		mesh_instance.position = box_position
		parent_node.add_child(mesh_instance)


## 表面ごと・色ごとの残り本数 (SurfaceHair) と同じ本数の毛を HairField に 1 本ずつ置く。
## 床とカーペットの表面では、同じ部屋のほかの物の真下 (手が届かず見えない所) に毛を置かない
func _build_hairs(layout: MansionLayout, progress: BuildingProgress) -> void:
	var counts_by_surface: Array[PackedInt32Array] = []
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		_hair_field.add_oriented_surface(
			String(surface.surface_id),
			surface.frame(),
			surface.extents,
			surface.hair_weight,
			surface_exclusions(layout, surface),
			surface.surface_type in MansionLayoutScript.GROUND,
			floor_drift_geometry(layout, surface),
			surface.surface_type in MansionLayout.WALKABLE,
		)
		var group_counts: PackedInt32Array = PackedInt32Array()
		var surface_hair: SurfaceHair = (
			progress.find_surface_hair(surface.surface_id) if progress != null else null
		)
		for color_id: StringName in SurfaceHairScript.STANDARD_COLORS:
			group_counts.append(
				surface_hair.count_for_color(color_id) if surface_hair != null else 0
			)
		counts_by_surface.append(group_counts)
	var initial_totals := PackedInt32Array()
	for initial: SurfaceHair in MansionBuilderScript.distribute_hairs(
		layout, layout.tuning.hair_count):
		initial_totals.append(initial.total_count())
	_hair_field.populate_with_group_counts(
		counts_by_surface, HairFieldScript.DEFAULT_SEED, initial_totals)


## 面 surface の毛を置かない範囲 (HairField の除外範囲の形)。床とカーペットの面は同じ部屋の物の足元と、最初の部屋では
## 買取業者の足元 ("keep_clear")。ほかの面は空
static func surface_exclusions(
	layout: MansionLayout, surface: MansionLayout.SurfaceDef
) -> Array[Dictionary]:
	var exclusions: Array[Dictionary] = []
	if surface.surface_type in MansionLayout.WALKABLE:
		exclusions = _object_footprints_in_room(layout, surface)
		if surface.room_id == layout.rooms[0].room_id:
			# 個々の毛は足元に置かない。毛の層 (FloorFur) は足元も覆い、買取業者はその上に立つ
			exclusions.append({
				"inverse": Transform3D(Basis.IDENTITY, trader_spot(layout)).affine_inverse(),
				"half": TRADER_HALF_SIZE,
				"height": 0.0,
				"keep_clear": true,
			})
	return exclusions


## 床の面 surface に毛が吹きだまる形 (FloorDrift の "drift_geometry")。部屋の床は壁の内面の線分 (扉の開口を除く) と、
## 扉の開口から部屋へ DOOR_CORRIDOR_DEPTH_M 入る通り道の中心線。扉の開口の床は、両側の部屋へ同じだけ入る通り道の中心線
## だけで、開口の脇 (枠) には吹きだまらせない。線分はワールド座標の XZ で 2 点ずつ。部屋の床は、毛の山 (FloorMounds) が
## 避ける所 ("mound_avoid") も持つ。床でない面は空の辞書
static func floor_drift_geometry(
	layout: MansionLayout, surface: MansionLayout.SurfaceDef
) -> Dictionary:
	if surface.surface_type not in MansionLayoutScript.GROUND:
		return {}
	var center := Vector2(surface.center.x, surface.center.z)
	var depth: float = MansionBuilderScript.DOOR_CORRIDOR_DEPTH_M
	if String(surface.surface_id).ends_with(MansionBuilderScript.DOORWAY_SURFACE_SUFFIX):
		var across := Vector2.DOWN if surface.extents.x > surface.extents.y else Vector2.RIGHT
		var reach: float = minf(surface.extents.x, surface.extents.y) * 0.5 + depth
		return {
			"paths": PackedVector2Array([center - across * reach, center + across * reach]),
			"path_half_width": maxf(surface.extents.x, surface.extents.y) * 0.5,
		}
	var room: MansionLayout.RoomDef = null
	for candidate: MansionLayout.RoomDef in layout.rooms:
		if candidate.room_id == surface.room_id:
			room = candidate
	if room == null:
		return {}
	var walls := PackedVector2Array()
	var paths := PackedVector2Array()
	var doors := PackedVector2Array()
	var door_half: float = door_opening_width(room.size.x) * 0.5
	var half: Vector2 = surface.extents * 0.5
	var sides: Array = [
		[room.open_north, Vector2.UP], [room.open_south, Vector2.DOWN],
		[room.open_west, Vector2.LEFT], [room.open_east, Vector2.RIGHT],
	]
	for side: Array in sides:
		# outward は部屋の外向き (XZ の Z を Vector2 の y に置く。北は -Z)
		var outward: Vector2 = side[1]
		var along := Vector2(-outward.y, outward.x)
		var edge: Vector2 = center + outward * absf(outward.dot(half))
		var length: float = absf(along.dot(half))
		if side[0]:
			var opening: float = minf(door_half, length)
			walls.append_array([edge - along * length, edge - along * opening])
			walls.append_array([edge + along * opening, edge + along * length])
			paths.append_array([edge + outward * WALL_THICKNESS_M, edge - outward * depth])
			doors.append(edge)
		else:
			walls.append_array([edge - along * length, edge + along * length])
	return {
		"walls": walls, "paths": paths, "path_half_width": door_half,
		"mound_avoid": FloorMounds.avoid_in_room(layout, room, doors),
	}


## 物 obj が床の上を占める高さ (m)。床に置くスーツ掛けは足元の台の高さ (柱は細く、上着は宙に掛かる)、ほかは物の高さ。
## 床の毛の層 (FloorFur) は、これが層より低い所では物を埋める
static func floor_height_of(obj: MansionLayout.ObjectDef) -> float:
	if obj.object_kind == MansionLayoutScript.OBJECT_SUIT_RACK:
		return MansionBuilderScript.SUIT_RACK_BASE_HEIGHT_M
	return obj.size.y


## 表面と同じ部屋に置いた物 (その表面自身の物を除く) の床の上の占有範囲を、HairField の除外範囲の形で返す。
## 要素は {"inverse": 物の枠の逆変換, "half": 占有範囲の半分の幅, "height": floor_height_of,
## "open_under": 脚の間が開いた物 (MansionBuilder.OPEN_UNDER_KINDS) か}
static func _object_footprints_in_room(
	layout: MansionLayout, surface: MansionLayout.SurfaceDef
) -> Array[Dictionary]:
	var footprints: Array[Dictionary] = []
	for obj: MansionLayout.ObjectDef in layout.objects:
		if (
			obj.room_id != surface.room_id or obj.wall_mounted
			or MansionBuilderScript.object_surface_id(obj.object_id) == surface.surface_id
		):
			continue
		# 床置きのスーツ掛けが床を占めるのは足元の台 (奥行の SUIT_RACK_BASE_DEPTH_RATIO) だけ。上着は宙に掛かる
		var depth_ratio: float = (
			MansionBuilderScript.SUIT_RACK_BASE_DEPTH_RATIO
			if obj.object_kind == MansionLayoutScript.OBJECT_SUIT_RACK
			else 1.0
		)
		footprints.append({
			"inverse": Transform3D(Basis(Vector3.UP, obj.rotation_y), obj.position).affine_inverse(),
			"half": Vector2(obj.size.x * 0.5, obj.size.z * 0.5 * depth_ratio),
			"height": floor_height_of(obj),
			"open_under": MansionBuilderScript.OPEN_UNDER_KINDS.has(obj.object_kind),
		})
	return footprints
