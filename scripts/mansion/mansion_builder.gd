class_name MansionBuilder
extends RefCounted
## 調整値 (MansionTuning) を入力にして、屋敷 1 階のレイアウトと初期進行状態を
## 決定論的に組み立てる純粋ロジック。

## 開発者向け調整値型スクリプト
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")
## 屋敷レイアウト型スクリプト
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 物の毛の面の決まり (上を向いた面か・壁に向いた面か・既製のモデルの実測の位置)
const ObjectFaceRules := preload("res://scripts/mansion/object_face_rules.gd")
## 降らせた毛を各面が受け止める割合の計算
const HairFall := preload("res://scripts/mansion/hair_fall.gd")
## 建物進行データ型スクリプト
const BuildingProgressScript := preload("res://scripts/data/building_progress.gd")
## 面ごとの毛データ型スクリプト
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")
## 探し物進捗データ型スクリプト
const FoundItemProgressScript := preload("res://scripts/data/found_item_progress.gd")

## 部屋ごとの毛の重みの合計に床が足す分 (部屋の合計は、これと部屋の物の weight の合計)。部屋全面を占める最大面積のため
## 家具・布より大きく設定。部屋の中の面への分け方は HairFall が降らせた毛を受け止める量で決める
const FLOOR_HAIR_WEIGHT: float = 2.5
## 床・金属の台の面積あたりの毛の付きやすさ (物の weight と同じ尺度。毛が引っかからない硬い面で、木の机・棚の 1.0 と同じ)
const HARD_SURFACE_DENSITY: float = 1.0
## 玄関の壁にスーツを掛ける床からの持ち上げ量 (m)。肩が立った人の目の高さにくるようにする
const JACKET_WALL_LIFT_M: float = 0.30
## 住人の初期機嫌 (0.0 不機嫌 〜 1.0 ご機嫌の中間値。開始時点で増減の余地を残す)
const INITIAL_RESIDENT_MOOD: float = 0.5
## ソファ表面 (座面) の高さ比率。MansionWorld の座面の衝突体の高さの単一情報源。
## ソファのモデル (Poly Haven の Sofa_01) の座面のクッションの上面 (0.37〜0.38 m) を、モデルの高さ 0.80 m で割った値
## (glTF の三角形に、上から下ろした縦の線が最初に当たる高さを、モデルの範囲の 10x10 の格子で測った。
## 以下の家具の比率も同じ測り方)
const SOFA_SEAT_HEIGHT_RATIO: float = 0.47
## ソファの肘掛けの幅 (物の幅に対する比率)。座面の表面の左右の端 (肘掛けの内側) の単一情報源
const SOFA_ARM_WIDTH_RATIO: float = 0.12
## ソファの肘掛けの中心の X 位置 (物の幅に対する比率)。Sofa_01 の座面の高さが続く左右の端 (中心から幅の 0.395 倍) が、
## 肘掛けの内側 (この値から幅の半分を引いた位置) になる値
const SOFA_ARM_OFFSET_RATIO: float = 0.455
## ソファの背もたれの中心の Z 位置 (物の奥行に対する比率。後ろが負)。MansionWorld の背もたれの衝突体の単一情報源
const SOFA_BACKREST_OFFSET_RATIO: float = -0.38
## ソファの背もたれの奥行 (物の奥行に対する比率)。Sofa_01 の背もたれの前端 (中心から奥行の 0.30 倍後ろ) が、
## 中心の位置にこの値の半分を足した位置になる値
const SOFA_BACKREST_DEPTH_RATIO: float = 0.16
## スーツの上着の中心位置 (物の幅・高さ・奥行に対する比率)。MansionWorld の SuitJacket と前身頃の表面の単一情報源
const SUIT_JACKET_CENTER_RATIO: Vector3 = Vector3(0.0, 0.66, 0.0)
## スーツの上着の大きさ (物の幅・高さ・奥行に対する比率)
const SUIT_JACKET_SIZE_RATIO: Vector3 = Vector3(0.72, 0.46, 0.55)
## 椅子に掛けたニットの中心位置 (物の幅・高さ・奥行に対する比率)。MansionWorld の KnitThrow と表面の単一情報源。
## 椅子のモデル (Poly Haven の GreenChair_01。高さ 1.06 m) の座面の上面 (0.44〜0.47 m) に厚み 2 cm の掛け布を乗せ、
## 背もたれの前端から座面の前の縁の手前までに広げる位置
const KNIT_THROW_CENTER_RATIO: Vector3 = Vector3(0.0, 0.449, 0.06)
## 椅子に掛けたニットの大きさ (物の幅・高さ・奥行に対する比率)。幅は GreenChair_01 の左右の肘掛けの内側
## (中心から幅の 0.40 倍) に収まる幅、高さは厚み 2 cm
const KNIT_THROW_SIZE_RATIO: Vector3 = Vector3(0.70, 0.019, 0.72)
## ニット椅子の背もたれの中心位置 (物の幅・高さ・奥行に対する比率)。ニットの表面はこの前端より手前に置く。
## GreenChair_01 の背もたれ (座面から上、前端は中心から奥行の 0.30 倍後ろ) を覆う位置
const CHAIR_BACK_CENTER_RATIO: Vector3 = Vector3(0.0, 0.72, -0.38)
## ニット椅子の背もたれの大きさ (物の幅・高さ・奥行に対する比率)。高さ 0.56 は中心 0.72 から上下に広げて、
## 座面の上面 (0.44) から椅子の上端 (1.0) までを覆う値。奥行 0.16 は、中心 -0.38 から前端が -0.30 (GreenChair_01 の
## 背もたれの前端を上から下ろした線で測った位置) に来る値
const CHAIR_BACK_SIZE_RATIO: Vector3 = Vector3(1.0, 0.56, 0.16)
## 縦の面 (スーツの前身頃) の向き。局所 +Y (法線) を物の前 (+Z) に、局所 Z を下向きにする
const FRONT_FACING_BASIS: Basis = Basis(
	Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, -1.0, 0.0)
)
## 毛の面の下端の高さ (物の高さに対する比率)。サイドボードの脚の部分 (床から高さの 1 割ほど) に縦の面の毛を浮かせない
const SOLID_FACE_BOTTOM_RATIO: float = 0.12
## 中まで詰まった物 (天板の下が箱の物) の、衝突体と縦の面に使う箱 (最小の角・最大の角。物の幅・高さ・奥行に対する比率で、
## 底面の中心が原点)。サイドボード (ClassicConsole_01) は天板と前の幕板 (高さ 0.80〜0.96、前の面は奥行の 0.33 倍、
## 側面は幅の 0.40 倍) だけで脚の間が空いている (glTF の三角形に横から当てた線が最初に当たる位置を 8x8 の格子で測った。PR #125)
const SOLID_BOX_RATIOS: Dictionary = {
	MansionLayoutScript.OBJECT_SIDEBOARD: [Vector3(-0.40, 0.78, -0.33), Vector3(0.40, 1.0, 0.33)],
}
## 脚の間が開いていて、立った目の高さから下の床を狙える物の種類 (机は天板だけ、サイドボードは高さの 0.78 より上だけが
## 衝突体)。下の床にも毛の層を薄く積もらせ、横に流れた毛 (FloorDrift.scatter) を入れる (issue #140)。椅子 (GreenChair_01) は
## 座面の枠の下端が床から 0.21 m で、脚の間から下を狙えないため含めない (glTF の頂点を高さ 0.1 ごとに数えて測った)
const OPEN_UNDER_KINDS: Array[StringName] = [
	MansionLayoutScript.OBJECT_TABLE, MansionLayoutScript.OBJECT_SIDEBOARD,
]
## テーブルの天板の厚み (m)。MansionWorld の天板の衝突体と、天板の縁の毛の面の単一情報源。木製テーブルとして自然な強度に
## 見える厚みで、モデルの天板の上面と衝突体の上面をそろえ、天板の下からは毛を遮らない
const TABLE_TOP_THICKNESS_M: float = 0.08
## 椅子に掛けたニットの、座面の前の縁から下へ垂らす長さ (物の高さに対する比率)。MansionWorld の KnitDrape と前の面の
## 単一情報源。座面の高さ (KNIT_THROW の下端) の半分ほど垂らし、掛け布が座面に乗っているだけの板に見えないようにする
const KNIT_DRAPE_LENGTH_RATIO: float = 0.2
## スーツの袖の幅 (m)。MansionWorld の袖と、袖の毛の面の単一情報源。大人の上着の袖口の幅 (13〜15 cm) より少し細い見当で、
## 上着の前身頃の幅に比べて袖と分かる太さ
const SUIT_SLEEVE_WIDTH_M: float = 0.11
## スーツの袖の中心を上着の中心から上げる量 (上着の高さに対する比率)。袖の長さ SUIT_SLEEVE_LENGTH_RATIO と合わせて、
## 袖の下端を上着の裾にそろえ、上端をハンガーの横棒のすぐ下まで届かせる値
const SUIT_SLEEVE_LIFT_RATIO: float = 0.05
## スーツの袖の長さ (上着の高さに対する比率)
const SUIT_SLEEVE_LENGTH_RATIO: float = 1.1
## スーツの袖の奥行 (上着の奥行に対する比率)。前身頃の面より奥に収め、前から見て前身頃の毛に被らない値
const SUIT_SLEEVE_DEPTH_RATIO: float = 0.7
## 床に置くスーツ掛けの台の高さ (m)。MansionWorld の台と、台の上の毛の面の単一情報源。床に置く金属の台の板の厚みの見当
const SUIT_RACK_BASE_HEIGHT_M: float = 0.04
## 床に置くスーツ掛けの台の奥行 (物の奥行に対する比率)。上着の奥行 5.5 割より少し広く、上着が台からはみ出さずに立って見える
const SUIT_RACK_BASE_DEPTH_RATIO: float = 0.6
## 扉の開口の床の面の id の末尾 (隣り合う 2 部屋の id の後ろに付ける)
const DOORWAY_SURFACE_SUFFIX: String = "doorway"
## 3 色分配で面インデックスに応じて主色・次点色へ割り振る比率 (3 色すべてが混ざりつつ偏りが見える値)
const PRIMARY_COLOR_RATIO_STANDARD: float = 0.50
## 3 色分配で標準パターンの次点色へ割り振る比率
const SECONDARY_COLOR_RATIO_STANDARD: float = 0.30
## 3 色分配で三毛主色パターンの主色へ割り振る比率
const PRIMARY_COLOR_RATIO_CALICO: float = 0.45
## 3 色分配で三毛主色パターンの次点色へ割り振る比率
const SECONDARY_COLOR_RATIO_CALICO: float = 0.35
## 家具 1 個の水平サイズを部屋幅の約 1/3 以下に収め、歩ける通路を残すための上限比率
const OBJECT_MAX_FOOTPRINT_RATIO: float = 0.34
## 1 部屋に 9 個目以降の家具を置く時に内側リングへ寄せる縮小比率 (周回ごとの重なりを避ける)
const RING_SHRINK_FACTOR: float = 0.75
## 内側リング配置時に X 軸へ交互にずらす距離 (m。家具どうしの完全一致を避ける)
const RING_STAGGER_X_M: float = 0.28
## 内側リング配置時に Z 軸へ交互にずらす距離 (m。家具どうしの完全一致を避ける)
const RING_STAGGER_Z_M: float = 0.22
## 家具と壁の間に確保する最小の余白 (m。壁の厚みとプレイヤー接触のゆとり)
const WALL_CLEARANCE_M: float = 0.20
## 家具サイズに関わらず壁際から離す下限距離 (m)
const MIN_WALL_MARGIN_M: float = 0.35
## 開口ドア正面の通路として空ける半幅 (m。プレイヤー半径 0.35m + 通行余裕 0.10m)
const DOOR_CORRIDOR_HALF_WIDTH_M: float = 0.45
## 開口ドア壁面から部屋内側へ確保する進入通路の奥行 (m。プレイヤー直径 0.70m 以上を確保)
const DOOR_CORRIDOR_DEPTH_M: float = 1.0
## 通路外へ押し出す際の浮動小数点丸め誤差を吸収する微小マージン (m)
const DOOR_CLEARANCE_EPSILON_M: float = 0.001
## 家具の面の縁から毛がはみ出さないよう表面範囲を絞る比率
const SURFACE_HAIR_EXTENT_RATIO: float = 0.85
## 探し物の置き場所を同一面内で均等分散させる黄金角 (ラジアン。約 137.5 度)
const GOLDEN_ANGLE_RAD: float = 2.3999632
## 探し物 1 周目の配置半径比率 (表面中央寄りに収める)
const SPOT_RADIUS_FIRST_PASS: float = 0.25
## 探し物 2 周目以降の配置半径比率 (1 周目と重ならない外周寄り)
const SPOT_RADIUS_OVERFLOW: float = 0.38
## 探し物置き場所を表面からわずかに浮かせて埋没を防ぐ高さオフセット (m)
const SPOT_HEIGHT_OFFSET_M: float = 0.05
## 初期スポーンを部屋中心から南側 (+Z) へ寄せる比率 (南壁を避けつつ部屋中央を見渡せる位置)
const SPAWN_BACK_OFFSET_RATIO: float = 0.36
## 最小部屋幅でも部屋中央から離して視界を確保するスポーン後方オフセット下限 (m)
const MIN_SPAWN_BACK_OFFSET_M: float = 0.9
## プレイヤー初期スポーンを床面からわずかに浮かせて床衝突への食い込みを防ぐ高さ (m)
const SPAWN_HEIGHT_M: float = 0.05
## 極小部屋でも床表面の毛配置領域がゼロにならない最小幅 (m)
const MIN_FLOOR_HAIR_EXTENT_M: float = 1.0
## 家具縮小時の水平フットプリント下限 (m。家具の形状が潰れない最小寸法)
const MIN_OBJECT_FOOTPRINT_M: float = 0.5
## 家具中心の配置許容範囲が潰れないための最小クランプ限界 (m)
const MIN_OBJECT_OFFSET_LIMIT_M: float = 0.1
## 家具表面の毛配置範囲が極端に狭まらない最小幅 (m)
const MIN_SURFACE_EXTENT_M: float = 0.3
## ゼロ除算を防ぎつつ表面ごとに正の分配比率を保証する毛重みの下限。降らせる配分 (HairFall) では細い面 (肘掛けの上・袖) の
## 重みが 0.001〜0.01 になるため、それより十分小さくし、下限で細い面の本数が広い面より密にならないようにする (issue #133。
## 0.01 では既定の屋敷のどの面にも約 30 本が配られ、縦の細い面が上を向いた面より密になった)
const MIN_HAIR_WEIGHT: float = 0.0001

