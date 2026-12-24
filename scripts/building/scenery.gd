extends RefCounted
## 建物の背景と表面。通り道の幅と区画の境 (衝突体) は屋敷と同じにする。形と色の決まりは documents/ART_STYLE.md。
## 遠景の物の名前は Far で始め、遊べる範囲に入らないことを integration が検査する。

## 区画の境の柵の高さ (m。衝突体の高さ)
const RAIL_HEIGHT_M: Dictionary = {&"cat_island": 0.75, &"city": 0.48}
## 通り道の上に架ける門の梁の高さ (m)。屋敷の扉 (MansionLayout.DOOR_HEIGHT_M) より上を空ける
const GATE_HEIGHT_M: float = 2.75
## 通り道の縁から門の柱の中心までの長さ (m)。柵の端の杭も同じ位置に立つ
const GATE_POST_INSET_M: float = 0.07
## 猫島の門の柱の半径 (m)
const PIER_POST_RADIUS_M: float = 0.068
## 街の信号の柱の半径 (m)
const SIGNAL_POST_RADIUS_M: float = 0.05
## 街のビルの壁の色と階数。先頭は北に立つ、猫の耳と肉球の看板の付いた主役のビルで、
## 看板が入口からの視界に収まる高さにする
const TOWERS: Array[Array] = [
	[&"plum_wall", 6],
	[&"lilac_wall", 8],
	[&"blue_wall", 11],
	[&"blush_wall", 6],
	[&"mint_wall", 9],
	[&"slate", 13],
	[&"terracotta_wall", 7],
]
## 街の店の壁と日よけの色
const SHOPS: Array[Array] = [
	[&"honey_wall", &"coral"],
	[&"mint_wall", &"mustard"],
	[&"blush_wall", &"teal"],
	[&"cream", &"sky_blue"],
]

## 種類と幅から決まるキー -> 作ったメッシュ。同じ形の区画と遠景で共有する
static var _meshes: Dictionary = {}


## 屋外の建物 building の空
static func sky(building: StringName) -> Sky:
	var island: bool = building == &"cat_island"
	var material: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	material.sky_top_color = Color("3f9fdc") if island else Color("6a5a9e")
	material.sky_horizon_color = Color("d9f1f2") if island else Color("ffc39a")
	material.sky_curve = 0.12 if island else 0.2
	material.ground_horizon_color = material.sky_horizon_color
	material.ground_bottom_color = Color("1f7f95") if island else Color("4a4668")
	var result: Sky = Sky.new()
	result.sky_material = material
	return result


## 屋外の地面、低い柵と遠景を、作り直した区画の親に加える
static func outdoors(world: Node3D, parent: Node3D, layout: MansionLayout, room_idx: int) -> void:
	var room: MansionLayout.RoomDef = layout.rooms[room_idx]
	var island: bool = layout.building_id == &"cat_island"
	var span: float = room.size.x
	world._add_collision_box(parent, "Ground", Vector3(0, -0.05, 0), Vector3(span, 0.1, span))
	_place(parent, "Deck" if island else "Road", span, _deck if island else _road, Vector3.ZERO)
	var openings: Array[bool] = [room.open_north, room.open_west, room.open_south, room.open_east]
	var thickness: float = MansionWorld.WALL_THICKNESS_M
	var height: float = RAIL_HEIGHT_M[layout.building_id]
	for side: int in range(4):
		var edge := Node3D.new()
		edge.rotation.y = side * PI / 2
		edge.position = edge.basis * Vector3(0, 0, -(span - thickness) * 0.5)
		parent.add_child(edge)
		var gap: float = MansionWorld.door_opening_width(span) if openings[side] else 0.0
		var width: float = (span - gap) * 0.5
		for sign_x: int in [-1, 1]:
			var x: float = sign_x * (span + gap) * 0.25
			world._add_collision_box(
				edge,
				"Rail%d" % sign_x,
				Vector3(x, height * 0.5, 0),
				Vector3(width, height, thickness)
			)
			_place(
				edge,
				"%s%d%s" % ["Fence" if island else "Planter", -sign_x, openings[side]],
				width,
				(_fence if island else _planter).bind(-sign_x, openings[side]),
				Vector3(x, 0, 0)
			)
		if not openings[side]:
			_place(
				edge,
				"Bunting" if island else "StreetLamps",
				span,
				_bunting if island else _street_lamps,
				Vector3.ZERO
			)
		elif side < 2:
			# 隣の区画の南と東の境は同じ通り道のため、門は北と西だけに架ける
			_place(
				edge,
				"PierGate" if island else "Signal",
				gap,
				_pier_gate if island else _signal,
				Vector3.ZERO
			)
	if room_idx == 0:
		var bounds := AABB()
		for section: MansionLayout.RoomDef in layout.rooms:
			var center: Vector3 = section.center - room.center
			bounds = bounds.merge(AABB(center - section.size * 0.5, section.size))
		_sunlight(parent, island)
		if island:
			_bay(parent, bounds)
		else:
			_skyline(parent, bounds)


