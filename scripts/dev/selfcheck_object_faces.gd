extends RefCounted
## 物の毛が付く面 (座面・天面のほか、背もたれの前と後ろ・肘掛け・側面・前の面) と、屋敷に置く物の種類の検証スイート
## (scripts/dev/selfcheck.gd から呼ぶ)。

## 屋敷レイアウト型スクリプト
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 屋敷ビルダーロジックスクリプト
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 物の毛の面の決まり (上を向いた面か・壁に向いた面か)
const ObjectFaceRules := preload("res://scripts/mansion/object_face_rules.gd")
## 開発者向け調整値データ型スクリプト
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")
## 保存データ型スクリプト
const SaveDataScript := preload("res://scripts/data/save_data.gd")
## JSON 保存ストレージスクリプト
const SaveStorageScript := preload("res://scripts/state/save_storage.gd")
## 状態管理 autoload スクリプト
const GameStateScript := preload("res://scripts/state/game_state.gd")
## selfcheck が使う一時セーブファイルパス
const TEST_SAVE_PATH: String = "user://selfcheck_object_faces_save_data.json"
## 面が 1 つの物の頃から背もたれ・肘掛け・側面の面を足した物の種類 (issue #123 の完了条件が名指しした物)
const MULTI_FACE_KINDS: Array[StringName] = [
	MansionLayoutScript.OBJECT_SOFA,
	MansionLayoutScript.OBJECT_KNIT_CHAIR,
	MansionLayoutScript.OBJECT_TABLE,
	MansionLayoutScript.OBJECT_SIDEBOARD,
	MansionLayoutScript.OBJECT_SUIT_RACK,
	MansionLayoutScript.OBJECT_ARMCHAIR,
	MansionLayoutScript.OBJECT_FOOTSTOOL,
	MansionLayoutScript.OBJECT_DAYBED,
	MansionLayoutScript.OBJECT_CHEST,
]

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 物の面の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_object_faces.gd").new()
	suite._checker = checker
	suite._check_every_kind_placed()
	suite._check_faces_registered_with_hairs()
	suite._check_vertical_faces_sparser()
	suite._check_no_wall_or_bottom_faces()
	suite._check_old_save_with_fewer_faces()
	suite._check_faces_wall_boundary()
	suite._check_face_densities_by_hand()
	suite._check_wall_mounted_back_face()
	suite._check_found_items_on_primary_faces()
	suite._check_object_weight_kept()
	suite._check_wall_side_face_not_registered()
	suite._check_upward_face_tilt_boundary()


## 条件 condition を label の検証結果として selfcheck に記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 既定の調整値で作った屋敷と、物の数が部屋の数で割り切れない屋敷 (6 部屋に物 10 個・3 部屋に物 10 個) に、
## OBJECT_PRESETS のどの種類の物も 1 つ以上置かれるか
func _check_every_kind_placed() -> void:
	for counts: Vector2i in [Vector2i(0, 0), Vector2i(6, 10), Vector2i(3, 10)]:
		var tuning: MansionTuning = MansionTuningScript.new()
		if counts.x > 0:
			tuning.room_count = counts.x
			tuning.object_count = counts.y
		var placed: Dictionary = {}
		for obj: MansionLayout.ObjectDef in MansionBuilderScript.build_layout(tuning).objects:
			placed[obj.object_kind] = true
		for preset: Dictionary in MansionBuilderScript.OBJECT_PRESETS:
			_check(
				placed.has(preset["kind"]),
				"%d 部屋に物 %d 個の屋敷に「%s」が 1 つ以上置かれる"
				% [tuning.room_count, tuning.object_count, String(preset["kind"])],
			)


