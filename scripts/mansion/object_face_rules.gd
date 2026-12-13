extends RefCounted
## 屋敷の物の毛が付く面の決まり (上を向いた面か・壁に向いた面か) と、既製のモデルの毛の面を置く位置 (モデルを測った比率)。
## 面の組み立ては MansionBuilder.object_local_faces が、面ごとの本数は HairFall が決める。

## 屋敷レイアウト型スクリプト
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 上を向いた面とみなす、法線と真上の角度の上限 (ラジアン。約 30 度)。肘掛けの上のように少し傾いた面も上を向いた面に数え、
## 背もたれの少し傾いた面 (真上から 80 度以上) は縦の面に数える
const UPWARD_FACE_MAX_TILT_RAD: float = 0.5236
## 縦の面の外向きの先にある壁 (の中心線) までの距離がこれより近い面は、壁に付いて見えず手が届かない面として登録しない (m)。
## 壁の厚みの半分 0.07 m と、家具を壁際に置く余白 (MansionBuilder.WALL_CLEARANCE_M 0.20 m) の間の値で、壁に寄せて置いた物の
## 背面だけが当たる
const FACE_WALL_GAP_M: float = 0.25
## ニット椅子 (GreenChair_01) の座面のクッションの横の面の、後ろの端の X (物の幅に対する比率)。クッションの横は後ろの
## 0.37 から前の 0.49 へ広がる (横から当てた線で測った。PR #125)。MansionWorld の座面の衝突体の幅もこの内側に収め、
## 横の面の毛を衝突体が遮らないようにする
const KNIT_CHAIR_SIDE_BACK_X_RATIO: float = 0.37
## ソファ (Sofa_01) の座面の前の面の Z (物の奥行に対する比率。前から当てた線で測った。PR #125)。MansionWorld の座面の
## 衝突体の前の端もここにそろえ、近くから前の面を狙った照準を衝突体が遮らないようにする
const SOFA_FRONT_Z_RATIO: float = 0.47


## 面が上を向いた面 (座面・天面・肘掛けの上) か。法線が真上から UPWARD_FACE_MAX_TILT_RAD 以内なら上を向いた面
static func is_upward_face(surface: MansionLayout.SurfaceDef) -> bool:
	return surface.basis.y.normalized().dot(Vector3.UP) >= cos(UPWARD_FACE_MAX_TILT_RAD)


## 縦の面 surface の外向きの先に、部屋 room の壁が FACE_WALL_GAP_M より近いか (壁に付いて見えず手の届かない面)。
## 上を向いた面は壁に向かないため false
static func faces_wall(room: MansionLayout.RoomDef, surface: MansionLayout.SurfaceDef) -> bool:
	if is_upward_face(surface):
		return false
	var outward: Vector2 = Vector2(surface.basis.y.x, surface.basis.y.z).normalized()
	var inner_half: Vector2 = Vector2(room.size.x, room.size.z) * 0.5
	var local_center: Vector2 = Vector2(
		surface.center.x - room.center.x, surface.center.z - room.center.z
	)
	var gap: float = INF
	if absf(outward.x) > 0.0001:
		gap = minf(gap, (signf(outward.x) * inner_half.x - local_center.x) / outward.x)
	if absf(outward.y) > 0.0001:
		gap = minf(gap, (signf(outward.y) * inner_half.y - local_center.y) / outward.y)
	return gap < FACE_WALL_GAP_M


