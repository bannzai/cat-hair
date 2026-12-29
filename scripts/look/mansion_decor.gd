class_name MansionDecor
extends RefCounted
## 屋敷とホテルの部屋の飾り (腰板・回り縁・天井と壁の灯り・窓のカーテン・主役の物・猫の額・棚) を置く。形は designs/decor の
## 設計から `make models` で作った glb (ADR 0004) で、材質は部品の名前ごとに ModelMaterials を当てる。壁の長さで寸法が変わる
## 腰板・見切り・回り縁だけは ModelBuilder で作る。決まりは documents/ART_STYLE.md。ホテルの配色・主役の物・天井の灯りは HotelDecor にある。
## 飾りはすべて壁か天井に付け、床に立てない。床に立てると、床の毛を置かない範囲と歩ける範囲 (遊びのルール) が変わるため。

## 屋敷の 3D ノード (壁の厚みと扉の幅の単一の正)
const MansionWorldScript := preload("res://scripts/mansion/mansion_world.gd")

## 飾りの設計の名前 -> glb のパス
const DESIGN_PATH: String = "res://assets/models/decor/%s.glb"

## 部屋の並び順の配色 (ModelMaterials.PALETTE の色の名前) と主役の物。
## wall は壁、panel は腰板 (walnut は木、ほかは塗装)、curtain はカーテンの布、arms は天井の灯りの腕の数、
## view は窓の外の景色 (WindowViews.SCENES の番号)
const THEMES: Array[Dictionary] = [
	{
		"wall": &"sage_wall",
		"panel": &"walnut",
		"curtain": &"mustard",
		"arms": 5,
		"feature": &"clock",
		"view": 0
	},
	{
		"wall": &"honey_wall",
		"panel": &"cream",
		"curtain": &"teal",
		"arms": 6,
		"feature": &"cat_shelf",
		"view": 1
	},
	{
		"wall": &"blue_wall",
		"panel": &"walnut",
		"curtain": &"berry",
		"arms": 4,
		"feature": &"books",
		"view": 2
	},
	{
		"wall": &"terracotta_wall",
		"panel": &"cream",
		"curtain": &"navy",
		"arms": 8,
		"feature": &"dishes",
		"view": 3
	},
]
## 主役の物が要る壁の幅 (m)
const FEATURE_WIDTH_M: Dictionary = {
	&"clock": 1.0, &"cat_shelf": 2.9, &"books": 2.6, &"dishes": 2.4
}
## 額と棚が要る壁の幅 (m)
const SMALL_WIDTH_M: float = 0.9
## 壁の灯りの中心の、床からの高さと、壁の端からの距離 (m)。壁掛けのスーツと部屋の角の間に収まる
const WALL_LAMP_HEIGHT_M: float = 1.5
const WALL_LAMP_CORNER_M: float = 0.25
## 灯りの球の光る強さ。部屋の光を受けた明るさに足しても、球が白く飛ばず暖かい色が見える値
const LAMP_GLOW_ENERGY: float = 0.8
## 腰板の上端の高さ (m)。窓の下端 (LookPrototypeRoom の窓の中心の高さと大きさで決まる 0.8 m) より下
const WAINSCOT_TOP_M: float = 0.74
## 本の色の名前
const BOOK_COLORS: Array[StringName] = [
	&"coral", &"mustard", &"teal", &"berry", &"cream", &"leaf", &"rose"
]
## 壁の向き -> 壁から部屋の内側へ向かう向き
const INWARD: Dictionary = {
	&"west": Vector3.RIGHT,
	&"east": Vector3.LEFT,
	&"south": Vector3.FORWARD,
	&"north": Vector3.BACK,
}


## 建物 building の index 番目の部屋の配色 (配色の数を超えたら最初から繰り返す)
static func theme(
	index: int, building: StringName = BuildingProgress.BUILDING_MANSION
) -> Dictionary:
	var themes: Array[Dictionary] = HotelDecor.themes if building == &"hotel" else THEMES
	return themes[index % themes.size()]


