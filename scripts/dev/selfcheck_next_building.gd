extends RefCounted
## 次の建物へ進む決まり (scripts/building/building_rules.gd) と入口 (GameState.next_building) の検証スイート
## (scripts/dev/selfcheck.gd から呼ぶ)。進める条件 (住人全員がご機嫌の時だけ)、持ち越す物と置いていく物、
## 探し物を返した数が持ち越す手の強化に効くことを確かめる。

## 検証する決まり
const BuildingRulesScript := preload("res://scripts/building/building_rules.gd")
## 状態管理 autoload スクリプト (買う物の種類の定数を使う)
const GameStateScript := preload("res://scripts/state/game_state.gd")
## JSON 保存ストレージスクリプト (一時セーブを消す)
const SaveStorageScript := preload("res://scripts/state/save_storage.gd")
## 開発者向け調整値データ型スクリプト
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")
## 建物進行データ型スクリプト (屋敷の id)
const BuildingProgressScript := preload("res://scripts/data/building_progress.gd")
## 探し物進捗データ型スクリプト
const FoundItemProgressScript := preload("res://scripts/data/found_item_progress.gd")
## 掃除代・機嫌の計算 (ご機嫌の線)
const EconomyRulesScript := preload("res://scripts/economy/economy_rules.gd")
## 屋敷に入った時の住人の機嫌
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 手で毛を取る時のルールの計算 (手の強化の id)
const HandRulesScript := preload("res://scripts/hand/hand_rules.gd")
## 手に持って使う道具のルールの計算 (手の強化の段の上限)
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 屋外の建物の柵・花壇・門の形
const SceneryScript := preload("res://scripts/building/scenery.gd")
## この検証だけが使う一時セーブのパス
const TEST_SAVE_PATH: String = "user://selfcheck_next_building_save_data.json"
## 検証の屋敷の毛の本数 (組み立てを軽くする本数)
const TEST_HAIR_COUNT: int = 400
## 検証の屋敷の部屋の数。2 にしたのは、住人が 2 人以上いて「1 人でもご機嫌でなければ進めない」を確かめられる最小の数のため
const TEST_ROOM_COUNT: int = 2
## 道具を買えるよう持たせる所持金 (integration からも使う)
const PLENTY_OF_MONEY: int = 20000000

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 次の建物へ進む決まりの検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_next_building.gd").new()
	suite._checker = checker
	suite._check_building_order()
	suite._check_local_content()
	suite._check_passage_posts()
	suite._check_closed_side_middles()
	suite._check_building_tuning()
	suite._check_advance_condition()
	suite._check_resident_state()
	suite._check_record()
	suite._check_carried_hand_upgrades()
	suite._check_game_state_advance()
	suite._check_last_building_and_new_game()
	suite._check_advance_without_progress()
	suite._check_advance_with_cmdline_override()
	suite._check_migrated_hotel_save()


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 通り道の門の柱から柵と植え込みが突き出さず、花壇の角で緑の帯が白い縁の外側にある
func _check_passage_posts() -> void:
	# 柱は多角形の筒のため、面の真ん中では半径がこの倍率まで縮む
	var facet: float = cos(PI / SweptMesh.RING_SEGMENTS)
	for id: StringName in [&"cat_island", &"city"]:
		var island: bool = id == &"cat_island"
		var layout := MansionBuilderScript.build_layout(MansionTuningScript.new(), id)
		var clean: bool = true
		for room: MansionLayout.RoomDef in layout.rooms:
			var width: float = (room.size.x - MansionWorld.door_opening_width(room.size.x)) * 0.5
			var axis := Vector2(width * 0.5 - SceneryScript.GATE_POST_INSET_M, 0)
			for gate_end: int in [-1, 1]:
				var builder := ModelBuilder.new()
				if island:
					SceneryScript._fence(builder, width, gate_end, true)
				else:
					SceneryScript._planter(builder, width, gate_end, true)
				# 真横から正面までの各向きで、いちばん外の頂点までの長さ (材質ごと)
				var reach: Dictionary[Material, PackedFloat32Array] = {}
				for material: Material in builder._parts:
					reach[material] = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
					for vertex: Vector3 in builder._parts[material]["vertices"]:
						var at := Vector2(vertex.x * gate_end, vertex.z)
						for i: int in range(5):
							reach[material][i] = maxf(
								reach[material][i], at.dot(Vector2.from_angle(i * PI / 8.0))
							)
						if island and at.x > axis.x:
							clean = clean and (
								at.distance_to(axis) < SceneryScript.PIER_POST_RADIUS_M * facet
							)
						elif material == BuildingMotifs.paint(&"leaf"):
							clean = clean and at.x < axis.x - SceneryScript.SIGNAL_POST_RADIUS_M
				if not island:
					var band: PackedFloat32Array = reach[BuildingMotifs.paint(&"teal")]
					var rim: PackedFloat32Array = reach[BuildingMotifs.paint(&"cream")]
					for i: int in range(5):
						clean = clean and band[i] - rim[i] > 0.003
					clean = clean and is_equal_approx(band[0], width * 0.5)
		_check(clean, "%s の門の柱と花壇の角から、柵・植え込み・下地が突き出さない" % id)


