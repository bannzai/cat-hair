extends RefCounted
## 猫 (CatShape) と掃除ロボット (LookPrototypeRoom) の形の検証スイート。設計の glb から作ったメッシュの大きさ・向き・
## 床に着く位置を、毛の通り道・照準・昼寝の場所の計算が使う寸法と比べる (scripts/dev/selfcheck_automation.gd から呼ぶ)。

## 面ごとの毛データ型スクリプト (毛の色の id)
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 猫と掃除ロボットの形の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_cat_robot_shape.gd").new()
	suite._checker = checker
	suite._check_cat_shape()
	suite._check_shape_ground()


## 判定を selfcheck 本体に記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 猫の形 (CatShape) を確かめる。設計から作った体と脚の大きさ・足元の原点・顔の向きが作り直す前と変わらないこと、
## 体のメッシュに尻より後ろで上へ反る尻尾の頂点があること、体の面の法線が外を向くこと (三角形の向きを取り違えると光が裏から
## 当たって黒く見える)、三毛猫の体に地の色とぶちの 2 色が出ること、目と鼻の前の端が頭の面に埋もれず前に出て、鼻が目より前になること
func _check_cat_shape() -> void:
	# コードで組んでいた時の体と脚の範囲 (m。issue #257)。毛並みの長さの半分ほどの違いまで許す
	var sizes: Dictionary = {
		"体": [
			CatShape.body_mesh(SurfaceHairScript.COLOR_WHITE).get_aabb(),
			AABB(Vector3(-0.122, 0.083, -0.320), Vector3(0.244, 0.368, 0.649)),
		],
		"脚": [
			CatShape.leg_mesh(SurfaceHairScript.COLOR_WHITE).get_aabb(),
			AABB(Vector3(-0.101, 0.0, -0.138), Vector3(0.202, 0.171, 0.306)),
		],
	}
	for part_name: String in sizes:
		var actual: AABB = sizes[part_name][0]
		var expected: AABB = sizes[part_name][1]
		var start_gap: Vector3 = (actual.position - expected.position).abs()
		var end_gap: Vector3 = (actual.end - expected.end).abs()
		var gap: float = maxf(
			start_gap[start_gap.max_axis_index()], end_gap[end_gap.max_axis_index()]
		)
		_check(gap < 0.009, "猫の%sの大きさと位置が作り直す前と同じ (いちばん大きい差 %.4f m)" % [part_name, gap])
	var arrays: Array = CatShape.body_mesh(SurfaceHairScript.COLOR_BLACK).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var outward: int = 0
	var counted: int = 0
	for index: int in range(vertices.size()):
		var point: Vector3 = vertices[index]
		# 胴の中ほど (尻尾と耳の無い区間) の頂点だけを、背骨から離れる向きと比べる
		if point.z < -0.1 or point.z > 0.1:
			continue
		var spine: Vector3 = Vector3(0.0, CatShape.TORSO_AXIS_Y_M, point.z)
		counted += 1
		if normals[index].dot(point - spine) > 0.0:
			outward += 1
	_check(
		counted > 0 and outward == counted,
		"猫の胴の面の法線が外を向く (%d / %d)" % [outward, counted],
	)
	# 尻尾は尻より後ろで、頭のてっぺんの高さまで上がる。尻の後ろの端は、尻尾の付け根より低い所の頂点で測る
	var tail_tip_found: bool = false
	var torso_back: float = 0.0
	for point: Vector3 in vertices:
		if point.z > CatShape.TORSO_BACK_Z_M + 0.05 and point.y > 0.398:
			tail_tip_found = true
		if point.y < CatShape.TORSO_AXIS_Y_M:
			torso_back = maxf(torso_back, point.z)
	_check(tail_tip_found, "猫の体のメッシュに、尻より後ろで上へ反った尻尾の頂点がある")
	_check(
		absf(torso_back - CatShape.TORSO_BACK_Z_M) < 0.005,
		"設計した猫の尻の後ろの端が TORSO_BACK_Z_M にある (実際: %.4f m)" % torso_back,
	)
	# 三毛猫の体の頂点の色に、地の白とぶちの 2 色がすべて出る (塗り分けの条件が当たらないと地の色だけになる)
	var calico_colors: PackedColorArray = (
		CatShape.body_mesh(SurfaceHairScript.COLOR_CALICO).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	)
	var expected_colors: Array[Color] = [CatShape.body_color(SurfaceHairScript.COLOR_CALICO)]
	for color_name: StringName in CatShape.CALICO_PATCH_NAMES:
		expected_colors.append(ModelMaterials.PALETTE[color_name])
	var missing_colors: Array[Color] = []
	for expected: Color in expected_colors:
		# 頂点の色は 8 bit で持つため、1 / 255 の丸めを許して比べる
		var found: bool = false
		for actual: Color in calico_colors:
			if Vector4(actual.r, actual.g, actual.b, 0.0).distance_to(
				Vector4(expected.r, expected.g, expected.b, 0.0)
			) < 0.01:
				found = true
				break
		if not found:
			missing_colors.append(expected)
	_check(missing_colors.is_empty(), "三毛猫の体に地の色とぶちの 2 色が出る (出ない色 %s)" % [missing_colors])
	# 目と鼻の球の前の端が、球の半径の半分の内にある体の頂点 (face_surface_z と別の求め方の頭の面) より前に出る
	var fronts: Array[float] = []
	for part: Array in [
		[
			Vector2(CatShape.EYE_HALF_SPAN_M, CatShape.EYE_Y_M), CatShape.EYE_DEPTH_M,
			CatShape.EYE_RADIUS_M,
		],
		[Vector2(0.0, CatShape.NOSE_Y_M), CatShape.NOSE_DEPTH_M, CatShape.NOSE_RADIUS_M],
	]:
		var head: float = INF
		for point: Vector3 in vertices:
			if Vector2(point.x, point.y).distance_to(part[0]) <= float(part[2]) * 0.5:
				head = minf(head, point.z)
		fronts.append(CatShape.face_surface_z(part[0].x, part[0].y) + float(part[1]) - float(part[2]))
		_check(fronts[-1] < head, "猫の顔の %s の球が頭の面より前に出る (%.4f / 頭 %.4f)" % [part[0], fronts[-1], head])
	_check(fronts[1] < fronts[0], "猫の鼻が目より前に出る (目 %.4f、鼻 %.4f)" % fronts)