## 屋敷 1 階の部屋名プリセット (先頭から順に使用し、9 部屋目以降は連番)
const ROOM_PRESETS: Array[Dictionary] = [
	{"id": &"hall", "name": "玄関ホール"},
	{"id": &"living", "name": "居間"},
	{"id": &"study", "name": "書斎"},
	{"id": &"dining", "name": "食堂"},
	{"id": &"parlor", "name": "応接間"},
	{"id": &"bedroom", "name": "寝室"},
	{"id": &"guest_room", "name": "客間"},
	{"id": &"corridor", "name": "廊下"},
]

## 配置する物のプリセット。
## size は寸法 (m)。既製のモデルで描く物 (MansionWorld が FurnitureModels で置く物) はモデルの実寸、
## それ以外は一般的な標準寸法。weight は面積と布の毛の付きやすさによる分配相対比。
## 床・カーペット・ソファ・家具・住人のスーツ・ニットの全表面種別が揃う順で定義する。
const OBJECT_PRESETS: Array[Dictionary] = [
	{
		"kind": MansionLayoutScript.OBJECT_CARPET,
		"surface_type": MansionLayoutScript.SURFACE_CARPET,
		"size": Vector3(2.4, 0.03, 1.8),
		"weight": 2.2,
	},
	{
		"kind": MansionLayoutScript.OBJECT_SOFA,
		"surface_type": MansionLayoutScript.SURFACE_SOFA,
		"size": Vector3(1.57, 0.8, 0.66),
		"weight": 1.8,
	},
	{
		"kind": MansionLayoutScript.OBJECT_TABLE,
		"surface_type": MansionLayoutScript.SURFACE_FURNITURE,
		"size": Vector3(1.13, 0.8, 0.71),
		"weight": 1.0,
	},
	{
		"kind": MansionLayoutScript.OBJECT_SUIT_RACK,
		"surface_type": MansionLayoutScript.SURFACE_SUIT,
		"size": Vector3(0.75, 1.55, 0.45),
		"weight": 1.3,
	},
	{
		"kind": MansionLayoutScript.OBJECT_KNIT_CHAIR,
		"surface_type": MansionLayoutScript.SURFACE_KNIT,
		"size": Vector3(0.67, 1.06, 0.66),
		"weight": 1.4,
	},
	{
		"kind": MansionLayoutScript.OBJECT_SIDEBOARD,
		"surface_type": MansionLayoutScript.SURFACE_FURNITURE,
		"size": Vector3(1.54, 0.95, 0.59),
		"weight": 1.0,
	},
]

