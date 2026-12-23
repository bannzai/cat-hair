class_name HotelDecor
extends RefCounted
## ホテルの客室だけの配色・主役の物・天井の灯り。壁の腰板・猫の額・棚・窓は屋敷と同じ MansionDecor が作る。
## 飾りはすべて壁か天井に付け、床に立てない (理由は MansionDecor の先頭)。

## 主役の物が要る壁の幅 (m)。扉の脇の壁 (6 m の部屋で 1.9 m) に収まる
const FEATURE_WIDTH_M: float = 1.8

## 客室の並び順の配色と主役の物。キーの意味は MansionDecor.THEMES と同じ。隣の客室と壁の色を変え、
## 屋敷の 4 つの部屋の壁の色は使わない
static var themes: Array[Dictionary] = [
	_theme(&"lilac_wall", &"plum_wall", &"rose", &"canopy", 4),
	_theme(&"blush_wall", &"cream", &"teal", &"mirror", 5),
	_theme(&"mint_wall", &"walnut", &"mustard", &"keys", 4),
	_theme(&"plum_wall", &"cream", &"berry", &"canopy", 5),
]


## 1 部屋分の配色。見切りはどの客室も真鍮にそろえる
static func _theme(
	wall: StringName, panel: StringName, curtain: StringName, feature: StringName, view: int
) -> Dictionary:
	return {
		"wall": wall,
		"panel": panel,
		"curtain": curtain,
		"feature": feature,
		"view": view,
		"rail": ModelMaterials.brass()
	}


## 配色 look の主役の物。奥行は壁から 24 cm まで
static func build_feature(look: Dictionary) -> Node3D:
	var builder: ModelBuilder = ModelBuilder.new()
	match look["feature"]:
		&"canopy":
			_canopy(builder, look["curtain"])
		&"mirror":
			_mirror(builder)
		&"keys":
			_keys(builder)
	return builder.build("Feature")


## 寝台の上に吊る天蓋。猫の耳の付いた冠から左右へ布を開き、間に肉球の飾りを付ける
static func _canopy(builder: ModelBuilder, cloth_name: StringName) -> void:
	var cloth: Material = ModelMaterials.fabric(cloth_name, ModelMaterials.WEAVE_WOOL)
	var brass: Material = ModelMaterials.brass()
	builder.box(cloth, Vector3(0, 2.4, 0.11), Vector3(1.3, 0.24, 0.2), 0.09)
	builder.box(brass, Vector3(0, 2.52, 0.11), Vector3(1.34, 0.06, 0.22), 0.028)
	BuildingMotifs.ears(builder, brass, Vector3(0, 2.53, 0.11), 0.7, Vector3(0.26, 0.24, 0.12))
	for scallop: int in range(7):
		builder.ball(cloth, Vector3((scallop - 3) * 0.182, 2.27, 0.12), Vector3(0.092, 0.08, 0.08))
		builder.ball(brass, Vector3((scallop - 3) * 0.182, 2.175, 0.12), Vector3.ONE * 0.022)
	for side: float in [-1.0, 1.0]:
		for fold: int in range(4):
			var points: Array[Vector3] = []
			for step: int in range(9):
				var down: float = float(step) / 8.0
				# 腰の高さで結び、裾でまた広がるひだ
				var pinch: float = 1.0 - 0.7 * exp(-pow((down - 0.68) / 0.16, 2.0))
				points.append(
					Vector3(
						side * (lerpf(0.42, 0.74, sqrt(down)) + (fold - 1.5) * 0.075 * pinch),
						lerpf(2.36, 0.8, down),
						0.07 + 0.02 * (fold % 2)
					)
				)
			builder.tube(cloth, points, 0.05)
		builder.ball(brass, Vector3(side * 0.69, 1.3, 0.1), Vector3(0.11, 0.035, 0.08))
	BuildingMotifs.paw(builder, brass, Vector3(0, 1.62, 0.0), 0.13, 0.035, BuildingMotifs.FRONT)


## 電球が囲む、猫の耳の付いた丸い鏡と化粧の棚
static func _mirror(builder: ModelBuilder) -> void:
	var brass: Material = ModelMaterials.brass()
	var center: Vector3 = Vector3(0, 1.78, 0)
	var bulb: Material = ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], 0.8)
	BuildingMotifs.ears(
		builder, brass, center + Vector3(0, 0.44, 0.05), 0.62, Vector3(0.32, 0.32, 0.09)
	)
	BuildingMotifs.disc(builder, brass, center, 0.56, 0.07, BuildingMotifs.FRONT)
	BuildingMotifs.disc(
		builder,
		BuildingMotifs.paint(&"shallows", 0.25),
		center + Vector3(0, 0, 0.066),
		0.44,
		0.012,
		BuildingMotifs.FRONT
	)
	for shine: int in range(2):
		builder.box(
			BuildingMotifs.paint(&"cream", 0.4),
			center + Vector3(-0.1 + shine * 0.14, 0.08, 0.079),
			Vector3(0.06 - shine * 0.03, 0.42, 0.006),
			0.003,
			Basis(Vector3.BACK, -0.6),
			1
		)
	for index: int in range(12):
		var angle: float = TAU * (float(index) + 0.5) / 12.0
		builder.ball(
			bulb, center + Vector3(cos(angle) * 0.5, sin(angle) * 0.5, 0.085), Vector3.ONE * 0.036
		)
	builder.box(
		ModelMaterials.wood(&"walnut"), Vector3(0, 1.05, 0.11), Vector3(1.3, 0.07, 0.22), 0.03
	)
	for index: int in range(5):
		var color: StringName = [&"rose", &"mustard", &"teal", &"cream", &"berry"][index]
		var foot: Vector3 = Vector3((index - 2) * 0.22, 1.08, 0.12)
		(
			builder
			. lathe(
				BuildingMotifs.paint(color, 0.4),
				foot,
				[
					Vector2(0, 0.045),
					Vector2(0.05, 0.06),
					Vector2(0.1, 0.045),
					Vector2(0.12, 0.02),
				]
			)
		)
		builder.ball(brass, foot + Vector3.UP * 0.145, Vector3.ONE * 0.026)


