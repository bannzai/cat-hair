extends RefCounted
## 建物に置く物の自作モデル。寸法は m、原点は底面中央、手前は +Z。形と色の決まりは documents/ART_STYLE.md。
## 物の種類は保存済みの面と衝突体を選ぶ。見た目は建物ごとに作り、同じ形の部屋で共有する。
## 毛の付く面は MansionBuilder.object_local_faces の位置にそろえる (ずれは selfcheck が検査する)。

var _builder: ModelBuilder = ModelBuilder.new()


## 建物を組み直す間だけ、同じ種類・同じ設置高さのメッシュを再利用する。
func model(
	building: StringName, obj: MansionLayout.ObjectDef, models: Dictionary
) -> MeshInstance3D:
	var key: String = String(obj.object_kind) + ("_high" if obj.wall_mounted else "")
	var instance: MeshInstance3D
	if models.has(key):
		instance = MeshInstance3D.new()
		instance.mesh = models[key]
		instance.name = instance.mesh.resource_name
	else:
		var title: String = _build(building, obj)
		instance = _builder.build(title)
		instance.mesh.resource_name = title
		models[key] = instance.mesh
	var size: Vector3 = MansionBuilder.preset_for_kind(obj.object_kind)["size"]
	instance.scale = obj.size / size
	return instance


## 組み立て中のメッシュに一つ分の部材を足す。繰り返すと重なるため model で毎回新しく作る。
func _build(building: StringName, obj: MansionLayout.ObjectDef) -> String:
	var hotel: bool = building == &"hotel"
	var pier: bool = building == &"cat_island"
	match obj.object_kind:
		MansionLayout.OBJECT_CARPET:
			_ground(hotel, pier)
			return "Mosaic" if hotel else ("FishingNet" if pier else "Drain")
		MansionLayout.OBJECT_SOFA:
			_seat(hotel, pier)
			return "Daybed" if hotel else ("PierBench" if pier else "BusStop")
		MansionLayout.OBJECT_TABLE:
			_cart(hotel, pier)
			return "LinenCart" if hotel else ("FishCrate" if pier else "MarketCart")
		MansionLayout.OBJECT_SUIT_RACK:
			_uniform(hotel, pier, obj.position.y)
			return "Suitcase" if hotel else ("LifeVest" if pier else "SafetyVest")
		MansionLayout.OBJECT_KNIT_CHAIR:
			_chair(hotel, pier)
			return "DressingSeat" if hotel else ("AnglerSeat" if pier else "CafeSeat")
		_:
			_stand(hotel, pier)
			return "LuggageRack" if hotel else ("DryingRack" if pier else "RoadBarrier")


## 床と一緒に歩ける面。肉球の印のタイル、浮きの付いた漁網、縁取りのある排水口の格子
func _ground(hotel: bool, pier: bool) -> void:
	var cream: Material = BuildingMotifs.paint(&"cream")
	if hotel:
		_builder.box(
			BuildingMotifs.paint(&"teal"), Vector3(0, 0.013, 0), Vector3(2.4, 0.026, 1.8), 0.012
		)
		for i: int in range(8):
			for j: int in range(6):
				_builder.box(
					cream if (i + j) % 2 else BuildingMotifs.paint(&"blush_wall"),
					Vector3((i - 3.5) * 0.295, 0.02, (j - 2.5) * 0.295),
					Vector3(0.28, 0.02, 0.28),
					0.008,
					Basis.IDENTITY,
					1
				)
		BuildingMotifs.paw(
			_builder, BuildingMotifs.paint(&"teal"), Vector3(0, 0.026, 0.12), 0.26, 0.006
		)
	elif pier:
		_builder.box(
			ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_WOOL),
			Vector3(0, 0.013, 0),
			Vector3(2.4, 0.026, 1.8),
			0.012
		)
		var rope: Material = BuildingMotifs.paint(&"cream", 0.95)
		for i: int in range(-9, 10):
			_builder.box(
				rope,
				Vector3(i * 0.126, 0.026, 0),
				Vector3(0.014, 0.009, 1.76),
				0.004,
				Basis.IDENTITY,
				1
			)
		for i: int in range(-6, 7):
			_builder.box(
				rope,
				Vector3(0, 0.027, i * 0.126),
				Vector3(2.34, 0.009, 0.014),
				0.004,
				Basis.IDENTITY,
				1
			)
		for side: int in [-1, 1]:
			_rod(rope, Vector3(-1.17, 0.03, side * 0.87), Vector3(1.17, 0.03, side * 0.87), 0.018)
			for i: int in range(-4, 5):
				_builder.ball(
					BuildingMotifs.paint(&"coral") if i % 2 else cream,
					Vector3(i * 0.26, 0.04, side * 0.87),
					Vector3(0.062, 0.045, 0.045)
				)
	else:
		_builder.box(
			BuildingMotifs.paint(&"ink"), Vector3(0, 0.008, 0), Vector3(2.3, 0.016, 1.7), 0.007
		)
		for side: int in [-1, 1]:
			_builder.box(
				BuildingMotifs.paint(&"mustard"),
				Vector3(0, 0.015, side * 0.86),
				Vector3(2.4, 0.03, 0.08),
				0.012
			)
			_builder.box(
				BuildingMotifs.paint(&"mustard"),
				Vector3(side * 1.16, 0.015, 0),
				Vector3(0.08, 0.03, 1.8),
				0.012
			)
		for i: int in range(-9, 10):
			_builder.box(
				BuildingMotifs.paint(&"slate"),
				Vector3(i * 0.118, 0.019, 0),
				Vector3(0.084, 0.022, 1.66),
				0.01,
				Basis.IDENTITY,
				2
			)
		for i: int in range(-1, 2):
			_builder.box(
				BuildingMotifs.paint(&"slate"),
				Vector3(0, 0.018, i * 0.5),
				Vector3(2.26, 0.022, 0.07),
				0.01,
				Basis.IDENTITY,
				2
			)