## 部屋内の相対配置スロット (部屋中心からの割合、-0.5..0.5)。
## 4 壁中央のドア開口と南側 (+Z) の初期スポーン位置を避けた 8 位置。
const ROOM_SLOTS: Array[Dictionary] = [
	{"rx": 0.0, "rz": -0.05, "rot": 0.0},
	{"rx": -0.27, "rz": -0.27, "rot": 0.0},
	{"rx": 0.27, "rz": -0.27, "rot": PI},
	{"rx": 0.27, "rz": 0.22, "rot": -PI * 0.5},
	{"rx": -0.27, "rz": 0.22, "rot": PI * 0.5},
	{"rx": -0.28, "rz": -0.04, "rot": PI * 0.5},
	{"rx": 0.28, "rz": -0.04, "rot": -PI * 0.5},
	{"rx": 0.0, "rz": -0.30, "rot": 0.0},
]


## 調整値から屋敷 1 階のレイアウトを組み立てる
static func build_layout(
	raw_tuning: MansionTuning, building_id: StringName = BuildingProgressScript.BUILDING_MANSION
) -> MansionLayout:
	var safe_tuning: MansionTuning = (
		raw_tuning.clamped() if raw_tuning != null else MansionTuningScript.new()
	)
	var layout: MansionLayout = MansionLayoutScript.new()
	layout.tuning = safe_tuning
	layout.building_id = building_id
	_build_rooms(layout, safe_tuning)
	_build_doorway_surfaces(layout)
	var faces: Dictionary = _build_objects_and_surfaces(layout, safe_tuning)
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if surface.surface_type == MansionLayoutScript.SURFACE_FLOOR:
			faces["densities"][surface.surface_id] = HARD_SURFACE_DENSITY
			match building_id:
				&"cat_island": surface.surface_type = MansionLayoutScript.SURFACE_PIER
				&"city": surface.surface_type = MansionLayoutScript.SURFACE_ROAD
	HairFall.assign_weights(layout, _room_budgets(layout), faces["densities"], faces["owners"])
	_build_found_item_spots(layout, safe_tuning)
	_configure_spawn(layout, safe_tuning)
	return layout


## 調整値とレイアウトから、新しい建物の初期進行状態を生成する
static func build_initial_progress(
	layout: MansionLayout,
	tuning: MansionTuning,
) -> BuildingProgress:
	var safe_tuning: MansionTuning = (
		tuning.clamped() if tuning != null else MansionTuningScript.new()
	)
	var progress: BuildingProgress = BuildingProgressScript.new()
	progress.building_id = layout.building_id
	progress.elapsed_seconds = 0.0
	progress.money = 0
	progress.surface_hairs = distribute_hairs(layout, safe_tuning.hair_count)
	progress.hair_stocks = []
	progress.owned_tools = []
	progress.resident_moods = _build_initial_resident_moods(layout)
	progress.found_items = _build_initial_found_items(layout)
	return progress


## 前の屋敷の作りで保存した進行 saved を、今のレイアウトの面・探し物・住人に合わせて直す (所持金・道具・在庫は変えない)。
## 残っていた面は保存した本数を今の最初の本数までに抑えて残し、足りない面はその部屋の残っていた面の残りの割合で最初の本数を
## 減らして足す (掃除し終えた部屋に毛を増やさないため)。面の一覧が今のレイアウトと一致する時は面の毛を変えない。
## 今のレイアウトに無い面・探し物・住人と、重なった 2 件目以降は捨てる。一致している進行に呼んでも変わらない
static func migrate_progress(
	saved: BuildingProgress,
	layout: MansionLayout,
	tuning: MansionTuning,
) -> void:
	var initial: BuildingProgress = build_initial_progress(layout, tuning)
	var kept_surfaces: Dictionary = {}
	for entry: SurfaceHair in saved.surface_hairs:
		if not kept_surfaces.has(entry.surface_id):
			kept_surfaces[entry.surface_id] = entry
	var surfaces_match: bool = saved.surface_hairs.size() == layout.surfaces.size()
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		surfaces_match = surfaces_match and kept_surfaces.has(surface.surface_id)
	if not surfaces_match:
		_migrate_surface_hairs(saved, layout, initial, kept_surfaces)
	_migrate_found_items_and_moods(saved, initial)


## migrate_progress のうち面の毛: 残っていた面は今の最初の本数までに抑え、足りない面は部屋の残りの割合で足す
static func _migrate_surface_hairs(
	saved: BuildingProgress,
	layout: MansionLayout,
	initial: BuildingProgress,
	kept_surfaces: Dictionary,
) -> void:
	var room_remaining: Dictionary = {}
	var room_initial: Dictionary = {}
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if not kept_surfaces.has(surface.surface_id):
			continue
		var start: SurfaceHair = initial.find_surface_hair(surface.surface_id)
		var entry: SurfaceHair = kept_surfaces[surface.surface_id]
		for color_key: Variant in entry.hair_counts.keys():
			entry.hair_counts[color_key] = mini(
				entry.count_for_color(color_key), start.count_for_color(color_key)
			)
		room_remaining[surface.room_id] = (
			int(room_remaining.get(surface.room_id, 0)) + entry.total_count()
		)
		room_initial[surface.room_id] = (
			int(room_initial.get(surface.room_id, 0)) + start.total_count()
		)
	var surfaces: Array[SurfaceHair] = []
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if kept_surfaces.has(surface.surface_id):
			surfaces.append(kept_surfaces[surface.surface_id])
			continue
		var added: SurfaceHair = initial.find_surface_hair(surface.surface_id)
		var start_total: int = int(room_initial.get(surface.room_id, 0))
		if start_total > 0:
			var left: int = int(room_remaining[surface.room_id])
			for color_key: Variant in added.hair_counts.keys():
				added.hair_counts[color_key] = added.count_for_color(color_key) * left / start_total
		surfaces.append(added)
	saved.surface_hairs = surfaces