## 通り道の無い辺の中央で、左右から突き合わせた柵の板と花壇の白い縁が途切れない
func _check_closed_side_middles() -> void:
	var world := MansionWorld.new()
	for id: StringName in [&"cat_island", &"city"]:
		var layout := MansionBuilderScript.build_layout(MansionTuningScript.new(), id)
		var material: Material = (
			ModelMaterials.wood(&"honey_wood")
			if id == &"cat_island"
			else BuildingMotifs.paint(&"cream")
		)
		var sides: int = 0
		var joined: bool = true
		for room_idx: int in range(layout.rooms.size()):
			var room: MansionLayout.RoomDef = layout.rooms[room_idx]
			var openings: Array[bool] = [
				room.open_north, room.open_west, room.open_south, room.open_east
			]
			var parent := Node3D.new()
			SceneryScript.outdoors(world, parent, layout, room_idx)
			for side: int in range(4):
				if openings[side]:
					continue
				sides += 1
				# 辺の中央の側へいちばん伸びた頂点の、辺の中央からの位置 (左の部品と右の部品)
				var left: float = -INF
				var right: float = INF
				for model: MeshInstance3D in _edge_models(parent, side):
					for surface: int in range(model.mesh.get_surface_count()):
						if model.mesh.surface_get_material(surface) != material:
							continue
						var arrays: Array = model.mesh.surface_get_arrays(surface)
						for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
							# 花壇の縁より上の花にも同じ色があるため、縁の高さまでを見る
							if vertex.y > 0.43:
								continue
							if model.position.x < 0.0:
								left = maxf(left, model.position.x + vertex.x)
							else:
								right = minf(right, model.position.x + vertex.x)
				joined = joined and is_finite(left) and is_finite(right) and absf(right - left) < 0.0005
			parent.free()
		_check(sides > 0 and joined, "%s の通り道の無い辺の中央で、柵の板と花壇の縁が途切れない" % id)
	world.free()


## 屋外の区画 parent の、向き side の辺に置いた柵か花壇 (左右の 2 つ)
func _edge_models(parent: Node3D, side: int) -> Array[MeshInstance3D]:
	var models: Array[MeshInstance3D] = []
	for edge: Node in parent.get_children():
		if edge is not Node3D or not edge.has_node("Rail1"):
			continue
		if not is_equal_approx(wrapf(edge.rotation.y - side * PI / 2, -PI, PI), 0.0):
			continue
		for child: Node in edge.get_children():
			if child is MeshInstance3D and child.name.begins_with("Fence"):
				models.append(child)
			elif child is MeshInstance3D and child.name.begins_with("Planter"):
				models.append(child)
	return models


## 共通の屋敷に専用の道具を混ぜず、どの建物にもその場所の毛の面と猫がいる
func _check_local_content() -> void:
	var expected: Dictionary = {
		&"mansion": [&"floor", &"mike", 0],
		&"hotel": [&"linen", &"butter", 2],
		&"cat_island": [&"pier", &"nori", 2],
		&"city": [&"road", &"signal", 3],
	}
	for id: StringName in expected:
		var layout := MansionBuilderScript.build_layout(MansionTuningScript.new(), id)
		var faces: Array[StringName] = []
		for surface: MansionLayout.SurfaceDef in layout.surfaces:
			if surface.hair_weight > 0:
				faces.append(surface.surface_type)
		var cats: Array[StringName] = []
		for route: Dictionary in preload("res://scripts/automation/cat_rules.gd").build_routes(layout):
			cats.append(route["cat_id"])
		var count: int = 0
		for tool: Dictionary in ToolCatalogScript.TOOLS:
			if tool.has("building") and ToolCatalogScript.available(tool, id):
				count += 1
		_check(faces.has(expected[id][0]) and cats.has(expected[id][1])
			and count == expected[id][2], "%s の表面・猫・専用道具" % id)
	_check(ToolRulesScript.covers_surface(&"sweeper", &"road")
		and not ToolRulesScript.covers_surface(&"sweeper", &"sofa")
		and not ToolRulesScript.covers_surface(&"boat", &"suit")
		and not ToolRulesScript.covers_surface(&"linen_machine", &"floor"),
		"清掃車は道路だけ、船はスーツを、大型機械は床を掃除しない")


