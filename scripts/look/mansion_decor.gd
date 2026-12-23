class_name MansionDecor
extends RefCounted
## 屋敷とホテルの部屋の飾り (腰板・回り縁・天井と壁の灯り・窓のカーテン・主役の物・猫の額・棚) を作る。形は ModelBuilder、材質は
## ModelMaterials で作る。決まりは documents/ART_STYLE.md。ホテルの配色・主役の物・天井の灯りは HotelDecor にある。
## 飾りはすべて壁か天井に付け、床に立てない。床に立てると、床の毛を置かない範囲と歩ける範囲 (遊びのルール) が変わるため。

## 屋敷の 3D ノード (壁の厚みと扉の幅の単一の正)
const MansionWorldScript := preload("res://scripts/mansion/mansion_world.gd")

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
	var brass: Material = ModelMaterials.brass()
	var globe: Material = ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], LAMP_GLOW_ENERGY)
	(
		builder
		. lathe(
			brass,
			Vector3.ZERO,
			[
				Vector2(-0.46, 0.02),
				Vector2(-0.44, 0.06),
				Vector2(-0.36, 0.075),
				Vector2(-0.30, 0.03),
				Vector2(-0.07, 0.018),
				Vector2(-0.05, 0.10),
				Vector2(0.0, 0.13),
			]
		)
	)
	for arm: int in range(arms):
		var outward: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(arm) / float(arms))
		(
			builder
			. tube(
				brass,
				[
					Vector3.DOWN * 0.38,
					outward * 0.14 + Vector3.DOWN * 0.45,
					outward * 0.28 + Vector3.DOWN * 0.45,
					outward * 0.37 + Vector3.DOWN * 0.39,
					outward * 0.39 + Vector3.DOWN * 0.33,
				],
				0.013
			)
		)
		(
			builder
			. lathe(
				brass,
				outward * 0.39 + Vector3.DOWN * 0.35,
				[
					Vector2(0.0, 0.025),
					Vector2(0.02, 0.05),
					Vector2(0.035, 0.045),
				]
			)
		)
		builder.ball(globe, outward * 0.39 + Vector3.DOWN * 0.25, Vector3(0.082, 0.078, 0.082))
	var lamp: MeshInstance3D = builder.build("CeilingLamp")
	lamp.position = room.center + Vector3(0.0, room.size.y, 0.0)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	content.add_child(lamp)


## 壁の灯り (真鍮の丸い台座・腕・受け皿と、丸い球)。影を落とさない
static func _build_wall_lamp() -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var brass: Material = ModelMaterials.brass()
	var center: Vector3 = Vector3(0.0, WALL_LAMP_HEIGHT_M, 0.0)
	builder.ball(brass, center + Vector3(0.0, -0.12, 0.01), Vector3(0.06, 0.09, 0.02))
	(
		builder
		. tube(
			brass,
			[
				center + Vector3(0.0, -0.13, 0.02),
				center + Vector3(0.0, -0.17, 0.07),
				center + Vector3(0.0, -0.15, 0.12),
				center + Vector3(0.0, -0.09, 0.13),
			],
			0.012
		)
	)
	(
		builder
		. lathe(
			brass,
			center + Vector3(0.0, -0.10, 0.13),
			[Vector2(0.0, 0.025), Vector2(0.02, 0.05), Vector2(0.035, 0.045)]
		)
	)
	builder.ball(
		ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], LAMP_GLOW_ENERGY),
		center + Vector3(0.0, 0.0, 0.13),
		Vector3(0.085, 0.085, 0.085)
	)
	var lamp: MeshInstance3D = builder.build("WallLamp")
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return lamp