## migrate_progress のうち探し物と住人: 今の屋敷にある物は保存した状態を、無かった物は最初の状態を使う
static func _migrate_found_items_and_moods(
	saved: BuildingProgress, initial: BuildingProgress
) -> void:
	var kept_items: Dictionary = {}
	for item: FoundItemProgress in saved.found_items:
		if not kept_items.has(item.found_item_id):
			kept_items[item.found_item_id] = item
	var items: Array[FoundItemProgress] = []
	for item: FoundItemProgress in initial.found_items:
		items.append(kept_items.get(item.found_item_id, item))
	saved.found_items = items

	var moods: Dictionary = {}
	for resident_key: Variant in initial.resident_moods.keys():
		moods[resident_key] = saved.resident_moods.get(
			resident_key, initial.resident_moods[resident_key]
		)
	saved.resident_moods = moods


## 部屋グリッドと隣接ドア開口および床表面を組み立てる
static func _build_rooms(layout: MansionLayout, tuning: MansionTuning) -> void:
	var room_total: int = tuning.room_count
	var grid_columns: int = maxi(1, ceili(sqrt(float(room_total))))
	var room_width: float = tuning.room_size_m
	var grid_cells: Dictionary = {}

	for room_idx: int in range(room_total):
		grid_cells[Vector2i(room_idx % grid_columns, room_idx / grid_columns)] = room_idx

	for room_idx: int in range(room_total):
		var grid_x: int = room_idx % grid_columns
		var grid_z: int = room_idx / grid_columns
		var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
		if room_idx < ROOM_PRESETS.size():
			room.room_id = ROOM_PRESETS[room_idx]["id"]
			room.display_name = ROOM_PRESETS[room_idx]["name"]
		else:
			room.room_id = StringName("room_%d" % room_idx)
			room.display_name = "部屋 %d" % (room_idx + 1)
		match layout.building_id:
			&"hotel": room.display_name = "ホテル %d 号室" % (101 + room_idx)
			&"cat_island": room.display_name = "猫島 第 %d 桟橋" % (1 + room_idx)
			&"city": room.display_name = "中央通り %d 丁目" % (1 + room_idx)
		room.grid_x = grid_x
		room.grid_z = grid_z
		room.center = Vector3(float(grid_x) * room_width, 0.0, -float(grid_z) * room_width)
		room.size = Vector3(room_width, MansionLayoutScript.CEILING_HEIGHT_M, room_width)
		room.open_north = grid_cells.has(Vector2i(grid_x, grid_z + 1))
		room.open_south = grid_cells.has(Vector2i(grid_x, grid_z - 1))
		room.open_east = grid_cells.has(Vector2i(grid_x + 1, grid_z))
		room.open_west = grid_cells.has(Vector2i(grid_x - 1, grid_z))
		layout.rooms.append(room)

		var floor_surface: MansionLayout.SurfaceDef = MansionLayoutScript.SurfaceDef.new()
		floor_surface.surface_id = StringName("%s_floor" % String(room.room_id))
		floor_surface.room_id = room.room_id
		floor_surface.surface_type = MansionLayoutScript.SURFACE_FLOOR
		floor_surface.center = Vector3(room.center.x, 0.0, room.center.z)
		floor_surface.extents = Vector2(
			maxf(MIN_FLOOR_HAIR_EXTENT_M, room_width - 2.0 * MansionWorld.WALL_THICKNESS_M),
			maxf(MIN_FLOOR_HAIR_EXTENT_M, room_width - 2.0 * MansionWorld.WALL_THICKNESS_M),
		)
		layout.surfaces.append(floor_surface)


## 隣り合う部屋の間の扉の開口の床 (2 部屋の床の面の間に空く、壁の厚み 2 枚分の帯のうち扉の幅の所) を床の面として登録する。
## 面は北か東の扉を持つ部屋に属し、id は「<その部屋の id>_<隣の部屋の id>_doorway」
static func _build_doorway_surfaces(layout: MansionLayout) -> void:
	var rooms_by_cell: Dictionary = {}
	for room: MansionLayout.RoomDef in layout.rooms:
		rooms_by_cell[Vector2i(room.grid_x, room.grid_z)] = room
	for room: MansionLayout.RoomDef in layout.rooms:
		var gap: float = 2.0 * MansionWorld.WALL_THICKNESS_M
		if room.open_north:
			_add_doorway_surface(
				layout, room, rooms_by_cell[Vector2i(room.grid_x, room.grid_z + 1)],
				Vector3(0.0, 0.0, -room.size.z * 0.5),
				Vector2(MansionWorld.door_opening_width(room.size.x), gap),
			)
		if room.open_east:
			_add_doorway_surface(
				layout, room, rooms_by_cell[Vector2i(room.grid_x + 1, room.grid_z)],
				Vector3(room.size.x * 0.5, 0.0, 0.0),
				Vector2(gap, MansionWorld.door_opening_width(room.size.z)),
			)


## 部屋 room と隣の部屋 neighbor の間の開口の床の面 (room の中心から offset の所、全幅 extents) を登録する
static func _add_doorway_surface(
	layout: MansionLayout,
	room: MansionLayout.RoomDef,
	neighbor: MansionLayout.RoomDef,
	offset: Vector3,
	extents: Vector2,
) -> void:
	var surface: MansionLayout.SurfaceDef = MansionLayoutScript.SurfaceDef.new()
	surface.surface_id = StringName(
		"%s_%s_%s" % [String(room.room_id), String(neighbor.room_id), DOORWAY_SURFACE_SUFFIX]
	)
	surface.room_id = room.room_id
	surface.surface_type = MansionLayoutScript.SURFACE_FLOOR
	surface.center = Vector3(room.center.x, 0.0, room.center.z) + offset
	surface.extents = extents
	layout.surfaces.append(surface)


## 部屋ごとの毛の重みの合計 (room_id -> float)。床の FLOOR_HAIR_WEIGHT と、部屋に置いた物の種類の weight の合計
static func _room_budgets(layout: MansionLayout) -> Dictionary:
	var budgets: Dictionary = {}
	for room: MansionLayout.RoomDef in layout.rooms:
		budgets[room.room_id] = FLOOR_HAIR_WEIGHT
	for obj: MansionLayout.ObjectDef in layout.objects:
		var weight: float = float(preset_for_kind(obj.object_kind)["weight"])
		budgets[obj.room_id] = float(budgets[obj.room_id]) + weight
	return budgets


## 物の種類 object_kind の OBJECT_PRESETS の要素 (無ければ空の辞書)
static func preset_for_kind(object_kind: StringName) -> Dictionary:
	for preset: Dictionary in OBJECT_PRESETS:
		if preset["kind"] == object_kind:
			return preset
	return {}