## 建物の並び (屋敷 → ホテル → 猫島 → 街全体) と、終えた数からの今いる建物・次の建物の有無
func _check_building_order() -> void:
	_check(
		BuildingRulesScript.BUILDING_ORDER == [
			BuildingProgressScript.BUILDING_MANSION,
			BuildingRulesScript.BUILDING_HOTEL,
			BuildingRulesScript.BUILDING_CAT_ISLAND,
			BuildingRulesScript.BUILDING_CITY,
		],
		"建物の並びは 屋敷 → ホテル → 猫島 → 街全体",
	)
	_check(
		BuildingRulesScript.building_id_at(0) == BuildingProgressScript.BUILDING_MANSION
		and BuildingRulesScript.building_id_at(1) == BuildingRulesScript.BUILDING_HOTEL
		and BuildingRulesScript.building_id_at(9) == BuildingRulesScript.BUILDING_CITY
		and BuildingRulesScript.building_index(-1) == 0,
		"終えた建物の数で今いる建物が決まり、最後の建物より先には進まない",
	)
	_check(
		BuildingRulesScript.has_next_building(0)
		and BuildingRulesScript.has_next_building(2)
		and not BuildingRulesScript.has_next_building(3)
		and not BuildingRulesScript.has_next_building(-1),
		"街全体 (最後の建物) の次の建物は無い",
	)
	_check(
		BuildingRulesScript.building_name(BuildingRulesScript.BUILDING_HOTEL) == "ホテル"
		and BuildingRulesScript.building_name(&"unknown") == "unknown",
		"建物の表示名 (並びに無い id はそのまま)",
	)


## 次の建物の作り: 最初の屋敷は調整値のまま、建物が進むごとに部屋が増え、毛・物・探し物が部屋の数に比例する
func _check_building_tuning() -> void:
	var base: MansionTuning = MansionTuningScript.new()
	base.hair_count = 1000
	base.room_count = 4
	base.object_count = 8
	base.found_item_count = 4
	_check(
		BuildingRulesScript.building_tuning(base, 0).equals(base),
		"最初の屋敷は開発者向けの調整値のままの作り",
	)
	var hotel: MansionTuning = BuildingRulesScript.building_tuning(base, 1)
	_check(
		hotel.room_count == 4 + BuildingRulesScript.EXTRA_ROOMS_PER_BUILDING
		and hotel.hair_count == 1500
		and hotel.object_count == 12
		and hotel.found_item_count == 6
		and is_equal_approx(hotel.room_size_m, base.room_size_m),
		"2 つ目の建物は部屋が 2 つ増え、毛・物・探し物が部屋の数に比例して増える (実際: %s)" % str(hotel.to_dict()),
	)
	var crowded_tuning: MansionTuning = base.clamped()
	crowded_tuning.room_count = MansionTuningScript.MAX_ROOM_COUNT
	_check(
		BuildingRulesScript.building_tuning(crowded_tuning, 3).equals(crowded_tuning),
		"部屋の数が上限の時は、次の建物も同じ作り (上限で丸める)",
	)
	_check(base.hair_count == 1000 and base.room_count == 4, "元の調整値は変えない")
	var near_max_tuning: MansionTuning = base.clamped()
	near_max_tuning.hair_count = MansionTuningScript.MAX_HAIR_COUNT
	near_max_tuning.object_count = MansionTuningScript.MAX_OBJECT_COUNT
	near_max_tuning.found_item_count = MansionTuningScript.MAX_FOUND_ITEM_COUNT
	var near_max_hotel: MansionTuning = BuildingRulesScript.building_tuning(near_max_tuning, 1)
	_check(
		near_max_hotel.room_count == 4 + BuildingRulesScript.EXTRA_ROOMS_PER_BUILDING
		and near_max_hotel.hair_count == MansionTuningScript.MAX_HAIR_COUNT
		and near_max_hotel.object_count == MansionTuningScript.MAX_OBJECT_COUNT
		and near_max_hotel.found_item_count == MansionTuningScript.MAX_FOUND_ITEM_COUNT,
		"部屋の数に比例させた毛・物・探し物の数は、それぞれの上限で丸める (実際: %s)"
		% str(near_max_hotel.to_dict()),
	)
	_check(
		BuildingRulesScript.building_tuning(null, 0).equals(MansionTuningScript.new().clamped()),
		"調整値が無い時は、既定の調整値の屋敷の作りを使う",
	)


