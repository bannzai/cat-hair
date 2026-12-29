extends RefCounted
## 建物に置く物の自作モデル。寸法は m、原点は底面中央、手前は +Z。形と色の決まりは documents/ART_STYLE.md。
## 形は designs/buildings の設計から `make models` で作った glb (ADR 0005) で、材質は部品の名前ごとに当てる。
## 物の種類は保存済みの面と衝突体を選ぶ。見た目は建物ごとに作り、同じ形の部屋で共有する。
## 毛の付く面は MansionBuilder.object_local_faces の位置にそろえる (ずれは selfcheck が検査する)。

## 服の台・支柱・袖は、屋敷のスーツ掛けと同じ設計を使う
const CLOTHES_DESIGN_PATH: String = "res://assets/models/clothes/%s.glb"
## 支柱の先の高さ (m)。designs/clothes/stand_pole.part の上の端
const POLE_TOP_M: float = 1.55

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
	if hotel:
		_design(
			"mosaic",
			{
				&"grout": BuildingMotifs.paint(&"teal"),
				&"cream": BuildingMotifs.paint(&"cream"),
				&"blush": BuildingMotifs.paint(&"blush_wall"),
			}
		)
		# 印はタイルの面 (3 cm) から 1 mm だけ出し、床の毛が埋まらないようにする
		BuildingMotifs.paw(
			_builder, BuildingMotifs.paint(&"teal"), Vector3(0, 0.025, 0.1), 0.22, 0.006
		)
	elif pier:
		_design(
			"fishingnet",
			{
				&"cloth": ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_WOOL),
				&"rope": BuildingMotifs.paint(&"cream", 0.95),
				&"float": BuildingMotifs.paint(&"coral"),
			}
		)
	else:
		_design(
			"drain",
			{
				&"dark": BuildingMotifs.paint(&"ink"),
				&"rim": BuildingMotifs.paint(&"mustard"),
				&"grate": BuildingMotifs.paint(&"slate"),
			}
		)


## 寝台は猫の耳の付いた頭板と枕と毛布、桟橋は板張りとロープを巻いた杭、バス停は標識と路線板で見分ける。
func _seat(hotel: bool, pier: bool) -> void:
	if hotel:
		_design(
			"daybed",
			{
				&"wood": ModelMaterials.wood(&"walnut"),
				&"velvet": ModelMaterials.fabric(&"berry", ModelMaterials.WEAVE_WOOL),
				&"linen": ModelMaterials.fabric(&"cream", ModelMaterials.WEAVE_WOOL),
				&"blanket": ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_KNIT),
				&"brass": ModelMaterials.brass(),
			}
		)
	elif pier:
		_design(
			"pierbench",
			{
				&"wood": ModelMaterials.wood(&"honey_wood"),
				&"dark": ModelMaterials.wood(&"walnut"),
				&"cream": BuildingMotifs.paint(&"cream", 0.95),
				&"coral": BuildingMotifs.paint(&"coral"),
			}
		)
	else:
		_design(
			"busstop",
			{
				&"sky": BuildingMotifs.paint(&"sky_blue", 0.6),
				&"navy": BuildingMotifs.paint(&"navy"),
				&"blue": BuildingMotifs.paint(&"sky_blue", 0.6),
				&"cream": BuildingMotifs.paint(&"cream"),
				&"coral": BuildingMotifs.paint(&"coral"),
				&"wheel": BuildingMotifs.paint(&"navy"),
			}
		)


## 脚の間から床を掃除できる高さに、リネンの天板・魚箱の蓋・屋台のカウンターを置く。
func _cart(hotel: bool, pier: bool) -> void:
	if pier:
		_fish_crate()
		return
	for s: int in [-1, 1]:
		for end: int in [-1, 1]:
			_design(
				"cartwheel",
				{&"tyre": BuildingMotifs.paint(&"navy"), &"hub": BuildingMotifs.paint(&"cream")},
				Transform3D(Basis.IDENTITY, Vector3(s * 0.46, 0, end * 0.28))
			)
	if hotel:
		_design(
			"linencart",
			{
				&"brass": ModelMaterials.brass(),
				&"wood": ModelMaterials.wood(&"walnut"),
				&"cloth": ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_WOOL),
				&"towel": ModelMaterials.fabric(&"cream", ModelMaterials.WEAVE_KNIT),
				&"rose": ModelMaterials.fabric(&"rose", ModelMaterials.WEAVE_KNIT),
			}
		)
	else:
		_market_stall()