## title と width が同じメッシュを 1 回だけ shape で作り、parent の position に置く
static func _place(
	parent: Node3D,
	title: String,
	width: float,
	shape: Callable,
	position: Vector3,
	turn: float = 0.0
) -> MeshInstance3D:
	var key: String = "%s/%.3f" % [title, width]
	if not _meshes.has(key):
		var builder: ModelBuilder = ModelBuilder.new()
		shape.call(builder, width)
		var model: MeshInstance3D = builder.build(title)
		_meshes[key] = model.mesh
		model.free()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = _meshes[key]
	instance.name = title
	instance.position = position
	instance.rotation.y = turn
	parent.add_child(instance, true)
	return instance


## 板の色と継ぎ目をずらした桟橋の床。板の上の面を毛の面の高さ (0) にそろえる
static func _deck(builder: ModelBuilder, span: float) -> void:
	builder.box(
		BuildingMotifs.paint(&"walnut"),
		Vector3(0, -0.06, 0),
		Vector3(span, 0.08, span),
		0.001,
		Basis.IDENTITY,
		1
	)
	var rows: int = roundi(span / 0.25)
	for row: int in range(rows):
		var joint: float = span * (0.3 + 0.13 * (row * 2 % 4))
		var z: float = span * ((row + 0.5) / rows - 0.5)
		for part: int in range(2):
			var length: float = joint if part == 0 else span - joint
			var x: float = (length - span) * 0.5 if part == 0 else (span - length) * 0.5
			builder.box(
				ModelMaterials.wood(&"honey_wood"),
				Vector3(x, -0.03, z),
				Vector3(length - 0.008, 0.06, span / rows - 0.008),
				0.012,
				Basis.IDENTITY,
				1
			)


## 丸い角の石畳と、横断歩道の縞。縞は毛の面から 2 mm だけ出す
static func _road(builder: ModelBuilder, span: float) -> void:
	builder.box(
		BuildingMotifs.paint(&"navy"),
		Vector3(0, -0.06, 0),
		Vector3(span, 0.08, span),
		0.001,
		Basis.IDENTITY,
		1
	)
	var rows: int = roundi(span)
	var tile: float = span / rows
	for i: int in range(rows * rows):
		builder.box(
			BuildingMotifs.paint(&"slate"),
			Vector3(
				(i % rows + 0.5) * tile - span * 0.5, -0.03, (i / rows + 0.5) * tile - span * 0.5
			),
			Vector3(tile - 0.012, 0.06, tile - 0.012),
			0.014,
			Basis.IDENTITY,
			1
		)
	for i: int in range(5):
		for side: int in [-1, 1]:
			builder.box(
				BuildingMotifs.paint(&"cream"),
				Vector3((i - 2) * 0.32, -0.004, side * span * 0.36),
				Vector3(0.18, 0.012, 0.9),
				0.005,
				Basis.IDENTITY,
				1
			)


## 桟橋の柵。丸い杭の間に 2 枚の板とたるんだロープを渡す。
## middle (-1 か 1) は辺の中央の側の端。gate の時は端の杭が門の柱と同じ位置に立つため、板の端も杭の頭も
## 門の柱 (PIER_POST_RADIUS_M) の中に収める。gate でない時は、突き合わせるもう片方の柵まで板を伸ばす
static func _fence(builder: ModelBuilder, width: float, middle: int, gate: bool) -> void:
	var wood: Material = ModelMaterials.wood(&"honey_wood")
	var length: float = width - GATE_POST_INSET_M * 2.0
	var joint: float = 0.0 if gate else GATE_POST_INSET_M
	for i: int in range(2):
		builder.box(
			wood,
			Vector3(middle * joint * 0.5, 0.15 + i * 0.25, 0),
			Vector3(length + joint, 0.2, 0.07),
			0.03
		)
	var bays: int = maxi(1, roundi(width / 1.3))
	for i: int in range(bays + 1):
		var x: float = (float(i) / bays - 0.5) * length
		builder.tube(
			ModelMaterials.wood(&"walnut", true), [Vector3(x, 0, 0), Vector3(x, 0.88, 0)], 0.064
		)
		builder.ball(
			BuildingMotifs.paint(&"cream"), Vector3(x, 0.92, 0), Vector3(0.066, 0.05, 0.066)
		)
		if i == bays:
			continue
		var rope: Array[Vector3] = []
		for step: int in range(7):
			var along: float = step / 6.0
			rope.append(
				Vector3(x + along * length / bays, 0.76 - 0.13 * sin(PI * along), 0)
			)
		builder.tube(BuildingMotifs.paint(&"cream", 0.95), rope, 0.024)


