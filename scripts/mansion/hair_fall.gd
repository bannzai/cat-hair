extends RefCounted
## 物を置いた後の屋敷に、毛を上から一様に降らせた時に各面が受け止める割合 (面の hair_weight) を決める純粋な計算 (issue #133)。
## 上を向いた面 (床・座面・天面・台の上) は、真上から落ちた毛が最初に当たる所の広さで受け止め、物の真下の床は受け止めない。
## 縦の面 (背もたれ・側面・前の面) は、そばを落ちる毛が付く分として、面積に VERTICAL_FACE_DENSITY_RATIO を掛けた分を受け止める。
## どちらも面の素材の付きやすさ (面積あたりの量) を掛ける。1 本ずつ落とすと既定の本数で屋敷を作るたびに数万回の判定が要るため、
## 格子の 1 区画を一様に降る毛の束とみなして、区画ごとに最初に当たる面を数える。

## 屋敷レイアウト型スクリプト
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 物の毛の面の決まり (上を向いた面か)
const ObjectFaceRules := preload("res://scripts/mansion/object_face_rules.gd")

## 縦の面の面積あたりの量の、上を向いた面に対する比率。owner の指定 (issue #123) で縦の面は上を向いた面より少なく 0 にしない。
## 0.35 は、玄関の上着の前の面 (縦の面だけの物) と同じくらいのまばらさに見える量として PR #125 で選んだ値
const VERTICAL_FACE_DENSITY_RATIO: float = 0.35
## 床の受ける面積を数える格子の間隔 (m)。物の足元の縁 (幅 0.5 m 以上) を 5 区画以上で表せる幅
const FLOOR_CELL_M: float = 0.1
## 物の上を向いた面の受ける面積を数える格子の間隔 (m)。いちばん細い面 (肘掛けの上。幅約 6 cm) にも 1 区画以上が入る幅
const FACE_CELL_M: float = 0.05


## layout の各面の hair_weight を、部屋ごとの重みの合計 room_budgets (room_id -> float) を、降らせた毛を受け止める量の比で
## 部屋の面に分けた値にする。densities は面 id ごとの面積あたりの付きやすさ (全部の面の分)、owners は物の面 id ごとの物
## (ObjectDef。床の面には無い)。部屋の面がどれも受け止めない時は、部屋の面に等しく分ける
static func assign_weights(
	layout: MansionLayout, room_budgets: Dictionary, densities: Dictionary, owners: Dictionary
) -> void:
	var blockers: Array[Dictionary] = fall_blockers(layout)
	for room: MansionLayout.RoomDef in layout.rooms:
		var room_surfaces: Array[MansionLayout.SurfaceDef] = []
		var catches: Array[float] = []
		var catch_sum: float = 0.0
		for surface: MansionLayout.SurfaceDef in layout.surfaces:
			if surface.room_id != room.room_id:
				continue
			var caught: float = catch_area(blockers, surface, owners.get(surface.surface_id)) * float(
				densities[surface.surface_id]
			)
			room_surfaces.append(surface)
			catches.append(caught)
			catch_sum += caught
		var budget: float = float(room_budgets.get(room.room_id, 0.0))
		for index: int in range(room_surfaces.size()):
			room_surfaces[index].hair_weight = (
				budget * catches[index] / catch_sum
				if catch_sum > 0.0
				else budget / room_surfaces.size()
			)


## 面 surface の広さのうち、遮る物が無い時に降らせた毛を受け止める分 (m2。上を向いた面は面積そのもの、縦の面は
## VERTICAL_FACE_DENSITY_RATIO を掛けた面積)。物の素材の密度を、主な面がこの広さで weight を受け持つように決める
static func face_area(surface: MansionLayout.SurfaceDef) -> float:
	var area: float = surface.extents.x * surface.extents.y
	return area if ObjectFaceRules.is_upward_face(surface) else area * VERTICAL_FACE_DENSITY_RATIO


## 降る毛を遮る物 (壁に掛けた物を除く床に置いた物) の一覧。要素は {"object": ObjectDef, "inverse": 物の枠の逆変換}
static func fall_blockers(layout: MansionLayout) -> Array[Dictionary]:
	var blockers: Array[Dictionary] = []
	for obj: MansionLayout.ObjectDef in layout.objects:
		if not obj.wall_mounted:
			blockers.append({
				"object": obj,
				"inverse": Transform3D(Basis(Vector3.UP, obj.rotation_y), obj.position).affine_inverse(),
			})
	return blockers


## 面 surface が降らせた毛を受け止める広さ (m2。縦の面は VERTICAL_FACE_DENSITY_RATIO を掛けた広さ)。
## blockers は fall_blockers の一覧、owner は面を持つ物 (床の面は null)
static func catch_area(
	blockers: Array[Dictionary], surface: MansionLayout.SurfaceDef, owner: MansionLayout.ObjectDef
) -> float:
	if not ObjectFaceRules.is_upward_face(surface):
		return face_area(surface)
	var cell: float = FLOOR_CELL_M if owner == null else FACE_CELL_M
	var columns: Vector2i = Vector2i((surface.extents / cell).ceil()).max(Vector2i.ONE)
	var step: Vector2 = surface.extents / Vector2(columns)
	var frame: Transform3D = surface.frame()
	var hit_cells: int = 0
	for z: int in range(columns.y):
		for x: int in range(columns.x):
			var local := Vector2(x + 0.5, z + 0.5) * step - surface.extents * 0.5
			var point: Vector3 = frame * Vector3(local.x, 0.0, local.y)
			if first_hit_is(blockers, surface, owner, point):
				hit_cells += 1
	return hit_cells * step.x * step.y


## 点 point の真上から落ちた毛が、owner の面 surface に最初に当たるか。床の面 (owner が null) には、どの物 (壁に掛けた物を
## 除く) の足元にも入らない所で当たる。物の面には、自分より高い別の物の足元に入らない所で当たる
static func first_hit_is(
	blockers: Array[Dictionary],
	surface: MansionLayout.SurfaceDef,
	owner: MansionLayout.ObjectDef,
	point: Vector3,
) -> bool:
	for blocker: Dictionary in blockers:
		var obj: MansionLayout.ObjectDef = blocker["object"]
		if obj == owner or (owner != null and obj.size.y <= surface.center.y):
			continue
		var local: Vector3 = (blocker["inverse"] as Transform3D) * point
		if absf(local.x) <= obj.size.x * 0.5 and absf(local.z) <= obj.size.z * 0.5:
			return false
	return true