## 既製のモデルの、主な面以外の面 (背もたれの前と後ろ・肘掛けの上・側面・前の面)。比率はモデルの範囲に対する位置で、
## glTF の三角形に上・前・後ろ・横から当てた線が最初に当たる位置を 8x8〜10x10 の格子で測った (PR #125)。曲面の所は、
## 平らな面が表面から浮かない範囲 (浮きが数 cm 以内) に絞り、傾いた背もたれは面を傾ける
static func measured_extra_specs(object_kind: StringName) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	match object_kind:
		MansionLayoutScript.OBJECT_SOFA:
			# Sofa_01: 背もたれの前 (前端 -0.30 から上へ後ろに傾く) と後ろ (-0.45〜-0.48)、肘掛けの上 (高さ 0.57〜0.59)、
			# 肘掛けの外側 (±0.49)、座面の前 (0.47)
			specs.append(rect_spec(&"back_front", Vector3(-0.39, 0.50, -0.30), Vector3(0.39, 0.50, -0.30),
				Vector3(-0.39, 0.75, -0.30), Vector3.BACK))
			specs.append(rect_spec(&"back_rear", Vector3(-0.45, 0.50, -0.45), Vector3(0.45, 0.50, -0.45),
				Vector3(-0.45, 0.85, -0.48), Vector3.FORWARD))
			specs.append_array(mirrored_specs(&"arm", Vector3(0.40, 0.58, -0.22),
				Vector3(0.49, 0.58, -0.22), Vector3(0.40, 0.58, 0.28), Vector3.UP))
			specs.append_array(mirrored_specs(&"side", Vector3(0.49, 0.18, -0.20),
				Vector3(0.49, 0.18, 0.32), Vector3(0.49, 0.55, -0.20), Vector3.RIGHT))
			specs.append(rect_spec(&"front", Vector3(-0.39, 0.26, SOFA_FRONT_Z_RATIO),
				Vector3(0.39, 0.26, SOFA_FRONT_Z_RATIO), Vector3(-0.39, 0.44, SOFA_FRONT_Z_RATIO),
				Vector3.BACK))
		MansionLayoutScript.OBJECT_KNIT_CHAIR:
			# GreenChair_01: 背もたれの前 (-0.29 から上へ後ろに傾く)、後ろ (-0.41〜-0.47)、肘掛けの上 (高さ 0.63〜0.64)、
			# 座面のクッションの横 (高さ 0.31〜0.40。後ろの 0.37 から前の 0.49 へ広がる)。肘掛けの下は細い木の枠で布の面が無い
			specs.append(rect_spec(&"back_front", Vector3(-0.30, 0.50, -0.295), Vector3(0.30, 0.50, -0.295),
				Vector3(-0.30, 0.72, -0.295), Vector3.BACK))
			specs.append(rect_spec(&"back_rear", Vector3(-0.30, 0.68, -0.41), Vector3(0.30, 0.68, -0.41),
				Vector3(-0.30, 0.90, -0.47), Vector3.FORWARD))
			specs.append_array(mirrored_specs(&"arm", Vector3(0.42, 0.635, 0.03),
				Vector3(0.49, 0.635, 0.03), Vector3(0.42, 0.635, 0.28), Vector3.UP))
			specs.append_array(mirrored_specs(&"side", Vector3(KNIT_CHAIR_SIDE_BACK_X_RATIO, 0.31, -0.25),
				Vector3(0.49, 0.31, 0.35), Vector3(KNIT_CHAIR_SIDE_BACK_X_RATIO, 0.40, -0.25), Vector3.RIGHT))
	return specs


## 物の右 (+X) 側の面 (名前 face_name + "_right") と、X を反転した左側の面 (face_name + "_left") の 2 つの面の一覧。
## 角と外向きは右側の面で書く
static func mirrored_specs(
	face_name: StringName, corner: Vector3, edge_end_a: Vector3, edge_end_b: Vector3, outward: Vector3
) -> Array[Dictionary]:
	var flip: Vector3 = Vector3(-1.0, 1.0, 1.0)
	return [
		rect_spec(StringName(String(face_name) + "_right"), corner, edge_end_a, edge_end_b, outward),
		rect_spec(StringName(String(face_name) + "_left"), corner * flip, edge_end_a * flip,
			edge_end_b * flip, outward * flip),
	]


## 比率で書いた長方形の面 1 つ。corner は 1 つの角、edge_end_a と edge_end_b は corner から伸びる直交する 2 辺の
## もう一方の端、outward は面の外向き (法線の向きを決める)
static func rect_spec(
	face_name: StringName, corner: Vector3, edge_end_a: Vector3, edge_end_b: Vector3, outward: Vector3
) -> Dictionary:
	return {"name": face_name, "corners": [corner, edge_end_a, edge_end_b], "out": outward}
