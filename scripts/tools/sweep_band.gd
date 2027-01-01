extends RefCounted
## 道具をかけた範囲 (押した所の円と、転がした・こすった帯) の中の毛を HairField から調べる計算。状態は持たない。

## 手に持って使う道具のルールの計算 (取れる毛があるかの判定を使う)
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 毛の見た目 (毛の長さを使う)
const HairLookScript := preload("res://scripts/hair_look.gd")
## 跡の円盤と帯を表面から浮かせる距離 (m。表面と重なってちらつかないように)
const TRACE_LIFT_M: float = 0.004
## 毛の端を探す間隔 (m)。道具の半径より十分に細かく、遅れが 3 m あっても 1 フレームに 100 回ほどの検索で済む
const EDGE_STEP_M: float = 0.03


## 半径 radius の道具が target ({"surface_index", "point"}) で届く毛の id を、近い順に返す。roll_from が有限の時は、
## roll_from から target の点までの線分に沿った帯 (線分の両端の間で、線分からの距離が道具の半径以内) の毛を返す
static func hairs_in_reach(
	hair_field: Node3D, target: Dictionary, radius: float, roll_from: Vector3
) -> PackedInt32Array:
	var point: Vector3 = target["point"]
	if not roll_from.is_finite():
		# 範囲の毛を近い順に全部取る (触れる本数は ToolRules.touchable_count で後から絞る)
		return hair_field.find_hairs_near(
			target["surface_index"], point, radius, hair_field.get_remaining_count()
		)
	var segment: Vector3 = point - roll_from
	var length_sq: float = maxf(segment.length_squared(), 1e-9)
	var nearby: PackedInt32Array = hair_field.find_hairs_near(
		target["surface_index"], (roll_from + point) * 0.5, segment.length() * 0.5 + radius,
		hair_field.get_remaining_count()
	)
	var in_band: PackedInt32Array = PackedInt32Array()
	for hair_id: int in nearby:
		var root: Vector3 = hair_field.get_hair_transform(hair_id).origin
		var along: float = (root - roll_from).dot(segment) / length_sq
		if along >= 0.0 and along <= 1.0 and root.distance_to(roll_from + segment * along) <= radius:
			in_band.append(hair_id)
	return in_band


## 表面 surface_index の点 point に半径 radius の道具を当てた時に、取れる毛 (ToolRules.touchable_count が 1 本以上) があるか。
## 表面の外 (surface_index が負) は false
static func has_touchable(
	hair_field: Node3D, surface_index: int, point: Vector3, radius: float
) -> bool:
	# 範囲の最後の 1 本は取れないため、2 本見つかれば取れる毛がある
	return ToolRulesScript.touchable_count(
		hair_field.find_hairs_near(surface_index, point, radius, 2).size(), 1
	) > 0


## 照準 target ({"surface_index", "point"}) から、表面 tip_surface の上を遅れて進む帯の先端 tip へ戻りながら、最初に取れる
## 毛がある点を返す。照準の先に取れる毛があれば照準の点そのもの。取れる毛が無ければ Vector3.INF。
## 照準と先端の表面が違う時は、間をつなぐ線が表面に沿わないため、照準の点だけを調べる。
## 通った毛が取れて端が先端の側へ下がっても、道具が今当たっている点 held (無ければ Vector3.INF) からは後戻りさせない。
## 照準を別の向きへ動かした時は後戻りに当たらないため、held が先端から照準までの線から EDGE_STEP_M より離れたら、端に移る
static func hair_edge(
	hair_field: Node3D, target: Dictionary, tip_surface: int, tip: Vector3, radius: float,
	held: Vector3
) -> Vector3:
	var aim: Vector3 = target["point"]
	if int(target["surface_index"]) != tip_surface:
		tip = aim
	var steps: int = ceili(aim.distance_to(tip) / EDGE_STEP_M)
	for step: int in range(steps + 1):
		var point: Vector3 = aim.lerp(tip, float(step) / maxi(steps, 1))
		if has_touchable(hair_field, target["surface_index"], point, radius):
			if step == 0 or not held.is_finite():
				return point
			var on_line: Vector3 = Geometry3D.get_closest_point_to_segment(held, tip, aim)
			var ahead: bool = (
				held.distance_to(on_line) <= EDGE_STEP_M
				and held.distance_to(tip) > point.distance_to(tip)
			)
			# 線の上に直した点を返すと、照準を少しずつ横へ動かした時に、毛の無い所へ運ばれる
			return held if ahead else point
	return Vector3.INF


## from から to まで、幅 radius の 2 倍で転がした帯のうち、毛 hair_ids (1 本以上) のある範囲だけを覆う半透明の跡を作る。
## 毛は根元から長さの分だけ寝て広がるため、根元の範囲を毛の長さだけ広げて帯に収める。normal は表面の外向き。
## 親の向きに関わらず表面に沿わせるため、座標は親に従わない (top_level)
static func build_trace(
	hair_field: Node3D, hair_ids: PackedInt32Array, from: Vector3, to: Vector3,
	normal: Vector3, radius: float, material: Material
) -> MeshInstance3D:
	var up: Vector3 = normal.normalized()
	var along: Vector3 = (to - from).normalized()
	var band: Transform3D = Transform3D(Basis(up.cross(along), up, along), (from + to) * 0.5)
	var to_band: Transform3D = band.affine_inverse()
	var first: Vector2 = Vector2.INF
	var last: Vector2 = -Vector2.INF
	for hair_id: int in hair_ids:
		var root: Vector3 = to_band * (hair_field.get_hair_transform(hair_id) as Transform3D).origin
		first = first.min(Vector2(root.x, root.z))
		last = last.max(Vector2(root.x, root.z))
	var size: Vector2 = Vector2(radius * 2.0, from.distance_to(to))
	var area: Rect2 = Rect2(first, last - first).grow(HairLookScript.HAIR_LENGTH_M).intersection(
		Rect2(-size * 0.5, size)
	)
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = area.size
	mesh.material = material
	var trace: MeshInstance3D = MeshInstance3D.new()
	trace.name = "TraceBand"
	trace.mesh = mesh
	trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trace.top_level = true
	var center: Vector2 = area.get_center()
	trace.transform = band.translated_local(Vector3(center.x, TRACE_LIFT_M, center.y))
	return trace
