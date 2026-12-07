class_name ObjectShapes
extends RefCounted
## 形を自作する物 (スーツの上着とハンガー・椅子に掛けたニット・カーペット) の、箱の形だけでは物に見えない所を
## 足すメッシュ (肩の丸み・襟と前の合わせ・ボタン・ハンガー・ニットの縁の丸みと房・カーペットの房)。
## 毛が乗る面 (MansionBuilder の箱の比率) は変えず、足す形は毛の面の外か、毛の根元を隠さない浅さに置く (issue #147)。
## 座標は物の局所 (底面の中心が原点・前が +Z)。材質は MansionWorld が貼る (頂点の色は使わない)。

## 毛の面の比率と、上着・ニットの形の比率の単一情報源
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 上着の前の合わせ・襟の縁の筒の半径 (m)。濃い色の縁取りとして遊ぶ距離から見える太さ
const SUIT_EDGE_RADIUS_M: float = 0.003
## 上着の縁取り・ボタンが、前身頃の毛の面から出る高さ (m)。毛の根元は面から
## HairField.SURFACE_LIFT_M 以上浮くため、それより低くして根元を足した形の中に埋めない
const TRIM_PROTRUSION_M: float = 0.001
## ニットの縁 (座面の前の角と垂れの裾) の筒の半径の、掛け布の厚みに対する比。筒の中心は厚みの中心のため、
## 面から出る高さは厚みの 5% (掛け布の厚み約 2 cm で約 1 mm) で、毛の根元の浮き (HairField.SURFACE_LIFT_M) より低い。
## 箱の角は筒の外に残り、筒は角に沿う浅い盛り上がりに見える (角を覆う半径にすると面から出て根元を埋める)
const KNIT_EDGE_RADIUS_RATIO: float = 0.55
## シャツの襟の、上着の上端から上へ出る高さ (m) と厚み (m)。上着の四角い輪郭の上に白い襟が立って見える大きさ
const SHIRT_COLLAR_RISE_M: float = 0.04
## シャツの襟の厚み (m)
const SHIRT_COLLAR_THICKNESS_M: float = 0.006
## 上着のボタンの半径 (m)。背広のボタンの径 2 cm の見当
const SUIT_BUTTON_RADIUS_M: float = 0.01
## ハンガーの針金の半径 (m)。撮影の距離 (1〜2 m) で線として見える太さ (針金のハンガーの実物 2〜3 mm では消える)
const HANGER_WIRE_RADIUS_M: float = 0.005
## ハンガーの首 (左右の腕が合う所) の、上着の上端からの高さ (m)。シャツの襟 (SHIRT_COLLAR_RISE_M) より上に出て見える高さ
const HANGER_NECK_RISE_M: float = 0.06
## ハンガーのフックが巻く横棒の、ハンガーの首からの高さ (m)。フックの曲がりが横棒を包んで見える高さ
const HANGER_HOOK_RISE_M: float = 0.045
## 床に置くスーツ掛けの横棒の半径 (m)。柱 (太さ 3 cm) より細い、フックが掛かる棒
const RACK_BAR_RADIUS_M: float = 0.008
## ニットの房の長さ (m)・間隔 (m)・太さの半径 (m)。手編みの膝掛けの房の見当
const KNIT_TASSEL_LENGTH_M: float = 0.06
## ニットの房の間隔 (m)
const KNIT_TASSEL_SPACING_M: float = 0.03
## ニットの房の太さの半径 (m)
const KNIT_TASSEL_RADIUS_M: float = 0.005
## カーペットの房の長さ (m)・間隔 (m)・太さの半径 (m)。織りの敷物の短い辺に付く房の見当
const CARPET_FRINGE_LENGTH_M: float = 0.09
## カーペットの房の間隔 (m)
const CARPET_FRINGE_SPACING_M: float = 0.025
## カーペットの房の太さの半径 (m)
const CARPET_FRINGE_RADIUS_M: float = 0.0045