## 建物 building の部屋 room (並び順 index) の飾りを content の子に置く。window_side は窓のある壁 (無ければ空)
static func add(
	room: MansionLayout.RoomDef,
	index: int,
	window_side: StringName,
	content: Node3D,
	building: StringName = BuildingProgress.BUILDING_MANSION,
) -> void:
	var spots: Array[Dictionary] = []
	var feature_spot: Dictionary = {}
	var look: Dictionary = theme(index, building)
	for side: StringName in [&"north", &"east", &"south", &"west"]:
		var frame: Node3D = Node3D.new()
		frame.name = "Wall_%s" % side
		frame.transform = wall_frame(room, side)
		content.add_child(frame)
		var span: float = room.size.x if side in [&"north", &"south"] else room.size.z
		var has_door: bool = room.get("open_" + String(side))
		var segments: Array[Vector2] = wall_segments(span, has_door)
		_add_trim(frame, span, segments, look)
		if side == window_side:
			continue
		for segment: Vector2 in segments:
			# 最初の部屋の南の壁は買取業者と札、北の扉の右は壁掛けのスーツが使う
			if index == 0 and side == &"north" and segment.x > 0.0:
				# 部屋に入った時の視界に天井の灯りが入らないため、正面の壁にも灯りを付ける
				_place(
					_build_wall_lamp(), {"frame": frame, "x": segment.y - WALL_LAMP_CORNER_M}
				)
				continue
			if index == 0 and side == &"south":
				continue
			spots.append(
				{"frame": frame, "x": (segment.x + segment.y) * 0.5, "width": segment.y - segment.x}
			)
	var hotel: bool = building == &"hotel"
	var needed: float = (
		HotelDecor.FEATURE_WIDTH_M if hotel else FEATURE_WIDTH_M[look["feature"]]
	)
	for spot: Dictionary in spots:
		if (
			spot["width"] >= needed
			and (feature_spot.is_empty() or spot["width"] > feature_spot["width"])
		):
			feature_spot = spot
	if not feature_spot.is_empty():
		spots.erase(feature_spot)
		_place(
			HotelDecor.build_feature(look) if hotel else _build_feature(look["feature"]), feature_spot
		)
	var small: int = 0
	for spot: Dictionary in spots:
		if spot["width"] < SMALL_WIDTH_M:
			continue
		_place(_build_plant_shelf() if small % 3 == 1 else _build_cat_portrait(index + small), spot)
		small += 1
	if hotel:
		HotelDecor.add_ceiling_lamp(room, look, content)
	else:
		_add_ceiling_lamp(room, look["arms"], content)


## 壁 side の内側の面の床の中央を原点に、+X を壁に向かって右、+Y を上、+Z を部屋の内側にした座標 (部屋の親の座標)
static func wall_frame(room: MansionLayout.RoomDef, side: StringName) -> Transform3D:
	var inward: Vector3 = INWARD[side]
	var depth: float = room.size.x if side in [&"west", &"east"] else room.size.z
	return Transform3D(
		Basis(Vector3.UP.cross(inward), Vector3.UP, inward),
		room.center - inward * (depth * 0.5 - MansionWorldScript.WALL_THICKNESS_M),
	)


## 長さ span の壁で、扉と隅の壁を除いた範囲 (x の左端と右端) の並び
static func wall_segments(span: float, has_door: bool) -> Array[Vector2]:
	var edge: float = span * 0.5 - MansionWorldScript.WALL_THICKNESS_M
	if not has_door:
		return [Vector2(-edge, edge)]
	var door: float = (
		MansionWorldScript.door_opening_width(span) * 0.5
		+ MansionWorldScript.DOOR_FRAME_WIDTH_M * 0.5
	)
	return [Vector2(-edge, -door), Vector2(door, edge)]