## 通りの花壇。クリーム色の縁の上に、丸い植え込みと花を並べる。
## middle (-1 か 1) は辺の中央の側の端。gate の時は、その端の植え込みを信号の柱の手前で止める。
## gate でない時は両端まで植え、突き合わせるもう片方の花壇まで縁を伸ばす
static func _planter(builder: ModelBuilder, width: float, middle: int, gate: bool) -> void:
	# 緑の帯を縁より四方に 4 mm ずつ出し、角の丸みの中心をそろえて、角でも帯の幅を変えない
	var lip: float = 0.004
	var joint: float = 0.0 if gate else lip
	builder.box(
		BuildingMotifs.paint(&"cream"),
		Vector3(middle * joint * 0.5, 0.21, 0),
		Vector3(width - lip * 2.0 + joint, 0.42, 0.13),
		0.04
	)
	builder.box(
		BuildingMotifs.paint(&"teal"),
		Vector3(0, 0.07, 0),
		Vector3(width, 0.12, 0.13 + lip * 2.0),
		0.04 + lip
	)
	var bush_radius: float = 0.125
	# 植え込みの両端の球の中心
	var ends: Array[float] = [-width * 0.5 + 0.15, width * 0.5 - 0.15]
	if gate:
		var post_side: float = width * 0.5 - GATE_POST_INSET_M - SIGNAL_POST_RADIUS_M
		ends[maxi(middle, 0)] = middle * (post_side - bush_radius - 0.005)
	var steps: int = maxi(1, roundi((ends[1] - ends[0]) / 0.2))
	for i: int in range(steps + 1):
		var x: float = lerpf(ends[0], ends[1], float(i) / steps)
		builder.ball(
			BuildingMotifs.paint(&"leaf"),
			Vector3(x, 0.46, 0),
			Vector3(bush_radius, 0.12 + 0.03 * (i % 3), 0.068)
		)
		if i % 3 == 1:
			builder.ball(
				BuildingMotifs.paint([&"rose", &"mustard", &"cream"][i / 3 % 3]),
				Vector3(x, 0.6, 0.02),
				Vector3(0.045, 0.035, 0.045)
			)


## 海側の柵に立てる 2 本の灯りの柱と、間に渡した旗
static func _bunting(builder: ModelBuilder, span: float) -> void:
	for side: int in [-1, 1]:
		_lantern(builder, Vector3(side * span * 0.42, 0, 0), ModelMaterials.wood(&"walnut", true))
	_string_of(
		builder,
		span * 0.42,
		2.2,
		func(at: Vector3, index: int) -> void:
			builder.box(
				BuildingMotifs.paint([&"coral", &"cream", &"teal", &"mustard"][index % 4]),
				at + Vector3.DOWN * 0.13,
				Vector3(0.22, 0.24, 0.02),
				0.009,
				Basis.IDENTITY,
				2,
				func(point: Vector3) -> Vector3:
					return Vector3(point.x * (0.55 + point.y / 0.24 * 0.9), point.y, point.z)
			)
	)


## 通りの端の 2 本の街灯と、間に渡した電球
static func _street_lamps(builder: ModelBuilder, span: float) -> void:
	for side: int in [-1, 1]:
		_lantern(builder, Vector3(side * span * 0.42, 0, 0), BuildingMotifs.paint(&"navy"))
	_string_of(
		builder,
		span * 0.42,
		2.2,
		func(at: Vector3, _index: int) -> void:
			builder.ball(_lit(1.6), at + Vector3.DOWN * 0.06, Vector3(0.042, 0.055, 0.042))
	)


## 猫の耳の付いた笠の灯りを載せた柱
static func _lantern(builder: ModelBuilder, foot: Vector3, post: Material) -> void:
	builder.tube(post, [foot, foot + Vector3.UP * 2.3], 0.05)
	builder.ball(_lit(1.2), foot + Vector3.UP * 2.46, Vector3(0.14, 0.16, 0.14))
	builder.lathe(
		post,
		foot + Vector3.UP * 2.56,
		[Vector2(0, 0.17), Vector2(0.03, 0.17), Vector2(0.1, 0.1), Vector2(0.12, 0.03)]
	)
	BuildingMotifs.ears(builder, post, foot + Vector3.UP * 2.6, 0.18, Vector3(0.12, 0.15, 0.07))