## 物を各部屋へ決定論的に配置し、それぞれの毛の面を登録する。
## 戻り値は {"densities": 物の面 id -> 面積あたりの付きやすさ, "owners": 物の面 id -> 面を持つ物 (ObjectDef)}
static func _build_objects_and_surfaces(layout: MansionLayout, tuning: MansionTuning) -> Dictionary:
	var faces: Dictionary = {"densities": {}, "owners": {}}
	var room_count: int = layout.rooms.size()
	if room_count == 0 or tuning.object_count <= 0:
		return faces
	var per_room_counts: Array[int] = []
	per_room_counts.resize(room_count)
	per_room_counts.fill(0)

	for obj_idx: int in range(tuning.object_count):
		var room_idx: int = obj_idx % room_count
		var room: MansionLayout.RoomDef = layout.rooms[room_idx]
		var local_idx: int = per_room_counts[room_idx]
		per_room_counts[room_idx] = local_idx + 1

		var preset: Dictionary = OBJECT_PRESETS[(local_idx + room_idx) % OBJECT_PRESETS.size()]
		var obj: MansionLayout.ObjectDef = MansionLayoutScript.ObjectDef.new()
		obj.object_id = StringName("obj_%d_%s" % [obj_idx, String(preset["kind"])])
		obj.room_id = room.room_id
		obj.object_kind = preset["kind"]
		obj.surface_type = preset["surface_type"]
		if layout.building_id == &"hotel" and obj.object_kind == MansionLayoutScript.OBJECT_TABLE:
			obj.surface_type = MansionLayoutScript.SURFACE_LINEN
		var raw_size: Vector3 = preset["size"]
		var fit_scale: float = minf(
			1.0,
			maxf(MIN_OBJECT_FOOTPRINT_M, room.size.x * OBJECT_MAX_FOOTPRINT_RATIO)
			/ maxf(raw_size.x, raw_size.z),
		)
		obj.size = Vector3(raw_size.x * fit_scale, raw_size.y, raw_size.z * fit_scale)

		var slot: Dictionary = ROOM_SLOTS[local_idx % ROOM_SLOTS.size()]
		if (room_idx == 0 and local_idx < OBJECT_PRESETS.size()
			and obj.object_kind == MansionLayoutScript.OBJECT_TABLE):
			# 壁掛けの前に立てるよう、机は部屋の入口側へ置く。
			slot = ROOM_SLOTS[3]
		obj.wall_mounted = (
			room_idx == 0 and local_idx < OBJECT_PRESETS.size()
			and obj.object_kind == MansionLayoutScript.OBJECT_SUIT_RACK
		)
		var rot_y: float = 0.0 if obj.wall_mounted else float(slot["rot"])
		var abs_cos: float = absf(cos(rot_y))
		var abs_sin: float = absf(sin(rot_y))
		var rotated_size_x: float = abs_cos * obj.size.x + abs_sin * obj.size.z
		var rotated_size_z: float = abs_sin * obj.size.x + abs_cos * obj.size.z
		var ring: int = local_idx / ROOM_SLOTS.size()
		var ring_shrink: float = pow(RING_SHRINK_FACTOR, float(ring))
		var offset_x: float = float(slot["rx"]) * room.size.x * ring_shrink
		var offset_z: float = float(slot["rz"]) * room.size.z * ring_shrink
		if ring > 0:
			offset_x += RING_STAGGER_X_M if (ring % 2 == 1) else -RING_STAGGER_X_M
			offset_z += RING_STAGGER_Z_M if ((local_idx % 2) == 0) else -RING_STAGGER_Z_M
		var limit_x: float = maxf(
			MIN_OBJECT_OFFSET_LIMIT_M,
			room.size.x * 0.5 - maxf(MIN_WALL_MARGIN_M, rotated_size_x * 0.5 + WALL_CLEARANCE_M),
		)
		var limit_z: float = maxf(
			MIN_OBJECT_OFFSET_LIMIT_M,
			room.size.z * 0.5 - maxf(MIN_WALL_MARGIN_M, rotated_size_z * 0.5 + WALL_CLEARANCE_M),
		)
		if obj.wall_mounted:
			# 北の扉の右側で、入口から前身頃が見え、手前に立てる高さに掛ける。
			offset_z = -limit_z
		offset_x = clampf(offset_x, -limit_x, limit_x)
		offset_z = clampf(offset_z, -limit_z, limit_z)
		if obj.object_kind != MansionLayoutScript.OBJECT_CARPET:
			var clear_offset: Vector2 = _keep_clear_of_open_doors(
				room,
				Vector2(offset_x, offset_z),
				rotated_size_x * 0.5,
				rotated_size_z * 0.5,
				limit_x,
				limit_z,
			)
			offset_x = clear_offset.x
			offset_z = clear_offset.y

		obj.position = Vector3(room.center.x + offset_x, 0.0, room.center.z + offset_z)
		if obj.wall_mounted:
			obj.position.y += JACKET_WALL_LIFT_M
		obj.rotation_y = rot_y
		layout.objects.append(obj)
		_add_object_surfaces(layout, room, obj, float(preset["weight"]), faces)
	return faces


## 物 obj の毛が付く面 (object_local_faces のうち、壁に向いた面・壁に掛けた物の後ろ向きの面と台を除く面) を layout に登録し、
## faces の "densities" に面積あたりの付きやすさ (面の素材。物の種類の weight か、金属の台なら HARD_SURFACE_DENSITY) を、
## "owners" に物を記録する
static func _add_object_surfaces(
	layout: MansionLayout,
	room: MansionLayout.RoomDef,
	obj: MansionLayout.ObjectDef,
	object_weight: float,
	faces: Dictionary,
) -> void:
	var object_basis: Basis = Basis(Vector3.UP, obj.rotation_y)
	var primary: bool = true
	for local_face: Dictionary in object_local_faces(obj.object_kind, obj.size):
		var surface: MansionLayout.SurfaceDef = MansionLayoutScript.SurfaceDef.new()
		surface.surface_id = object_face_surface_id(obj.object_id, local_face["name"])
		surface.room_id = room.room_id
		surface.surface_type = local_face.get("type", obj.surface_type)
		surface.center = obj.position + object_basis * (local_face["center"] as Vector3)
		surface.basis = object_basis * (local_face["basis"] as Basis)
		surface.extents = (local_face["size"] as Vector2) * SURFACE_HAIR_EXTENT_RATIO
		if primary:
			# 主な面 (座面・天面・前身頃) は、狭い部屋で物が縮んでも毛を散らす幅が残るよう下限を付ける。
			# ほかの面は肘掛けの上のように細い面があり、下限で広げると物の外に毛が浮くため付けない
			surface.extents = surface.extents.max(Vector2.ONE * MIN_SURFACE_EXTENT_M)
		elif (
			ObjectFaceRules.faces_wall(room, surface)
			or (obj.wall_mounted and (
				(local_face["basis"] as Basis).y.z < -0.5 or local_face["name"] == &"base_top"
			))
		):
			# 壁に掛けた物の後ろ向きの面は、壁との間が空いていても見えず手が届かない。壁に掛けた物には台が無い
			continue
		primary = false
		faces["densities"][surface.surface_id] = (
			HARD_SURFACE_DENSITY if local_face.has("type") else object_weight
		)
		faces["owners"][surface.surface_id] = obj
		layout.surfaces.append(surface)