## 寝台は猫の耳の付いた頭板と枕と毛布、桟橋は板張りとロープを巻いた杭、バス停は標識と路線板で見分ける。
func _seat(hotel: bool, pier: bool) -> void:
	var frame: Material = ModelMaterials.wood(&"walnut")
	var seat: Material = ModelMaterials.wood(&"honey_wood")
	if not hotel and not pier:
		frame = BuildingMotifs.paint(&"navy")
		seat = BuildingMotifs.paint(&"sky_blue", 0.6)
	for s: int in [-1, 1]:
		for z: float in [-0.2, 0.2]:
			_builder.ball(frame, Vector3(s * 0.67, 0.08, z), Vector3(0.06, 0.08, 0.06))
		_builder.box(frame, Vector3(s * 0.70, 0.294, 0.01), Vector3(0.14, 0.34, 0.51), 0.03)
	_builder.box(frame, Vector3(0, 0.2, 0.05), Vector3(1.31, 0.12, 0.50), 0.025)
	if hotel:
		var velvet: Material = ModelMaterials.fabric(&"berry", ModelMaterials.WEAVE_WOOL)
		var linen: Material = ModelMaterials.fabric(&"cream", ModelMaterials.WEAVE_WOOL)
		_builder.box(
			velvet,
			Vector3(0, 0.55, -0.25),
			Vector3(1.54, 0.5, 0.104),
			0.04,
			Basis.IDENTITY,
			ModelBuilder.CORNER_STEPS,
			_lean_back.bind(0.07)
		)
		BuildingMotifs.ears(
			_builder, velvet, Vector3(0, 0.77, -0.262), 0.95, Vector3(0.27, 0.2, 0.09)
		)
		_builder.box(linen, Vector3(0, 0.296, 0.054), Vector3(1.26, 0.16, 0.512), 0.035)
		_builder.box(
			ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_KNIT),
			Vector3(0.2, 0.297, 0.054),
			Vector3(0.84, 0.166, 0.52),
			0.037
		)
		for s: int in [-1, 1]:
			# 頭板に立て掛けた薄い枕。背もたれの面の毛が埋まらない厚みにする
			_builder.box(linen, Vector3(s * 0.3, 0.5, -0.2), Vector3(0.46, 0.22, 0.024), 0.011)
			_builder.ball(
				ModelMaterials.brass(), Vector3(s * 0.70, 0.3, 0.262), Vector3(0.026, 0.026, 0.016)
			)
		return
	# 座板と背板の隙間の奥の板。隙間に乗る毛も支える
	_builder.box(frame, Vector3(0, 0.316, 0.06), Vector3(1.25, 0.1, 0.49), 0.02)
	_builder.box(frame, Vector3(0, 0.59, -0.253), Vector3(1.46, 0.4, 0.084), 0.02)
	for i: int in range(5):
		_builder.box(seat, Vector3(0, 0.316, -0.144 + i * 0.102), Vector3(1.27, 0.12, 0.096), 0.02)
	for i: int in range(4):
		_builder.box(seat, Vector3(0, 0.43 + i * 0.108, -0.248), Vector3(1.5, 0.1, 0.1), 0.025)
	if pier:
		for s: int in [-1, 1]:
			_rod(frame, Vector3(s * 0.70, 0, -0.25), Vector3(s * 0.70, 0.94, -0.25), 0.08)
			_builder.ball(
				BuildingMotifs.paint(&"cream"),
				Vector3(s * 0.70, 0.96, -0.25),
				Vector3(0.094, 0.05, 0.094)
			)
			for i: int in range(3):
				BuildingMotifs.ring(
					_builder,
					(
						BuildingMotifs.paint(&"coral")
						if i == 1
						else BuildingMotifs.paint(&"cream", 0.95)
					),
					Vector3(s * 0.70, 0.76 + 0.036 * i, -0.25),
					0.086,
					0.02
				)
	else:
		for s: int in [-1, 1]:
			_builder.box(frame, Vector3(s * 0.70, 0.5, -0.256), Vector3(0.09, 0.66, 0.1), 0.03)
		_bus_sign()