## 左右の reach の間に高さ height のたるんだ紐を渡し、35 cm おきの位置と番号で hang を呼ぶ
static func _string_of(builder: ModelBuilder, reach: float, height: float, hang: Callable) -> void:
	var count: int = maxi(3, roundi(reach * 2.0 / 0.35))
	var points: Array[Vector3] = []
	for i: int in range(count + 1):
		var along: float = float(i) / count
		points.append(Vector3((along * 2.0 - 1.0) * reach, height - 0.35 * sin(PI * along), 0))
		if i > 0 and i < count:
			hang.call(points[-1], i)
	builder.tube(BuildingMotifs.paint(&"ink"), points, 0.012)


## 桟橋の通り道に架ける木の門。魚の看板を両側から読める
static func _pier_gate(builder: ModelBuilder, gap: float) -> void:
	var wood: Material = ModelMaterials.wood(&"walnut", true)
	for side: int in [-1, 1]:
		var x: float = side * (gap * 0.5 + GATE_POST_INSET_M)
		builder.tube(
			wood, [Vector3(x, 0, 0), Vector3(x, GATE_HEIGHT_M + 0.1, 0)], PIER_POST_RADIUS_M
		)
		builder.ball(
			BuildingMotifs.paint(&"cream"),
			Vector3(x, GATE_HEIGHT_M + 0.16, 0),
			Vector3(0.09, 0.07, 0.09)
		)
	builder.box(
		ModelMaterials.wood(&"honey_wood"),
		Vector3(0, GATE_HEIGHT_M, 0),
		Vector3(gap + 0.5, 0.16, 0.12),
		0.05
	)
	BuildingMotifs.fish(
		builder,
		BuildingMotifs.paint(&"coral"),
		Transform3D(Basis.IDENTITY, Vector3(0, GATE_HEIGHT_M + 0.32, 0)),
		0.9,
		0.16
	)


## 街の通り道に架ける信号。猫の耳の付いた箱に、赤・黄・青の灯りを両側へ向ける
static func _signal(builder: ModelBuilder, gap: float) -> void:
	var navy: Material = BuildingMotifs.paint(&"navy")
	for side: int in [-1, 1]:
		var x: float = side * (gap * 0.5 + GATE_POST_INSET_M)
		builder.tube(navy, [Vector3(x, 0, 0), Vector3(x, GATE_HEIGHT_M, 0)], SIGNAL_POST_RADIUS_M)
	builder.box(navy, Vector3(0, GATE_HEIGHT_M, 0), Vector3(gap + 0.3, 0.1, 0.1), 0.045)
	builder.box(
		BuildingMotifs.paint(&"mustard"),
		Vector3(0, GATE_HEIGHT_M + 0.04, 0),
		Vector3(0.86, 0.34, 0.2),
		0.09
	)
	BuildingMotifs.ears(
		builder,
		BuildingMotifs.paint(&"mustard"),
		Vector3(0, GATE_HEIGHT_M + 0.18, 0),
		0.56,
		Vector3(0.24, 0.24, 0.13)
	)
	for i: int in range(3):
		var color: Color = ModelMaterials.PALETTE[[&"coral", &"mustard", &"shallows"][i]]
		builder.ball(
			ModelMaterials.glow(color, 0.9 if i == 2 else 0.25),
			Vector3((i - 1) * 0.25, GATE_HEIGHT_M + 0.04, 0),
			Vector3(0.09, 0.09, 0.125)
		)


## 建物の外から差す太陽の光
static func _sunlight(parent: Node3D, island: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -32, 0) if island else Vector3(-28, -32, 0)
	sun.light_color = Color("ffebce") if island else Color("ffbd8e")
	sun.shadow_enabled = true
	parent.add_child(sun)