## 作った飾りを、壁の場所 spot の床の高さに置く
static func _place(node: Node3D, spot: Dictionary) -> void:
	node.position.x = spot["x"]
	(spot["frame"] as Node3D).add_child(node)


## 腰板・その上の見切り・天井際の回り縁を壁に付ける
static func _add_trim(
	frame: Node3D, span: float, segments: Array[Vector2], look: Dictionary
) -> void:
	var builder: ModelBuilder = ModelBuilder.new()
	var wooden: bool = look["panel"] == &"walnut"
	var panel: Material = (
		ModelMaterials.wood(&"walnut", true)
		if wooden
		else ModelMaterials.paint(ModelMaterials.PALETTE[look["panel"]])
	)
	var rail: Material = look.get("rail", ModelMaterials.wood(&"honey_wood"))
	for segment: Vector2 in segments:
		var width: float = segment.y - segment.x
		if width <= 0.1:
			continue
		var middle: float = (segment.x + segment.y) * 0.5
		# 板の継ぎ目から奥の巾木が見えないように塞ぐ板
		builder.box(
			panel,
			Vector3(middle, WAINSCOT_TOP_M * 0.5, 0.01),
			Vector3(width, WAINSCOT_TOP_M, 0.028),
			0.001,
			Basis.IDENTITY,
			1
		)
		# 幅 25 cm 前後の縦の板を、角の丸みで継ぎ目が見えるように並べる
		var boards: int = maxi(1, roundi(width / 0.25))
		for board: int in range(boards):
			var x: float = segment.x + width * (float(board) + 0.5) / float(boards)
			builder.box(
				panel,
				Vector3(x, WAINSCOT_TOP_M * 0.5, 0.018),
				Vector3(width / float(boards), WAINSCOT_TOP_M, 0.024),
				0.008,
				Basis.IDENTITY,
				2
			)
		builder.box(rail, Vector3(middle, WAINSCOT_TOP_M, 0.025), Vector3(width, 0.05, 0.05), 0.018)
	var ceiling: float = MansionLayout.CEILING_HEIGHT_M
	builder.box(
		rail,
		Vector3(0.0, ceiling - 0.055, 0.03),
		Vector3(span - MansionWorldScript.WALL_THICKNESS_M * 2.0, 0.11, 0.09),
		0.035
	)
	frame.add_child(builder.build("Trim"))


## 部屋の天井の中央に、丸い笠の並ぶ灯りを吊る。光は MansionWorld の RoomLight が出し、灯りの形は影を落とさない
static func _add_ceiling_lamp(room: MansionLayout.RoomDef, arms: int, content: Node3D) -> void:
	var builder: ModelBuilder = ModelBuilder.new()
	builder.design(DESIGN_PATH % "lamphub", {&"brass": ModelMaterials.brass()})
	for arm: int in range(arms):
		builder.design(
			DESIGN_PATH % "lamparm",
			_lamp_materials(),
			Transform3D(Basis(Vector3.UP, TAU * float(arm) / float(arms)), Vector3.ZERO)
		)
	var lamp: MeshInstance3D = builder.build("CeilingLamp")
	lamp.position = room.center + Vector3(0.0, room.size.y, 0.0)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	content.add_child(lamp)


## 灯りの設計の部品 -> 材質
static func _lamp_materials() -> Dictionary:
	return {
		&"brass": ModelMaterials.brass(),
		&"globe": ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], LAMP_GLOW_ENERGY),
	}


## 壁の灯り (真鍮の丸い台座・腕・受け皿と、丸い球)。影を落とさない
static func _build_wall_lamp() -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	builder.design(DESIGN_PATH % "walllamp", _lamp_materials(), _at(0.0, WALL_LAMP_HEIGHT_M, 0.0))
	var lamp: MeshInstance3D = builder.build("WallLamp")
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return lamp