## 前と後ろのどちらからも読める、丸い標識の中のバスと路線板
func _bus_sign() -> void:
	var blue: Material = BuildingMotifs.paint(&"sky_blue", 0.6)
	var cream: Material = BuildingMotifs.paint(&"cream")
	_rod(
		BuildingMotifs.paint(&"navy"), Vector3(-0.69, 0, -0.26), Vector3(-0.69, 2.02, -0.26), 0.036
	)
	_builder.box(cream, Vector3(-0.69, 1.23, -0.26), Vector3(0.34, 0.5, 0.09), 0.03)
	for side: float in [1.0, -1.0]:
		var turn: Basis = Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		var frame: Transform3D = Transform3D(turn, Vector3(-0.69, 1.8, -0.26))
		var out: Basis = turn * BuildingMotifs.FRONT
		BuildingMotifs.disc(_builder, blue, frame.origin, 0.28, 0.05, out)
		BuildingMotifs.disc(_builder, cream, frame * Vector3(0, 0, 0.044), 0.22, 0.014, out)
		_builder.box(
			BuildingMotifs.paint(&"coral"),
			frame * Vector3(0, 0.01, 0.062),
			Vector3(0.27, 0.17, 0.03),
			0.014,
			turn
		)
		for s: int in [-1, 1]:
			_builder.box(
				cream,
				frame * Vector3(s * 0.063, 0.04, 0.074),
				Vector3(0.1, 0.07, 0.016),
				0.007,
				turn,
				2
			)
			BuildingMotifs.disc(
				_builder,
				BuildingMotifs.paint(&"navy"),
				frame * Vector3(s * 0.075, -0.08, 0.06),
				0.034,
				0.024,
				out
			)
		for i: int in range(5):
			_builder.box(
				BuildingMotifs.paint(&"coral") if i == 0 else blue,
				frame * Vector3(0, -0.4 - i * 0.082, 0.044),
				Vector3(0.24, 0.04, 0.012),
				0.005,
				turn,
				2
			)
	BuildingMotifs.ears(
		_builder, blue, Vector3(-0.69, 2.03, -0.26), 0.26, Vector3(0.15, 0.14, 0.07)
	)


## 脚の間から床を掃除できる高さに、リネンの天板・魚箱の蓋・屋台のカウンターを置く。
func _cart(hotel: bool, pier: bool) -> void:
	var frame: Material = ModelMaterials.brass() if hotel else ModelMaterials.wood(&"walnut", true)
	for s: int in [-1, 1]:
		for end: int in [-1, 1]:
			var foot: Vector3 = Vector3(s * 0.46, 0.08, end * 0.28)
			_rod(frame, foot, Vector3(foot.x, 0.74, foot.z), 0.034)
			if pier:
				_builder.ball(frame, Vector3(foot.x, 0.05, foot.z), Vector3(0.055, 0.05, 0.055))
			else:
				BuildingMotifs.disc(
					_builder,
					BuildingMotifs.paint(&"navy"),
					foot - Vector3(0, 0, 0.032),
					0.08,
					0.064,
					BuildingMotifs.FRONT
				)
				BuildingMotifs.disc(
					_builder,
					BuildingMotifs.paint(&"cream"),
					foot + Vector3(0, 0, 0.026),
					0.042,
					0.016,
					BuildingMotifs.FRONT
				)
	if hotel:
		_linen()
	elif pier:
		_fish_crate()
	else:
		_market_stall()