## 形の名前 (mesh に渡す)。上着の肩・上着の前 (襟の縁・合わせ・ボタン)・シャツの襟・ハンガー・ニットの縁・ニットの房・
## カーペットの房
const SHAPE_SUIT_SHOULDERS: StringName = &"suit_shoulders"
## 上着の前の形の名前
const SHAPE_SUIT_FRONT: StringName = &"suit_front"
## シャツの襟の形の名前
const SHAPE_SHIRT_COLLAR: StringName = &"shirt_collar"
## ハンガーの形の名前
const SHAPE_SUIT_HANGER: StringName = &"suit_hanger"
## ニットの縁の形の名前
const SHAPE_KNIT_EDGES: StringName = &"knit_edges"
## ニットの房の形の名前
const SHAPE_KNIT_TASSELS: StringName = &"knit_tassels"
## カーペットの房の形の名前
const SHAPE_CARPET_FRINGE: StringName = &"carpet_fringe"
## 床に置くスーツ掛けの横棒の形の名前
const SHAPE_RACK_BAR: StringName = &"rack_bar"

## "形の名前 大きさ" -> 作ったメッシュ (同じ大きさの物が部屋ごとに並ぶため、1 回だけ作って使い回す)
static var _cache: Dictionary = {}


## 大きさ size の物の、名前 shape の形のメッシュ
static func mesh(shape: StringName, size: Vector3) -> ArrayMesh:
	var key: String = "%s %s" % [shape, size]
	if not _cache.has(key):
		_cache[key] = (Callable(ObjectShapes, String(shape)) as Callable).call(size)
	return _cache[key]


## 上着の肩の丸み (首の付け根から左右の肩先へ下がる、前後に厚い楕円の断面の筒)。前身頃と袖の前の面より奥に収める
static func suit_shoulders(size: Vector3) -> ArrayMesh:
	var jacket: Vector3 = MansionBuilderScript.SUIT_JACKET_SIZE_RATIO * size
	var top: float = MansionBuilderScript.SUIT_JACKET_CENTER_RATIO.y * size.y + jacket.y * 0.5
	var reach: float = jacket.x * 0.5 + MansionBuilderScript.SUIT_SLEEVE_WIDTH_M * 0.6
	var tool: SurfaceTool = SweptMesh.begin()
	var centers: Array[Vector3] = []
	var radii: Array[Vector2] = []
	# 区切りの数は、肩の丸みが撮影で折れ線に見えない数
	var steps: int = 12
	for step: int in range(steps + 1):
		var x: float = lerpf(-reach, reach, float(step) / float(steps))
		var from_neck: float = absf(x) / reach
		# 肩は首の付け根で 5 cm 盛り上がり、肩先で袖の上へなで下ろす。両端は丸く閉じる
		centers.append(Vector3(x, top + 0.05 * (1.0 - from_neck * from_neck) - 0.01, 0.0))
		# 前後の半径は袖の前の毛の面より 5% 奥に収め、袖の前の毛を隠さない
		radii.append(
			Vector2(0.04, jacket.z * MansionBuilderScript.SUIT_SLEEVE_DEPTH_RATIO * 0.5 * 0.95)
			* sqrt(maxf(1.0 - pow(from_neck, 8.0), 0.0))
		)
	SweptMesh.sweep(tool, centers, radii, _white(), Vector3.UP)
	return SweptMesh.finish(tool, SweptMesh.OVERRIDDEN_ROUGHNESS)