## 既定の屋敷の物ごとに、壁に向いていない面がすべて登録され、どの面の毛も 0 本でないか。
## MULTI_FACE_KINDS の物は主な面のほかに縦の面が 1 つ以上あるか
func _check_faces_registered_with_hairs() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	var progress: BuildingProgress = MansionBuilderScript.build_initial_progress(layout, tuning)
	var empty_faces: Array[String] = []
	var single_face_kinds: Dictionary = {}
	for obj: MansionLayout.ObjectDef in layout.objects:
		var registered: int = 0
		for face: Dictionary in MansionBuilderScript.object_local_faces(obj.object_kind, obj.size):
			var surface_id: StringName = MansionBuilderScript.object_face_surface_id(
				obj.object_id, face["name"]
			)
			if layout.find_surface(surface_id) == null:
				continue
			registered += 1
			if _hair_count(progress, surface_id) <= 0:
				empty_faces.append(String(surface_id))
		if MULTI_FACE_KINDS.has(obj.object_kind) and registered < 2:
			single_face_kinds[obj.object_kind] = true
	_check(
		empty_faces.is_empty(),
		"既定の屋敷の物の面のどれも毛が 0 本でない (0 本の面: %s)" % ", ".join(empty_faces),
	)
	_check(
		single_face_kinds.is_empty(),
		"背もたれ・肘掛け・側面を足した物は面が 2 つ以上登録される (1 つだけの物: %s)"
		% ", ".join(single_face_kinds.keys()),
	)


## 同じ物の中で、縦の面の面積あたりの毛の本数が上を向いた面より少なく 0 でないか。
## 比べるのは初期の配分の重み (面積あたりの量) で、本数は丸めの誤差があるため重みで確かめる。
## 上着の前の面・ソファの背もたれの面積あたりの本数を、量の決まりの目安としてログに出す
func _check_vertical_faces_sparser() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	var progress: BuildingProgress = MansionBuilderScript.build_initial_progress(layout, tuning)
	var not_sparser: Array[String] = []
	for obj: MansionLayout.ObjectDef in layout.objects:
		var upward_density: float = -1.0
		var vertical_densities: Array[float] = []
		for surface: MansionLayout.SurfaceDef in _object_surfaces(layout, obj):
			var density: float = surface.hair_weight / (surface.extents.x * surface.extents.y)
			if ObjectFaceRules.is_upward_face(surface):
				upward_density = maxf(upward_density, density)
			else:
				vertical_densities.append(density)
		if upward_density <= 0.0:
			continue
		for density: float in vertical_densities:
			if not (density > 0.0 and density < upward_density):
				not_sparser.append(String(obj.object_id))
	_check(
		not_sparser.is_empty(),
		"縦の面の面積あたりの量が、同じ物の上を向いた面より少なく 0 でない (違う物: %s)"
		% ", ".join(not_sparser),
	)
	for obj: MansionLayout.ObjectDef in layout.objects:
		for surface: MansionLayout.SurfaceDef in _object_surfaces(layout, obj):
			print(
				"object face density: %s %d hairs / %.2f m2 = %.0f per m2"
				% [
					String(surface.surface_id),
					_hair_count(progress, surface.surface_id),
					surface.extents.x * surface.extents.y,
					_hair_count(progress, surface.surface_id) / (surface.extents.x * surface.extents.y),
				]
			)


## 登録された縦の面が壁に向いておらず、法線が下を向いた面 (床に接する底の面) が無いか。
## 玄関の壁に掛けた上着の背の面は登録されないか
func _check_no_wall_or_bottom_faces() -> void:
	var layout: MansionLayout = MansionBuilderScript.build_layout(MansionTuningScript.new())
	var bad_faces: Array[String] = []
	for obj: MansionLayout.ObjectDef in layout.objects:
		var room: MansionLayout.RoomDef = null
		for candidate: MansionLayout.RoomDef in layout.rooms:
			if candidate.room_id == obj.room_id:
				room = candidate
		for surface: MansionLayout.SurfaceDef in _object_surfaces(layout, obj):
			# 法線が真下から 45 度以内の面を、床に接する底の面とみなす (後ろに傾いた背もたれの後ろの面は少し下を向く)
			if (
				surface.basis.y.y < -0.7
				or (
					surface.surface_id != MansionBuilderScript.object_surface_id(obj.object_id)
					and ObjectFaceRules.faces_wall(room, surface)
				)
			):
				bad_faces.append(String(surface.surface_id))
	_check(
		bad_faces.is_empty(),
		"底の面と壁に向いた面が登録されない (登録された面: %s)" % ", ".join(bad_faces),
	)
	var wall_suit_back_registered: bool = false
	var wall_suit_found: bool = false
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.wall_mounted:
			wall_suit_found = true
			wall_suit_back_registered = (
				layout.find_surface(MansionBuilderScript.object_face_surface_id(obj.object_id, &"back"))
				!= null
			)
	_check(
		wall_suit_found and not wall_suit_back_registered,
		"玄関の壁に掛けた上着の背 (壁に付いた面) には毛の面が無い",
	)