## 位置 (x, y, z) に、等倍か scale 倍で置く向きの変わらない座標
static func _at(x: float, y: float, z: float, scale: float = 1.0) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * scale), Vector3(x, y, z))


## 窓の部品 (丸い窓枠・桟・窓台) と、色 curtain のカーテンと窓台の花を作る。大きさは LookPrototypeRoom.WINDOW_SIZE_M の窓に
## 合わせて設計してある。原点は窓の中心の壁の面、+X は壁に向かって右、+Z は部屋の内側。窓の光を遮らないよう影を落とさない
static func build_window_trim(curtain: StringName) -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	(
		builder
		. design(
			DESIGN_PATH % "window",
			{
				&"wood": ModelMaterials.wood(&"honey_wood"),
				&"post": ModelMaterials.wood(&"honey_wood", true),
				&"cloth": ModelMaterials.fabric(curtain, ModelMaterials.WEAVE_WOOL),
				&"brass": ModelMaterials.brass(),
			}
		)
	)
	_add_plant(builder, Vector3(-0.34, -0.771, 0.09), &"coral", &"mustard")
	_add_plant(builder, Vector3(0.34, -0.771, 0.09), &"teal", &"rose")
	var trim: MeshInstance3D = builder.build("Trim")
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return trim


## 丸い葉と花の鉢植えを、底の中心 foot に足す
static func _add_plant(
	builder: ModelBuilder, foot: Vector3, pot: StringName, flower: StringName
) -> void:
	(
		builder
		. design(
			DESIGN_PATH % "plant",
			{
				&"pot": ModelMaterials.paint(ModelMaterials.PALETTE[pot], 0.5),
				&"leaf": ModelMaterials.paint(ModelMaterials.PALETTE[&"leaf"]),
				&"petal": ModelMaterials.paint(ModelMaterials.PALETTE[flower]),
			},
			Transform3D(Basis.IDENTITY, foot)
		)
	)


## 猫の顔 (毛の色 fur) を、中心 center・頭の半径 radius で正面 (+Z) 向きに足す。奥行はつぶす
static func _add_cat_face(
	builder: ModelBuilder, center: Vector3, radius: float, fur: Color
) -> void:
	(
		builder
		. design(
			DESIGN_PATH % "catface",
			{
				&"coat": ModelMaterials.paint(fur),
				&"ink": ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"], 0.35),
				&"pink": ModelMaterials.paint(ModelMaterials.PALETTE[&"rose"]),
				&"white": ModelMaterials.paint(ModelMaterials.PALETTE[&"cream"]),
			},
			# 設計は頭の半径が 0.1 m
			_at(center.x, center.y, center.z, radius / 0.1)
		)
	)


## 丸い木の額に入った猫の肖像。variant で毛と背景の色を変える
static func _build_cat_portrait(variant: int) -> Node3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var furs: Array[Color] = [
		ModelMaterials.PALETTE[&"ginger_fur"],
		ModelMaterials.PALETTE[&"gray_fur"],
		ModelMaterials.PALETTE[&"white_fur"],
		ModelMaterials.PALETTE[&"black_fur"],
	]
	var backs: Array[StringName] = [&"teal", &"mustard", &"berry", &"rose"]
	var cloths: Array[StringName] = [&"mustard", &"berry", &"navy", &"teal"]
	var pick: int = variant % furs.size()
	var middle: Vector3 = Vector3(0.0, 1.68, 0.0)
	(
		builder
		. design(
			DESIGN_PATH % "portrait",
			{
				&"frame": ModelMaterials.wood(&"walnut"),
				&"brass": ModelMaterials.brass(),
				&"back": ModelMaterials.paint(ModelMaterials.PALETTE[backs[pick]]),
				&"cloth": ModelMaterials.fabric(cloths[pick], ModelMaterials.WEAVE_WOOL),
				&"tie": ModelMaterials.paint(ModelMaterials.PALETTE[&"coral"]),
			},
			Transform3D(Basis.IDENTITY, middle)
		)
	)
	_add_cat_face(builder, middle + Vector3(0.0, 0.0, 0.065), 0.15, furs[pick])
	return builder.build("CatPortrait")


