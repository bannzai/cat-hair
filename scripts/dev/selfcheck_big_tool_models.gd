extends RefCounted
## 大型の道具の見た目 (吸引車の運転席・粘着シート・アンドロイド) の形の検証スイート (scripts/dev/selfcheck.gd から呼ぶ)。
## 運転席の計器・シートの縁と継ぎ目とめくれた角・アンドロイドの関節が、組み立てた形にあることを確かめる。

## 大型の道具の見た目の組み立て
const BigToolModelsScript := preload("res://scripts/tools/big_tool_models.gd")
## 屋敷レイアウト型スクリプト (部屋の定義を作る)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 大型の道具の見た目の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_big_tool_models.gd").new()
	suite._checker = checker
	suite._check_cockpit_model()
	suite._check_floor_sheet_model()
	suite._check_android_model()


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 吸引車の運転席に、文字盤・縁・針のある丸い計器 2 つと光る表示窓があり、ハンドルに中心と支えがあることを検証する
func _check_cockpit_model() -> void:
	var cockpit: Node3D = BigToolModelsScript.build_cockpit()
	var dials_ok: bool = true
	var needle_angles: Array[float] = []
	for dial_name: String in ["DialLeft", "DialRight"]:
		var dial: Node = cockpit.get_node_or_null("Gauge/%s" % dial_name)
		var pivot: Node3D = (
			dial.get_node_or_null("NeedlePivot") as Node3D if dial != null else null
		)
		if (
			dial == null or dial.get_node_or_null("Face") == null
			or dial.get_node_or_null("Bezel") == null
			or dial.get_node_or_null("Tick0") == null or dial.get_node_or_null("Tick8") == null
			or pivot == null or pivot.get_node_or_null("Needle") == null
		):
			dials_ok = false
			continue
		needle_angles.append(pivot.rotation.z)
	_check(
		dials_ok and needle_angles.size() == 2
		and not is_equal_approx(needle_angles[0], needle_angles[1]),
		"運転席の計器は文字盤・目盛り・縁・針のある丸い計器 2 つで、針の向きが違う",
	)
	var display: MeshInstance3D = cockpit.get_node_or_null("Gauge/Display") as MeshInstance3D
	_check(
		display != null and (display.material_override as StandardMaterial3D).emission_enabled,
		"運転席の計器の間に光る表示窓がある",
	)
	# 計器の面は運転席の目 (カメラの原点) の方を向く (面の +Z と、計器から目への向きが同じ側)
	var gauge: Node3D = cockpit.get_node_or_null("Gauge") as Node3D
	var gauge_facing: float = (
		gauge.basis.z.dot(-gauge.position.normalized()) if gauge != null else -1.0
	)
	_check(gauge_facing > 0.9, "計器の面は運転席の目の方を向く (%.2f)" % gauge_facing)
	_check(
		cockpit.get_node_or_null("SteeringWheel/Hub") != null
		and cockpit.get_node_or_null("SteeringWheel/SpokeLeft") != null
		and cockpit.get_node_or_null("DashboardTrim") != null,
		"ハンドルに中心と支え、計器盤の手前の角に縁がある",
	)
	cockpit.free()