## 桟橋を囲む湾。猫の耳の灯台・猫の頭の形の島・ヨット・浮き・雲を、遊べる範囲 bounds の外に置く
static func _bay(parent: Node3D, bounds: AABB) -> void:
	var middle: Vector3 = bounds.get_center() * Vector3(1, 0, 1)
	var half: Vector3 = bounds.size * 0.5
	_place(parent, "Sea", 460.0, _sea, middle + Vector3.DOWN * 0.6)
	_place(parent, "Waves", 120.0, _waves, middle + Vector3.DOWN * 0.55)
	# 通常の構図を保ち、広い桟橋では灯台の土台を北端より沖に置く
	_place(
		parent,
		"FarLighthouse",
		4.6,
		_lighthouse,
		Vector3(-8, -0.6, minf(-26, bounds.position.z - 6.5))
	)
	for spot: Array in [
		[0.55, 62.0, 13.0], [-0.75, 80.0, 17.0], [2.2, 70.0, 12.0], [-2.3, 66.0, 14.0]
	]:
		_place(
			parent,
			"FarIsland",
			spot[2],
			_cat_isle,
			(
				middle
				+ Vector3(
					sin(spot[0]) * (half.x + spot[1]), -0.6, -cos(spot[0]) * (half.z + spot[1])
				)
			)
		)
	for spot: Array in [[0.32, 17.0], [-1.25, 13.0], [1.5, 15.0], [2.7, 18.0], [-2.4, 16.0]]:
		_place(
			parent,
			"FarYacht",
			3.2,
			_yacht,
			(
				middle
				+ Vector3(
					sin(spot[0]) * (half.x * 1.5 + spot[1]),
					-0.6,
					-cos(spot[0]) * (half.z * 1.5 + spot[1])
				)
			),
			spot[0] * 2.0
		)
	for i: int in range(10):
		var angle: float = TAU * (i + 0.35) / 10.0
		_place(
			parent,
			"FarBuoy",
			0.34,
			_buoy,
			(
				middle
				+ Vector3(
					sin(angle) * (half.x * 1.5 + 5.0), -0.6, cos(angle) * (half.z * 1.5 + 5.0)
				)
			)
		)
	_clouds(parent, middle, half.length(), &"white_fur")


static func _sea(builder: ModelBuilder, size: float) -> void:
	builder.box(
		BuildingMotifs.paint(&"sea", 0.3),
		Vector3.ZERO,
		Vector3(size, 0.1, size),
		0.04,
		Basis.IDENTITY,
		1
	)


## 海の上の、丸い波がしら
static func _waves(builder: ModelBuilder, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i: int in range(150):
		var at: Vector3 = Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)) * size
		builder.ball(
			BuildingMotifs.paint(&"cream" if i % 3 == 0 else &"shallows"),
			at,
			Vector3(rng.randf_range(0.4, 1.6), 0.04, rng.randf_range(0.08, 0.16))
		)


## 岩の上の赤白の灯台。頂の灯りの部屋に猫の耳を付け、正面に肉球の印を付ける
static func _lighthouse(builder: ModelBuilder, base: float) -> void:
	var slate: Material = BuildingMotifs.paint(&"slate")
	var coral: Material = BuildingMotifs.paint(&"coral")
	var cream: Material = BuildingMotifs.paint(&"cream")
	builder.ball(slate, Vector3.ZERO, Vector3(base * 0.8, 1.5, base * 0.8))
	for i: int in range(9):
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 9.0)
		builder.ball(slate, out * base * 0.72, Vector3(1.2, 0.7 + 0.25 * (i % 3), 1.1))
	for i: int in range(6):
		var low: float = 1.95 - i * 0.13
		(
			builder
			. lathe(
				coral if i % 2 else cream,
				Vector3.UP * (1.2 + i * 1.25),
				[
					Vector2(0, low - 0.05),
					Vector2(0.05, low),
					Vector2(1.2, low - 0.13),
					Vector2(1.25, low - 0.18),
				]
			)
		)
	builder.lathe(
		BuildingMotifs.paint(&"navy"),
		Vector3.UP * 8.7,
		[Vector2(0, 1.4), Vector2(0.08, 1.6), Vector2(0.24, 1.6), Vector2(0.3, 1.5)]
	)
	builder.lathe(_lit(1.4), Vector3.UP * 9.0, [Vector2(0, 0.85), Vector2(1.2, 0.85)])
	for i: int in range(8):
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
		builder.tube(cream, [out * 0.88 + Vector3.UP * 9.0, out * 0.88 + Vector3.UP * 10.2], 0.05)
		builder.tube(cream, [out * 1.45 + Vector3.UP * 9.0, out * 1.45 + Vector3.UP * 9.55], 0.05)
	BuildingMotifs.ring(builder, cream, Vector3.UP * 9.55, 1.45, 0.06)
	builder.lathe(
		coral,
		Vector3.UP * 10.2,
		[
			Vector2(0, 1.15),
			Vector2(0.12, 1.2),
			Vector2(0.55, 0.85),
			Vector2(0.85, 0.4),
			Vector2(0.95, 0.1)
		]
	)
	BuildingMotifs.ears(builder, coral, Vector3(0, 10.4, 0), 1.35, Vector3(0.85, 1.15, 0.5))
	BuildingMotifs.paw(
		builder,
		BuildingMotifs.paint(&"navy"),
		Vector3(0, 5.35, 1.38),
		0.42,
		0.14,
		BuildingMotifs.FRONT
	)
	builder.box(
		ModelMaterials.wood(&"walnut", true), Vector3(0, 2.0, 1.86), Vector3(0.9, 1.6, 0.3), 0.14
	)