## 衝突あり家具がいずれかの開口ドア正面通路と重なっているか判定する
static func _blocks_open_door_corridor(
	room: MansionLayout.RoomDef,
	pos: Vector2,
	half_x: float,
	half_z: float,
) -> bool:
	var half_room_x: float = room.size.x * 0.5
	var half_room_z: float = room.size.z * 0.5
	var clear_x: float = DOOR_CORRIDOR_HALF_WIDTH_M + half_x
	var clear_z: float = DOOR_CORRIDOR_HALF_WIDTH_M + half_z
	if room.open_north and pos.y - half_z < -half_room_z + DOOR_CORRIDOR_DEPTH_M:
		if absf(pos.x) < clear_x:
			return true
	if room.open_south and pos.y + half_z > half_room_z - DOOR_CORRIDOR_DEPTH_M:
		if absf(pos.x) < clear_x:
			return true
	if room.open_east and pos.x + half_x > half_room_x - DOOR_CORRIDOR_DEPTH_M:
		if absf(pos.y) < clear_z:
			return true
	if room.open_west and pos.x - half_x < -half_room_x + DOOR_CORRIDOR_DEPTH_M:
		if absf(pos.y) < clear_z:
			return true
	return false


## 衝突あり家具が全方向の開口ドア正面通路を同時に塞がない最も近い壁内位置へ補正する
static func _keep_clear_of_open_doors(
	room: MansionLayout.RoomDef,
	offset: Vector2,
	half_x: float,
	half_z: float,
	limit_x: float,
	limit_z: float,
) -> Vector2:
	if not _blocks_open_door_corridor(room, offset, half_x, half_z):
		return offset
	var half_room_x: float = room.size.x * 0.5
	var half_room_z: float = room.size.z * 0.5
	var clear_x: float = DOOR_CORRIDOR_HALF_WIDTH_M + half_x + DOOR_CLEARANCE_EPSILON_M
	var clear_z: float = DOOR_CORRIDOR_HALF_WIDTH_M + half_z + DOOR_CLEARANCE_EPSILON_M
	var depth_x: float = half_room_x - DOOR_CORRIDOR_DEPTH_M - half_x - DOOR_CLEARANCE_EPSILON_M
	var depth_z: float = half_room_z - DOOR_CORRIDOR_DEPTH_M - half_z - DOOR_CLEARANCE_EPSILON_M
	var x_candidates: Array[float] = [
		offset.x, 0.0, clear_x, -clear_x, depth_x, -depth_x, limit_x, -limit_x,
	]
	var y_candidates: Array[float] = [
		offset.y, 0.0, clear_z, -clear_z, depth_z, -depth_z, limit_z, -limit_z,
	]
	var best_pos: Vector2 = Vector2.ZERO
	var best_dist_sq: float = INF
	for raw_x: float in x_candidates:
		var cx: float = clampf(raw_x, -limit_x, limit_x)
		for raw_y: float in y_candidates:
			var candidate: Vector2 = Vector2(cx, clampf(raw_y, -limit_z, limit_z))
			if _blocks_open_door_corridor(room, candidate, half_x, half_z):
				continue
			var dist_sq: float = candidate.distance_squared_to(offset)
			if dist_sq < best_dist_sq:
				best_dist_sq = dist_sq
				best_pos = candidate
	return best_pos


## 調整値で指定された数だけ、探し物の置き場所を決定論的に割り当てる
static func _build_found_item_spots(layout: MansionLayout, tuning: MansionTuning) -> void:
	if layout.surfaces.is_empty() or tuning.found_item_count <= 0:
		return
	# 探し物は物ごとの主な面 (座面・天面・前身頃) に埋める。背面や肘掛けの上には埋めない
	var candidate_surfaces: Array[MansionLayout.SurfaceDef] = []
	for obj: MansionLayout.ObjectDef in layout.objects:
		candidate_surfaces.append(layout.find_surface(object_surface_id(obj.object_id)))
	if candidate_surfaces.is_empty():
		candidate_surfaces = layout.surfaces
	# 持ち主は、埋める部屋の次の部屋の住人にする。埋めた部屋の住人にすると、取ったその場で返し終わり、返しに歩くことが無い
	var owner_room_ids: Dictionary = {}
	for room_idx: int in range(layout.rooms.size()):
		owner_room_ids[layout.rooms[room_idx].room_id] = (
			layout.rooms[(room_idx + 1) % layout.rooms.size()].room_id
		)

	for spot_idx: int in range(tuning.found_item_count):
		var surface: MansionLayout.SurfaceDef = (
			candidate_surfaces[spot_idx % candidate_surfaces.size()]
		)
		var spot: MansionLayout.FoundItemSpotDef = MansionLayoutScript.FoundItemSpotDef.new()
		spot.found_item_id = StringName("found_item_%d" % spot_idx)
		spot.room_id = surface.room_id
		spot.owner_room_id = owner_room_ids[surface.room_id]
		spot.surface_id = surface.surface_id
		var angle_rad: float = float(spot_idx) * GOLDEN_ANGLE_RAD
		var radius_scale: float = (
			SPOT_RADIUS_FIRST_PASS
			if spot_idx < candidate_surfaces.size()
			else SPOT_RADIUS_OVERFLOW
		)
		spot.position = surface.frame() * Vector3(
			cos(angle_rad) * surface.extents.x * radius_scale,
			SPOT_HEIGHT_OFFSET_M,
			sin(angle_rad) * surface.extents.y * radius_scale,
		)
		layout.found_item_spots.append(spot)


## 一人称プレイヤーの初期スポーン位置を部屋 0 の南側寄りに設定し、部屋中央へ向ける
static func _configure_spawn(layout: MansionLayout, tuning: MansionTuning) -> void:
	if layout.rooms.is_empty():
		layout.spawn_position = Vector3.ZERO
		layout.spawn_yaw = 0.0
		return
	var first_room: MansionLayout.RoomDef = layout.rooms[0]
	layout.spawn_position = Vector3(
		first_room.center.x,
		SPAWN_HEIGHT_M,
		first_room.center.z
		+ maxf(MIN_SPAWN_BACK_OFFSET_M, tuning.room_size_m * SPAWN_BACK_OFFSET_RATIO),
	)
	layout.spawn_yaw = 0.0


## 全表面へ毛を厳密に total_hair_count 本だけ決定論的に分配する
static func distribute_hairs(
	layout: MansionLayout,
	total_hair_count: int,
) -> Array[SurfaceHair]:
	var result: Array[SurfaceHair] = []
	if layout.surfaces.is_empty():
		return result
	var safe_total: int = maxi(0, total_hair_count)
	var total_weight: float = 0.0
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		total_weight += maxf(MIN_HAIR_WEIGHT, surface.hair_weight)

	var allocated: Array[int] = []
	allocated.resize(layout.surfaces.size())
	var assigned_sum: int = 0
	for surface_idx: int in range(layout.surfaces.size()):
		var share: int = int(
			floor(
				float(safe_total)
				* (maxf(MIN_HAIR_WEIGHT, layout.surfaces[surface_idx].hair_weight) / total_weight)
			)
		)
		allocated[surface_idx] = share
		assigned_sum += share

	var remainder: int = safe_total - assigned_sum
	var cursor: int = 0
	while remainder > 0:
		allocated[cursor % allocated.size()] += 1
		remainder -= 1
		cursor += 1

	for surface_idx: int in range(layout.surfaces.size()):
		var entry: SurfaceHair = SurfaceHairScript.new()
		entry.surface_id = layout.surfaces[surface_idx].surface_id
		entry.hair_counts = _split_by_color(allocated[surface_idx], surface_idx)
		result.append(entry)
	return result