## 窓の部品 (丸い窓枠・桟・窓台) と、色 curtain のカーテンと窓台の花を作る。原点は窓の中心の壁の面、
## +X は壁に向かって右、+Z は部屋の内側。窓の光を遮らないよう影を落とさない
static func build_window_trim(size: Vector2, curtain: StringName) -> MeshInstance3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var wood: Material = ModelMaterials.wood(&"honey_wood")
	var post: Material = ModelMaterials.wood(&"honey_wood", true)
	var half: Vector2 = size * 0.5
	for side: float in [-1.0, 1.0]:
		builder.box(
			post, Vector3(side * half.x, 0.0, 0.03), Vector3(0.09, size.y + 0.09, 0.08), 0.025
		)
		builder.box(
			post, Vector3(side * half.x / 3.0, 0.0, 0.018), Vector3(0.035, size.y, 0.04), 0.012
		)
	builder.box(wood, Vector3(0.0, half.y, 0.03), Vector3(size.x + 0.13, 0.09, 0.08), 0.025)
	builder.box(wood, Vector3(0.0, half.y * 0.3, 0.018), Vector3(size.x, 0.035, 0.04), 0.012)
	builder.box(wood, Vector3(0.0, -half.y, 0.08), Vector3(size.x + 0.24, 0.06, 0.2), 0.022)
	var cloth: Material = ModelMaterials.fabric(curtain, ModelMaterials.WEAVE_WOOL)
	var top: float = half.y + 0.17
	builder.tube(
		ModelMaterials.brass(),
		[Vector3(-half.x - 0.42, top, 0.12), Vector3(half.x + 0.42, top, 0.12)],
		0.016
	)
	for side: float in [-1.0, 1.0]:
		builder.ball(
			ModelMaterials.brass(),
			Vector3(side * (half.x + 0.44), top, 0.12),
			Vector3.ONE * 0.036
		)
		for fold: int in range(8):
			# 上は窓へ開き、窓の下から 3 割の高さで結び、裾でまた広がるひだ
			var spread: float = float(fold) / 7.0
			var points: Array[Vector3] = []
			for step: int in range(13):
				var height: float = lerpf(top - 0.01, -half.y - 0.12, float(step) / 12.0)
				var pinch: float = 1.0 - 0.62 * exp(-pow((height + half.y * 0.35) / 0.28, 2.0))
				var x: float = half.x + 0.36 - spread * 0.52 * pinch
				points.append(Vector3(side * x, height, 0.10 + 0.028 * float(fold % 2)))
			builder.tube(cloth, points, 0.046)
		builder.box(
			ModelMaterials.brass(),
			Vector3(side * (half.x + 0.26), -half.y * 0.35, 0.12),
			Vector3(0.29, 0.05, 0.15),
			0.022
		)
	_add_plant(builder, Vector3(-half.x * 0.45, -half.y + 0.03, 0.09), &"coral", &"mustard")
	_add_plant(builder, Vector3(half.x * 0.45, -half.y + 0.03, 0.09), &"teal", &"rose")
	var trim: MeshInstance3D = builder.build("Trim")
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return trim


## 丸い葉と花の鉢植えを、底の中心 foot に足す
static func _add_plant(
	builder: ModelBuilder, foot: Vector3, pot: StringName, flower: StringName
) -> void:
	(
		builder
		. lathe(
			ModelMaterials.paint(ModelMaterials.PALETTE[pot], 0.5),
			foot,
			[
				Vector2(0.0, 0.045),
				Vector2(0.085, 0.062),
				Vector2(0.09, 0.07),
				Vector2(0.115, 0.07),
			]
		)
	)
	var leaf: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"leaf"])
	var petal: Material = ModelMaterials.paint(ModelMaterials.PALETTE[flower])
	for index: int in range(7):
		var around: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(index) / 6.0)
		var at: Vector3 = foot + Vector3.UP * 0.16 + around * 0.045
		if index == 6:
			at = foot + Vector3.UP * 0.20
		builder.ball(leaf, at, Vector3(0.042, 0.05, 0.042))
		if index % 2 == 0:
			builder.ball(
				petal, at + Vector3.UP * 0.045 + around * 0.012, Vector3(0.02, 0.016, 0.02)
			)


