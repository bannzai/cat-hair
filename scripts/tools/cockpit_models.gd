extends RefCounted
## 乗り物 4 種 (業務用の吸引車・回収船・道路清掃車・ヘリで吊る巨大な粘着ローラー) の運転席の見た目を組み立てる。
## 絵柄は documents/ART_STYLE.md。実在の車や機械の意匠に似せない (DIRECTION.md「デザインの方向」)。状態は持たない。
## カメラの原点を運転席の目、-Z を前とする。寸法は、画面の中央の照準の周りと、右下の所持金・道具の名前の後ろが
## 明るい色にならないことを撮影 (tmp/screenshot-*.png) で見て決めた値で、ゲームの計算には使わない

## 運転席を持つ乗り物の識別子
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")

## 円盤と輪の厚みの向きを、運転席の目 (+Z) へ向ける向き
const FACING: Basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
## 計器盤の手前の面の奥行 (m)
const DASH_FRONT_Z: float = -0.55
## 計器盤の上面の高さ (m)
const DASH_TOP_Y: float = -0.26
## 計器盤の針の先と操作レバーの色
const ACCENT: StringName = &"coral"


## 4 種の運転席を、乗り物の識別子を名前にした子として持つノードを組み立てる。カメラの子にし、乗っている物だけを見せる
static func build_cockpits() -> Node3D:
	var cockpits: Node3D = Node3D.new()
	cockpits.name = "Cockpit"
	var builders: Dictionary = {
		ToolCatalogScript.TOOL_SUCTION_TRUCK: _build_suction_truck,
		ToolCatalogScript.TOOL_BOAT: _build_boat,
		ToolCatalogScript.TOOL_SWEEPER: _build_sweeper,
		ToolCatalogScript.TOOL_SKY_ROLLER: _build_sky_roller,
	}
	for tool_id: StringName in builders:
		var builder: ModelBuilder = ModelBuilder.new()
		(builders[tool_id] as Callable).call(builder)
		var cockpit: MeshInstance3D = builder.build(tool_id)
		# 運転席はカメラに付いて動くため、部屋の毛に影を落とさない
		cockpit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cockpits.add_child(cockpit)
	return cockpits


## 業務用の吸引車: 辛子色の丸い窓枠と、毛を吸う太いじゃばらのホース
static func _build_suction_truck(builder: ModelBuilder) -> void:
	var mustard: Material = _paint(&"mustard")
	var cream: Material = _paint(&"cream")
	_dashboard(builder, &"teal", &"mustard")
	_window_arch(builder, mustard, 0.075)
	_steering_wheel(builder, Vector3(-0.36, -0.21, -0.68), _paint(&"rubber"), cream)
	_gauges(builder, Vector3(0.24, -0.185, -0.72), [0.8, -0.5], _paint(&"mustard"))
	# 丸い鼻先
	builder.box(mustard, Vector3(0.0, -0.56, -1.45), Vector3(1.7, 0.36, 1.0), 0.16)
	builder.box(
		cream, Vector3(0.0, -0.39, -1.45), Vector3(0.22, 0.05, 0.9), 0.025, Basis.IDENTITY, 2
	)
	# ホースは右の足元から鼻先の右を通り、前の床の吸い口へ下りる
	var path: Array[Vector3] = [
		Vector3(1.02, -0.62, -0.8),
		Vector3(0.99, -0.36, -1.0),
		Vector3(0.98, -0.24, -1.25),
		Vector3(0.98, -0.28, -1.55),
		Vector3(0.96, -0.48, -1.85),
		Vector3(0.94, -0.72, -2.0),
	]
	builder.tube(_paint(&"rubber"), path, 0.095)
	for index: int in range(path.size() - 1):
		for step: int in range(3):
			var at: Vector3 = path[index].lerp(path[index + 1], float(step) / 3.0)
			var along: Vector3 = (path[index + 1] - path[index]).normalized()
			builder.disc(_paint(&"coral"), at, 0.12, 0.045, 0.02, _y_along(along))
	builder.box(cream, Vector3(0.94, -0.84, -2.05), Vector3(0.62, 0.2, 0.3), 0.08)
	_cat_ornament(builder, Vector3(-0.72, DASH_TOP_Y, -0.8))


