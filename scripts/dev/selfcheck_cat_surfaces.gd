extends RefCounted
## 猫が足元の面と昼寝の面を選ぶ計算 (CatRules) の検証。どの建物でも、同時に昼寝する猫の体が重ならず、面の上で寝るか
## (scripts/dev/selfcheck_automation.gd から呼ぶ)。

## 猫の通り道・昼寝の面の計算
const CatRulesScript := preload("res://scripts/automation/cat_rules.gd")
## 決まった所を順に回る動きの時刻の計算
const RouteClockScript := preload("res://scripts/automation/route_clock.gd")
## 建物の並び
const BuildingRulesScript := preload("res://scripts/building/building_rules.gd")
## 屋敷レイアウト型スクリプト (表面の種類)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 面ごとの毛データ型スクリプト (毛の色の id)
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")


## 猫の面の選び方の検証をすべて実行し、判定を selfcheck 本体に記録する
static func run_all(checker: SceneTree) -> void:
	_check_surface_choice(checker)
	_check_nap_spots(checker)


## 猫の足元の面 (カーペットの上ならカーペット、外と片方の軸だけ入る所は床) と、昼寝の面 (上を向いたソファを
## カーペットより先に選び、上を向いていないソファの面は選ばず、どちらも無ければ null) を、座標の決まった屋敷で確かめる。
## 回転した家具が向きどおりの範囲を塞ぐことも確かめる
static func _check_surface_choice(checker: SceneTree) -> void:
	var layout: MansionLayout = MansionLayout.new()
	var room: MansionLayout.RoomDef = MansionLayout.RoomDef.new()
	room.room_id = &"r"
	room.size = Vector3(6.0, 3.0, 6.0)
	layout.rooms.append(room)
	var floor_surface: MansionLayout.SurfaceDef = _surface(&"floor", MansionLayoutScript.SURFACE_FLOOR)
	floor_surface.extents = Vector2(6.0, 6.0)
	var carpet: MansionLayout.SurfaceDef = _surface(&"carpet", MansionLayoutScript.SURFACE_CARPET)
	carpet.center = Vector3(1.0, 0.02, 1.0)
	carpet.extents = Vector2(2.0, 1.0)
	layout.surfaces.append(floor_surface)
	layout.surfaces.append(carpet)
	var under: Array[StringName] = []
	for point: Vector3 in [
		Vector3(1.5, 0.0, 1.2), Vector3(-1.0, 0.0, -1.0), Vector3(1.5, 0.0, 2.0), Vector3(2.5, 0.0, 1.2)
	]:
		under.append(CatRulesScript.surface_under(layout, &"r", point).surface_id)
	checker._check(
		under == [&"carpet", &"floor", &"floor", &"floor"],
		"猫の足元はカーペットの中ならカーペット、外・X だけ入る所・Z だけ入る所は床 (実際: %s)" % str(under),
	)
	checker._check(
		CatRulesScript.nap_surface_for(layout, 0, []) == carpet,
		"ソファが無い屋敷では、上を向いたカーペットで昼寝する",
	)
	var sofa_back: MansionLayout.SurfaceDef = _surface(&"sofa_back", MansionLayoutScript.SURFACE_SOFA)
	sofa_back.basis = Basis(Vector3.RIGHT, PI * 0.5)
	layout.surfaces.append(sofa_back)
	checker._check(
		CatRulesScript.nap_surface_for(layout, 0, []) == carpet,
		"上を向いていないソファの面 (背もたれ) では昼寝せず、カーペットを選ぶ",
	)
	var sofa_arm: MansionLayout.SurfaceDef = _surface(&"sofa_arm", MansionLayoutScript.SURFACE_SOFA)
	sofa_arm.extents = Vector2(0.19, 0.66)
	layout.surfaces.append(sofa_arm)
	checker._check(
		CatRulesScript.nap_surface_for(layout, 0, []) == carpet,
		"猫の胴が載らない細いソファの面 (肘掛け) では昼寝せず、カーペットを選ぶ",
	)
	var sofa_seat: MansionLayout.SurfaceDef = _surface(&"sofa_seat", MansionLayoutScript.SURFACE_SOFA)
	layout.surfaces.append(sofa_seat)
	checker._check(
		CatRulesScript.nap_surface_for(layout, 0, []) == sofa_seat,
		"上を向いたソファの座面があれば、カーペットより先にソファで昼寝する",
	)
	checker._check(
		CatRulesScript.nap_surface_for(layout, 0, [&"sofa_seat"]) == carpet
		and CatRulesScript.nap_surface_for(layout, 0, [&"sofa_seat", &"carpet"]) == null,
		"ほかの猫が昼寝するソファは選ばず空いたカーペットで昼寝し、空いた面が無ければ昼寝しない (null)",
	)
	var bare: MansionLayout = MansionLayout.new()
	bare.rooms.append(room)
	bare.surfaces.append(floor_surface)
	checker._check(
		CatRulesScript.nap_surface_for(bare, 0, []) == null,
		"ソファもカーペットも無い屋敷では昼寝の面が無い (null)",
	)
	var turned: MansionLayout.ObjectDef = MansionLayout.ObjectDef.new()
	turned.room_id = &"r"
	turned.object_kind = MansionLayoutScript.OBJECT_TABLE
	turned.size = Vector3(2.0, 1.0, 0.2)
	turned.rotation_y = PI * 0.5
	layout.objects.append(turned)
	checker._check(
		CatRulesScript.is_blocked(layout, &"r", Vector3(0.0, 0.0, 0.9))
		and not CatRulesScript.is_blocked(layout, &"r", Vector3(0.9, 0.0, 0.0)),
		"90 度回した細長い家具は、回した向き (Z) の範囲を塞ぎ、回す前の向き (X) の範囲は塞がない",
	)