## 猫の顔 (毛の色 fur) を、中心 center・頭の半径 radius で正面 (+Z) 向きに足す。奥行はつぶす
static func _add_cat_face(
	builder: ModelBuilder, center: Vector3, radius: float, fur: Color
) -> void:
	var coat: Material = ModelMaterials.paint(fur)
	var ink: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"], 0.35)
	var pink: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"rose"])
	var white: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"cream"])
	builder.ball(coat, center, Vector3(radius * 1.1, radius * 0.92, radius * 0.4))
	for side: float in [-1.0, 1.0]:
		var ear: Basis = Basis(Vector3.BACK, -side * 0.4) * Basis.from_scale(Vector3(1.0, 1.0, 0.4))
		var ear_foot: Vector3 = center + Vector3(side * 0.62, 0.52, 0.0) * radius
		(
			builder
			. lathe(
				coat,
				ear_foot,
				[
					Vector2(0.0, radius * 0.44),
					Vector2(radius * 0.4, radius * 0.27),
					Vector2(radius * 0.72, radius * 0.07),
				],
				ear
			)
		)
		(
			builder
			. lathe(
				pink,
				ear_foot + Vector3(0.0, 0.05, 0.1) * radius,
				[
					Vector2(0.0, radius * 0.28),
					Vector2(radius * 0.5, radius * 0.05),
				],
				ear
			)
		)
		builder.ball(
			ink,
			center + Vector3(side * 0.42, 0.05, 0.36) * radius,
			Vector3(0.12, 0.16, 0.08) * radius
		)
		builder.ball(
			white,
			center + Vector3(side * 0.17, -0.27, 0.36) * radius,
			Vector3(0.24, 0.18, 0.12) * radius
		)
	builder.ball(
		pink, center + Vector3(0.0, -0.13, 0.46) * radius, Vector3(0.09, 0.065, 0.06) * radius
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
	builder.box(
		ModelMaterials.wood(&"walnut"),
		middle + Vector3.BACK * 0.02,
		Vector3(0.66, 0.78, 0.05),
		0.024
	)
	builder.box(
		ModelMaterials.brass(), middle + Vector3.BACK * 0.035, Vector3(0.55, 0.67, 0.035), 0.014
	)
	builder.box(
		ModelMaterials.paint(ModelMaterials.PALETTE[backs[pick]]),
		middle + Vector3.BACK * 0.04,
		Vector3(0.50, 0.62, 0.035),
		0.01
	)
	# 肩から下は額の下の縁で切れる、蝶ネクタイの服
	builder.ball(
		ModelMaterials.fabric(cloths[pick], ModelMaterials.WEAVE_WOOL),
		middle + Vector3(0.0, -0.215, 0.055),
		Vector3(0.18, 0.09, 0.03)
	)
	_add_cat_face(builder, middle + Vector3(0.0, 0.0, 0.065), 0.15, furs[pick])
	for side: float in [-1.0, 1.0]:
		builder.ball(
			ModelMaterials.paint(ModelMaterials.PALETTE[&"coral"]),
			middle + Vector3(side * 0.035, -0.15, 0.10),
			Vector3(0.035, 0.022, 0.014)
		)
	return builder.build("CatPortrait")


## 鉢植え・本・毛糸玉を載せた小さな壁の棚
static func _build_plant_shelf() -> Node3D:
	var builder: ModelBuilder = ModelBuilder.new()
	var wood: Material = ModelMaterials.wood(&"honey_wood")
	builder.box(wood, Vector3(0.0, 1.45, 0.10), Vector3(0.86, 0.045, 0.2), 0.02)
	for side: float in [-1.0, 1.0]:
		(
			builder
			. tube(
				ModelMaterials.brass(),
				[
					Vector3(side * 0.3, 1.28, 0.01),
					Vector3(side * 0.3, 1.32, 0.08),
					Vector3(side * 0.3, 1.43, 0.15),
				],
				0.012
			)
		)
	_add_plant(builder, Vector3(-0.29, 1.47, 0.10), &"cream", &"coral")
	_add_books(builder, -0.12, 0.14, 1.472, 0.2, 5)
	_add_yarn(builder, Vector3(0.29, 1.55, 0.10), 0.08, &"berry")
	return builder.build("PlantShelf")


## 毛糸玉を足す
static func _add_yarn(
	builder: ModelBuilder, center: Vector3, radius: float, color: StringName
) -> void:
	var wool: Material = ModelMaterials.fabric(color, ModelMaterials.WEAVE_KNIT)
	builder.ball(wool, center, Vector3.ONE * radius * 0.95)
	for turn: int in range(4):
		var tilt: Basis = Basis(Vector3(1.0, 0.3, 0.2).normalized(), PI * float(turn) / 4.0)
		var points: Array[Vector3] = []
		for step: int in range(17):
			points.append(
				(
					center
					+ (
						tilt
						* (
							Vector3.RIGHT.rotated(Vector3.UP, TAU * float(step) / 16.0)
							* radius
							* 0.94
						)
					)
				)
			)
		builder.tube(wool, points, radius * 0.09)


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
		builder.box(
			ModelMaterials.paint(color, 0.7),
			Vector3(x + width * 0.5, floor_y + height * 0.5, 0.115),
			Vector3(width - 0.003, height, 0.15),
			0.01,
			Basis.IDENTITY,
			1
		)
		builder.box(
			ModelMaterials.brass(),
			Vector3(x + width * 0.5, floor_y + height * 0.8, 0.19),
			Vector3(width - 0.008, 0.012, 0.004),
			0.002,
			Basis.IDENTITY,
			1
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
	var walnut: Material = ModelMaterials.wood(&"walnut", true)
	var honey: Material = ModelMaterials.wood(&"honey_wood", true)
	var cream: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"cream"], 0.5)
	var ink: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"], 0.4)
	var out: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var face: Vector3 = Vector3(0.0, 2.02, 0.0)
	for side: float in [-1.0, 1.0]:
		(
			builder
			. lathe(
				honey,
				face + Vector3(side * 0.25, 0.23, 0.09),
				[
					Vector2(0.0, 0.16),
					Vector2(0.12, 0.10),
					Vector2(0.21, 0.025),
				],
				Basis(Vector3.BACK, -side * 0.45) * Basis.from_scale(Vector3(1.0, 1.0, 0.5))
			)
		)
	builder.box(honey, Vector3(0.0, 1.45, 0.08), Vector3(0.46, 0.86, 0.16), 0.05)
	builder.box(walnut, Vector3(0.0, 1.41, 0.155), Vector3(0.32, 0.58, 0.02), 0.009)
	builder.box(honey, Vector3(0.0, 1.03, 0.09), Vector3(0.56, 0.10, 0.18), 0.04)
	(
		builder
		. lathe(
			honey,
			face,
			[
				Vector2(0.0, 0.36),
				Vector2(0.13, 0.36),
				Vector2(0.17, 0.335),
				Vector2(0.18, 0.30),
			],
			out
		)
	)
	(
		builder
		. lathe(
			ModelMaterials.brass(),
			face,
			[
				Vector2(0.17, 0.305),
				Vector2(0.195, 0.30),
				Vector2(0.20, 0.28),
			],
			out
		)
	)
	builder.lathe(cream, face, [Vector2(0.18, 0.275), Vector2(0.205, 0.272)], out)
	for hour: int in range(12):
		var angle: float = TAU * float(hour) / 12.0
		var dot: float = 0.022 if hour % 3 == 0 else 0.012
		builder.ball(
			ink,
			face + Vector3(sin(angle) * 0.225, cos(angle) * 0.225, 0.208),
			Vector3(dot, dot, 0.006)
		)
	# 10 時 8 分の針と、ひげのある鼻
	for hand: Array in [[-1.03, 0.12, 0.014], [0.84, 0.18, 0.010]]:
		var tip: Vector3 = Vector3(sin(hand[0]), cos(hand[0]), 0.0) * float(hand[1])
		builder.tube(ink, [face + Vector3.BACK * 0.218, face + Vector3.BACK * 0.218 + tip], hand[2])
	builder.ball(
		ModelMaterials.paint(ModelMaterials.PALETTE[&"rose"]),
		face + Vector3.BACK * 0.222,
		Vector3(0.03, 0.022, 0.014)
	)
	builder.tube(
		ModelMaterials.brass(), [Vector3(0.0, 1.68, 0.18), Vector3(0.05, 1.32, 0.18)], 0.008
	)
	(
		builder
		. lathe(
			ModelMaterials.brass(),
			Vector3(0.05, 1.29, 0.17),
			[
				Vector2(0.0, 0.08),
				Vector2(0.015, 0.085),
				Vector2(0.03, 0.06),
			],
			out
		)
	)