## 面が 1 つの物の頃の保存データ (物ごとに主な面の毛だけを持つ) を読んでも失敗せず、今の面の屋敷を作り直して
## 毛の総本数が調整値と一致し、「続きから」を出さないか
func _check_old_save_with_fewer_faces() -> void:
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)
	var tuning: MansionTuning = MansionTuningScript.new()
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	var old_save: SaveData = SaveDataScript.new()
	old_save.tuning = tuning
	old_save.building_progress = MansionBuilderScript.build_initial_progress(layout, tuning)
	var old_surface_hairs: Array[SurfaceHair] = []
	for entry: SurfaceHair in old_save.building_progress.surface_hairs:
		var entry_id: String = String(entry.surface_id)
		if entry_id.ends_with("_surface") or not entry_id.begins_with("obj_"):
			old_surface_hairs.append(entry)
	old_save.building_progress.surface_hairs = old_surface_hairs
	_check(
		old_surface_hairs.size() < layout.surfaces.size(),
		"面が 1 つの物の頃の保存データの面の数が、今の屋敷の面の数より少ない (検証の前提)",
	)
	SaveStorageScript.save_to_path(old_save, TEST_SAVE_PATH)
	var state: Node = GameStateScript.new()
	state.initialize_from_storage(TEST_SAVE_PATH)
	_check(
		state.save_data != null
		and not state.loaded_from_save
		and state.save_data.building_progress.surface_hairs.size() == state.current_layout.surfaces.size()
		and state.get_total_remaining_hairs() == tuning.hair_count,
		"面が 1 つの物の頃の保存データを読むと、今の面の屋敷を作り直し毛の総本数が調整値と一致する",
	)
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## faces_wall の境界: 縦の面の外向きの先の壁 (の中心線) まで 0.24 m なら壁に向いた面、0.26 m なら壁に向いていない面。
## X 方向と Z 方向の壁のどちらでも同じで、上を向いた面は壁のすぐ横でも壁に向いた面にならない
func _check_faces_wall_boundary() -> void:
	var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
	room.size = Vector3(4.0, 3.0, 4.0)
	_check(
		ObjectFaceRules.faces_wall(room, _face_toward(Vector3.RIGHT, Vector3(1.76, 0.5, 0.0)))
		and not ObjectFaceRules.faces_wall(room, _face_toward(Vector3.RIGHT, Vector3(1.74, 0.5, 0.0))),
		"X 方向の壁まで 0.24 m の縦の面は壁に向いた面、0.26 m の面は壁に向いていない面",
	)
	_check(
		ObjectFaceRules.faces_wall(room, _face_toward(Vector3.FORWARD, Vector3(0.0, 0.5, -1.76)))
		and not ObjectFaceRules.faces_wall(room, _face_toward(Vector3.FORWARD, Vector3(0.0, 0.5, -1.74))),
		"Z 方向の壁まで 0.24 m の縦の面は壁に向いた面、0.26 m の面は壁に向いていない面",
	)
	_check(
		not ObjectFaceRules.faces_wall(room, _face_toward(Vector3.UP, Vector3(1.9, 0.5, 1.9))),
		"上を向いた面は、壁のすぐ横でも壁に向いた面にならない",
	)