## 上着の襟 (ラペル) の左右の縁、前の合わせの線、2 つのボタン。MansionWorld が前身頃より濃い色を貼り、縁取りに見せる
static func suit_front(size: Vector3) -> ArrayMesh:
	var jacket: Vector3 = MansionBuilderScript.SUIT_JACKET_SIZE_RATIO * size
	var center_y: float = MansionBuilderScript.SUIT_JACKET_CENTER_RATIO.y * size.y
	var top: float = center_y + jacket.y * 0.5
	var bottom: float = center_y - jacket.y * 0.5
	var front: float = jacket.z * 0.5
	# 縁の筒の中心は、前身頃の面から TRIM_PROTRUSION_M だけ出る奥に置く
	var edge_z: float = front + TRIM_PROTRUSION_M - SUIT_EDGE_RADIUS_M
	var tool: SurfaceTool = SweptMesh.begin()
	# 左右の襟の縁が前身頃の上の角から胸の V の底 (高さの 3 割下) で合い、そこから前の合わせが裾へ下りる
	var v_point: Vector3 = Vector3(0.0, top - jacket.y * 0.3, edge_z)
	for side: float in [-1.0, 1.0]:
		_add_wire(tool, [
			Vector3(side * jacket.x * 0.17, top, edge_z),
			Vector3(side * jacket.x * 0.08, top - jacket.y * 0.15, edge_z),
			v_point,
		], SUIT_EDGE_RADIUS_M)
	_add_wire(tool, [
		v_point, Vector3(0.0, bottom + jacket.y * 0.1, edge_z), Vector3(jacket.x * 0.06, bottom, edge_z),
	], SUIT_EDGE_RADIUS_M)
	# ボタン: 前の合わせの上に、V の底の下と裾の少し上に 1 つずつ。前身頃の面から TRIM_PROTRUSION_M だけ出る平たい円盤
	for button_y: float in [v_point.y - jacket.y * 0.08, v_point.y - jacket.y * 0.35]:
		var tip: Vector3 = Vector3(0.0, button_y, front + TRIM_PROTRUSION_M)
		SweptMesh.sweep(
			tool,
			[tip + Vector3.FORWARD * 0.003, tip + Vector3.FORWARD * 0.0005, tip] as Array[Vector3],
			[
				Vector2(SUIT_BUTTON_RADIUS_M, SUIT_BUTTON_RADIUS_M),
				Vector2(SUIT_BUTTON_RADIUS_M, SUIT_BUTTON_RADIUS_M) * 0.85,
				Vector2.ZERO,
			] as Array[Vector2],
			_white(),
			Vector3.UP,
		)
	return SweptMesh.finish(tool, SweptMesh.OVERRIDDEN_ROUGHNESS)


## シャツの襟 (首の回りを前後に長い楕円で 1 周する帯)。上着の上端から上へ立ち、MansionWorld が白を貼る
static func shirt_collar(size: Vector3) -> ArrayMesh:
	var jacket: Vector3 = MansionBuilderScript.SUIT_JACKET_SIZE_RATIO * size
	var top: float = MansionBuilderScript.SUIT_JACKET_CENTER_RATIO.y * size.y + jacket.y * 0.5
	var tool: SurfaceTool = SweptMesh.begin()
	var collar: Array[Vector3] = []
	var collar_radii: Array[Vector2] = []
	# 区切りの数は、首の回りの楕円が撮影で角張って見えない数
	var collar_steps: int = 24
	for step: int in range(collar_steps + 1):
		var angle: float = TAU * float(step) / float(collar_steps)
		collar.append(Vector3(
			sin(angle) * jacket.x * 0.17, top + SHIRT_COLLAR_RISE_M * 0.5 + 0.004,
			cos(angle) * jacket.z * 0.45,
		))
		# 断面の横 (基準の上向き) を襟の高さ、縦を厚みにする
		collar_radii.append(Vector2(SHIRT_COLLAR_RISE_M * 0.5, SHIRT_COLLAR_THICKNESS_M * 0.5))
	SweptMesh.sweep(tool, collar, collar_radii, _white(), Vector3.UP)
	return SweptMesh.finish(tool, SweptMesh.OVERRIDDEN_ROUGHNESS)