## 猫が登る段・丸い寝床・爪とぎの柱・揺れる毛糸玉の遊び場
static func _build_cat_shelf(builder: ModelBuilder) -> void:
	var wood: Material = ModelMaterials.wood(&"honey_wood")
	var coral: Material = ModelMaterials.fabric(&"coral", ModelMaterials.WEAVE_CARPET)
	var teal: Material = ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_CARPET)
	var rope: Material = ModelMaterials.fabric(&"cream", ModelMaterials.WEAVE_KNIT)
	for step: Array in [
		[-1.05, 1.12, 0.6],
		[-0.35, 1.45, 0.6],
		[0.55, 1.62, 0.9],
		[-0.95, 1.98, 0.62],
		[1.15, 1.18, 0.5]
	]:
		builder.box(wood, Vector3(step[0], step[1], 0.12), Vector3(step[2], 0.05, 0.24), 0.024)
		builder.box(
			teal if float(step[0]) < 0.0 else coral,
			Vector3(step[0], float(step[1]) + 0.03, 0.12),
			Vector3(float(step[2]) - 0.05, 0.03, 0.21),
			0.014
		)
	# 丸い寝床: 正面に丸い入口の開いた、耳の付いた小屋
	var out: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var house: Vector3 = Vector3(0.55, 1.90, 0.0)
	builder.lathe(
		coral,
		house,
		[Vector2(0.0, 0.26), Vector2(0.18, 0.26), Vector2(0.22, 0.23), Vector2(0.225, 0.17)],
		out
	)
	(
		builder
		. lathe(
			ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"]),
			house,
			[
				Vector2(0.2, 0.165),
				Vector2(0.228, 0.165),
			],
			out
		)
	)
	for side: float in [-1.0, 1.0]:
		(
			builder
			. lathe(
				coral,
				house + Vector3(side * 0.16, 0.18, 0.11),
				[
					Vector2(0.0, 0.10),
					Vector2(0.13, 0.02),
				],
				Basis(Vector3.BACK, -side * 0.4)
			)
		)
		builder.ball(
			ModelMaterials.glow(ModelMaterials.PALETTE[&"mustard"], 0.8),
			house + Vector3(side * 0.05, 0.0, 0.23),
			Vector3(0.02, 0.026, 0.008)
		)
	# 縄を巻いた爪とぎの柱
	for turn: int in range(14):
		(
			builder
			. lathe(
				rope,
				Vector3(-0.35, 1.49 + 0.042 * float(turn), 0.12),
				[
					Vector2(0.0, 0.05),
					Vector2(0.02, 0.06),
					Vector2(0.042, 0.05),
				]
			)
		)
	builder.lathe(
		wood,
		Vector3(-0.35, 2.07, 0.12),
		[Vector2(0.0, 0.10), Vector2(0.03, 0.11), Vector2(0.05, 0.09)]
	)
	builder.tube(rope, [Vector3(1.15, 1.98, 0.14), Vector3(1.15, 1.55, 0.14)], 0.005)
	builder.tube(wood, [Vector3(1.15, 1.98, 0.0), Vector3(1.15, 1.98, 0.16)], 0.018)
	_add_yarn(builder, Vector3(1.15, 1.49, 0.14), 0.075, &"mustard")
	# 魚の形のクッション
	var fish: Material = ModelMaterials.fabric(&"mustard", ModelMaterials.WEAVE_KNIT)
	builder.ball(fish, Vector3(-0.98, 2.10, 0.13), Vector3(0.16, 0.08, 0.06))
	builder.ball(fish, Vector3(-0.80, 2.10, 0.13), Vector3(0.05, 0.075, 0.035))
	builder.ball(
		ModelMaterials.paint(ModelMaterials.PALETTE[&"ink"], 0.4),
		Vector3(-1.08, 2.12, 0.18),
		Vector3(0.012, 0.012, 0.008)
	)