## 猫の脚の足先の下端が床 (局所の Y 0) に着き、掃除ロボットの底が床に着いて上蓋の上端が ROBOT_HEIGHT_M にそろうことを
## 確かめる (ずれると猫と掃除ロボットが床から浮くか床に埋まる。毛の通り道と照準は寸法の定数で決まるため形とずれる)
func _check_shape_ground() -> void:
	var leg_bounds: AABB = CatShape.leg_mesh(SurfaceHairScript.COLOR_WHITE).get_aabb()
	_check(
		absf(leg_bounds.position.y) < 0.001,
		"猫の足先の下端が床に着く (下端 %.4f m)" % leg_bounds.position.y,
	)
	var robot_meshes: Dictionary = LookPrototypeRoom._build_robot_meshes()
	var skirt_bottom: float = (robot_meshes["Skirt"] as ArrayMesh).get_aabb().position.y
	var lid_bounds: AABB = (robot_meshes["Lid"] as ArrayMesh).get_aabb()
	_check(
		absf(skirt_bottom) < 0.001
		and absf(lid_bounds.end.y - LookPrototypeRoom.ROBOT_HEIGHT_M) < 0.001,
		"掃除ロボットの底が床に着き、上蓋の上端が ROBOT_HEIGHT_M (%.3f m) にそろう (底 %.4f m、上端 %.4f m)"
		% [LookPrototypeRoom.ROBOT_HEIGHT_M, skirt_bottom, lid_bounds.end.y],
	)
	# 緩衝材は本体の側面を縦に覆う帯 (高さは本体の 0.44 倍、厚み 14 mm)
	var bumper_height: float = (robot_meshes["Bumper"] as ArrayMesh).get_aabb().size.y
	_check(
		bumper_height > LookPrototypeRoom.ROBOT_HEIGHT_M * 0.4,
		"掃除ロボットの緩衝材が縦に長い帯になる (高さ %.4f m)" % bumper_height,
	)
	# 本体の半径は毛の通り道と照準の寸法 (ROBOT_RADIUS_M)、前 (+X) は緩衝材とブラシと顔の側
	var body_bounds: AABB = (robot_meshes["Body"] as ArrayMesh).get_aabb()
	_check(
		absf(body_bounds.end.x - LookPrototypeRoom.ROBOT_RADIUS_M) < 0.001
		and absf(body_bounds.end.z - LookPrototypeRoom.ROBOT_RADIUS_M) < 0.001,
		"掃除ロボットの本体の半径が ROBOT_RADIUS_M (実際の端: %s)" % body_bounds.end,
	)
	var robot: Node3D = Node3D.new()
	LookPrototypeRoom.add_robot_body(robot)
	var bumper_node: MeshInstance3D = robot.get_node("Bumper")
	var bumper_bounds: AABB = bumper_node.transform * bumper_node.mesh.get_aabb()
	robot.free()
	var face_bounds: AABB = (robot_meshes["Face"] as ArrayMesh).get_aabb()
	_check(
		absf(bumper_bounds.end.x - LookPrototypeRoom.ROBOT_RADIUS_M - 0.01) < 0.001
		and bumper_bounds.position.x > 0.0 and face_bounds.get_center().x > 0.0,
		"掃除ロボットの緩衝材と顔が前 (+X) にある (緩衝材 %s、顔 %s)" % [bumper_bounds, face_bounds],
	)