## 客室の鍵を並べた板。札は色違いで、上に猫の耳と肉球の看板を付ける
static func _keys(builder: ModelBuilder) -> void:
	var walnut: Material = ModelMaterials.wood(&"walnut")
	var brass: Material = ModelMaterials.brass()
	builder.box(walnut, Vector3(0, 1.6, 0.03), Vector3(1.6, 1.05, 0.07), 0.03)
	builder.box(
		ModelMaterials.wood(&"honey_wood"), Vector3(0, 1.6, 0.055), Vector3(1.46, 0.91, 0.03), 0.013
	)
	BuildingMotifs.ears(builder, walnut, Vector3(0, 2.3, 0.05), 0.42, Vector3(0.22, 0.2, 0.08))
	builder.box(
		BuildingMotifs.paint(&"cream"), Vector3(0, 2.2, 0.05), Vector3(0.7, 0.24, 0.08), 0.036
	)
	BuildingMotifs.paw(
		builder,
		BuildingMotifs.paint(&"coral"),
		Vector3(0, 2.17, 0.086),
		0.055,
		0.015,
		BuildingMotifs.FRONT
	)
	for row: int in range(2):
		for column: int in range(5):
			var hook: Vector3 = Vector3((column - 2) * 0.27, 1.93 - row * 0.44, 0.09)
			builder.ball(brass, hook, Vector3(0.024, 0.024, 0.036))
			BuildingMotifs.ring(
				builder, brass, hook + Vector3(0, -0.045, 0.012), 0.034, 0.009, BuildingMotifs.FRONT
			)
			builder.box(brass, hook + Vector3(0, -0.13, 0.012), Vector3(0.022, 0.11, 0.018), 0.008)
			var color: StringName = [&"coral", &"teal", &"mustard", &"berry", &"sky_blue"][
				(column + row * 2) % 5
			]
			builder.box(
				BuildingMotifs.paint(color),
				hook + Vector3(0, -0.24, 0.012),
				Vector3(0.1, 0.14, 0.03),
				0.013
			)


## 天井の丸い台座から、房の付いた布の笠を吊る。光は MansionWorld の RoomLight が出し、灯りの形は影を落とさない
static func add_ceiling_lamp(
	room: MansionLayout.RoomDef, look: Dictionary, content: Node3D
) -> void:
	var builder: ModelBuilder = ModelBuilder.new()
	var brass: Material = ModelMaterials.brass()
	(
		builder
		. lathe(
			BuildingMotifs.paint(&"cream"),
			Vector3.ZERO,
			[
				Vector2(-0.05, 0.3),
				Vector2(-0.035, 0.42),
				Vector2(-0.01, 0.5),
				Vector2(0.0, 0.5),
			]
		)
	)
	(
		builder
		. lathe(
			brass,
			Vector3.ZERO,
			[
				Vector2(-0.7, 0.03),
				Vector2(-0.66, 0.05),
				Vector2(-0.6, 0.02),
				Vector2(-0.1, 0.02),
				Vector2(-0.06, 0.12),
				Vector2(-0.04, 0.12),
			]
		)
	)
	(
		builder
		. lathe(
			ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], 0.5),
			Vector3.ZERO,
			[
				Vector2(-0.62, 0.36),
				Vector2(-0.6, 0.38),
				Vector2(-0.44, 0.34),
				Vector2(-0.34, 0.22),
				Vector2(-0.32, 0.12),
			]
		)
	)
	var trim: Material = ModelMaterials.fabric(look["curtain"], ModelMaterials.WEAVE_WOOL)
	BuildingMotifs.ring(builder, trim, Vector3.DOWN * 0.61, 0.375, 0.024)
	for index: int in range(14):
		var outward: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(index) / 14.0)
		builder.ball(trim, outward * 0.375 + Vector3.DOWN * 0.665, Vector3(0.026, 0.04, 0.026))
	var lamp: MeshInstance3D = builder.build("CeilingLamp")
	lamp.position = room.center + Vector3(0.0, room.size.y, 0.0)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	content.add_child(lamp)