## 横板を張った箱と板の蓋。箱の前と後ろに魚の印を付ける
func _fish_crate() -> void:
	_design(
		"fishcrate",
		{
			&"wood": ModelMaterials.wood(&"honey_wood"),
			&"leg": ModelMaterials.wood(&"walnut", true),
			&"rope": BuildingMotifs.paint(&"cream", 0.95),
		}
	)
	for s: int in [-1, 1]:
		BuildingMotifs.fish(
			_builder,
			BuildingMotifs.paint(&"coral"),
			Transform3D(Basis.IDENTITY, Vector3(0, 0.58, s * 0.33)),
			0.44,
			0.04
		)


## 縞の日よけの下に電球を並べ、前と後ろに肉球の看板を付けた屋台
func _market_stall() -> void:
	_design(
		"marketcart",
		{
			&"wood": ModelMaterials.wood(&"honey_wood"),
			&"leg": ModelMaterials.wood(&"walnut", true),
			&"panel": BuildingMotifs.paint(&"teal"),
			&"stripe": ModelMaterials.fabric(&"coral", ModelMaterials.WEAVE_WOOL),
			&"canvas": ModelMaterials.fabric(&"cream", ModelMaterials.WEAVE_WOOL),
			&"bulb": ModelMaterials.glow(ModelMaterials.PALETTE[&"lamp_glow"], 1.3),
		}
	)
	for turn: float in [0.0, PI]:
		var facing: Basis = Basis(Vector3.UP, turn)
		BuildingMotifs.paw(
			_builder,
			BuildingMotifs.paint(&"cream"),
			facing * Vector3(0, 0.55, 0.31),
			0.062,
			0.016,
			facing * BuildingMotifs.FRONT
		)


## 依頼の服。胴・袖と台を従来の面に合わせ、入口で持ち上がる分 (lift) も支柱を床まで延ばす。
func _uniform(hotel: bool, pier: bool, lift: float) -> void:
	var cloth: Material = ModelMaterials.fabric(
		&"berry" if hotel else (&"coral" if pier else &"mustard"), ModelMaterials.WEAVE_WOOL
	)
	var floor_frame: Transform3D = Transform3D(Basis.IDENTITY, Vector3.DOWN * lift)
	_builder.design_part(
		CLOTHES_DESIGN_PATH % "stand", &"base", ModelMaterials.wood(&"walnut"), floor_frame
	)
	_builder.design_part(
		CLOTHES_DESIGN_PATH % "stand",
		&"pole",
		ModelMaterials.brass() if hotel else ModelMaterials.wood(&"walnut", true),
		floor_frame.scaled_local(Vector3(1.0, (POLE_TOP_M + lift) / POLE_TOP_M, 1.0))
	)
	# 胴衣は下に着た服の袖を違う色にして、袖の無い胴衣と読めるようにする
	_sleeves(
		(
			cloth
			if hotel
			else ModelMaterials.fabric(
				&"teal" if pier else &"sky_blue", ModelMaterials.WEAVE_KNIT
			)
		)
	)
	if hotel:
		_design("bellhop", {&"cloth": cloth, &"brass": ModelMaterials.brass()})
		_suitcase(floor_frame)
		return
	_design("shelfdisc", {&"wood": ModelMaterials.wood(&"honey_wood")}, floor_frame)
	if pier:
		_design(
			"lifevest",
			{
				&"cloth": cloth,
				&"belt": BuildingMotifs.paint(&"navy"),
				&"brass": ModelMaterials.brass(),
			}
		)
		_design("ropecoil", {&"rope": BuildingMotifs.paint(&"cream", 0.95)}, floor_frame)
	else:
		_design(
			"safetyvest",
			{
				&"cloth": cloth,
				&"band": BuildingMotifs.paint(&"cream"),
				&"brass": ModelMaterials.brass(),
			}
		)
		_design(
			"cone",
			{&"shell": BuildingMotifs.paint(&"coral"), &"band": BuildingMotifs.paint(&"cream")},
			floor_frame
		)