## 回収船: 木の舵輪と羅針盤、日よけの縞の布、毛をすくう網、先のとがった船首
static func _build_boat(builder: ModelBuilder) -> void:
	var honey: Material = ModelMaterials.wood(&"honey_wood")
	var walnut: Material = ModelMaterials.wood(&"walnut")
	var cream: Material = _paint(&"cream")
	var coral: Material = _paint(&"coral")
	_dashboard(builder, &"walnut", &"honey_wood", true)
	# 舵輪: 輪の外へ握りが 8 本張り出す
	var hub: Vector3 = Vector3(-0.38, -0.2, -0.72)
	var tilt: Basis = Basis(Vector3.RIGHT, -0.3)
	builder.ring(honey, hub, 0.17, 0.02, tilt * FACING)
	for index: int in range(8):
		var out: Vector3 = tilt * Vector3.UP.rotated(Vector3.BACK, TAU * float(index) / 8.0)
		builder.tube(walnut, [hub, hub + out * 0.2] as Array[Vector3], 0.011)
		builder.ball(honey, hub + out * 0.235, Vector3.ONE * 0.022)
	builder.disc(
		ModelMaterials.brass(),
		hub + tilt * Vector3(0.0, 0.0, 0.01),
		0.045,
		0.05,
		0.015,
		tilt * FACING
	)
	# 羅針盤
	var compass: Vector3 = Vector3(0.24, DASH_TOP_Y, -0.76)
	builder.lathe(
		ModelMaterials.brass(),
		compass,
		[Vector2(-0.01, 0.10), Vector2(0.015, 0.10), Vector2(0.03, 0.06), Vector2(0.05, 0.06)]
	)
	_dial(
		builder,
		Transform3D(Basis(Vector3.RIGHT, -0.7), compass + Vector3(0.0, 0.085, 0.0)),
		0.1,
		0.5,
		ModelMaterials.brass()
	)
	# 速さのレバー
	builder.tube(
		ModelMaterials.brass(),
		(
			[Vector3(0.54, DASH_TOP_Y, -0.76), Vector3(0.55, DASH_TOP_Y + 0.14, -0.82)]
			as Array[Vector3]
		),
		0.014
	)
	builder.ball(coral, Vector3(0.55, DASH_TOP_Y + 0.16, -0.83), Vector3.ONE * 0.032)
	# 日よけ: 2 本の柱と、縁の丸い縞の布
	for side: float in [-1.0, 1.0]:
		builder.tube(
			honey,
			(
				[Vector3(1.08 * side, -0.5, -0.95), Vector3(1.06 * side, 0.75, -0.95)]
				as Array[Vector3]
			),
			0.04
		)
	for index: int in range(11):
		var cloth: Material = ModelMaterials.fabric(
			&"coral" if index % 2 == 0 else &"cream", ModelMaterials.WEAVE_CARPET
		)
		builder.box(
			cloth,
			Vector3(-1.2 + 0.24 * float(index), 0.67, -0.92),
			Vector3(0.235, 0.17, 0.12),
			0.055,
			Basis.IDENTITY,
			2
		)
	# 船首: 左右の縁が前で合わさり、間に甲板を張る
	for side: float in [-1.0, 1.0]:
		var rail: Array[Vector3] = [
			Vector3(1.0 * side, -0.62, -1.0),
			Vector3(0.86 * side, -0.56, -1.6),
			Vector3(0.52 * side, -0.5, -2.2),
			Vector3(0.0, -0.44, -2.6),
		]
		builder.tube(cream, rail, 0.075)
		var stripe: Array[Vector3] = []
		for point: Vector3 in rail:
			stripe.append(point + Vector3(0.0, 0.07, 0.0))
		builder.tube(coral, stripe, 0.028)
	builder.box(
		honey,
		Vector3(0.0, -0.68, -1.75),
		Vector3(1.8, 0.06, 1.6),
		0.03,
		Basis.IDENTITY,
		4,
		func(point: Vector3) -> Vector3:
			return Vector3(point.x * clampf((point.z + 0.85) / 1.2, 0.03, 1.0), point.y, point.z)
	)
	# 浮き輪は左の柱に掛ける
	for quarter: int in range(4):
		var arc: Array[Vector3] = []
		for step: int in range(6):
			var angle: float = PI * 0.5 * (float(quarter) + float(step) / 5.0) + PI * 0.25
			arc.append(Vector3(-1.02 + cos(angle) * 0.12, -0.02 + sin(angle) * 0.12, -0.88))
		builder.tube(coral if quarter % 2 == 0 else cream, arc, 0.035)
	# 毛をすくう網は右の柱に立てかける
	builder.tube(
		walnut, [Vector3(0.98, -0.5, -0.9), Vector3(1.0, 0.16, -0.95)] as Array[Vector3], 0.017
	)
	var net_center: Vector3 = Vector3(1.0, 0.29, -0.96)
	builder.ring(ModelMaterials.brass(), net_center, 0.13, 0.012, FACING)
	for index: int in range(-2, 3):
		var offset: float = float(index) * 0.045
		var reach: float = sqrt(0.13 * 0.13 - offset * offset)
		for along: Vector3 in [Vector3.RIGHT, Vector3.UP]:
			var across: Vector3 = Vector3(along.y, along.x, 0.0) * offset
			builder.tube(
				cream,
				(
					[net_center + across - along * reach, net_center + across + along * reach]
					as Array[Vector3]
				),
				0.004
			)