## 実際に遊ぶ時の部屋と物の数で組んだどの建物でも、同じ時刻に昼寝する猫の体が重ならず、猫の胴がどちらを向いてもソファかカーペットの面の中に収まり、面の高さにあり、
## カーペットの上で家具にめり込まないか。体どうしは、向きによらず重ならない距離 (足元から鼻先か尾までの長い方の 2 倍) で比べる
static func _check_nap_spots(checker: SceneTree) -> void:
	var bounds: AABB = CatShape.body_mesh(SurfaceHairScript.COLOR_WHITE).get_aabb()
	var body_length: float = 2.0 * maxf(absf(bounds.position.z), absf(bounds.end.z))
	var torso_reach: float = (CatShape.SPINE[-1][0] as Vector2).y
	for index: int in range(BuildingRulesScript.BUILDING_ORDER.size()):
		var building_id: StringName = BuildingRulesScript.building_id_at(index)
		var layout: MansionLayout = MansionBuilder.build_layout(
			BuildingRulesScript.building_tuning(null, index), building_id
		)
		var routes: Array[Dictionary] = CatRulesScript.build_routes(layout)
		var napping: int = 0
		var closest: float = INF
		var off_surface: Array[String] = []
		var cycle: float = float(routes[0]["cycle_seconds"])
		for step: int in range(ceili(cycle)):
			var spots: Array[Vector3] = []
			for route: Dictionary in routes:
				var stop_index: int = RouteClockScript.stop_index_at(route, float(step))
				var stop: Dictionary = route["stops"][stop_index]
				var stayed: float = RouteClockScript.seconds_in_stop(route, float(step))
				if not bool(stop["nap"]) or stayed < RouteClockScript.MOVE_SECONDS:
					continue
				var spot: Vector3 = RouteClockScript.position_at(route, float(step))
				for other: Vector3 in spots:
					closest = minf(closest, spot.distance_to(other))
				spots.append(spot)
				var surface: MansionLayout.SurfaceDef = layout.find_surface(stop["surface_id"])
				var local: Vector3 = surface.frame().affine_inverse() * spot
				if (
					absf(local.x) + torso_reach > surface.extents.x * 0.5
					or absf(local.z) + torso_reach > surface.extents.y * 0.5
					or absf(local.y) > 0.001
					or not surface.surface_type in CatRulesScript.NAP_SURFACE_TYPES
					or (
						surface.surface_type == MansionLayoutScript.SURFACE_CARPET
						and CatRulesScript.is_blocked(layout, surface.room_id, spot)
					)
				):
					off_surface.append("%s: %s" % [route["name"], str(spot)])
			napping = maxi(napping, spots.size())
		checker._check(
			napping == routes.size() and closest > body_length and off_surface.is_empty(),
			(
				"%s (%d 部屋) の猫 %d 匹は同時に昼寝しても体が重ならず、ソファかカーペットの面の上で寝る"
				+ " (同時に寝た猫: %d / 最も近い距離: %.2f m / 体の長さ: %.2f m / 面から外れた猫: %s)"
			)
			% [
				building_id,
				layout.rooms.size(),
				routes.size(),
				napping,
				closest,
				body_length,
				str(off_surface),
			],
		)


## 部屋 r の、中心が原点で上を向いた幅 1 m の面 (検証用)
static func _surface(surface_id: StringName, surface_type: StringName) -> MansionLayout.SurfaceDef:
	var surface: MansionLayout.SurfaceDef = MansionLayout.SurfaceDef.new()
	surface.surface_id = surface_id
	surface.room_id = &"r"
	surface.surface_type = surface_type
	return surface