## 進める条件: 住人全員がご機嫌の時だけ (ご機嫌の線ちょうどは進める、1 人でも下なら進めない)
func _check_advance_condition() -> void:
	var happy_mood_line: float = EconomyRulesScript.HAPPY_MOOD
	_check(
		BuildingRulesScript.can_advance(0, [happy_mood_line, 1.0])
		and not BuildingRulesScript.can_advance(0, [1.0, happy_mood_line - 0.001])
		and not BuildingRulesScript.can_advance(0, [MansionBuilderScript.INITIAL_RESIDENT_MOOD])
		and not BuildingRulesScript.can_advance(0, Array([], TYPE_FLOAT, &"", null)),
		"住人全員がご機嫌の時だけ進める (線ちょうどは進め、1 人でも下か住人がいなければ進めない)",
	)
	_check(
		BuildingRulesScript.can_advance(2, [1.0])
		and not BuildingRulesScript.can_advance(3, [1.0]),
		"最後の建物 (街全体) では全員がご機嫌でも次へは進まない",
	)


## 住人の状態: ご機嫌・待てばご機嫌・片付け不足の境と、取る本数・待つ秒数が、実際のきれいさと機嫌の計算に合う。
## 状態を出すために機嫌のルールの値を変えていない
func _check_resident_state() -> void:
	_check(
		EconomyRulesScript.HAPPY_MOOD == 0.8
		and EconomyRulesScript.MOOD_CHANGE_PER_SECOND == 0.01
		and MansionBuilderScript.INITIAL_RESIDENT_MOOD == 0.5,
		"ご機嫌の線は 0.8、機嫌の上がる速さは 1 秒に 0.01、入った時の機嫌は 0.5",
	)
	_check(
		EconomyRulesScript.resident_state(0.8, 0.0) == EconomyRulesScript.RESIDENT_HAPPY
		and EconomyRulesScript.resident_state(0.799, 0.8) == EconomyRulesScript.RESIDENT_WAITING
		and EconomyRulesScript.resident_state(0.799, 0.799)
		== EconomyRulesScript.RESIDENT_NEEDS_CLEANING,
		"機嫌が線以上ならご機嫌、きれいさだけが線以上なら待てばよく、どちらも下なら片付け不足",
	)
	var mismatched: Array[int] = []
	for initial: int in [1, 3, 5, 7, 10, 333, 99999, 1666667, 2499999]:
		var needed: int = EconomyRulesScript.hairs_to_clean(initial, initial)
		var enough: float = EconomyRulesScript.cleanliness(initial - needed, initial)
		var one_short: float = EconomyRulesScript.cleanliness(initial - needed + 1, initial)
		if not EconomyRulesScript.is_happy(enough) or EconomyRulesScript.is_happy(one_short):
			mismatched.append(initial)
	_check(
		mismatched.is_empty()
		and EconomyRulesScript.hairs_to_clean(10, 10) == 8
		and EconomyRulesScript.hairs_to_clean(2, 10) == 0
		and EconomyRulesScript.hairs_to_clean(15, 10) == 13
		and EconomyRulesScript.hairs_to_clean(3, 0) == 3
		and EconomyRulesScript.hairs_to_clean(0, 0) == 0,
		"出した本数を取るときれいさが線に届き、1 本少ないと届かない (合わない最初の本数: %s)" % str(mismatched),
	)
	_check(
		EconomyRulesScript.seconds_to_happy(0.5) == 30
		and EconomyRulesScript.seconds_to_happy(0.795) == 1
		and EconomyRulesScript.seconds_to_happy(0.0) == 80
		and EconomyRulesScript.seconds_to_happy(0.8) == 0
		and EconomyRulesScript.seconds_to_happy(1.0) == 0,
		"待つ秒数は、線までの差を 1 秒 0.01 で割って切り上げる",
	)
	_check(
		ResidentMoodPanel.percent(0.7999) == 79 and ResidentMoodPanel.percent(0.8) == 80,
		"百分率は切り捨て、線に届く前に 80% と出さない",
	)