## 道路清掃車: 葉の色の窓枠と、前で回る 2 つの大きな丸いブラシ、自転車のような持ち手
static func _build_sweeper(builder: ModelBuilder) -> void:
	var leaf: Material = _paint(&"leaf")
	var cream: Material = _paint(&"cream")
	var mustard: Material = _paint(&"mustard")
	_dashboard(builder, &"leaf", &"cream")
	_window_arch(builder, cream, 0.06)
	# 屋根の上の回転灯
	for side: float in [-1.0, 1.0]:
		builder.disc(_paint(&"rubber"), Vector3(0.62 * side, 0.58, -0.9), 0.075, 0.04, 0.015)
		builder.ball(
			ModelMaterials.glow(ModelMaterials.PALETTE[&"ginger_fur"], 0.7),
			Vector3(0.62 * side, 0.54, -0.9),
			Vector3(0.055, 0.07, 0.055)
		)
	# 持ち手: 真ん中の柱から左右へ曲がり、先に握りが付く
	var post: Vector3 = Vector3(-0.36, DASH_TOP_Y, -0.76)
	builder.tube(cream, [post, post + Vector3(0.0, 0.1, 0.03)] as Array[Vector3], 0.03)
	for side: float in [-1.0, 1.0]:
		var bar: Array[Vector3] = [
			post + Vector3(0.0, 0.1, 0.03),
			post + Vector3(0.12 * side, 0.12, 0.03),
			post + Vector3(0.2 * side, 0.09, 0.08),
			post + Vector3(0.23 * side, 0.06, 0.16),
		]
		builder.tube(cream, bar, 0.018)
		builder.tube(_paint(&"rubber"), [bar[2], bar[3]] as Array[Vector3], 0.03)
	builder.ball(_paint(&"coral"), post + Vector3(0.0, 0.12, 0.05), Vector3(0.04, 0.03, 0.04))
	_gauges(builder, Vector3(0.16, -0.185, -0.72), [0.2], cream)
	# 押しボタン 3 つ
	var button_colors: Array[StringName] = [&"coral", &"mustard", &"blue_wall"]
	for index: int in range(3):
		var at: Vector3 = Vector3(0.38 + 0.1 * float(index), DASH_TOP_Y + 0.01, -0.72)
		builder.disc(cream, at, 0.042, 0.03, 0.01)
		builder.ball(
			_paint(button_colors[index]), at + Vector3.UP * 0.015, Vector3(0.03, 0.025, 0.03)
		)
	# 前の丸いブラシ: 腕の先の円い台から、毛先が外へ広がる
	for side: float in [-1.0, 1.0]:
		var center: Vector3 = Vector3(0.74 * side, -0.42, -1.85)
		builder.tube(
			leaf,
			(
				[
					Vector3(0.5 * side, -0.6, -1.0),
					Vector3(0.62 * side, -0.36, -1.4),
					center + Vector3.UP * 0.12
				]
				as Array[Vector3]
			),
			0.055
		)
		builder.disc(cream, center + Vector3.UP * 0.1, 0.24, 0.09, 0.04)
		builder.ball(_paint(&"coral"), center + Vector3.UP * 0.16, Vector3(0.09, 0.05, 0.09))
		builder.lathe(
			mustard,
			center,
			[Vector2(-0.2, 0.36), Vector2(-0.16, 0.39), Vector2(0.0, 0.3), Vector2(0.07, 0.22)]
		)
		for index: int in range(18):
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(index) / 18.0)
			builder.tube(
				_paint(&"ginger_fur"),
				(
					[
						center + out * 0.24 + Vector3.UP * 0.06,
						center + out * 0.43 + Vector3.DOWN * 0.19
					]
					as Array[Vector3]
				),
				0.022
			)