## 粘着シートが部屋の床の四辺に縁、1.2 m ごとに継ぎ目、角に持ち上がった剥離紙を持つことを検証する
func _check_floor_sheet_model() -> void:
	var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
	room.center = Vector3(4.0, 0.0, -2.0)
	room.size = Vector3(5.0, 3.2, 4.0)
	var sheet: MeshInstance3D = BigToolModelsScript.build_floor_sheet(room)
	var edges_ok: bool = true
	for edge_name: String in ["EdgeNorth", "EdgeSouth", "EdgeWest", "EdgeEast"]:
		var edge: MeshInstance3D = sheet.get_node_or_null(edge_name) as MeshInstance3D
		if edge == null:
			edges_ok = false
			continue
		# 縁の外側の端が部屋の床の端に揃う (シートの局所で、縁の中心 + 半分の幅 = 部屋の半分)
		var edge_size: Vector3 = (edge.mesh as BoxMesh).size
		var outer: Vector2 = Vector2(
			absf(edge.position.x) + edge_size.x * 0.5, absf(edge.position.z) + edge_size.z * 0.5
		)
		if not outer.is_equal_approx(Vector2(room.size.x, room.size.z) * 0.5):
			edges_ok = false
	_check(sheet.name == "AdhesiveSheet" and edges_ok, "粘着シートの四辺に、部屋の床の端に揃った縁がある")
	# 幅 5 m の部屋は 1.2 m ごとに 4 本 (1.2・2.4・3.6・4.8 m) の継ぎ目
	var seams: int = 0
	for child: Node in sheet.get_children():
		if String(child.name).begins_with("Seam"):
			seams += 1
	_check(seams == 4, "幅 5 m の部屋の粘着シートには 1.2 m ごとに 4 本の継ぎ目がある (%d)" % seams)
	var corner: Node3D = sheet.get_node_or_null("PeeledCorner") as Node3D
	var paper: MeshInstance3D = (
		corner.get_node_or_null("ReleasePaper") as MeshInstance3D if corner != null else null
	)
	# めくれた角: 部屋の南東の角の真上の剥離紙の頂点が、シートの面より 10 cm 以上持ち上がる
	var lifted_tip: Vector3 = Vector3.ZERO
	if paper != null:
		var half_paper: float = (paper.mesh as BoxMesh).size.x * 0.5
		lifted_tip = corner.transform * (paper.transform * Vector3(half_paper, 0.0, half_paper))
	_check(
		paper != null
		and Vector2(lifted_tip.x, lifted_tip.z).distance_to(
			Vector2(room.size.x, room.size.z) * 0.5
		) < 0.15
		and lifted_tip.y > 0.1,
		"粘着シートの南東の角がめくれ、剥離紙の先が角の上に持ち上がる (%s)" % lifted_tip,
	)
	sheet.free()


## アンドロイドの腕と脚が関節で分かれ、関節が外装より暗く、頭の上端が背の高さに揃うことを検証する
func _check_android_model() -> void:
	var android: Node3D = BigToolModelsScript.build_android()
	var joints_ok: bool = true
	for joint_name: String in [
		"Neck", "Waist", "ShoulderLeft", "ShoulderRight", "ElbowLeft", "ElbowRight",
		"HipLeft", "HipRight", "KneeLeft", "KneeRight",
	]:
		var joint: MeshInstance3D = android.get_node_or_null(joint_name) as MeshInstance3D
		if joint == null:
			joints_ok = false
			continue
		var albedo: Color = (joint.material_override as StandardMaterial3D).albedo_color
		if albedo.get_luminance() > BigToolModelsScript.ANDROID_COLOR.get_luminance() - 0.4:
			joints_ok = false
	_check(joints_ok, "アンドロイドの首・腰・肩・肘・股・膝に、外装より暗い関節がある")
	# 肘は上腕と前腕の間、膝は腿とすねの間にある
	var between_ok: bool = true
	for pair: Array in [
		["UpperArmLeft", "ElbowLeft", "ForearmLeft"], ["ThighLeft", "KneeLeft", "ShinLeft"],
	]:
		var upper: Node3D = android.get_node_or_null(pair[0]) as Node3D
		var middle: Node3D = android.get_node_or_null(pair[1]) as Node3D
		var lower: Node3D = android.get_node_or_null(pair[2]) as Node3D
		if (
			upper == null or middle == null or lower == null
			or not (upper.position.y > middle.position.y and middle.position.y > lower.position.y)
		):
			between_ok = false
	_check(between_ok, "肘は上腕と前腕の間、膝は腿とすねの間にある")
	var head: MeshInstance3D = android.get_node_or_null("Head") as MeshInstance3D
	var head_top: float = (
		head.position.y + (head.mesh as SphereMesh).radius if head != null else 0.0
	)
	_check(
		is_equal_approx(head_top, BigToolModelsScript.ANDROID_HEIGHT_M)
		and android.get_node_or_null("Eyes") != null,
		"アンドロイドの頭の上端は背の高さ (%.2f m) で、目がある" % head_top,
	)
	android.free()