## 成績: かかった時間と、住人に返した探し物の数 (返していない物は数えない。探し物が無ければ 0)
func _check_record() -> void:
	var progress: BuildingProgress = BuildingProgressScript.new()
	progress.elapsed_seconds = 4321.5
	_check(
		BuildingRulesScript.make_record(progress).returned_found_item_count == 0,
		"探し物がまだ無い時は、返した数を 0 として扱う",
	)
	var negative_elapsed_progress: BuildingProgress = BuildingProgressScript.new()
	negative_elapsed_progress.elapsed_seconds = -5.0
	_check(
		BuildingRulesScript.make_record(negative_elapsed_progress).clear_seconds == 0.0,
		"遊んだ時間が負の値の時も、成績のかかった時間は 0 秒にする",
	)
	for returned: bool in [true, false, true]:
		var item: FoundItemProgress = FoundItemProgressScript.new()
		item.condition = FoundItemProgressScript.Condition.CLEAN
		item.is_returned = returned
		progress.found_items.append(item)
	var record: BuildingRecord = BuildingRulesScript.make_record(progress)
	_check(
		record.building_id == BuildingProgressScript.BUILDING_MANSION
		and is_equal_approx(record.clear_seconds, 4321.5)
		and record.returned_found_item_count == 2,
		"成績は建物の id・遊んだ時間・住人に返した探し物の数 (見つけただけの物は数えない)",
	)


## 持ち越す手の強化: 買った段はそのまま残り、返した探し物 1 つにつき 1 段をいちばん低い強化に足す (上限まで)
func _check_carried_hand_upgrades() -> void:
	var bought: Dictionary = {
		HandRulesScript.UPGRADE_DEXTERITY: 2, HandRulesScript.UPGRADE_GRAB_COUNT: 0
	}
	var none_returned: Dictionary = BuildingRulesScript.carried_hand_upgrades(bought, 0)
	_check(
		HandRulesScript.upgrade_level(none_returned, HandRulesScript.UPGRADE_DEXTERITY) == 2
		and HandRulesScript.upgrade_level(none_returned, HandRulesScript.UPGRADE_GRAB_COUNT) == 0,
		"探し物を返していなくても、買った手の強化の段はそのまま持ち越す",
	)
	var three_returned: Dictionary = BuildingRulesScript.carried_hand_upgrades(bought, 3)
	_check(
		HandRulesScript.upgrade_level(three_returned, HandRulesScript.UPGRADE_DEXTERITY) == 3
		and HandRulesScript.upgrade_level(three_returned, HandRulesScript.UPGRADE_GRAB_COUNT) == 2,
		"返した探し物 3 つで 3 段を、段の低い強化から足す (実際: %s)" % str(three_returned),
	)
	_check(
		HandRulesScript.upgrade_level(bought, HandRulesScript.UPGRADE_DEXTERITY) == 2
		and HandRulesScript.upgrade_level(bought, HandRulesScript.UPGRADE_GRAB_COUNT) == 0,
		"持ち越しの計算は元の段を変えない",
	)
	var previous_total: int = -1
	var increasing: bool = true
	for returned: int in range(6):
		var carried: Dictionary = BuildingRulesScript.carried_hand_upgrades(bought, returned)
		var total: int = (
			HandRulesScript.upgrade_level(carried, HandRulesScript.UPGRADE_DEXTERITY)
			+ HandRulesScript.upgrade_level(carried, HandRulesScript.UPGRADE_GRAB_COUNT)
		)
		increasing = increasing and total == 2 + returned and total > previous_total
		previous_total = total
	_check(increasing, "返した探し物が多いほど、持ち越す手の強化の段が多い")
	var max_level: int = ToolRulesScript.MAX_HAND_UPGRADE_LEVEL
	var near_max_levels: Dictionary = BuildingRulesScript.carried_hand_upgrades(
		{
			HandRulesScript.UPGRADE_DEXTERITY: max_level,
			HandRulesScript.UPGRADE_GRAB_COUNT: max_level - 1,
		},
		5
	)
	_check(
		HandRulesScript.upgrade_level(near_max_levels, HandRulesScript.UPGRADE_DEXTERITY)
		== max_level
		and HandRulesScript.upgrade_level(near_max_levels, HandRulesScript.UPGRADE_GRAB_COUNT)
		== max_level,
		"持ち越しで足す段は上限 (%d 段) を超えない" % max_level,
	)


