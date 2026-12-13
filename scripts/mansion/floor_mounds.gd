class_name FloorMounds
extends RefCounted
## 部屋の床にわざと置く、毛の山 (issue #146)。owner の指示「「山」みたいなのをわざといくつか作っておく」に合わせ、乱数の
## 起伏ではなく、部屋ごとに場所と大きさを決めて置く。山は円錐に近い形で、てっぺんを丸め、すそ野はなだらかに床の層へ
## つながる (2026-12-06 に owner が不自然と言った、上が平らで側面が急な台地の形にしない)。
## 場所は、扉から部屋へ入る通り道・部屋の中心と開口・開口どうしを結ぶ線・猫と掃除ロボットの通る所・買取業者と加工機の
## 並ぶ所・アンドロイドの立つ所・最初に立つ所と、部屋の物 (家具・低い物) からすそ野ごと離し、壁からは頂を離す。屋敷の作り (layout)
## だけから決め、同じ調整値からは同じ場所に同じ山ができる。

## 猫の通り道の計算 (猫が歩く折れ線)
const CatRulesScript := preload("res://scripts/automation/cat_rules.gd")
## 掃除ロボットの回る順の計算 (部屋の中の 8 の字の輪)
const RobotRulesScript := preload("res://scripts/automation/robot_rules.gd")
## 決まった所を順に回る動きの時刻の計算 (部屋に着いてから輪を走り出すまでの秒)
const RouteClockScript := preload("res://scripts/automation/route_clock.gd")
## アンドロイドの立つ所と加工機の並びの決まり
const BigToolSiteScript := preload("res://scripts/tools/big_tool_site.gd")
## 道具の一覧 (加工機を並べられる台数)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")

## 山のすそ野の半径の上限と下限 (m)。層の上に足す高さは、上限の山で約 0.74 m、下限の山で約 0.43 m (rise(0, 半径))。
## 部屋の中の空いた所が狭い時は、同じ形を縮めて置き、下限より狭い所には置かない
const RADIUS_MAX_M: float = 1.2
const RADIUS_MIN_M: float = 0.7
## 斜面のいちばん急な所の傾き (高さ ÷ 水平の距離。0.85 は約 40 度)。絡み合った毛が崩れずに留まる角度として、乾いた砂の
## 安息角 (30〜35 度) より急にした。てっぺんから水平に 0.5 m 離れた所で、どの大きさの山も約 0.35 m 低くなる急さ。
## 0.9 では壁際の吹きだまりの傾きと重なった所が 45 度を超えた (CI run 47744251667 の selfcheck で 1.04)
const SLOPE: float = 0.85
## 形の基準のすそ野の半径 (m)。てっぺんを丸める幅 (TIP_ROUND)・急な斜面が続く所 (STEEP_END) はこれに対する長さで、
## 半径を変えた山はこの形を縦横同じ比で縮める (傾きは変わらない)
const BASE_RADIUS_M: float = 1.2
const TIP_ROUND_M: float = 0.1
const STEEP_END_M: float = 0.65
## 壁の内面から頂までの距離の下限 (m)。頂から 0.5 m の所でも壁際の吹きだまりが数 cm しか足されない距離
const WALL_CLEARANCE_M: float = 1.1
## 猫・掃除ロボット・買取業者など、山を避ける物の体の幅の半分 (m)。すそ野の端からこれだけ離す
const BODY_CLEARANCE_M: float = 0.3
## 1 部屋に置く山の数の上限
const PER_ROOM: int = 2
## 置き場所を探す格子の間隔 (m)
const SEARCH_STEP_M: float = 0.15
## 掃除ロボットの輪を調べる時刻の間隔 (秒)
const ROBOT_SAMPLE_SECONDS: float = 0.25


## 中心 (XZ) からの水平の距離 distance の所に、すそ野の半径 radius の山が床の層に足す高さ (m)。すそ野の外は 0。
## 頂のまわり (TIP_ROUND) は放物線で丸め、STEEP_END までは傾き SLOPE の直線、その先はすそ野の端で傾き 0 になる放物線
static func rise(distance: float, radius: float) -> float:
	var scale: float = radius / BASE_RADIUS_M
	var x: float = distance / scale
	var tail: float = BASE_RADIUS_M - STEEP_END_M
	var h: float
	if x >= BASE_RADIUS_M:
		return 0.0
	if x >= STEEP_END_M:
		h = (BASE_RADIUS_M - x) * (BASE_RADIUS_M - x) / (2.0 * tail)
	elif x >= TIP_ROUND_M:
		h = (STEEP_END_M - x) + tail * 0.5
	else:
		h = (
			(TIP_ROUND_M * TIP_ROUND_M - x * x) / (2.0 * TIP_ROUND_M)
			+ (STEEP_END_M - TIP_ROUND_M) + tail * 0.5
		)
	return scale * SLOPE * h


## point (ワールド座標の XZ) に、山の並び mounds ({"center": Vector2, "radius": float}) が足す高さ (m)
static func rise_at(point: Vector2, mounds: Array) -> float:
	var total: float = 0.0
	for mound: Dictionary in mounds:
		total += rise(point.distance_to(mound["center"]), mound["radius"])
	return total