## 胴の左右の外に付ける、材質 material の袖
func _sleeves(material: Material) -> void:
	for turn: float in [0.0, PI]:
		# 左の袖の設計を、右では後ろ向きに回して使う
		var facing: Basis = Basis(Vector3.UP, turn)
		_builder.design(
			CLOTHES_DESIGN_PATH % "sleeve",
			{&"cloth": material},
			Transform3D(
				facing,
				(
					facing
					* Vector3.LEFT
					* 0.5
					* (
						(
							MansionBuilder.preset_for_kind(MansionLayout.OBJECT_SUIT_RACK)["size"].x
							* MansionBuilder.SUIT_JACKET_SIZE_RATIO.x
						)
						+ MansionBuilder.SUIT_SLEEVE_WIDTH_M
					)
				)
			)
		)


## 支柱に掛けた旅行かばん。床の台の毛が埋まらないよう、台から浮いた高さに設計してある
func _suitcase(floor_frame: Transform3D) -> void:
	_design(
		"suitcase",
		{
			&"leather": BuildingMotifs.paint(&"mustard", 0.65),
			&"strap": BuildingMotifs.paint(&"walnut", 0.65),
			&"brass": ModelMaterials.brass(),
		},
		floor_frame
	)
	BuildingMotifs.paw(
		_builder,
		BuildingMotifs.paint(&"cream"),
		floor_frame * Vector3(0, 0.29, 0.122),
		0.05,
		0.01,
		BuildingMotifs.FRONT
	)


## 前へ広がるふっくらした座布と、少し後ろへ傾いた背。脚は建物ごとに猫脚・交差する木・鉄の丸棒にする
func _chair(hotel: bool, pier: bool) -> void:
	var fabric: Material = ModelMaterials.fabric(
		&"rose" if hotel else (&"teal" if pier else &"coral"), ModelMaterials.WEAVE_KNIT
	)
	_design("chairseat", {&"cloth": fabric, &"cord": BuildingMotifs.paint(&"cream")})
	if hotel:
		_design("dressingseat", {&"brass": ModelMaterials.brass(), &"ear": fabric})
	elif pier:
		_design("anglerseat", {&"wood": ModelMaterials.wood(&"walnut", true)})
	else:
		_design("cafeseat", {&"steel": BuildingMotifs.paint(&"navy")})


## 細長い天板の下を開け、荷物台の革帯、干した魚、工事柵の縞を作る。
func _stand(hotel: bool, pier: bool) -> void:
	if hotel:
		_design(
			"luggagerack",
			{
				&"wood": ModelMaterials.wood(&"walnut"),
				&"brass": ModelMaterials.brass(),
				&"teal": ModelMaterials.fabric(&"teal", ModelMaterials.WEAVE_WOOL),
				&"red": ModelMaterials.fabric(&"berry", ModelMaterials.WEAVE_WOOL),
			}
		)
		return
	if not pier:
		_design(
			"roadbarrier",
			{
				&"cream": BuildingMotifs.paint(&"cream"),
				&"coral": BuildingMotifs.paint(&"coral"),
				&"foot": BuildingMotifs.paint(&"navy"),
			}
		)
		return
	_design(
		"dryingrack",
		{
			&"wood": ModelMaterials.wood(&"honey_wood"),
			&"dark": ModelMaterials.wood(&"walnut", true),
			&"rope": BuildingMotifs.paint(&"cream"),
		}
	)
	for i: int in range(4):
		BuildingMotifs.fish(
			_builder,
			BuildingMotifs.paint(&"coral" if i % 2 else &"cream"),
			Transform3D(
				Basis(Vector3.BACK, PI * 0.5),
				Vector3((i - 1.5) * 0.25, 0.55, 0.13 if i % 2 else -0.13)
			),
			0.26,
			0.05
		)


## designs/buildings の設計 title を、部品の名前 -> 材質 の materials で frame に足す
func _design(
	title: String, materials: Dictionary, frame: Transform3D = Transform3D.IDENTITY
) -> void:
	_builder.design(BuildingMotifs.DESIGN_PATH % title, materials, frame)