## 本と猫の置物の並ぶ大きな吊り本棚
static func _build_bookshelf(builder: ModelBuilder) -> void:
	var wood: Material = ModelMaterials.wood(&"honey_wood")
	var post: Material = ModelMaterials.wood(&"honey_wood", true)
	builder.box(
		ModelMaterials.wood(&"walnut"), Vector3(0.0, 1.76, 0.012), Vector3(2.36, 1.30, 0.03), 0.01
	)
	for x: float in [-1.18, -0.4, 0.4, 1.18]:
		builder.box(post, Vector3(x, 1.76, 0.11), Vector3(0.055, 1.34, 0.21), 0.022)
	for shelf: int in range(4):
		builder.box(
			wood, Vector3(0.0, 1.13 + 0.42 * float(shelf), 0.11), Vector3(2.44, 0.05, 0.22), 0.022
		)
	builder.box(wood, Vector3(0.0, 2.44, 0.12), Vector3(2.54, 0.07, 0.24), 0.03)
	for shelf: int in range(3):
		var floor_y: float = 1.155 + 0.42 * float(shelf)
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
				(
					builder
					. lathe(
						ModelMaterials.paint(fur),
						ornament,
						[
							Vector2(0.0, 0.085),
							Vector2(0.03, 0.095),
							Vector2(0.12, 0.065),
							Vector2(0.16, 0.04),
						]
					)
				)
				_add_cat_face(builder, ornament + Vector3(0.0, 0.20, 0.0), 0.08, fur)