## 折ったタオルを積んだ棚と、布を掛けた天板
func _linen() -> void:
	_builder.box(
		ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_WOOL),
		Vector3(0, 0.76, 0),
		Vector3(1.13, 0.08, 0.71),
		0.025
	)
	_builder.box(
		ModelMaterials.wood(&"walnut"), Vector3(0, 0.44, 0), Vector3(1.04, 0.05, 0.66), 0.022
	)
	for s: int in [-1, 1]:
		var x: float = s * 0.545
		_builder.tube(
			ModelMaterials.brass(),
			[
				Vector3(x, 0.77, -0.28),
				Vector3(x, 0.89, -0.28),
				Vector3(x, 0.94, -0.22),
				Vector3(x, 0.94, 0.22),
				Vector3(x, 0.89, 0.28),
				Vector3(x, 0.77, 0.28)
			],
			0.02
		)
		for i: int in range(3):
			_builder.box(
				ModelMaterials.fabric(
					&"cream" if (i + s) % 2 else &"rose", ModelMaterials.WEAVE_KNIT
				),
				Vector3(s * 0.23, 0.505 + i * 0.076, 0),
				Vector3(0.42, 0.078, 0.54),
				0.034
			)


## 横板を張った箱と板の蓋。箱の前と後ろに魚の印を付ける
func _fish_crate() -> void:
	var wood: Material = ModelMaterials.wood(&"honey_wood")
	_builder.box(wood, Vector3(0, 0.76, 0), Vector3(1.115, 0.078, 0.69), 0.01)
	for i: int in range(7):
		_builder.box(wood, Vector3(0, 0.76, (i - 3) * 0.102), Vector3(1.13, 0.08, 0.098), 0.02)
	for s: int in [-1, 1]:
		for i: int in range(2):
			_builder.box(
				wood, Vector3(0, 0.52 + i * 0.12, s * 0.3), Vector3(1.03, 0.112, 0.05), 0.022
			)
		_builder.box(wood, Vector3(s * 0.5, 0.58, 0), Vector3(0.05, 0.23, 0.6), 0.022)
		BuildingMotifs.fish(
			_builder,
			BuildingMotifs.paint(&"coral"),
			Transform3D(Basis.IDENTITY, Vector3(0, 0.58, s * 0.33)),
			0.44,
			0.04
		)


## 縞の日よけの下に電球を並べ、前と後ろに肉球の看板を付けた屋台
func _market_stall() -> void:
	_builder.box(
		ModelMaterials.wood(&"honey_wood"), Vector3(0, 0.76, 0), Vector3(1.13, 0.08, 0.71), 0.025
	)
	for s: int in [-1, 1]:
		_rod(
			ModelMaterials.wood(&"walnut", true),
			Vector3(s * 0.52, 0.76, -0.3),
			Vector3(s * 0.52, 1.95, -0.3),
			0.03
		)
		_builder.box(
			BuildingMotifs.paint(&"teal"),
			Vector3(0, 0.58, s * 0.29),
			Vector3(0.94, 0.25, 0.06),
			0.026
		)
		var out: Basis = (
			BuildingMotifs.FRONT if s > 0 else (Basis(Vector3.UP, PI) * BuildingMotifs.FRONT)
		)
		BuildingMotifs.paw(
			_builder, BuildingMotifs.paint(&"cream"), Vector3(0, 0.55, s * 0.315), 0.062, 0.016, out
		)
	var slope: Basis = Basis(Vector3.RIGHT, 0.16)
	for i: int in range(7):
		var x: float = (i - 3) * 0.165
		var stripe: Material = ModelMaterials.fabric(
			&"cream" if i % 2 else &"coral", ModelMaterials.WEAVE_WOOL
		)
		_builder.box(stripe, Vector3(x, 1.97, 0.02), Vector3(0.167, 0.06, 0.76), 0.02, slope)
		_builder.box(stripe, Vector3(x, 1.86, 0.385), Vector3(0.163, 0.14, 0.036), 0.017)
		_builder.ball(stripe, Vector3(x, 1.795, 0.385), Vector3(0.081, 0.06, 0.018))
		if i % 2:
			_builder.ball(
				ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], 1.3),
				Vector3(x, 1.86, 0.1),
				Vector3(0.034, 0.044, 0.034)
			)