## 砂浜の上に、猫の耳の形の 2 つの峰がある緑の島
static func _cat_isle(builder: ModelBuilder, radius: float) -> void:
	builder.ball(
		BuildingMotifs.paint(&"honey_wall"), Vector3.ZERO, Vector3(radius, 1.1, radius * 0.6)
	)
	builder.ball(
		BuildingMotifs.paint(&"leaf"),
		Vector3.ZERO,
		Vector3(radius * 0.76, radius * 0.4, radius * 0.4)
	)
	BuildingMotifs.ears(
		builder,
		BuildingMotifs.paint(&"leaf"),
		Vector3.UP * radius * 0.22,
		radius * 0.86,
		Vector3(radius * 0.46, radius * 0.46, radius * 0.4)
	)
	for i: int in range(3):
		var foot: Vector3 = Vector3((i - 1) * radius * 0.3, 0.9, radius * 0.46)
		builder.box(
			BuildingMotifs.paint(&"cream"), foot + Vector3.UP * 0.6, Vector3(1.7, 1.5, 1.4), 0.2
		)
		builder.box(
			BuildingMotifs.paint(&"coral"), foot + Vector3.UP * 1.6, Vector3(2.1, 0.8, 1.8), 0.35
		)


## 縞の帆のヨット
static func _yacht(builder: ModelBuilder, length: float) -> void:
	builder.box(
		BuildingMotifs.paint(&"coral"),
		Vector3(0, 0.22, 0),
		Vector3(length, 0.7, 1.1),
		0.2,
		Basis.IDENTITY,
		ModelBuilder.CORNER_STEPS,
		func(point: Vector3) -> Vector3:
			var narrow: float = 1.0 - 0.75 * pow(absf(point.x) / length * 2.0, 3.0)
			return Vector3(point.x * (0.9 + point.y * 0.3), point.y, point.z * narrow)
	)
	builder.box(
		BuildingMotifs.paint(&"cream"), Vector3(0, 0.56, 0), Vector3(length * 0.62, 0.12, 0.7), 0.05
	)
	builder.tube(
		ModelMaterials.wood(&"honey_wood", true), [Vector3(0.2, 0.5, 0), Vector3(0.2, 4.2, 0)], 0.05
	)
	for side: int in [-1, 1]:
		var width: float = 1.5 if side < 0 else 0.95
		builder.box(
			BuildingMotifs.paint(&"cream" if side < 0 else &"mustard"),
			Vector3(0.2 + side * 0.08, 2.35, 0),
			Vector3(width * 2.0, 3.0, 0.08),
			0.035,
			Basis.IDENTITY,
			ModelBuilder.CORNER_STEPS,
			func(point: Vector3) -> Vector3:
				var along: float = (point.x / width + 1.0) * 0.5
				return Vector3(side * along * width * (0.53 - point.y / 3.2), point.y, point.z)
		)


static func _buoy(builder: ModelBuilder, radius: float) -> void:
	builder.ball(BuildingMotifs.paint(&"coral"), Vector3.UP * 0.1, Vector3.ONE * radius)
	BuildingMotifs.ring(builder, BuildingMotifs.paint(&"cream"), Vector3.UP * 0.14, radius, 0.06)
	BuildingMotifs.ears(
		builder,
		BuildingMotifs.paint(&"coral"),
		Vector3.UP * (radius + 0.02),
		radius,
		Vector3(0.24, 0.24, 0.14)
	)


## 丸い雲を、遊べる範囲の中央 middle のまわりの空に浮かべる
static func _clouds(parent: Node3D, middle: Vector3, reach: float, color: StringName) -> void:
	for i: int in range(9):
		var angle: float = TAU * i / 9.0 + 0.3 * (i % 2)
		var cloud: MeshInstance3D = _place(
			parent,
			"FarCloud_%s" % color,
			9.0,
			_cloud.bind(color),
			(
				middle
				+ Vector3(
					sin(angle) * (reach + 90.0), 30.0 + 9.0 * (i % 3), -cos(angle) * (reach + 90.0)
				)
			),
			-angle
		)
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _cloud(builder: ModelBuilder, radius: float, color: StringName) -> void:
	var white: Material = ModelMaterials.glow(ModelMaterials.PALETTE[color], 0.35)
	for lobe: Array in [[-1.0, 0.0, 0.5], [-0.4, 0.25, 0.7], [0.3, 0.35, 0.8], [1.0, 0.0, 0.55]]:
		builder.ball(
			white, Vector3(lobe[0], lobe[1], 0) * radius, Vector3(1.0, 0.62, 0.6) * radius * lobe[2]
		)


