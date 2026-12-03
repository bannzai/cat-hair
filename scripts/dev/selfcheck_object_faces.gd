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


## 条件 condition を label の検証結果として selfcheck に記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 既定の調整値で作った屋敷に、OBJECT_PRESETS のどの種類の物も 1 つ以上置かれるか
func _check_every_kind_placed() -> void:
	var layout: MansionLayout = MansionBuilderScript.build_layout(MansionTuningScript.new())
	var placed: Dictionary = {}
	for obj: MansionLayout.ObjectDef in layout.objects:
		placed[obj.object_kind] = true
	for preset: Dictionary in MansionBuilderScript.OBJECT_PRESETS:
		_check(
			placed.has(preset["kind"]),
			"既定の屋敷に「%s」が 1 つ以上置かれる" % String(preset["kind"]),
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
			var surface: MansionLayout.SurfaceDef = layout.find_surface(surface_id)
			if surface == null:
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
			var primary: bool = surface.surface_id == MansionBuilderScript.object_surface_id(obj.object_id)
			# 法線が真下から 45 度以内の面を、床に接する底の面とみなす (後ろに傾いた背もたれの後ろの面は少し下を向く)
			if (
				surface.basis.y.y < -0.7
				or (not primary and ObjectFaceRules.faces_wall(room, surface))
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