## 上着を掛けるハンガー (肩の線に沿って下がる左右の腕と、真ん中から上へ出て前に曲がるフック)
static func suit_hanger(size: Vector3) -> ArrayMesh:
	var jacket: Vector3 = MansionBuilderScript.SUIT_JACKET_SIZE_RATIO * size
	var top: float = MansionBuilderScript.SUIT_JACKET_CENTER_RATIO.y * size.y + jacket.y * 0.5
	var reach: float = jacket.x * 0.5 + MansionBuilderScript.SUIT_SLEEVE_WIDTH_M * 0.5
	var neck: Vector3 = Vector3(0.0, top + HANGER_NECK_RISE_M, 0.0)
	var tool: SurfaceTool = SweptMesh.begin()
	_add_wire(tool, [
		Vector3(-reach, top + 0.01, 0.0), Vector3(-reach * 0.5, top + 0.035, 0.0), neck,
		Vector3(reach * 0.5, top + 0.035, 0.0), Vector3(reach, top + 0.01, 0.0),
	], HANGER_WIRE_RADIUS_M)
	add_hanger_hook(tool, size)
	return SweptMesh.finish(tool, SweptMesh.OVERRIDDEN_ROUGHNESS)


## 大きさ size の物のハンガーのフックを tool に足す。フックはハンガーの首から上へ出て、横棒 (rack_bar。首の上
## HANGER_HOOK_RISE_M) を前から後ろへ巻く。フックは YZ の面を通るため、断面の基準にその面に直交する X を渡す
static func add_hanger_hook(tool: SurfaceTool, size: Vector3) -> void:
	var bar: Vector3 = Vector3(0.0, hook_bar_height(size), 0.0)
	_add_wire(tool, [
		bar + Vector3.DOWN * HANGER_HOOK_RISE_M, bar + Vector3(0.0, -0.025, 0.012),
		bar + Vector3(0.0, 0.0, 0.015), bar + Vector3(0.0, 0.016, 0.0),
		bar + Vector3(0.0, 0.004, -0.014), bar + Vector3(0.0, -0.01, -0.012),
	], HANGER_WIRE_RADIUS_M, Vector3.RIGHT)


## ハンガーのフックが巻く棒 (床に置く物は横棒、壁に掛ける物は壁の掛け具) の中心の高さ (m)
static func hook_bar_height(size: Vector3) -> float:
	var jacket: Vector3 = MansionBuilderScript.SUIT_JACKET_SIZE_RATIO * size
	return (
		MansionBuilderScript.SUIT_JACKET_CENTER_RATIO.y * size.y + jacket.y * 0.5
		+ HANGER_NECK_RISE_M + HANGER_HOOK_RISE_M
	)


## 床に置くスーツ掛けの、柱の上でハンガーのフックを受ける横棒 (物の幅の 95%)
static func rack_bar(size: Vector3) -> ArrayMesh:
	var tool: SurfaceTool = SweptMesh.begin()
	_add_rod_along_x(
		tool, Vector3(0.0, hook_bar_height(size), 0.0), size.x * 0.475, RACK_BAR_RADIUS_M
	)
	return SweptMesh.finish(tool, SweptMesh.OVERRIDDEN_ROUGHNESS)