## 依頼の服。胴・袖と台を従来の面に合わせ、入口で持ち上がる分も支柱を床まで延ばす。
func _uniform(hotel: bool, pier: bool, lift: float) -> void:
	var size: Vector3 = MansionBuilder.preset_for_kind(MansionLayout.OBJECT_SUIT_RACK)["size"]
	var body: Vector3 = size * MansionBuilder.SUIT_JACKET_SIZE_RATIO
	var y: float = size.y * MansionBuilder.SUIT_JACKET_CENTER_RATIO.y
	var z: float = body.z * 0.5
	var cloth: Material = ModelMaterials.fabric(
		&"berry" if hotel else (&"coral" if pier else &"mustard"), ModelMaterials.WEAVE_WOOL
	)
	# 胴衣は下に着た服の袖を違う色にして、袖の無い胴衣と読めるようにする
	var sleeve: Material = (
		cloth
		if hotel
		else ModelMaterials.fabric(&"teal" if pier else &"sky_blue", ModelMaterials.WEAVE_KNIT)
	)
	var trim: Material = ModelMaterials.brass() if hotel else BuildingMotifs.paint(&"cream")
	var frame: Material = ModelMaterials.brass() if hotel else ModelMaterials.wood(&"walnut", true)
	_builder.box(
		ModelMaterials.wood(&"walnut"),
		Vector3(0, MansionBuilder.SUIT_RACK_BASE_HEIGHT_M * 0.5 - lift, 0),
		Vector3(
			size.x,
			MansionBuilder.SUIT_RACK_BASE_HEIGHT_M,
			size.z * MansionBuilder.SUIT_RACK_BASE_DEPTH_RATIO
		),
		0.015
	)
	_rod(frame, Vector3(0, -lift, 0), Vector3(0, 1.49, 0), 0.032)
	_builder.ball(frame, Vector3(0, 1.53, 0), Vector3.ONE * 0.05)
	_builder.box(cloth, Vector3(0, y, 0), body, 0.05)
	_builder.tube(
		frame,
		[
			Vector3(-0.32, 1.36, 0),
			Vector3(-0.16, 1.43, 0),
			Vector3(0, 1.46, 0),
			Vector3(0.16, 1.43, 0),
			Vector3(0.32, 1.36, 0)
		],
		0.026
	)
	for s: int in [-1, 1]:
		_builder.box(
			sleeve,
			Vector3(
				s * (body.x + MansionBuilder.SUIT_SLEEVE_WIDTH_M) * 0.5,
				y + body.y * MansionBuilder.SUIT_SLEEVE_LIFT_RATIO,
				0
			),
			Vector3(
				MansionBuilder.SUIT_SLEEVE_WIDTH_M,
				body.y * MansionBuilder.SUIT_SLEEVE_LENGTH_RATIO,
				body.z * MansionBuilder.SUIT_SLEEVE_DEPTH_RATIO
			),
			0.04
		)
		_builder.tube(
			trim,
			[
				Vector3(s * 0.11, 1.4, 0),
				Vector3(s * 0.11, 1.35, z * 0.9),
				Vector3(s * 0.01, 1.2, z)
			],
			0.022
		)
	if hotel:
		_bellhop_details(z, lift)
	else:
		_vest_details(pier, body, lift)