## face_densities の配分を手で計算した値と比べる。広さ 1 m2 の上を向いた面と縦の面、物の重み 2 の時、
## 面積あたりの量は上を向いた面 2 × 2 / 1.35 ≈ 2.963、縦の面はその 0.35 倍 ≈ 1.037。面が 1 つなら物の重みそのまま、
## 面積が 0 の面だけでも有限の値を返す
func _check_face_densities_by_hand() -> void:
	var upward: MansionLayout.SurfaceDef = _face_toward(Vector3.UP, Vector3.ZERO)
	var vertical: MansionLayout.SurfaceDef = _face_toward(Vector3.BACK, Vector3.ZERO)
	var densities: Array[float] = ObjectFaceRules.face_densities([upward, vertical], 2.0)
	_check(
		absf(densities[0] - 4.0 / 1.35) < 0.0001 and absf(densities[1] - 1.4 / 1.35) < 0.0001,
		"上を向いた面と縦の面の面積あたりの量が手で計算した値 (%.4f, %.4f) と一致する (%.4f, %.4f)"
		% [4.0 / 1.35, 1.4 / 1.35, densities[0], densities[1]],
	)
	_check(
		absf(ObjectFaceRules.face_densities([upward], 1.6)[0] - 1.6) < 0.0001,
		"面が 1 つの物は、面積あたりの量が物の重みと同じ",
	)
	var empty_face: MansionLayout.SurfaceDef = _face_toward(Vector3.UP, Vector3.ZERO)
	empty_face.extents = Vector2.ZERO
	_check(
		is_finite(ObjectFaceRules.face_densities([empty_face], 1.0)[0]),
		"面積が 0 の面だけの物でも、面積あたりの量が有限の値になる",
	)


## 壁から離して置いても、壁に掛けた物 (wall_mounted) の後ろ向きの面 (上着の背) は登録せず、
## 壁に掛けていない同じ物では登録するか (壁までの距離の判定とは別の条件だけを確かめる)
func _check_wall_mounted_back_face() -> void:
	var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
	room.room_id = &"room_test"
	room.size = Vector3(8.0, 3.0, 8.0)
	var registered: Array[bool] = []
	for wall_mounted: bool in [true, false]:
		var layout: MansionLayout = MansionLayoutScript.new()
		var obj: MansionLayout.ObjectDef = MansionLayoutScript.ObjectDef.new()
		obj.object_id = &"obj_test"
		obj.room_id = room.room_id
		obj.object_kind = MansionLayoutScript.OBJECT_SUIT_RACK
		obj.surface_type = MansionLayoutScript.SURFACE_SUIT
		obj.size = Vector3(0.6, 1.6, 0.3)
		obj.wall_mounted = wall_mounted
		MansionBuilderScript._add_object_surfaces(layout, room, obj, 1.0, false)
		registered.append(
			layout.find_surface(MansionBuilderScript.object_face_surface_id(obj.object_id, &"back")) != null
		)
	_check(
		registered == [false, true],
		"部屋の中央に置いた上着の背は、壁に掛けた物なら登録せず、壁に掛けていない物なら登録する (%s)" % str(registered),
	)


## 既定の屋敷の探し物の置き場所が、どれも物の主な面 (座面・天面・上着の前) にあり、背面や肘掛けの面に無いか
func _check_found_items_on_primary_faces() -> void:
	var layout: MansionLayout = MansionBuilderScript.build_layout(MansionTuningScript.new())
	var primary_ids: Dictionary = {}
	for obj: MansionLayout.ObjectDef in layout.objects:
		primary_ids[MansionBuilderScript.object_surface_id(obj.object_id)] = true
	var off_primary: Array[String] = []
	for spot: MansionLayout.FoundItemSpotDef in layout.found_item_spots:
		if not primary_ids.has(spot.surface_id):
			off_primary.append(String(spot.surface_id))
	_check(
		not layout.found_item_spots.is_empty() and off_primary.is_empty(),
		"探し物の置き場所がどれも物の主な面にある (主な面でない置き場所: %s)" % ", ".join(off_primary),
	)