## GameState の入口: 全員がご機嫌でない時は何も変えず、ご機嫌の時に進むと手の強化・図鑑・成績を残し、
## お金・道具・在庫を置いていき、次の建物の作り (部屋が増えた屋敷) で毛と機嫌が戻る。読み戻しても同じ
func _check_game_state_advance() -> void:
	var state: Node = _new_state()
	var base_tuning: MansionTuning = state.get_tuning().clamped()
	var progress: BuildingProgress = state.save_data.building_progress
	progress.money = PLENTY_OF_MONEY
	_check(
		state.purchase(GameStateScript.PURCHASE_TOOL, ToolCatalogScript.TOOL_PACKING_TAPE)
		and state.purchase(GameStateScript.PURCHASE_HAND_UPGRADE, HandRulesScript.UPGRADE_GRAB_COUNT),
		"検証の前提: 道具と手の強化を買える",
	)
	state.save_data.found_rare_hair_ids.append(HandRulesScript.RARE_WHISKER)
	progress.found_items[0].is_returned = true
	progress.elapsed_seconds = 3600.0
	var surface: SurfaceHair = progress.surface_hairs[0]
	state.pluck_hair(surface.surface_id, surface.hair_counts.keys()[0])
	var money_before: int = progress.money

	_check(
		not state.next_building.can_advance() and state.next_building.advance() == null,
		"住人がご機嫌でない時 (屋敷に入った時の機嫌) は進めない",
	)
	_check(
		state.save_data.building_progress == progress
		and progress.money == money_before
		and state.save_data.building_records.is_empty(),
		"進めない時は何も変えない",
	)
	make_everyone_happy(state)
	progress.resident_moods[progress.resident_moods.keys()[0]] = EconomyRulesScript.HAPPY_MOOD - 0.01
	_check(not state.next_building.can_advance(), "1 人でもご機嫌でなければ進めない")
	make_everyone_happy(state)
	_check(state.next_building.can_advance(), "住人全員がご機嫌なら進める")

	var record: BuildingRecord = state.next_building.advance()
	var next_tuning: MansionTuning = BuildingRulesScript.building_tuning(base_tuning, 1)
	_check(
		record != null
		and record.building_id == BuildingProgressScript.BUILDING_MANSION
		and is_equal_approx(record.clear_seconds, 3600.0)
		and record.returned_found_item_count == 1
		and state.save_data.building_records.size() == 1,
		"進むと屋敷の成績 (かかった時間・返した探し物の数) を記録する",
	)
	var next_progress: BuildingProgress = state.save_data.building_progress
	_check(
		next_progress.building_id == BuildingRulesScript.BUILDING_HOTEL
		and state.current_layout.rooms.size() == next_tuning.room_count
		and state.get_total_remaining_hairs() == next_tuning.hair_count
		and next_progress.elapsed_seconds == 0.0,
		"進んだ先は次の建物の作りで、残りの毛が最初の本数に戻る (残り %d 本、期待 %d 本)"
		% [state.get_total_remaining_hairs(), next_tuning.hair_count],
	)
	_check(
		next_progress.money == 0
		and next_progress.owned_tools.is_empty()
		and next_progress.hair_stocks.is_empty()
		and state.find_owned_tool(ToolCatalogScript.TOOL_PACKING_TAPE) == null,
		"お金・道具・在庫は置いていく (次の建物でも手で取るところから始める)",
	)
	var initial_mood_everywhere: bool = true
	for mood: float in state.next_building.resident_moods():
		initial_mood_everywhere = (
			initial_mood_everywhere and is_equal_approx(mood, MansionBuilderScript.INITIAL_RESIDENT_MOOD)
		)
	_check(
		initial_mood_everywhere and not state.next_building.can_advance(),
		"次の建物の住人は入った時の機嫌から始まり、すぐには進めない",
	)
	_check(
		state.get_hand_upgrade_level(HandRulesScript.UPGRADE_GRAB_COUNT) == 1
		and state.get_hand_upgrade_level(HandRulesScript.UPGRADE_DEXTERITY) == 1
		and state.get_found_rare_hair_ids() == [HandRulesScript.RARE_WHISKER]
		and state.get_tuning().equals(base_tuning),
		"買った手の強化と返した探し物 1 つ分の 1 段・図鑑を持ち越し、開発者向けの調整値は最初の屋敷のまま",
	)

	var reloaded: Node = GameStateScript.new()
	reloaded.initialize_from_storage(TEST_SAVE_PATH)
	_check(
		reloaded.loaded_from_save
		and reloaded.save_data.building_progress.building_id == BuildingRulesScript.BUILDING_HOTEL
		and reloaded.current_layout.rooms.size() == next_tuning.room_count
		and reloaded.get_total_remaining_hairs() == next_tuning.hair_count
		and reloaded.get_money() == 0
		and reloaded.save_data.building_records.size() == 1
		and reloaded.get_hand_upgrade_level(HandRulesScript.UPGRADE_DEXTERITY) == 1
		and reloaded.get_hand_upgrade_level(HandRulesScript.UPGRADE_GRAB_COUNT) == 1,
		"進んだ後の保存を読み戻すと、同じ建物・残りの毛・成績・手の強化で続きから遊べる",
	)
	_check_room_cleanliness(state, "進んだ直後")
	_check_room_cleanliness(reloaded, "読み戻した後")
	reloaded.free()
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 次の建物で増えた部屋 (最後の部屋) の毛を半分にすると、きれいさがその建物に入った時の本数を分母にした値 (0.5 前後) になる。
## 分母を最初の屋敷の作りから取ると、最初の屋敷に無い部屋の分母が 0 になり、毛が残る間はきれいさが 0 になる
func _check_room_cleanliness(state: Node, timing_label: String) -> void:
	var room_id: StringName = state.current_layout.rooms.back().room_id
	var initial_room_hair_count: int = int(state.get_room_status(room_id)["hair_count"])
	for surface_def: MansionLayout.SurfaceDef in state.current_layout.surfaces:
		if surface_def.room_id != room_id:
			continue
		var surface: SurfaceHair = state.save_data.building_progress.find_surface_hair(
			surface_def.surface_id
		)
		for color_key: Variant in surface.hair_counts.keys():
			surface.hair_counts[color_key] = int(surface.hair_counts[color_key]) / 2
	var remaining: int = int(state.get_room_status(room_id)["hair_count"])
	var cleanliness: float = float(state.get_room_status(room_id)["cleanliness"])
	_check(
		remaining < initial_room_hair_count
		and cleanliness > 0.0
		and is_equal_approx(
			cleanliness, EconomyRulesScript.cleanliness(remaining, initial_room_hair_count)
		),
		"%s、次の建物のきれいさはその建物に入った時の部屋の毛 (%d 本) を分母にする (残り %d 本できれいさ %.2f)"
		% [timing_label, initial_room_hair_count, remaining, cleanliness],
	)