## 1 面の本数を 3 色 (白・黒・三毛) に合計一致で分ける
static func _split_by_color(surface_total: int, surface_index: int) -> Dictionary:
	var white_count: int = 0
	var black_count: int = 0
	var calico_count: int = 0
	if surface_total > 0:
		var color_pattern: int = surface_index % 3
		if color_pattern == 0:
			white_count = int(floor(float(surface_total) * PRIMARY_COLOR_RATIO_STANDARD))
			black_count = int(floor(float(surface_total) * SECONDARY_COLOR_RATIO_STANDARD))
			calico_count = surface_total - white_count - black_count
		elif color_pattern == 1:
			black_count = int(floor(float(surface_total) * PRIMARY_COLOR_RATIO_STANDARD))
			calico_count = int(floor(float(surface_total) * SECONDARY_COLOR_RATIO_STANDARD))
			white_count = surface_total - black_count - calico_count
		else:
			calico_count = int(floor(float(surface_total) * PRIMARY_COLOR_RATIO_CALICO))
			white_count = int(floor(float(surface_total) * SECONDARY_COLOR_RATIO_CALICO))
			black_count = surface_total - calico_count - white_count
	return {
		SurfaceHairScript.COLOR_WHITE: white_count,
		SurfaceHairScript.COLOR_BLACK: black_count,
		SurfaceHairScript.COLOR_CALICO: calico_count,
	}


## 部屋 id から対応する住人 id を生成する (進行生成とレイアウト照合の単一情報源)
static func resident_id_for_room(room_id: StringName) -> StringName:
	return StringName("resident_%s" % String(room_id))


## 物の毛が乗る表面の id を返す (物の id から決まる)
static func object_surface_id(object_id: StringName) -> StringName:
	return StringName("%s_surface" % String(object_id))


## 物の face_name の面の表面の id を返す。主な面 (face_name が空) は object_surface_id と同じ id にし、
## 面が 1 つだった頃の保存データの面の id と変わらないようにする
static func object_face_surface_id(object_id: StringName, face_name: StringName) -> StringName:
	if face_name.is_empty():
		return object_surface_id(object_id)
	return StringName("%s_%s" % [String(object_surface_id(object_id)), String(face_name)])


## 物の種別と大きさから、毛が乗る面の一覧を物の局所座標 (底面中心が原点・回転前・前が +Z) で返す。先頭が主な面
## (object_surface_local_face)。要素は object_surface_local_face の戻り値の形で、金属の台の上の面だけ "type" (面の種類) を持つ。
## 壁に向いた面・壁に掛けた物の後ろ向きの面と台を除くのは呼び出し側 (_add_object_surfaces)
static func object_local_faces(object_kind: StringName, object_size: Vector3) -> Array[Dictionary]:
	var faces: Array[Dictionary] = [object_surface_local_face(object_kind, object_size)]
	for spec: Dictionary in _extra_face_specs(object_kind, object_size):
		faces.append(_face_from_corners(spec, object_size))
	if object_kind == MansionLayoutScript.OBJECT_SUIT_RACK:
		# 床に置くスーツ掛けの金属の台の上面 (MansionWorld の Base)。毛を受ける硬い面で、柱の所も含めた全面
		faces.append({
			"name": &"base_top",
			"type": MansionLayoutScript.SURFACE_FURNITURE,
			"center": Vector3(0.0, SUIT_RACK_BASE_HEIGHT_M, 0.0),
			"basis": Basis.IDENTITY,
			"size": Vector2(object_size.x, object_size.z * SUIT_RACK_BASE_DEPTH_RATIO),
		})
	return faces


## 物の主な面 (座面・天面・前身頃) を、物の局所座標 (底面中心が原点・回転前) で返す。
## 戻り値は {"name": 面の名前 (主な面は空), "center": 面の中心 Vector3, "basis": 面の向き Basis (局所 +Y が法線),
## "size": 面の全幅 Vector2}。
## 面の位置は MansionWorld が描くメッシュの面そのもの (上の比率の定数を両方が使う)
static func object_surface_local_face(object_kind: StringName, object_size: Vector3) -> Dictionary:
	var width: float = object_size.x
	var height: float = object_size.y
	var depth: float = object_size.z
	if object_kind == MansionLayoutScript.OBJECT_SOFA:
		# 座面のうち、左右の肘掛けの内側と背もたれの前端より手前
		var inner_half_x: float = (SOFA_ARM_OFFSET_RATIO - SOFA_ARM_WIDTH_RATIO * 0.5) * width
		var back_front_z: float = (
			(SOFA_BACKREST_OFFSET_RATIO + SOFA_BACKREST_DEPTH_RATIO * 0.5) * depth
		)
		return {
			"name": &"",
			"center": Vector3(
				0.0, height * SOFA_SEAT_HEIGHT_RATIO, (back_front_z + depth * 0.5) * 0.5
			),
			"basis": Basis.IDENTITY,
			"size": Vector2(inner_half_x * 2.0, depth * 0.5 - back_front_z),
		}
	if object_kind == MansionLayoutScript.OBJECT_SUIT_RACK:
		# 上着の前身頃 (物の前 +Z を向く縦の面)
		var jacket_size: Vector3 = SUIT_JACKET_SIZE_RATIO * object_size
		return {
			"name": &"",
			"center": SUIT_JACKET_CENTER_RATIO * object_size + Vector3(0.0, 0.0, jacket_size.z * 0.5),
			"basis": FRONT_FACING_BASIS,
			"size": Vector2(jacket_size.x, jacket_size.y),
		}
	if object_kind == MansionLayoutScript.OBJECT_KNIT_CHAIR:
		# 掛けたニットの上面のうち、背もたれの前端より手前
		var throw_center: Vector3 = KNIT_THROW_CENTER_RATIO * object_size
		var throw_size: Vector3 = KNIT_THROW_SIZE_RATIO * object_size
		var back_front_z: float = (
			CHAIR_BACK_CENTER_RATIO.z * depth + CHAIR_BACK_SIZE_RATIO.z * depth * 0.5
		)
		var throw_front_z: float = throw_center.z + throw_size.z * 0.5
		return {
			"name": &"",
			"center": Vector3(
				0.0, throw_center.y + throw_size.y * 0.5, (back_front_z + throw_front_z) * 0.5
			),
			"basis": Basis.IDENTITY,
			"size": Vector2(throw_size.x, throw_front_z - back_front_z),
		}
	return {
		"name": &"",
		"center": Vector3(0.0, height, 0.0),
		"basis": Basis.IDENTITY,
		"size": Vector2(width, depth),
	}