## 夕焼けの街並み。手前に日よけの付いた店と街路樹、奥に窓の灯るビルを、遊べる範囲 bounds を囲んで並べる
static func _skyline(parent: Node3D, bounds: AABB) -> void:
	var middle: Vector3 = bounds.get_center() * Vector3(1, 0, 1)
	var reach: float = Vector2(bounds.size.x, bounds.size.z).length() * 0.5
	_place(parent, "Pavement", (reach + 90.0) * 2.0, _pavement, middle + Vector3.DOWN * 0.15)
	var near: float = reach + 9.0
	var shops: int = roundi(TAU * near / 6.6)
	for i: int in range(shops):
		var angle: float = TAU * (i + 0.5) / shops
		_place(
			parent,
			"FarShop%d" % (i % SHOPS.size()),
			5.0,
			_shop.bind(i % SHOPS.size()),
			middle + Vector3(sin(angle), 0, -cos(angle)) * near,
			-angle
		)
		var between: float = TAU * i / shops
		_place(
			parent,
			"FarTree",
			0.9,
			_tree,
			middle + Vector3(sin(between), 0, -cos(between)) * (near - 2.0)
		)
	# 街の外接円からビルの角と窓まで余裕があるように離す
	var far: float = maxf(44.0, reach + 26.0)
	var towers: int = roundi(TAU * far / 11.0)
	for i: int in range(towers):
		var kind: int = 0 if i == 0 else 1 + (i * 5) % (TOWERS.size() - 1)
		var angle: float = TAU * i / towers
		_place(
			parent,
			"FarTower%d" % kind,
			9.4,
			_tower.bind(kind),
			middle + Vector3(sin(angle), 0, -cos(angle)) * far,
			-angle
		)
	_clouds(parent, middle, reach, &"rose")


static func _pavement(builder: ModelBuilder, size: float) -> void:
	builder.box(
		BuildingMotifs.paint(&"slate"),
		Vector3.ZERO,
		Vector3(size, 0.1, size),
		0.04,
		Basis.IDENTITY,
		1
	)


## 日よけと灯る窓のある 2 階建ての店。正面は +Z
static func _shop(builder: ModelBuilder, width: float, kind: int) -> void:
	var wall: Material = BuildingMotifs.paint(SHOPS[kind][0])
	var accent: StringName = SHOPS[kind][1]
	builder.box(wall, Vector3(0, 2.4, 0), Vector3(width, 4.9, 3.6), 0.3)
	builder.box(
		BuildingMotifs.paint(accent), Vector3(0, 4.85, 0), Vector3(width + 0.3, 0.4, 3.9), 0.18
	)
	for i: int in range(7):
		builder.box(
			BuildingMotifs.paint(&"cream" if i % 2 else accent),
			Vector3((i - 3) * width * 0.135, 2.5, 2.1),
			Vector3(width * 0.135, 0.14, 1.0),
			0.06,
			Basis(Vector3.RIGHT, 0.4),
			2
		)
	builder.box(_lit(0.7), Vector3(-0.75, 1.15, 1.78), Vector3(2.5, 1.4, 0.14), 0.06)
	builder.box(
		ModelMaterials.wood(&"walnut", true),
		Vector3(1.4, 0.95, 1.78),
		Vector3(1.0, 1.9, 0.14),
		0.06
	)
	for side: int in [-1, 1]:
		builder.box(
			BuildingMotifs.paint(&"cream"),
			Vector3(side * 1.2, 3.65, 1.78),
			Vector3(1.25, 1.2, 0.12),
			0.05
		)
		builder.box(_lit(0.7), Vector3(side * 1.2, 3.65, 1.84), Vector3(1.0, 0.95, 0.1), 0.04)
	if kind % 2 == 0:
		BuildingMotifs.ears(
			builder,
			BuildingMotifs.paint(accent),
			Vector3(0, 4.95, 0),
			width * 0.62,
			Vector3(1.3, 1.3, 0.9)
		)
	else:
		BuildingMotifs.disc(
			builder,
			BuildingMotifs.paint(&"cream"),
			Vector3(0, 5.6, 1.4),
			0.8,
			0.2,
			BuildingMotifs.FRONT
		)
		BuildingMotifs.paw(
			builder,
			BuildingMotifs.paint(accent),
			Vector3(0, 5.45, 1.58),
			0.27,
			0.1,
			BuildingMotifs.FRONT
		)