## 保存データはあるが今いる建物の進行が無い時は、進めず何も変えない
func _check_advance_without_progress() -> void:
	var state: Node = _new_state()
	make_everyone_happy(state)
	state.save_data.building_progress = null
	_check(
		not state.next_building.can_advance()
		and state.next_building.advance() == null
		and state.save_data.building_records.is_empty(),
		"今いる建物の進行が無い時は進めない",
	)
	state.free()
	var uninitialized: Node = GameStateScript.new()
	_check(
		uninitialized.next_building.building_index() == 0
		and uninitialized.next_building.resident_moods().is_empty()
		and not uninitialized.next_building.can_advance()
		and uninitialized.next_building.advance() == null,
		"保存データを読む前の GameState では、今いる建物は屋敷で、住人がいないため進めない",
	)
	uninitialized.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 調整値を引数で上書きして起動した時は、進んでも既定のセーブ (この検証では一時セーブ) を書かない
func _check_advance_with_cmdline_override() -> void:
	var state: Node = _new_state()
	state.save_current_state()
	state.launched_with_cmdline_override = true
	make_everyone_happy(state)
	var record: BuildingRecord = state.next_building.advance()
	var saved: Node = GameStateScript.new()
	saved.initialize_from_storage(TEST_SAVE_PATH)
	_check(
		record != null
		and state.save_data.building_progress.building_id == BuildingRulesScript.BUILDING_HOTEL
		and saved.save_data.building_records.is_empty()
		and saved.save_data.building_progress.building_id == BuildingProgressScript.BUILDING_MANSION,
		"引数で上書きして起動した時は、次の建物へ進んでも保存せず、既定のセーブの進行を壊さない",
	)
	saved.free()
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 2 つ目の建物のセーブの面の一覧が今の作りと合わない時も、その建物の作りの本数を基準に合わせ、残りの毛を減らさない。
## 最初の屋敷の本数を基準にすると、残っている面の毛が屋敷の本数まで切り詰められる
func _check_migrated_hotel_save() -> void:
	var state: Node = _new_state()
	make_everyone_happy(state)
	state.next_building.advance()
	var hotel_hair_count: int = state.get_total_remaining_hairs()
	state.save_data.building_progress.surface_hairs.pop_back()
	state.save_current_state()
	var reloaded: Node = GameStateScript.new()
	reloaded.initialize_from_storage(TEST_SAVE_PATH)
	_check(
		reloaded.save_data.building_progress.building_id == BuildingRulesScript.BUILDING_HOTEL
		and reloaded.get_total_remaining_hairs() == hotel_hair_count,
		"面が足りないホテルのセーブを読み込むと、ホテルの本数を基準に面を足す (残り %d 本、期待 %d 本)"
		% [reloaded.get_total_remaining_hairs(), hotel_hair_count],
	)
	reloaded.free()
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 最後の建物 (街全体) では進めず、「はじめから」は屋敷・手の強化なし・成績なしに戻す
func _check_last_building_and_new_game() -> void:
	var state: Node = _new_state()
	for _index: int in range(BuildingRulesScript.BUILDING_ORDER.size() - 1):
		make_everyone_happy(state)
		if state.next_building.advance() == null:
			break
	_check(
		state.save_data.building_progress.building_id == BuildingRulesScript.BUILDING_CITY
		and state.save_data.building_records.size() == 3,
		"屋敷からホテル・猫島を経て街全体まで進める",
	)
	make_everyone_happy(state)
	_check(
		not state.next_building.can_advance() and state.next_building.advance() == null,
		"最後の建物 (街全体) では全員がご機嫌でも次へは進まない",
	)
	state.set_hand_upgrade_level(HandRulesScript.UPGRADE_DEXTERITY, 4)
	state.start_new_game()
	_check(
		state.save_data.building_progress.building_id == BuildingProgressScript.BUILDING_MANSION
		and state.save_data.building_records.is_empty()
		and state.get_hand_upgrade_level(HandRulesScript.UPGRADE_DEXTERITY) == 0
		and state.current_layout.rooms.size() == TEST_ROOM_COUNT,
		"「はじめから」は最初の屋敷の作りに戻し、手の強化と成績も消す",
	)
	state.free()
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)


## 検証の屋敷 (毛 TEST_HAIR_COUNT 本・TEST_ROOM_COUNT 部屋) で始めた GameState を作る (呼び出し側が free する)
func _new_state() -> Node:
	SaveStorageScript.delete_save_file(TEST_SAVE_PATH)
	var state: Node = GameStateScript.new()
	state.initialize_from_storage(
		TEST_SAVE_PATH,
		PackedStringArray([
			"%s%d" % [MansionTuningScript.ARG_HAIR_COUNT, TEST_HAIR_COUNT],
			"%s%d" % [MansionTuningScript.ARG_ROOM_COUNT, TEST_ROOM_COUNT],
		]),
	)
	# 引数は検証の屋敷を軽くするためだけに渡しており、進んだ時の保存は通常の起動と同じに確かめる
	state.launched_with_cmdline_override = false
	return state


## state の今いる建物の住人全員の機嫌を 1.0 (ご機嫌) にする (integration・screenshot からも使う)
static func make_everyone_happy(state: Node) -> void:
	var moods: Dictionary = state.save_data.building_progress.resident_moods
	for resident_key: Variant in moods.keys():
		moods[resident_key] = 1.0