## 物の主な面以外の面 (背もたれ・肘掛けの上・側面・前の面・背面) の、_face_from_corners が読む形の一覧。
## 既製のモデルの面は ObjectFaceRules.measured_extra_specs、箱の物は SOLID_BOX_RATIOS、
## MansionWorld が描く自作の形 (ニットの垂れ・上着の袖と背・テーブルの天板) に合わせる面は形の比率の定数から作る
static func _extra_face_specs(object_kind: StringName, object_size: Vector3) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	specs.assign(ObjectFaceRules.measured_extra_specs(object_kind))
	if SOLID_BOX_RATIOS.has(object_kind):
		var box: Array = SOLID_BOX_RATIOS[object_kind]
		var box_min: Vector3 = box[0]
		specs.append_array(_box_side_specs(
			Vector3(box_min.x, maxf(box_min.y, SOLID_FACE_BOTTOM_RATIO), box_min.z), box[1]
		))
	if object_kind == MansionLayoutScript.OBJECT_KNIT_CHAIR:
		# 座面の前の縁から垂らしたニット (MansionWorld の KnitDrape) の前の面。
		# 垂れの厚みは掛け布の厚み (高さの比率) と同じ長さで、奥行の比率に直して足す
		var front_z: float = (
			KNIT_THROW_CENTER_RATIO.z + KNIT_THROW_SIZE_RATIO.z * 0.5
			+ KNIT_THROW_SIZE_RATIO.y * object_size.y / object_size.z
		)
		var top_y: float = KNIT_THROW_CENTER_RATIO.y + KNIT_THROW_SIZE_RATIO.y * 0.5
		var half_x: float = KNIT_THROW_SIZE_RATIO.x * 0.5
		specs.append(ObjectFaceRules.rect_spec(
			&"front",
			Vector3(-half_x, top_y - KNIT_DRAPE_LENGTH_RATIO, front_z),
			Vector3(half_x, top_y - KNIT_DRAPE_LENGTH_RATIO, front_z),
			Vector3(-half_x, top_y, front_z),
			Vector3.BACK,
		))
	elif object_kind == MansionLayoutScript.OBJECT_SUIT_RACK:
		specs.append_array(_suit_extra_face_specs(object_size))
	elif object_kind == MansionLayoutScript.OBJECT_TABLE:
		# 天板 (MansionWorld の TableTop。厚み TABLE_TOP_THICKNESS_M) の前後左右の縁
		var bottom_y: float = 1.0 - TABLE_TOP_THICKNESS_M / object_size.y
		specs.append_array(_box_side_specs(Vector3(-0.5, bottom_y, -0.5), Vector3(0.5, 1.0, 0.5)))
	return specs


## スーツ掛けの上着の背と、左右の袖 (MansionWorld の SleeveLeft / SleeveRight) の前と外側の面
static func _suit_extra_face_specs(object_size: Vector3) -> Array[Dictionary]:
	var jacket_size: Vector3 = SUIT_JACKET_SIZE_RATIO
	var jacket_bottom: float = SUIT_JACKET_CENTER_RATIO.y - jacket_size.y * 0.5
	var jacket_top: float = SUIT_JACKET_CENTER_RATIO.y + jacket_size.y * 0.5
	var specs: Array[Dictionary] = [
		ObjectFaceRules.rect_spec(
			&"back",
			Vector3(-jacket_size.x * 0.5, jacket_bottom, -jacket_size.z * 0.5),
			Vector3(jacket_size.x * 0.5, jacket_bottom, -jacket_size.z * 0.5),
			Vector3(-jacket_size.x * 0.5, jacket_top, -jacket_size.z * 0.5),
			Vector3.FORWARD,
		),
	]
	var sleeve_width: float = SUIT_SLEEVE_WIDTH_M / object_size.x
	var sleeve_center_y: float = SUIT_JACKET_CENTER_RATIO.y + jacket_size.y * SUIT_SLEEVE_LIFT_RATIO
	var sleeve_half_y: float = jacket_size.y * SUIT_SLEEVE_LENGTH_RATIO * 0.5
	var sleeve_half_z: float = jacket_size.z * SUIT_SLEEVE_DEPTH_RATIO * 0.5
	for side: float in [-1.0, 1.0]:
		var inner_x: float = side * jacket_size.x * 0.5
		var outer_x: float = side * (jacket_size.x * 0.5 + sleeve_width)
		var prefix: String = "sleeve_left" if side < 0.0 else "sleeve_right"
		specs.append(ObjectFaceRules.rect_spec(
			StringName(prefix + "_front"),
			Vector3(inner_x, sleeve_center_y - sleeve_half_y, sleeve_half_z),
			Vector3(outer_x, sleeve_center_y - sleeve_half_y, sleeve_half_z),
			Vector3(inner_x, sleeve_center_y + sleeve_half_y, sleeve_half_z),
			Vector3.BACK,
		))
		specs.append(ObjectFaceRules.rect_spec(
			StringName(prefix + "_outer"),
			Vector3(outer_x, sleeve_center_y - sleeve_half_y, -sleeve_half_z),
			Vector3(outer_x, sleeve_center_y - sleeve_half_y, sleeve_half_z),
			Vector3(outer_x, sleeve_center_y + sleeve_half_y, -sleeve_half_z),
			Vector3(side, 0.0, 0.0),
		))
	return specs


## 比率の箱 (最小の角 low・最大の角 high) の前・背・左・右の 4 つの縦の面の、_face_from_corners が読む形の一覧
static func _box_side_specs(low: Vector3, high: Vector3) -> Array[Dictionary]:
	return [
		ObjectFaceRules.rect_spec(&"front", Vector3(low.x, low.y, high.z),
			Vector3(high.x, low.y, high.z), Vector3(low.x, high.y, high.z), Vector3.BACK),
		ObjectFaceRules.rect_spec(&"back", Vector3(low.x, low.y, low.z),
			Vector3(high.x, low.y, low.z), Vector3(low.x, high.y, low.z), Vector3.FORWARD),
		ObjectFaceRules.rect_spec(&"side_left", Vector3(low.x, low.y, low.z),
			Vector3(low.x, low.y, high.z), Vector3(low.x, high.y, low.z), Vector3.LEFT),
		ObjectFaceRules.rect_spec(&"side_right", Vector3(high.x, low.y, low.z),
			Vector3(high.x, low.y, high.z), Vector3(high.x, high.y, low.z), Vector3.RIGHT),
	]


## 比率の長方形の面 spec を、大きさ object_size の物の局所座標の面 (object_local_faces の要素の形) にする。
## 面の局所 X / Z は 2 辺の向き、局所 +Y は spec の "out" の側を向く法線
static func _face_from_corners(spec: Dictionary, object_size: Vector3) -> Dictionary:
	var corners: Array = spec["corners"]
	var corner: Vector3 = (corners[0] as Vector3) * object_size
	var edge_a: Vector3 = (corners[1] as Vector3) * object_size - corner
	var edge_b: Vector3 = (corners[2] as Vector3) * object_size - corner
	var axis_x: Vector3 = edge_a.normalized()
	var axis_z: Vector3 = edge_b.normalized()
	var normal: Vector3 = axis_z.cross(axis_x)
	if normal.dot(spec["out"]) < 0.0:
		axis_x = -axis_x
		normal = -normal
	return {
		"name": spec["name"],
		"center": corner + edge_a * 0.5 + edge_b * 0.5,
		"basis": Basis(axis_x, normal, axis_z),
		"size": Vector2(edge_a.length(), edge_b.length()),
	}


## 各部屋に対応する住人の初期機嫌辞書を生成する
static func _build_initial_resident_moods(layout: MansionLayout) -> Dictionary:
	var moods: Dictionary = {}
	for room: MansionLayout.RoomDef in layout.rooms:
		moods[resident_id_for_room(room.room_id)] = INITIAL_RESIDENT_MOOD
	return moods


## 探し物の置き場所ごとに対応する初期進捗 (HIDDEN) を生成する
static func _build_initial_found_items(layout: MansionLayout) -> Array[FoundItemProgress]:
	var items: Array[FoundItemProgress] = []
	for spot: MansionLayout.FoundItemSpotDef in layout.found_item_spots:
		var progress: FoundItemProgress = FoundItemProgressScript.new()
		progress.found_item_id = spot.found_item_id
		progress.condition = FoundItemProgressScript.Condition.HIDDEN
		progress.is_returned = false
		items.append(progress)
	return items