## 制服の 2 列の金ボタンと、支柱に掛けた旅行かばん。床の台の毛が埋まらないよう、台から浮かせる。壁掛けの分だけ上がるのは服だけにする
func _bellhop_details(front_z: float, lift: float) -> void:
	for s: int in [-1, 1]:
		for i: int in range(4):
			_builder.ball(
				ModelMaterials.brass(),
				Vector3(s * 0.085, 0.78 + i * 0.12, front_z),
				Vector3(0.022, 0.022, 0.014)
			)
	var leather: Material = BuildingMotifs.paint(&"mustard", 0.65)
	_builder.box(leather, Vector3(0, 0.31 - lift, 0), Vector3(0.62, 0.38, 0.25), 0.06)
	for s: int in [-1, 1]:
		_builder.box(
			BuildingMotifs.paint(&"walnut", 0.65),
			Vector3(s * 0.19, 0.31 - lift, 0),
			Vector3(0.06, 0.392, 0.262),
			0.055
		)
	_builder.tube(
		BuildingMotifs.paint(&"walnut", 0.65),
		[
			Vector3(-0.1, 0.49 - lift, 0),
			Vector3(-0.08, 0.565 - lift, 0),
			Vector3(0.08, 0.565 - lift, 0),
			Vector3(0.1, 0.49 - lift, 0)
		],
		0.022
	)
	BuildingMotifs.paw(
		_builder,
		BuildingMotifs.paint(&"cream"),
		Vector3(0, 0.29 - lift, 0.122),
		0.05,
		0.01,
		BuildingMotifs.FRONT
	)


## 胴衣の帯と留め具、支柱の棚に載せたロープの束か三角の工事の置き物。棚は床の台の毛が埋まらない高さに付ける
func _vest_details(pier: bool, body: Vector3, lift: float) -> void:
	for height: float in [0.82, 0.98]:
		_builder.box(
			BuildingMotifs.paint(&"navy") if pier else BuildingMotifs.paint(&"cream"),
			Vector3(0, height, 0),
			Vector3(body.x + 0.008, 0.055, body.z + 0.01),
			0.026
		)
		_builder.box(
			ModelMaterials.brass(),
			Vector3(0, height, body.z * 0.5 + 0.004),
			Vector3(0.09, 0.07, 0.016),
			0.007
		)
	BuildingMotifs.disc(
		_builder, ModelMaterials.wood(&"honey_wood"), Vector3(0, 0.115 - lift, 0), 0.15, 0.03
	)
	if pier:
		for i: int in range(5):
			BuildingMotifs.ring(
				_builder,
				BuildingMotifs.paint(&"cream", 0.95),
				Vector3(0, 0.168 - lift + i * 0.045, 0),
				0.105,
				0.027
			)
		return
	_builder.lathe(
		BuildingMotifs.paint(&"coral"),
		Vector3(0, 0.14 - lift, 0),
		[
			Vector2(0, 0.13),
			Vector2(0.03, 0.13),
			Vector2(0.05, 0.11),
			Vector2(0.36, 0.05),
			Vector2(0.38, 0.03)
		]
	)
	_builder.lathe(
		BuildingMotifs.paint(&"cream"),
		Vector3(0, 0.14 - lift, 0),
		[Vector2(0.15, 0.097), Vector2(0.24, 0.08)]
	)