## 鉢植え・本・毛糸玉を載せた小さな壁の棚
static func _build_plant_shelf() -> Node3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var top: float = 1.472
	(
		builder
		. design(
			DESIGN_PATH % "plantshelf",
			{&"board": ModelMaterials.wood(&"honey_wood"), &"brass": ModelMaterials.brass()},
			_at(0.0, top, 0.0)
		)
	)
	_add_plant(builder, Vector3(-0.29, top, 0.10), &"cream", &"coral")
	_add_books(builder, -0.12, 0.14, top, 0.2, 5)
	_add_yarn(builder, Vector3(0.29, top + 0.078, 0.10), 0.08, &"berry")
	return builder.build("PlantShelf")


## 毛糸玉を足す
static func _add_yarn(
	builder: ModelBuilder, center: Vector3, radius: float, color: StringName
) -> void:
	builder.design(
		DESIGN_PATH % "yarn",
		{&"wool": ModelMaterials.fabric(color, ModelMaterials.WEAVE_KNIT)},
		# 設計は半径が 0.1 m
		_at(center.x, center.y, center.z, radius / 0.1)
	)


## x の from〜to に、背の高さと色の違う本を、棚板の上端 floor_y に並べる。種 pattern で並びを変える
static func _add_books(
	builder: ModelBuilder, from: float, to: float, floor_y: float, tallest: float, pattern: int
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = pattern
	var x: float = from
	while true:
		var width: float = rng.randf_range(0.035, 0.06)
		if x + width > to:
			return
		var height: float = tallest * rng.randf_range(0.74, 1.0)
		var color: Color = ModelMaterials.PALETTE[BOOK_COLORS[rng.randi() % BOOK_COLORS.size()]]
		(
			builder
			. design(
				DESIGN_PATH % "book",
				{
					&"cover": ModelMaterials.paint(color, 0.7),
					&"pages": ModelMaterials.paint(ModelMaterials.PALETTE[&"cream"]),
					&"brass": ModelMaterials.brass(),
				},
				# 設計は幅 0.05 m・高さ 0.33 m
				Transform3D(
					Basis.from_scale(Vector3((width - 0.003) / 0.05, height / 0.33, 1.0)),
					Vector3(x + width * 0.5, floor_y, 0.115)
				)
			)
		)
		x += width


## 主役の物 kind を作る。奥行は壁から 24 cm までで、立って歩く体の範囲に入らない
static func _build_feature(kind: StringName) -> Node3D:
	var builder: ModelBuilder = ModelBuilder.new()
	match kind:
		&"clock":
			_build_clock(builder)
		&"cat_shelf":
			_build_cat_shelf(builder)
		&"books":
			_build_bookshelf(builder)
		&"dishes":
			_build_dishes(builder)
	return builder.build("Feature")


## 猫の耳と顔の付いた大きな振り子時計
static func _build_clock(builder: ModelBuilder) -> void:
	(
		builder
		. design(
			DESIGN_PATH % "clock",
			{
				&"case": ModelMaterials.wood(&"honey_wood", true),
				&"panel": ModelMaterials.wood(&"walnut", true),
				&"dial": ModelMaterials.paint(ModelMaterials.PALETTE[&"cream"], 0.5),
				&"ink": ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"], 0.4),
				&"brass": ModelMaterials.brass(),
				&"nose": ModelMaterials.paint(ModelMaterials.PALETTE[&"rose"]),
			}
		)
	)


## 猫が登る段・丸い寝床・爪とぎの柱・揺れる毛糸玉の遊び場
static func _build_cat_shelf(builder: ModelBuilder) -> void:
	(
		builder
		. design(
			DESIGN_PATH % "catshelf",
			{
				&"wood": ModelMaterials.wood(&"honey_wood"),
				&"teal": ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_CARPET),
				&"coral": ModelMaterials.fabric(&"coral", ModelMaterials.WEAVE_CARPET),
				&"rope": ModelMaterials.fabric(&"cream", ModelMaterials.WEAVE_KNIT),
				&"ink": ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"]),
				&"eyes": ModelMaterials.glow(ModelMaterials.PALETTE[&"mustard"], 0.8),
				&"fish": ModelMaterials.fabric(&"mustard", ModelMaterials.WEAVE_KNIT),
				&"button": ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"], 0.4),
			}
		)
	)
	_add_yarn(builder, Vector3(1.15, 1.49, 0.146), 0.075, &"mustard")


