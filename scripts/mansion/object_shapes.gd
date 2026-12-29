class_name ObjectShapes
extends RefCounted
## スーツ掛け (上着・ハンガー・台) の形と、椅子に掛けたニット・カーペットの、箱の形だけでは物に見えない所を足すメッシュ
## (ニットの縁の丸みと房・カーペットの房)。スーツ掛けの形は designs/clothes の設計から `make models` で作る (ADR 0004)。
## 毛が乗る面 (MansionBuilder の箱の比率) は変えず、足す形は毛の面の外か、毛の根元を隠さない浅さに置く (issue #147)。
## 座標は物の局所 (底面の中心が原点・前が +Z)。材質は MansionWorld が貼る (頂点の色は使わない)。

## 毛の面の比率と、上着・ニットの形の比率の単一情報源
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## ニットの縁 (座面の前の角と垂れの裾) の筒の半径の、掛け布の厚みに対する比。筒の中心は厚みの中心のため、
## 面から出る高さは厚みの 5% (掛け布の厚み約 2 cm で約 1 mm) で、毛の根元の浮き (HairField.SURFACE_LIFT_M) より低い。
## 箱の角は筒の外に残り、筒は角に沿う浅い盛り上がりに見える (角を覆う半径にすると面から出て根元を埋める)
const KNIT_EDGE_RADIUS_RATIO: float = 0.55
## スーツ掛けの設計で、ハンガーのフックが巻く棒の中心の高さ (m)。壁掛けの掛け具もこの高さに付ける
const HOOK_BAR_HEIGHT_M: float = 1.4845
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

## 形の名前 (mesh に渡す)。上着の胴と肩
const SHAPE_SUIT_JACKET: StringName = &"suit_jacket"
## 上着の左の袖の形の名前
const SHAPE_SLEEVE_LEFT: StringName = &"sleeve_left"
## 上着の右の袖の形の名前
const SHAPE_SLEEVE_RIGHT: StringName = &"sleeve_right"
## 上着のボタンの形の名前
const SHAPE_SUIT_BUTTONS: StringName = &"suit_buttons"
## シャツの襟の形の名前
const SHAPE_SHIRT_COLLAR: StringName = &"shirt_collar"
## ハンガーの形の名前
const SHAPE_SUIT_HANGER: StringName = &"suit_hanger"
## 床に置くスーツ掛けの台の形の名前
const SHAPE_STAND_BASE: StringName = &"stand_base"
## 床に置くスーツ掛けの柱の形の名前
const SHAPE_STAND_POLE: StringName = &"stand_pole"
## 床に置くスーツ掛けの横棒の形の名前
const SHAPE_STAND_BAR: StringName = &"stand_bar"
## ニットの縁の形の名前
const SHAPE_KNIT_EDGES: StringName = &"knit_edges"
## ニットの房の形の名前
const SHAPE_KNIT_TASSELS: StringName = &"knit_tassels"
## カーペットの房の形の名前
const SHAPE_CARPET_FRINGE: StringName = &"carpet_fringe"

## スーツ掛けの形の名前 -> 設計の [glb の名前, 部品の名前]。どれも物の大きさ (MansionBuilder の OBJECT_PRESETS) で設計してある
const SUIT_RACK_DESIGNS: Dictionary = {
	SHAPE_SUIT_JACKET: ["suit", &"cloth"],
	SHAPE_SLEEVE_LEFT: ["sleeve", &"cloth"],
	SHAPE_SLEEVE_RIGHT: ["sleeve", &"cloth"],
	SHAPE_SUIT_BUTTONS: ["suit", &"trim"],
	SHAPE_SHIRT_COLLAR: ["suit", &"shirt"],
	SHAPE_SUIT_HANGER: ["hanger", &"metal"],
	SHAPE_STAND_BASE: ["stand", &"base"],
	SHAPE_STAND_POLE: ["stand", &"pole"],
	SHAPE_STAND_BAR: ["stand", &"bar"],
}

## "形の名前 大きさ" -> 作ったメッシュ (同じ大きさの物が部屋ごとに並ぶため、1 回だけ作って使い回す)
static var _cache: Dictionary = {}


## 大きさ size の物の、名前 shape の形のメッシュ
static func mesh(shape: StringName, size: Vector3) -> ArrayMesh:
	var key: String = "%s %s" % [shape, size]
	if not _cache.has(key):
		_cache[key] = (
			_suit_rack_mesh(shape, size)
			if SUIT_RACK_DESIGNS.has(shape)
			else (Callable(ObjectShapes, String(shape)) as Callable).call(size)
		)
	return _cache[key]


## 設計から作ったスーツ掛けの形を、大きさ size の物に合わせて伸び縮みさせたメッシュ。袖は上着の胴の左右の外に置く。
## 袖の幅は毛の面 (MansionBuilder.SUIT_SLEEVE_WIDTH_M) が物の大きさに依らないため変えない
static func _suit_rack_mesh(shape: StringName, size: Vector3) -> ArrayMesh:
	var fit: Vector3 = (
		size / MansionBuilderScript.preset_for_kind(MansionLayout.OBJECT_SUIT_RACK)["size"]
	)
	var frame: Transform3D = Transform3D(Basis.from_scale(fit), Vector3.ZERO)
	if shape in [SHAPE_SLEEVE_LEFT, SHAPE_SLEEVE_RIGHT]:
		var side: float = -1.0 if shape == SHAPE_SLEEVE_LEFT else 1.0
		frame = Transform3D(
			# 右の袖は左の袖を後ろ向きに回して使う (裏返すと面の表裏が逆になる)
			Basis(Vector3.UP, 0.0 if side < 0.0 else PI).scaled(Vector3(1.0, fit.y, fit.z)),
			Vector3(
				side * (
					MansionBuilderScript.SUIT_JACKET_SIZE_RATIO.x * size.x
					+ MansionBuilderScript.SUIT_SLEEVE_WIDTH_M
				) * 0.5,
				0.0,
				0.0,
			),
		)
	var builder: ModelBuilder = ModelBuilder.new()
	builder.design_part(
		"res://assets/models/clothes/%s.glb" % SUIT_RACK_DESIGNS[shape][0],
		SUIT_RACK_DESIGNS[shape][1],
		null,
		frame,
	)
	var built: MeshInstance3D = builder.build("SuitRack")
	var suit_mesh: ArrayMesh = built.mesh
	built.free()
	return suit_mesh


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
