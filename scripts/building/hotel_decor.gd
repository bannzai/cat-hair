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
	var brass: Material = ModelMaterials.brass()
	builder.design(
		BuildingMotifs.DESIGN_PATH % "canopy",
		{&"cloth": ModelMaterials.fabric(cloth_name, ModelMaterials.WEAVE_WOOL), &"brass": brass}
	)
	BuildingMotifs.ears(builder, brass, Vector3(0, 2.53, 0.11), 0.9, Vector3(0.26, 0.24, 0.12))
	BuildingMotifs.paw(builder, brass, Vector3(0, 1.62, 0.0), 0.13, 0.035, BuildingMotifs.FRONT)


## 電球が囲む、猫の耳の付いた丸い鏡と化粧の棚
static func _mirror(builder: ModelBuilder) -> void:
	var brass: Material = ModelMaterials.brass()
	builder.design(
		BuildingMotifs.DESIGN_PATH % "vanity",
		{
			&"brass": brass,
			&"glass": BuildingMotifs.paint(&"shallows", 0.25),
			&"shine": BuildingMotifs.paint(&"cream", 0.4),
			&"bulb": ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], 0.8),
			&"wood": ModelMaterials.wood(&"walnut"),
		}
	)
	for index: int in range(5):
		builder.design(
			BuildingMotifs.DESIGN_PATH % "perfume",
			{
				&"glass":
				BuildingMotifs.paint([&"rose", &"mustard", &"teal", &"cream", &"berry"][index], 0.4),
				&"brass": brass,
			},
			Transform3D(Basis.IDENTITY, Vector3((index - 2) * 0.22, 1.08, 0.12))
		)


## 客室の鍵を並べた板。札は色違いで、上に猫の耳と肉球の看板を付ける
static func _keys(builder: ModelBuilder) -> void:
	builder.design(
		BuildingMotifs.DESIGN_PATH % "keyboard",
		{
			&"wood": ModelMaterials.wood(&"walnut"),
			&"panel": ModelMaterials.wood(&"honey_wood"),
			&"plate": BuildingMotifs.paint(&"cream"),
		}
	)
	BuildingMotifs.paw(
		builder,
		BuildingMotifs.paint(&"coral"),
		Vector3(0, 2.2, 0.08),
		0.055,
		0.015,
		BuildingMotifs.FRONT
	)
	for row: int in range(2):
		for column: int in range(5):
			builder.design(
				BuildingMotifs.DESIGN_PATH % "key",
				{
					&"brass": ModelMaterials.brass(),
					&"tag":
					BuildingMotifs.paint(
						[&"coral", &"teal", &"mustard", &"berry", &"sky_blue"][(column + row * 2) % 5]
					),
				},
				# 鍵の釘は板の前の面 (壁から 4.6 cm) に付ける
				Transform3D(
					Basis.IDENTITY, Vector3((column - 2) * 0.27, 1.95 - row * 0.44, 0.046)
				)
			)


## 天井の丸い台座から、房の付いた布の笠を吊る。光は MansionWorld の RoomLight が出し、灯りの形は影を落とさない
static func add_ceiling_lamp(
	room: MansionLayout.RoomDef, look: Dictionary, content: Node3D
) -> void:
	var builder: ModelBuilder = ModelBuilder.new()
	builder.design(
		BuildingMotifs.DESIGN_PATH % "hotellamp",
		{
			&"cream": BuildingMotifs.paint(&"cream"),
			&"brass": ModelMaterials.brass(),
			&"shade": ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], 0.5),
			&"trim": ModelMaterials.fabric(look["curtain"], ModelMaterials.WEAVE_WOOL),
		}
	)
	var lamp: MeshInstance3D = builder.build("CeilingLamp")
	lamp.position = room.center + Vector3(0.0, room.size.y, 0.0)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	content.add_child(lamp)