## 本と猫の置物の並ぶ大きな吊り本棚
static func _build_bookshelf(builder: ModelBuilder) -> void:
	(
		builder
		. design(
			DESIGN_PATH % "bookshelf",
			{
				&"wood": ModelMaterials.wood(&"honey_wood"),
				&"post": ModelMaterials.wood(&"honey_wood", true),
				&"back": ModelMaterials.wood(&"walnut"),
			}
		)
	)
	for shelf: int in range(3):
		# 設計の棚板の上端の高さ。いちばん下の板だけ 4 mm 厚い
		var floor_y: float = 1.155 if shelf == 0 else 1.151 + 0.42 * float(shelf)
		for bay: int in range(3):
			var left: float = -1.145 + 0.785 * float(bay)
			var cat_bay: bool = (shelf + bay) % 4 == 1
			_add_books(
				builder,
				left,
				left + (0.34 if cat_bay else 0.71),
				floor_y,
				0.33,
				10 + shelf * 3 + bay
			)
			if cat_bay:
				var ornament: Vector3 = Vector3(left + 0.53, floor_y, 0.12)
				var fur: Color = (
					ModelMaterials.PALETTE[&"cream"] if bay == 1 else ModelMaterials.PALETTE[&"ginger_fur"]
				)
				builder.design(
					DESIGN_PATH % "ornament",
					{&"coat": ModelMaterials.paint(fur)},
					Transform3D(Basis.IDENTITY, ornament)
				)
				_add_cat_face(builder, ornament + Vector3(0.0, 0.20, 0.03), 0.08, fur)


## 絵皿・湯のみ・急須を飾った吊り食器棚
static func _build_dishes(builder: ModelBuilder) -> void:
	var cream: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"cream"], 0.35)
	var glazes: Array[StringName] = [&"teal", &"mustard", &"berry", &"navy"]
	(
		builder
		. design(
			DESIGN_PATH % "rack",
			{
				&"wood": ModelMaterials.wood(&"honey_wood"),
				&"post": ModelMaterials.wood(&"honey_wood", true),
				&"back": ModelMaterials.wood(&"walnut"),
			}
		)
	)
	for index: int in range(5):
		var glaze: Material = ModelMaterials.paint(
			ModelMaterials.PALETTE[glazes[index % glazes.size()]], 0.35
		)
		var x: float = -0.82 + 0.41 * float(index)
		# 皿は上を壁へ少し倒して立て掛ける。白い猫の顔が離れても見えるよう、皿を色に、縁と点をクリームにする
		builder.design(
			DESIGN_PATH % "plate",
			{&"cream": glaze, &"glaze": cream},
			Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(x, 1.886, 0.06))
		)
		_add_cat_face(builder, Vector3(x, 1.89, 0.08), 0.06, ModelMaterials.PALETTE[&"cream"])
		if index != 2:
			builder.design(DESIGN_PATH % "cup", {&"glaze": glaze}, _at(x, 1.145, 0.13))
	builder.design(
		DESIGN_PATH % "teapot",
		{
			&"cream": cream, &"coral": ModelMaterials.paint(ModelMaterials.PALETTE[&"coral"], 0.35)
		},
		_at(0.0, 1.145, 0.12)
	)