## 絵皿・湯のみ・急須を飾った吊り食器棚
static func _build_dishes(builder: ModelBuilder) -> void:
	var wood: Material = ModelMaterials.wood(&"honey_wood")
	var cream: Material = ModelMaterials.paint(ModelMaterials.PALETTE[&"cream"], 0.35)
	var out: Basis = Basis(Vector3.RIGHT, PI * 0.5 - 0.12)
	var glazes: Array[StringName] = [&"teal", &"mustard", &"berry", &"navy"]
	builder.box(
		ModelMaterials.wood(&"walnut"), Vector3(0.0, 1.74, 0.012), Vector3(2.1, 1.26, 0.03), 0.01
	)
	for side: float in [-1.0, 1.0]:
		builder.box(
			ModelMaterials.wood(&"honey_wood", true),
			Vector3(side * 1.06, 1.74, 0.11),
			Vector3(0.06, 1.3, 0.21),
			0.024
		)
	for shelf_y: float in [1.12, 1.68, 2.2]:
		builder.box(wood, Vector3(0.0, shelf_y, 0.11), Vector3(2.16, 0.05, 0.22), 0.022)
	builder.box(wood, Vector3(0.0, 2.42, 0.12), Vector3(2.3, 0.08, 0.24), 0.034)
	for index: int in range(5):
		var glaze: Material = ModelMaterials.paint(
			ModelMaterials.PALETTE[glazes[index % glazes.size()]], 0.35
		)
		var plate: Vector3 = Vector3(-0.82 + 0.41 * float(index), 1.89, 0.06)
		builder.lathe(
			cream,
			plate,
			[Vector2(0.0, 0.10), Vector2(0.02, 0.18), Vector2(0.032, 0.18), Vector2(0.03, 0.13)],
			out
		)
		builder.lathe(glaze, plate, [Vector2(0.024, 0.135), Vector2(0.036, 0.13)], out)
		_add_cat_face(
			builder, plate + Vector3(0.0, 0.0, 0.045), 0.06, ModelMaterials.PALETTE[&"cream"]
		)
		if index == 2:
			continue
		var cup: Vector3 = Vector3(plate.x, 1.145, 0.13)
		(
			builder
			. lathe(
				glaze,
				cup,
				[
					Vector2(0.0, 0.045),
					Vector2(0.02, 0.07),
					Vector2(0.10, 0.082),
					Vector2(0.13, 0.078),
				]
			)
		)
		(
			builder
			. tube(
				glaze,
				[
					cup + Vector3(0.075, 0.10, 0.0),
					cup + Vector3(0.12, 0.09, 0.0),
					cup + Vector3(0.12, 0.05, 0.0),
					cup + Vector3(0.07, 0.035, 0.0),
				],
				0.012
			)
		)
	var pot: Vector3 = Vector3(0.0, 1.145, 0.13)
	(
		builder
		. lathe(
			cream,
			pot,
			[
				Vector2(0.0, 0.07),
				Vector2(0.03, 0.11),
				Vector2(0.10, 0.125),
				Vector2(0.17, 0.09),
				Vector2(0.19, 0.05),
			],
			Basis.from_scale(Vector3(1.25, 1.25, 0.85))
		)
	)
	builder.ball(
		ModelMaterials.paint(ModelMaterials.PALETTE[&"coral"], 0.35),
		pot + Vector3.UP * 0.26,
		Vector3.ONE * 0.028
	)
	(
		builder
		. tube(
			cream,
			[
				pot + Vector3(0.12, 0.08, 0.0),
				pot + Vector3(0.20, 0.13, 0.0),
				pot + Vector3(0.24, 0.21, 0.0),
			],
			0.022
		)
	)
	(
		builder
		. tube(
			cream,
			[
				pot + Vector3(-0.12, 0.18, 0.0),
				pot + Vector3(-0.21, 0.18, 0.0),
				pot + Vector3(-0.22, 0.09, 0.0),
				pot + Vector3(-0.13, 0.06, 0.0),
			],
			0.015
		)
	)