## ヘリで吊る巨大な粘着ローラー: 下まで見える丸い窓の枠、操縦桿、頭の上の羽根、2 本の綱で吊ったローラー
static func _build_sky_roller(builder: ModelBuilder) -> void:
	var berry: Material = _paint(&"berry")
	var cream: Material = _paint(&"cream")
	var navy: Material = _paint(&"navy")
	var rubber: Material = _paint(&"rubber")
	# 窓の枠は、足元から頭の上の 1 点へ集まる
	for side: float in [-1.0, 1.0]:
		var strut: Array[Vector3] = []
		for step: int in range(13):
			var angle: float = PI * 0.5 * float(step) / 12.0
			strut.append(Vector3(1.24 * cos(angle) * side, -0.45 + 1.1 * sin(angle), -0.95))
		builder.tube(berry, strut, 0.045)
	builder.ball(berry, Vector3(0.0, 0.66, -0.95), Vector3(0.16, 0.07, 0.12))
	# 羽根: 窓の上を左右へ伸び、先だけ色が違う
	builder.tube(
		rubber, [Vector3(0.0, 0.68, -1.1), Vector3(0.0, 0.9, -1.25)] as Array[Vector3], 0.04
	)
	for side: float in [-1.0, 1.0]:
		var tilt: Basis = Basis(Vector3.BACK, -0.05 * side)
		builder.box(
			navy, Vector3(0.58 * side, 0.83, -1.35), Vector3(1.0, 0.035, 0.17), 0.017, tilt, 2
		)
		builder.box(
			cream, Vector3(1.22 * side, 0.80, -1.35), Vector3(0.3, 0.035, 0.17), 0.017, tilt, 2
		)
	# 真ん中だけの丸い計器台
	builder.box(navy, Vector3(0.1, -0.56, -0.8), Vector3(0.92, 0.56, 0.4), 0.14)
	builder.tube(
		berry, [Vector3(-0.28, -0.3, -0.62), Vector3(0.48, -0.3, -0.62)] as Array[Vector3], 0.018
	)
	_gauges(builder, Vector3(0.14, -0.185, -0.76), [1.0, 0.0, -0.8], berry)
	# 操縦桿
	builder.tube(
		rubber,
		(
			[Vector3(-0.44, -0.62, -0.62), Vector3(-0.46, -0.4, -0.68), Vector3(-0.44, -0.26, -0.7)]
			as Array[Vector3]
		),
		0.018
	)
	builder.box(
		_paint(ACCENT),
		Vector3(-0.435, -0.2, -0.7),
		Vector3(0.06, 0.15, 0.065),
		0.028,
		Basis(Vector3.RIGHT, 0.15)
	)
	# 吊ったローラー: 紙の筒と両端の輪、頭の上へ伸びる綱
	var along_x: Basis = _y_along(Vector3.RIGHT)
	var center: Vector3 = Vector3(0.0, -0.64, -2.2)
	builder.disc(cream, center, 0.25, 1.9, 0.04, along_x)
	for side: float in [-1.0, 1.0]:
		var end: Vector3 = center + Vector3(0.98 * side, 0.0, 0.0)
		builder.disc(berry, end, 0.29, 0.09, 0.04, along_x)
		builder.ball(
			ModelMaterials.brass(), end + Vector3(0.07 * side, 0.0, 0.0), Vector3.ONE * 0.07
		)
		builder.tube(
			rubber,
			(
				[end + Vector3(0.07 * side, 0.0, 0.0), Vector3(1.0 * side, 1.7, -2.2)]
				as Array[Vector3]
			),
			0.018
		)


## 塗装した部品の材質。0.5 は部屋の壁 (0.8) より照りがあり、塗った玩具と分かる粗さ
static func _paint(color_name: StringName) -> Material:
	return ModelMaterials.paint(ModelMaterials.PALETTE[color_name], 0.5)


## 向き along を Y 軸にした向き (円盤や輪の厚みの向きを along に合わせる)
static func _y_along(along: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, along))


## 画面の下の幅いっぱいの、手前の角に縁の付いた計器盤。wooden は塗装の代わりに木にするか
static func _dashboard(
	builder: ModelBuilder, color_name: StringName, trim_name: StringName, wooden: bool = false
) -> void:
	var body: Material = ModelMaterials.wood(color_name) if wooden else _paint(color_name)
	var trim: Material = ModelMaterials.wood(trim_name) if wooden else _paint(trim_name)
	builder.box(
		body, Vector3(0.0, DASH_TOP_Y - 0.25, DASH_FRONT_Z - 0.23), Vector3(3.0, 0.5, 0.46), 0.07
	)
	builder.tube(
		trim,
		(
			[
				Vector3(-1.4, DASH_TOP_Y - 0.015, DASH_FRONT_Z - 0.01),
				Vector3(1.4, DASH_TOP_Y - 0.015, DASH_FRONT_Z - 0.01)
			]
			as Array[Vector3]
		),
		0.017
	)