## 丸い葉の街路樹
static func _tree(builder: ModelBuilder, radius: float) -> void:
	builder.tube(ModelMaterials.wood(&"walnut", true), [Vector3.DOWN * 0.1, Vector3.UP * 1.8], 0.1)
	for lobe: Vector3 in [Vector3(-0.4, 2.1, 0), Vector3(0.4, 2.2, 0.1), Vector3(0, 2.8, 0)]:
		builder.ball(BuildingMotifs.paint(&"leaf"), lobe, Vector3.ONE * radius * 0.8)


## 角の丸いビル。正面 (+Z) に灯る窓と消えた窓を並べ、屋上に猫の耳か水槽を載せる
static func _tower(builder: ModelBuilder, width: float, kind: int) -> void:
	var wall: Material = BuildingMotifs.paint(TOWERS[kind][0])
	var levels: int = TOWERS[kind][1]
	var top: float = levels * 2.8 + 1.0
	builder.box(wall, Vector3(0, top * 0.5, 0), Vector3(width, top, 7.0), 0.7)
	builder.box(
		BuildingMotifs.paint(&"cream"),
		Vector3(0, top - 0.1, 0),
		Vector3(width + 0.4, 0.5, 7.4),
		0.24
	)
	for level: int in range(levels):
		for column: int in range(4):
			var on: bool = (level * 7 + column * 5 + kind * 3) % 5 < 3
			builder.box(
				_lit(0.75) if on else BuildingMotifs.paint(&"navy", 0.4),
				Vector3((column - 1.5) * width * 0.225, 1.9 + level * 2.8, 3.5),
				Vector3(width * 0.16, 1.7, 0.24),
				0.11,
				Basis.IDENTITY,
				2
			)
	if kind % 2 == 0:
		BuildingMotifs.ears(builder, wall, Vector3(0, top, 0), width * 0.66, Vector3(2.9, 3.2, 2.0))
	else:
		builder.lathe(
			ModelMaterials.wood(&"honey_wood", true),
			Vector3(1.6, top + 0.1, 0),
			[Vector2(0, 1.2), Vector2(2.0, 1.2), Vector2(2.1, 1.35), Vector2(3.0, 0.1)]
		)
	if kind == 0:
		var sign_center: Vector3 = Vector3(0, top - 5.6, 3.6)
		BuildingMotifs.disc(
			builder, BuildingMotifs.paint(&"navy"), sign_center, 3.6, 0.5, BuildingMotifs.FRONT
		)
		BuildingMotifs.paw(
			builder,
			ModelMaterials.glow(ModelMaterials.PALETTE[&"rose"], 0.9),
			sign_center + Vector3(0, -0.7, 0.45),
			1.3,
			0.3,
			BuildingMotifs.FRONT
		)


## 灯りの色で光る材質
static func _lit(energy: float) -> Material:
	return ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], energy)


## 客室の扉の上に、猫の耳の付いた札と部屋番号を付ける。扉の無い壁には窓か飾りがあるため付けない
static func hotel(room_node: Node3D, room: MansionLayout.RoomDef, number: int) -> void:
	var wall_name: String = ""
	for entry: Array in [
		["North", room.open_north],
		["West", room.open_west],
		["South", room.open_south],
		["East", room.open_east]
	]:
		if entry[1]:
			wall_name = entry[0]
			break
	if wall_name.is_empty():
		return
	var plate: MeshInstance3D = _place(
		room_node.get_node("Wall" + wall_name), "RoomPlate", 0.62, _room_plate, Vector3.ZERO
	)
	# 南と東の壁は、壁の座標の -Z が部屋の内側になる
	var inside: float = -1.0 if wall_name in ["South", "East"] else 1.0
	plate.position = Vector3(0, 2.48, inside * MansionWorld.WALL_THICKNESS_M * 0.5)
	plate.rotation.y = 0.0 if inside > 0.0 else PI
	var label := Label3D.new()
	label.text = "%d" % number
	label.font_size = 52
	label.modulate = ModelMaterials.PALETTE[&"cream"]
	label.outline_modulate = ModelMaterials.PALETTE[&"ink"]
	label.position.z = 0.07
	plate.add_child(label)


static func _room_plate(builder: ModelBuilder, width: float) -> void:
	BuildingMotifs.ears(
		builder,
		ModelMaterials.brass(),
		Vector3(0, 0.1, 0.02),
		width * 0.62,
		Vector3(0.17, 0.15, 0.05)
	)
	builder.box(ModelMaterials.brass(), Vector3(0, 0, 0.02), Vector3(width, 0.29, 0.05), 0.024)
	builder.box(
		ModelMaterials.wood(&"walnut"),
		Vector3(0, 0, 0.04),
		Vector3(width - 0.07, 0.22, 0.04),
		0.018
	)