## 床の範囲 bounds (ワールド座標の XZ) に置く山の並び ({"center": Vector2, "radius": float})。blockers は高い物と人物の
## 立つ所の範囲 (HairField の除外範囲の形)、avoid は avoid_in_room の形 ({"segments", "points"}) に扉から入る通り道
## ("paths"・"path_half_width") を足したもの。大きい山を置ける所から順に PER_ROOM 個まで選ぶ
static func sites(bounds: Rect2, blockers: Array, avoid: Dictionary) -> Array[Dictionary]:
	var chosen: Array[Dictionary] = []
	var area: Rect2 = bounds.grow(-WALL_CLEARANCE_M)
	if area.size.x < 0.0 or area.size.y < 0.0:
		return chosen
	var steps := Vector2i((area.size / SEARCH_STEP_M).floor()) + Vector2i.ONE
	for _round: int in range(PER_ROOM):
		var best: Dictionary = {}
		for z: int in range(steps.y):
			for x: int in range(steps.x):
				var p: Vector2 = area.position + Vector2(x, z) * SEARCH_STEP_M
				var fit: float = _fit_radius(p, blockers, avoid, chosen)
				if fit >= RADIUS_MIN_M and (best.is_empty() or fit > float(best["radius"]) + 0.0001):
					best = {"center": p, "radius": fit}
		if best.is_empty():
			break
		chosen.append(best)
	return chosen


## p を頂にした時に、避ける物に届かないすそ野の半径 (上限 RADIUS_MAX_M)
static func _fit_radius(
	p: Vector2, blockers: Array, avoid: Dictionary, chosen: Array[Dictionary]
) -> float:
	var fit: float = RADIUS_MAX_M
	for footprint: Dictionary in blockers:
		fit = minf(fit, FloorDrift._distance_to(p, footprint) - BODY_CLEARANCE_M)
	var segments: PackedVector2Array = avoid.get("segments", PackedVector2Array())
	for i: int in range(0, segments.size() - 1, 2):
		fit = minf(fit, _to_segment(p, segments[i], segments[i + 1]) - BODY_CLEARANCE_M)
	for point: Vector2 in avoid.get("points", PackedVector2Array()):
		fit = minf(fit, p.distance_to(point) - BODY_CLEARANCE_M)
	var paths: PackedVector2Array = avoid.get("paths", PackedVector2Array())
	var path_half: float = avoid.get("path_half_width", 0.0)
	for i: int in range(0, paths.size() - 1, 2):
		fit = minf(fit, _to_segment(p, paths[i], paths[i + 1]) - path_half)
	for mound: Dictionary in chosen:
		fit = minf(fit, p.distance_to(mound["center"]) - float(mound["radius"]))
	return fit


## p から from と to を結ぶ線分までの距離 (m)
static func _to_segment(p: Vector2, from: Vector2, to: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, to))


## 部屋 room の中で山が避ける所。"segments" (ワールド座標の XZ。2 点ずつ) は猫の通り道の折れ線・掃除ロボットが部屋を
## 移る道 (猫と同じく部屋の中心と開口を通る)・掃除ロボットが部屋の中で走る輪・部屋の中心から各開口への線・開口どうしを
## 結ぶ線。"points" はアンドロイドの立つ所、最初の部屋の買取業者・加工機の並び・最初に立つ所。doors は部屋の開口の
## 中ほど (ワールド座標の XZ)
static func avoid_in_room(
	layout: MansionLayout, room: MansionLayout.RoomDef, doors: PackedVector2Array
) -> Dictionary:
	var segments := PackedVector2Array()
	var all_rooms: Array[StringName] = []
	for each: MansionLayout.RoomDef in layout.rooms:
		all_rooms.append(each.room_id)
	var routes: Array[Dictionary] = CatRulesScript.build_routes(layout)
	routes.append(RobotRulesScript.build_route(layout, all_rooms))
	for route: Dictionary in routes:
		for stop: Dictionary in route["stops"]:
			var path: Array = stop.get("path", [stop["point"]])
			for i: int in range(1, path.size()):
				segments.append_array([_xz(path[i - 1]), _xz(path[i])])
	for i: int in range(doors.size()):
		segments.append_array([_xz(room.center), doors[i]])
		for j: int in range(i + 1, doors.size()):
			segments.append_array([doors[i], doors[j]])
	var points := PackedVector2Array()
	var loop: Dictionary = RobotRulesScript.build_route(layout, [room.room_id] as Array[StringName])
	var sizes: Dictionary = {room.room_id: room.size}
	# 輪は時刻を刻んで折れ線にし、刻みの間を走る所も線分として避ける
	var t: float = RouteClockScript.MOVE_SECONDS
	var last: Vector2 = _xz(RobotRulesScript.position_at(loop, t, sizes))
	while t < RobotRulesScript.ROOM_SECONDS:
		t = minf(t + ROBOT_SAMPLE_SECONDS, RobotRulesScript.ROOM_SECONDS)
		var next: Vector2 = _xz(RobotRulesScript.position_at(loop, t, sizes))
		segments.append_array([last, next])
		last = next
	points.append(_xz(BigToolSiteScript.android_spot(layout, room)))
	if room == layout.rooms[0]:
		var trader: Vector2 = _xz(MansionWorld.trader_spot(layout))
		points.append(trader)
		for i: int in range(ToolCatalogScript.max_owned(ToolCatalogScript.TOOL_HAIR_PROCESSOR)):
			points.append(trader + Vector2(
				BigToolSiteScript.PROCESSOR_ROW_START_M + BigToolSiteScript.PROCESSOR_SPACING_M * i,
				-BigToolSiteScript.PROCESSOR_NORTH_OFFSET_M,
			))
		points.append(_xz(layout.spawn_position))
	return {"segments": segments, "points": points}


## point の水平の位置 (XZ)
static func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