## 椅子に掛けたニットの、座面の前の縁で折れる角の丸みと、垂れの裾の丸み
static func knit_edges(size: Vector3) -> ArrayMesh:
	var throw_center: Vector3 = MansionBuilderScript.KNIT_THROW_CENTER_RATIO * size
	var throw_size: Vector3 = MansionBuilderScript.KNIT_THROW_SIZE_RATIO * size
	var top: float = throw_center.y + throw_size.y * 0.5
	var front: float = throw_center.z + throw_size.z * 0.5
	var thickness: float = throw_size.y
	var half_x: float = throw_size.x * 0.5
	var tool: SurfaceTool = SweptMesh.begin()
	# 角の丸み: 掛け布の上面と垂れの前の面が交わる角の、厚みの中心を通る筒
	_add_rod_along_x(
		tool,
		Vector3(0.0, top - thickness * 0.5, front + thickness * 0.5),
		half_x,
		thickness * KNIT_EDGE_RADIUS_RATIO,
	)
	# 裾の丸み: 垂れの下端を、厚みの中心を通る筒で丸める
	_add_rod_along_x(
		tool,
		Vector3(
			0.0, top - size.y * MansionBuilderScript.KNIT_DRAPE_LENGTH_RATIO, front + thickness * 0.5
		),
		half_x,
		thickness * KNIT_EDGE_RADIUS_RATIO,
	)
	return SweptMesh.finish(tool, SweptMesh.OVERRIDDEN_ROUGHNESS)


## 椅子に掛けたニットの房。垂れの裾から下がる房と、左右の端から座面の上へ外へ流れる房 (垂れは椅子の座面の前の
## 張り地に隠れるため、上から見える左右の端にも付ける)。房は毛の面 (上面と垂れの前の面) の外から出す
static func knit_tassels(size: Vector3) -> ArrayMesh:
	var throw_center: Vector3 = MansionBuilderScript.KNIT_THROW_CENTER_RATIO * size
	var throw_size: Vector3 = MansionBuilderScript.KNIT_THROW_SIZE_RATIO * size
	var bottom: float = throw_center.y - throw_size.y * 0.5
	var front: float = throw_center.z + throw_size.z * 0.5
	var back: float = throw_center.z - throw_size.z * 0.5
	var thickness: float = throw_size.y
	var half_x: float = throw_size.x * 0.5
	var drape_bottom: float = (
		throw_center.y + throw_size.y * 0.5 - size.y * MansionBuilderScript.KNIT_DRAPE_LENGTH_RATIO
	)
	var tool: SurfaceTool = SweptMesh.begin()
	var count: int = int(floor(throw_size.x / KNIT_TASSEL_SPACING_M))
	for index: int in range(count + 1):
		var x: float = lerpf(-half_x, half_x, float(index) / float(count))
		var root: Vector3 = Vector3(x, drape_bottom, front + thickness * 0.5)
		_add_strand(tool, [
			root, root + Vector3(0.0, -KNIT_TASSEL_LENGTH_M * 0.5, 0.002),
			root + Vector3(0.0, -KNIT_TASSEL_LENGTH_M, 0.004),
		], KNIT_TASSEL_RADIUS_M)
	var side_count: int = int(floor(throw_size.z / KNIT_TASSEL_SPACING_M))
	for side: float in [-1.0, 1.0]:
		for index: int in range(1, side_count):
			var z: float = lerpf(back, front, float(index) / float(side_count))
			# 付け根は側面の下の端のすぐ外。座面に沿って外へ流し、先を少し前後に散らす
			var root: Vector3 = Vector3(
				side * (half_x + KNIT_TASSEL_RADIUS_M), bottom + KNIT_TASSEL_RADIUS_M, z
			)
			var sway: float = sin(float(index) * 1.7 + side) * 0.008
			_add_strand(tool, [
				root, root + Vector3(side * KNIT_TASSEL_LENGTH_M * 0.5, 0.0, sway * 0.5),
				root + Vector3(side * KNIT_TASSEL_LENGTH_M, -KNIT_TASSEL_RADIUS_M * 0.5, sway),
			], KNIT_TASSEL_RADIUS_M)
	return SweptMesh.finish(tool, SweptMesh.OVERRIDDEN_ROUGHNESS)