## 玄関の外の物は、面ごとの重み (hair_weight) の合計が物の種類の重み (OBJECT_PRESETS の weight) と一致し、
## 面が 1 つだった時と物 1 つ分の毛の量が変わらないか
func _check_object_weight_kept() -> void:
	var layout: MansionLayout = MansionBuilderScript.build_layout(MansionTuningScript.new())
	var preset_weights: Dictionary = {}
	for preset: Dictionary in MansionBuilderScript.OBJECT_PRESETS:
		preset_weights[preset["kind"]] = float(preset["weight"])
	var mismatched: Array[String] = []
	var checked: int = 0
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.room_id == layout.rooms[0].room_id:
			continue
		var weight_sum: float = 0.0
		for surface: MansionLayout.SurfaceDef in _object_surfaces(layout, obj):
			weight_sum += surface.hair_weight
		checked += 1
		if absf(weight_sum - float(preset_weights[obj.object_kind])) > 0.0001:
			mismatched.append("%s %.4f" % [String(obj.object_id), weight_sum])
	_check(
		checked > 0 and mismatched.is_empty(),
		"玄関の外の物の面の重みの合計が、物の種類の重みと一致する (違う物: %s)" % ", ".join(mismatched),
	)


## 壁に掛けていない物でも、背面を壁 (の中心線) から約 0.14 m に寄せて置くと背面 (壁に向いた面) を登録せず、部屋の中央に置くと登録するか
## (壁に掛けた物の条件とは別の、壁までの距離の条件だけを確かめる)
func _check_wall_side_face_not_registered() -> void:
	var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
	room.room_id = &"room_test"
	room.size = Vector3(8.0, 3.0, 8.0)
	var registered: Array[bool] = []
	for back_z: float in [-3.9, 0.0]:
		var layout: MansionLayout = MansionLayoutScript.new()
		var obj: MansionLayout.ObjectDef = MansionLayoutScript.ObjectDef.new()
		obj.object_id = &"obj_test"
		obj.room_id = room.room_id
		obj.object_kind = MansionLayoutScript.OBJECT_CHEST
		obj.surface_type = MansionLayoutScript.SURFACE_FURNITURE
		obj.size = Vector3(1.2, 1.2, 0.6)
		obj.position = Vector3(0.0, 0.0, back_z + 0.3)
		MansionBuilderScript._add_object_surfaces(layout, room, obj, 1.0, false)
		registered.append(
			layout.find_surface(MansionBuilderScript.object_face_surface_id(obj.object_id, &"back")) != null
		)
	_check(
		registered == [false, true],
		"壁に掛けていないたんすの背面は、壁際なら登録せず、部屋の中央なら登録する (%s)" % str(registered),
	)


## is_upward_face の境界: 法線が真上から 29 度の面は上を向いた面、31 度の面は縦の面
func _check_upward_face_tilt_boundary() -> void:
	_check(
		ObjectFaceRules.is_upward_face(
			_face_toward(Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(29.0)), Vector3.ZERO)
		)
		and not ObjectFaceRules.is_upward_face(
			_face_toward(Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(31.0)), Vector3.ZERO)
		),
		"法線が真上から 29 度の面は上を向いた面、31 度の面は縦の面",
	)


## 法線 normal を向き、中心が center で 1 m 四方 (extents 1 × 1) の面
static func _face_toward(normal: Vector3, center: Vector3) -> MansionLayout.SurfaceDef:
	var surface: MansionLayout.SurfaceDef = MansionLayoutScript.SurfaceDef.new()
	surface.center = center
	# 面の決まり (上を向いた面か・壁に向いた面か) は法線 (局所 +Y) だけを読むため、ほかの 2 軸は決まった向きにする
	surface.basis = Basis(Vector3.RIGHT, normal, Vector3.BACK)
	surface.extents = Vector2.ONE
	return surface


## 物 obj の毛の面 (主な面と、登録されたほかの面) を layout の並びで返す
static func _object_surfaces(
	layout: MansionLayout, obj: MansionLayout.ObjectDef
) -> Array[MansionLayout.SurfaceDef]:
	var surfaces: Array[MansionLayout.SurfaceDef] = []
	var prefix: String = String(MansionBuilderScript.object_surface_id(obj.object_id))
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if String(surface.surface_id) == prefix or String(surface.surface_id).begins_with(prefix + "_"):
			surfaces.append(surface)
	return surfaces


## 進行 progress の、面 surface_id の毛の本数 (面が無ければ 0)
static func _hair_count(progress: BuildingProgress, surface_id: StringName) -> int:
	for entry: SurfaceHair in progress.surface_hairs:
		if entry.surface_id == surface_id:
			return entry.total_count()
	return 0