## 前へ広がるふっくらした座布と、少し後ろへ傾いた背。脚は建物ごとに猫脚・交差する木・丸棒にする
func _chair(hotel: bool, pier: bool) -> void:
	var frame: Material = ModelMaterials.brass() if hotel else ModelMaterials.wood(&"walnut", true)
	if not hotel and not pier:
		frame = BuildingMotifs.paint(&"navy")
	var fabric: Material = ModelMaterials.fabric(
		&"rose" if hotel else (&"teal" if pier else &"coral"), ModelMaterials.WEAVE_KNIT
	)
	var trim: Material = BuildingMotifs.paint(&"cream")
	# 横の面の後ろの端は MansionBuilder の面 (KNIT_CHAIR_SIDE_BACK_X_RATIO) に合わせて狭くする
	_builder.box(
		fabric,
		Vector3(0, 0.393, 0.045),
		Vector3(0.58, 0.186, 0.49),
		0.045,
		Basis.IDENTITY,
		ModelBuilder.CORNER_STEPS,
		func(point: Vector3) -> Vector3:
			return Vector3(point.x * (1.0 + 0.7 * point.z), point.y, point.z)
	)
	_builder.box(fabric, Vector3(0, 0.36, 0.278), Vector3(0.5, 0.2, 0.038), 0.018)
	_builder.box(trim, Vector3(0, 0.272, 0.279), Vector3(0.5, 0.024, 0.04), 0.011)
	_builder.box(
		fabric,
		Vector3(0, 0.745, -0.2375),
		Vector3(0.5, 0.49, 0.085),
		0.04,
		Basis.IDENTITY,
		ModelBuilder.CORNER_STEPS,
		_lean_back.bind(0.17)
	)
	if hotel:
		BuildingMotifs.ears(
			_builder, fabric, Vector3(0, 0.96, -0.255), 0.31, Vector3(0.15, 0.13, 0.07)
		)
	for s: int in [-1, 1]:
		var x: float = s * 0.295
		if pier:
			for end: int in [-1, 1]:
				# 座布の横の面の毛に脚が重ならないよう、座布の高さで内側へ寄せる
				_builder.tube(
					frame,
					[
						Vector3(x, 0.03, end * 0.25),
						Vector3(s * 0.25, 0.3, end * 0.066),
						Vector3(s * 0.25, 0.46, -end * 0.045),
						Vector3(x, 0.64, -end * 0.17)
					],
					0.028
				)
		else:
			for end: int in [-1, 1]:
				_builder.tube(
					frame,
					[
						Vector3(s * 0.27, 0.03, end * 0.23 - 0.01),
						Vector3(s * 0.24, 0.17, end * 0.2),
						Vector3(s * 0.22, 0.32, end * 0.18)
					],
					0.028
				)
			for end: float in [-0.12, 0.17]:
				_rod(frame, Vector3(s * 0.27, 0.36, end), Vector3(x, 0.65, end), 0.024)
		_rod(frame, Vector3(x, 0.65, -0.13), Vector3(s * 0.23, 0.72, -0.24), 0.026)
		_builder.box(
			frame if hotel else ModelMaterials.wood(&"honey_wood"),
			Vector3(s * 0.3, 0.652, 0.04),
			Vector3(0.076, 0.044, 0.36),
			0.02
		)


## 細長い天板の下を開け、荷物台の革帯、干した魚、工事柵の縞を作る。
func _stand(hotel: bool, pier: bool) -> void:
	var frame: Material = ModelMaterials.wood(&"walnut" if hotel else &"honey_wood")
	if not hotel and not pier:
		frame = BuildingMotifs.paint(&"cream")
	_builder.box(frame, Vector3(0, 0.825, 0), Vector3(1.232, 0.17, 0.39), 0.03)
	var leg: Material = ModelMaterials.brass() if hotel else ModelMaterials.wood(&"walnut", true)
	for s: int in [-1, 1]:
		for end: int in [-1, 1]:
			_rod(
				leg,
				Vector3(s * 0.56, 0.03, end * 0.255),
				Vector3(s * 0.56, 0.8, -end * 0.16),
				0.034
			)
	for i: int in range(11):
		var slat: Material = ModelMaterials.wood(&"walnut" if i % 2 else &"honey_wood")
		if hotel:
			slat = ModelMaterials.fabric(&"teal" if i % 2 else &"berry", ModelMaterials.WEAVE_WOOL)
		elif not pier:
			slat = BuildingMotifs.paint(&"cream" if i % 2 else &"coral")
			if i % 2 == 0:
				_builder.box(
					slat, Vector3((i - 5) * 0.11, 0.825, 0), Vector3(0.112, 0.176, 0.398), 0.03
				)
		_builder.box(slat, Vector3((i - 5) * 0.14, 0.927, 0), Vector3(0.138, 0.046, 0.59), 0.02)
	if pier:
		for i: int in range(4):
			var top: Vector3 = Vector3((i - 1.5) * 0.25, 0.75, 0.13 if i % 2 else -0.13)
			_rod(BuildingMotifs.paint(&"cream"), top, top + Vector3.DOWN * 0.07, 0.008)
			BuildingMotifs.fish(
				_builder,
				BuildingMotifs.paint(&"coral" if i % 2 else &"cream"),
				Transform3D(Basis(Vector3.BACK, PI * 0.5), top + Vector3.DOWN * 0.2),
				0.26,
				0.05
			)


## 背もたれの後ろの面だけを、上へ行くほど後ろへ slope の傾きで出す (毛の面の傾きに合わせる)
static func _lean_back(point: Vector3, slope: float) -> Vector3:
	return point - Vector3.BACK * (point.y * slope if point.z < 0.0 else 0.0)


## 端の丸い棒
func _rod(material: Material, from: Vector3, to: Vector3, radius: float) -> void:
	_builder.tube(material, [from, to], radius)