## カーペットの短い辺の両端から床に沿って外へ伸びる房
static func carpet_fringe(size: Vector3) -> ArrayMesh:
	# 房は長い向きの両端 (短い辺) に付ける。along は辺に沿う向き、out は辺から外へ出る向き
	var long_x: bool = size.x >= size.z
	var along: Vector3 = Vector3.BACK if long_x else Vector3.RIGHT
	var out: Vector3 = Vector3.RIGHT if long_x else Vector3.BACK
	var half_long: float = (size.x if long_x else size.z) * 0.5
	var half_edge: float = (size.z if long_x else size.x) * 0.5 * 0.9
	var tool: SurfaceTool = SweptMesh.begin()
	var count: int = int(floor(half_edge * 2.0 / CARPET_FRINGE_SPACING_M))
	for end: float in [-1.0, 1.0]:
		for index: int in range(count + 1):
			var root: Vector3 = (
				along * lerpf(-half_edge, half_edge, float(index) / float(count))
				+ out * end * (half_long - 0.01) + Vector3.UP * CARPET_FRINGE_RADIUS_M
			)
			# 房の先を少しずつ違う向きへ散らし、揃いすぎた櫛の歯に見えないようにする (位置から決まる散らし方)
			var sway: float = sin(float(index) * 2.3) * 0.012
			_add_strand(tool, [
				root, root + out * end * CARPET_FRINGE_LENGTH_M * 0.5 + along * sway * 0.5,
				root + out * end * CARPET_FRINGE_LENGTH_M + along * sway + Vector3.DOWN * 0.002,
			], CARPET_FRINGE_RADIUS_M)
	return SweptMesh.finish(tool, SweptMesh.OVERRIDDEN_ROUGHNESS)


## 中心の並び centers を通る、太さ radius の一様な針金を足す (両端は丸めずに切る)。
## reference は針金が通る面に直交する向き (既定は前後の向きで、XY の面を通る針金)。面に直交する向きを渡すと、
## 進む向きが基準と平行になる所が無く、隣り合う断面の向きが入れ替わって筒がくびれない
static func _add_wire(
	tool: SurfaceTool, centers: Array, radius: float, reference: Vector3 = Vector3.BACK
) -> void:
	var path: Array[Vector3] = []
	path.assign(centers)
	var radii: Array[Vector2] = []
	for _point: Vector3 in path:
		radii.append(Vector2(radius, radius))
	SweptMesh.sweep(tool, path, radii, _white(), reference)


## 中心の並び centers を通り、先を丸く閉じた同じ太さ (半径 radius) の房を 1 本足す
static func _add_strand(tool: SurfaceTool, centers: Array, radius: float) -> void:
	var path: Array[Vector3] = []
	path.assign(centers)
	# 先は細らせず、半径の半分だけ先で丸く閉じる (細らせると糸ではなく棘に見えた)
	var tip: Vector3 = path[-1]
	path.append(tip + (tip - path[-2]).normalized() * radius * 0.5)
	var thread: Vector2 = Vector2(radius, radius)
	var radii: Array[Vector2] = [thread, thread, thread * 0.9, Vector2.ZERO]
	SweptMesh.sweep(tool, path, radii, _white(), Vector3.UP)


## 中心 center を通り X に沿う長さ half_x * 2 の、半径 radius の筒を足す (両端は半径の半分の断面で止め、蓋はしない)
static func _add_rod_along_x(
	tool: SurfaceTool, center: Vector3, half_x: float, radius: float
) -> void:
	var path: Array[Vector3] = [
		center + Vector3.LEFT * (half_x + radius * 0.2), center + Vector3.LEFT * half_x,
		center + Vector3.RIGHT * half_x, center + Vector3.RIGHT * (half_x + radius * 0.2),
	]
	var radii: Array[Vector2] = [
		Vector2(radius, radius) * 0.5, Vector2(radius, radius), Vector2(radius, radius),
		Vector2(radius, radius) * 0.5,
	]
	SweptMesh.sweep(tool, path, radii, _white(), Vector3.UP)


## 頂点の色の決め方 (材質を MansionWorld が上書きするため使わない。白にする)
static func _white() -> Callable:
	return func(_point: Vector3) -> Color: return Color.WHITE