## 計器盤から立ち上がり、頭の上でつながる角の丸い窓枠
static func _window_arch(builder: ModelBuilder, material: Material, thickness: float) -> void:
	var points: Array[Vector3] = [Vector3(-1.12, -0.5, -0.9)]
	for side: float in [-1.0, 1.0]:
		for step: int in range(7):
			var angle: float = PI * 0.5 * float(step if side < 0.0 else 6 - step) / 6.0
			points.append(
				Vector3((0.82 + 0.28 * cos(angle)) * side, 0.36 + 0.28 * sin(angle), -0.9)
			)
	points.append(Vector3(1.12, -0.5, -0.9))
	builder.tube(material, points, thickness)


## 太い輪のハンドル。輪の面は運転席の目の方へ起こす
static func _steering_wheel(
	builder: ModelBuilder, center: Vector3, rim: Material, spoke: Material
) -> void:
	var tilt: Basis = Basis(Vector3.RIGHT, -0.45)
	builder.ring(rim, center, 0.17, 0.026, tilt * FACING)
	for angle: float in [PI * 0.5, -PI * 0.5, PI]:
		var out: Vector3 = tilt * Vector3.UP.rotated(Vector3.BACK, angle)
		builder.tube(spoke, [center, center + out * 0.16] as Array[Vector3], 0.017)
	builder.disc(spoke, center + tilt * Vector3(0.0, 0.0, 0.01), 0.055, 0.045, 0.02, tilt * FACING)
	builder.tube(
		spoke, [center, center + tilt * Vector3(0.0, -0.06, -0.14)] as Array[Vector3], 0.025
	)


## 針の向き needles (rad) の数だけ、丸い計器を center を真ん中に横へ並べる
static func _gauges(
	builder: ModelBuilder, center: Vector3, needles: Array[float], bezel: Material
) -> void:
	for index: int in range(needles.size()):
		var x: float = (float(index) - float(needles.size() - 1) * 0.5) * 0.2
		_dial(
			builder,
			Transform3D(Basis(Vector3.RIGHT, -0.25), center + Vector3(x, 0.0, 0.0)),
			0.085,
			needles[index],
			bezel
		)


## 厚い縁・目盛り・針のある丸い計器。frame の +Z が文字盤の向き、needle は真上から左へ傾けた針の向き (rad)
static func _dial(
	builder: ModelBuilder, frame: Transform3D, radius: float, needle: float, bezel: Material
) -> void:
	var facing: Basis = frame.basis * FACING
	builder.disc(bezel, frame * Vector3(0.0, 0.0, -0.03), radius, 0.06, 0.02, facing)
	builder.ring(bezel, frame.origin, radius * 0.92, radius * 0.13, facing)
	builder.disc(_paint(&"cream"), frame.origin, radius * 0.85, 0.008, 0.002, facing)
	for index: int in range(5):
		var turn: Basis = Basis(Vector3.BACK, (float(index) - 2.0) * PI / 5.0)
		builder.ball(
			_paint(&"rubber"),
			frame * (turn * Vector3(0.0, radius * 0.64, 0.005)),
			Vector3.ONE * radius * 0.055
		)
	var tip: Vector3 = Basis(Vector3.BACK, needle) * Vector3(0.0, radius * 0.5, 0.0)
	builder.tube(
		_paint(ACCENT),
		(
			[frame * Vector3(0.0, 0.0, 0.008), frame * (tip + Vector3(0.0, 0.0, 0.008))]
			as Array[Vector3]
		),
		radius * 0.055
	)
	builder.ball(_paint(ACCENT), frame * Vector3(0.0, 0.0, 0.008), Vector3.ONE * radius * 0.12)


## 計器盤に載せた、茶トラ猫の頭の置き物。base は首の付け根
static func _cat_ornament(builder: ModelBuilder, base: Vector3) -> void:
	var fur: Material = _paint(&"ginger_fur")
	var head: Vector3 = base + Vector3(0.0, 0.075, 0.0)
	builder.disc(_paint(&"cream"), base, 0.05, 0.03, 0.012)
	builder.ball(fur, head, Vector3(0.075, 0.062, 0.06))
	for side: float in [-1.0, 1.0]:
		builder.lathe(
			fur,
			head + Vector3(0.042 * side, 0.035, 0.0),
			[Vector2(0.0, 0.028), Vector2(0.03, 0.016), Vector2(0.045, 0.004)],
			Basis(Vector3.BACK, -0.3 * side)
		)
		builder.ball(
			_paint(&"rubber"), head + Vector3(0.027 * side, 0.008, 0.056), Vector3.ONE * 0.008
		)
	builder.ball(_paint(&"rose"), head + Vector3(0.0, -0.01, 0.06), Vector3(0.009, 0.006, 0.006))
