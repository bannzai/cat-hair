extends RefCounted
## 買取業者の体・猫の毛並みの長さ・家具・掃除ロボットのモデルの検証 (scripts/dev/selfcheck.gd から呼ぶ)。
## 描画は確かめず (CI の撮影で目視する)、置いたモデルの範囲と向きと材質を確かめる。

## 屋敷ビルダーロジックスクリプト
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 屋敷のノードを組み立てるスクリプト
const MansionWorldScript := preload("res://scripts/mansion/mansion_world.gd")
## 屋敷の生成パラメータのスクリプト
const MansionTuningScript := preload("res://scripts/data/mansion_tuning.gd")
## 物の種別ごとのモデルと、モデルの範囲を測る関数
const FurnitureModels := preload("res://scripts/mansion/furniture_models.gd")
## ホテル・猫島・街の物
const LocalObjects := preload("res://scripts/building/local_objects.gd")
## 家具の毛の面の比率
const ObjectFaceRules := preload("res://scripts/mansion/object_face_rules.gd")
## 長さを同じとみなす誤差 (m)。モデルを合わせる寸法 (cm 単位) より十分小さく、浮動小数の丸めより大きい値
const POSITION_TOLERANCE_M: float = 0.001
## 家具の部品 1 つの大きさの上限。いちばん長い家具 (幅 1.57 m) より大きく、単位を mm と取り違えた時の値より小さい
const PART_SIZE_LIMIT_M: float = 2.0
## 線を当てる前にモデルを広げる倍率。TriangleMesh.intersect_ray は面積の 2 倍が 1e-5 未満の三角形に当たらず、
## m のままだと直角の 2 辺が 3.1 mm の三角形をすり抜けた (Godot 4.7 で実測。3.2 mm は当たる) ため、mm にして当てる
const RAY_MESH_SCALE: float = 1000.0
## 毛の面と家具の表面のずれの許容 (m)。寝た毛の重なりの厚みに隠れ、毛が浮いて見えない差
const FACE_GAP_TOLERANCE_M: float = 0.025
## 毛の面のうち、家具の表面にそろっていなければならない点の割合。残りは丸い角と、引き出しの継ぎ目・取っ手の分
const FACE_TOUCH_RATIO: float = 0.85
## 角と継ぎ目の点でも超えてはならない、毛の面と家具の表面のずれ (m)
const FACE_GAP_LIMIT_M: float = 0.05
## 毛の面の外側から線を当て始める距離 (m)。隣の部品 (座面の上の背もたれ等) に先に当たらない短さ
const FACE_RAY_START_M: float = 0.06
## 家具の表面が毛の面より前に出てよい差 (m)。毛は寝ていて薄く、11 mm 出たソファの前面では毛がほとんど見えなくなった
const FACE_BURY_LIMIT_M: float = 0.01
## 毛の面のうち、FACE_BURY_LIMIT_M を超えて埋まってはならない点の割合。残りは取っ手と、肘掛けの張り出しの分
const FACE_BARE_RATIO: float = 0.6
## 買取業者の体の中心と立つ位置の水平のずれの許容 (m)。立った人の体は腕や靴で左右前後に非対称なため、
## 人の肩幅の 1/4 ほどの 0.1 m まで許す
const TRADER_BODY_CENTER_TOLERANCE_M: float = 0.1
## 自動化で走る掃除ロボットを作るスクリプト
const AutomationControllerScript := preload("res://scripts/automation/automation_controller.gd")
## 買取業者に話しかけられる距離 (TRADER_RANGE_M) を持つメインシーンのスクリプト
const MainScript := preload("res://scripts/main.gd")
## 遊ぶ人の目の高さ (EYE_HEIGHT_M) を持つスクリプト
const FirstPersonPlayerScript := preload("res://scripts/player/first_person_player.gd")
## 目元がフードに隠れるかを確かめる、立つ位置から見る所までの水平距離 (m)。顔の寄りの撮影 (0.55 m。
## screenshot_props.gd の TRADER_FACE_DISTANCE_M)・斜めの撮影 (1.0 m)・話しかけられる距離の端・全身の撮影 (3 m)
const TRADER_VIEW_DISTANCES_M: Array[float] = [0.55, 1.0, MainScript.TRADER_RANGE_M, 3.0]
## 目元がフードに隠れるかを確かめる、正面からの向きの角度 (度)。正面と左右の斜め前 (撮影と同じ 45 度)
const TRADER_VIEW_ANGLES_DEG: Array[float] = [0.0, 45.0, -45.0]
## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 人の形の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_human.gd").new()
	suite._checker = checker
	suite._check_trader_body()
	suite._check_trader_eyes_hidden_by_hood()
	suite._check_cat_fur_length()
	suite._check_furniture_models_fit_box()
	suite._check_furniture_faces_touch_model()
	suite._check_suit_rack_faces_touch_shapes()
	suite._check_building_objects_touch_model()
	suite._check_robot_bumper_faces_forward()


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 買取業者の目があるはずの位置を、遊ぶ人が見る距離・向き・高さのどれからもフードが遮り、正面からは口を遮らないか
## (issue #154)。高さは目元と同じ高さ (顔の寄りの撮影) から遊ぶ人の目の高さまでを見る
func _check_trader_eyes_hidden_by_hood() -> void:
	var body: Node3D = TraderShape.build()
	var hood: MeshInstance3D = body.get_node("Hood")
	var hood_faces: PackedVector3Array = body.transform * hood.mesh.get_faces()
	var seen: PackedStringArray = []
	var mouth_blocked: PackedStringArray = []
	for height: float in [TraderShape.HIDDEN_EYE.y, FirstPersonPlayerScript.EYE_HEIGHT_M]:
		for distance: float in TRADER_VIEW_DISTANCES_M:
			for angle: float in TRADER_VIEW_ANGLES_DEG:
				var view: Vector3 = (
					Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(angle)) * distance + Vector3.UP * height
				)
				for side: float in [-1.0, 1.0]:
					var eye: Vector3 = TraderShape.HIDDEN_EYE * Vector3(side, 1.0, 1.0)
					if not _segment_hits(view, body.transform * eye, hood_faces):
						seen.append("高さ %.2f・距離 %.2f・角度 %d" % [height, distance, int(angle)])
				var mouth: Vector3 = TraderShape._on_face(0.0, TraderShape.MOUTH_Y_M, 0.0)
				if angle == 0.0 and _segment_hits(view, body.transform * mouth, hood_faces):
					mouth_blocked.append("高さ %.2f・距離 %.2f" % [height, distance])
	_check(seen.is_empty(), "買取業者の目元は、どの距離・向き・高さから見てもフードに隠れる (見える所: %s)" % ", ".join(seen))
	_check(
		mouth_blocked.is_empty(),
		"買取業者の口は、正面から見てフードに隠れない (隠れる所: %s)" % ", ".join(mouth_blocked),
	)
	body.free()


## from から to までの線分が、三角形の並び faces (3 頂点ずつ) のどれかに当たるか
static func _segment_hits(from: Vector3, to: Vector3, faces: PackedVector3Array) -> bool:
	for i: int in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


## 猫の毛の長さの割合 (頂点の色の不透明度) が、胴の中ほどでは 1、顔の前の端では胴の半分より短く、頭の面が外を向くか
func _check_cat_fur_length() -> void:
	var arrays: Array = CatShape.body_mesh(SurfaceHair.COLOR_BLACK).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var head_points: int = 0
	var head_inward: int = 0
	var body_fur: float = 1.0
	var face_fur: float = 0.0
	for index: int in range(vertices.size()):
		# 頭の球の面に乗る頂点だけを、球の中心から離れる向きと比べる (頬・耳のふくらみの頂点と、毛がごく短い口元と
		# 耳の内側の部品の、頭に埋まって見えない裏側の頂点を除く)
		var from_head: Vector3 = vertices[index] - CatShape.HEAD_CENTER
		if colors[index].a > 0.15 and absf((from_head / CatShape.HEAD_RADII_M).length() - 1.0) < 0.01:
			head_points += 1
			if normals[index].dot(from_head) <= 0.0:
				head_inward += 1
		if vertices[index].z > -0.05 and vertices[index].z < 0.1:
			body_fur = minf(body_fur, colors[index].a)
		elif vertices[index].z < CatShape.HEAD_CENTER.z - CatShape.HEAD_RADII_M.z * 0.9:
			face_fur = maxf(face_fur, colors[index].a)
	_check(
		body_fur > 0.99 and face_fur > 0.0 and face_fur < 0.5,
		"猫の毛並みは胴で長く、顔の前で短い (胴の最短 %.2f、顔の最長 %.2f)" % [body_fur, face_fur],
	)
	_check(
		head_points > 100 and head_inward == 0,
		"猫の頭の面の法線が外を向く (内向き %d / %d)" % [head_inward, head_points],
	)


## 家具の毛の面 (座面・背もたれ・肘掛け・天板等) に垂直な線を当て、家具の表面が毛の面の位置にあるか (毛が宙に浮いたり
## 家具に埋まったりしないか) を確かめる。屋敷の椅子の掛け布の面は家具の形ではないため除く
func _check_furniture_faces_touch_model() -> void:
	for preset: Dictionary in MansionBuilderScript.OBJECT_PRESETS:
		var kind: StringName = preset["kind"]
		if not FurnitureModels.has_model(kind):
			continue
		var skipped: Array[StringName] = []
		if kind == MansionLayout.OBJECT_KNIT_CHAIR:
			var measured: Array[StringName] = []
			for spec: Dictionary in ObjectFaceRules.measured_extra_specs(kind):
				measured.append(spec["name"])
			for face: Dictionary in MansionBuilderScript.object_local_faces(kind, preset["size"]):
				if not measured.has(face["name"]):
					skipped.append(face["name"])
		var model: Node3D = FurnitureModels.instantiate_fitted(kind, preset["size"])
		_check_faces_touch(String(kind), kind, preset["size"], model, skipped)
		model.free()


## 屋敷のスーツ掛けの上着と台の毛の面が、設計から作った形の表面にそろい、毛が埋まらないか
func _check_suit_rack_faces_touch_shapes() -> void:
	var kind: StringName = MansionLayout.OBJECT_SUIT_RACK
	var size: Vector3 = MansionBuilderScript.preset_for_kind(kind)["size"]
	var model: Node3D = Node3D.new()
	for shape: StringName in ObjectShapes.SUIT_RACK_DESIGNS:
		var part: MeshInstance3D = MeshInstance3D.new()
		part.mesh = ObjectShapes.mesh(shape, size)
		model.add_child(part)
	_check_faces_touch("屋敷の suit_rack", kind, size, model, [])
	model.free()


## ホテル・猫島・街の物も、すべての毛の面が物の表面にそろうか (床置きと壁掛けの両方)
func _check_building_objects_touch_model() -> void:
	for building: StringName in [&"hotel", &"cat_island", &"city"]:
		for preset: Dictionary in MansionBuilderScript.OBJECT_PRESETS:
			for mounted: bool in [false, true]:
				if mounted and preset["kind"] != MansionLayout.OBJECT_SUIT_RACK:
					continue
				var obj: MansionLayout.ObjectDef = MansionLayout.ObjectDef.new()
				obj.object_kind = preset["kind"]
				obj.size = preset["size"]
				obj.wall_mounted = mounted
				obj.position.y = 0.12 if mounted else 0.0
				var model: Node3D = LocalObjects.new().model(building, obj, {})
				# 壁掛けの台の面は、MansionBuilder が毛を置かない
				var skipped: Array[StringName] = []
				if mounted:
					skipped.append(&"base_top")
				_check_faces_touch(
					"%s の %s%s" % [building, obj.object_kind, " (壁掛け)" if mounted else ""],
					obj.object_kind, obj.size, model, skipped
				)
				model.free()


## 種類 kind・大きさ size の物の毛の面 (skipped を除く) に、面ごとに 9x9 の線を当て、model の表面とのずれを確かめる。
## 物の表面が毛の面より前に出て、毛が埋まっていないかも確かめる
func _check_faces_touch(
	label: String, kind: StringName, size: Vector3, model: Node3D, skipped: Array[StringName]
) -> void:
	var triangles: Array[Dictionary] = []
	var parts: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		parts.append(model)
	for node: Node in parts:
		var to_model: Transform3D = Transform3D.IDENTITY
		var current: Node = node
		while current != null:
			to_model = (current as Node3D).transform * to_model
			current = current.get_parent()
		var enlarged: TriangleMesh = TriangleMesh.new()
		var faces: PackedVector3Array = (
			Transform3D(Basis.from_scale(Vector3.ONE * RAY_MESH_SCALE))
			* (node as MeshInstance3D).mesh.get_faces()
		)
		enlarged.create_from_faces(faces)
		to_model = to_model.scaled_local(Vector3.ONE / RAY_MESH_SCALE)
		triangles.append(
			{
				"mesh": enlarged,
				"faces": faces,
				"to_mesh": to_model.affine_inverse(),
				"to_model": to_model
			}
		)
	for face: Dictionary in MansionBuilderScript.object_local_faces(kind, size):
		if skipped.has(face["name"]):
			continue
		var touching: int = 0
		var bare: int = 0
		var worst: float = 0.0
		for step: int in range(81):
			var at: Vector2 = Vector2(float(step % 9) / 8.0 - 0.5, float(step / 9) / 8.0 - 0.5) * 0.92
			var gap: float = _face_gap(face, at, triangles)
			worst = maxf(worst, absf(gap))
			if absf(gap) <= FACE_GAP_TOLERANCE_M:
				touching += 1
			if gap <= FACE_BURY_LIMIT_M and not _starts_inside(face, at, triangles):
				bare += 1
		_check(
			float(touching) / 81.0 >= FACE_TOUCH_RATIO and worst <= FACE_GAP_LIMIT_M,
			"%s の毛の面 '%s' は物の表面にそろう (そろう点 %d / 81、最大のずれ %.3f m)"
			% [label, face["name"], touching, worst],
		)
		_check(
			float(bare) / 81.0 >= FACE_BARE_RATIO,
			"%s の毛の面 '%s' の毛は物に埋まらない (埋まらない点 %d / 81)" % [label, face["name"], bare],
		)


## 毛の面 face の、中心からの比率 at の点の外側 FACE_RAY_START_M が、物の部品の中に入っているか。
## 入っていれば、その部品が毛の面を厚く覆っている (外向きの線が、部品の面に裏側から当たる)
static func _starts_inside(face: Dictionary, at: Vector2, triangles: Array[Dictionary]) -> bool:
	var basis: Basis = face["basis"]
	var size: Vector2 = face["size"]
	var normal: Vector3 = basis.y.normalized()
	var from: Vector3 = (
		face["center"]
		+ basis * Vector3(at.x * size.x, 0.0, at.y * size.y)
		+ normal * FACE_RAY_START_M
	)
	for entry: Dictionary in triangles:
		var to_mesh: Transform3D = entry["to_mesh"]
		var direction: Vector3 = (to_mesh.basis * normal).normalized()
		var mesh: TriangleMesh = entry["mesh"]
		var hit: Dictionary = mesh.intersect_ray(to_mesh * from, direction)
		if hit.is_empty():
			continue
		var faces: PackedVector3Array = entry["faces"]
		var first: int = int(hit["face_index"]) * 3
		if Plane(faces[first], faces[first + 1], faces[first + 2]).normal.dot(direction) > 0.0:
			return true
	return false


## 毛の面 face の、中心からの比率 at の点から家具の表面までの、面の外向きのずれ (m)。表面が無ければ 1
static func _face_gap(face: Dictionary, at: Vector2, triangles: Array[Dictionary]) -> float:
	var basis: Basis = face["basis"]
	var size: Vector2 = face["size"]
	var normal: Vector3 = basis.y.normalized()
	var point: Vector3 = face["center"] + basis * Vector3(at.x * size.x, 0.0, at.y * size.y)
	var gap: float = 1.0
	for entry: Dictionary in triangles:
		var to_mesh: Transform3D = entry["to_mesh"]
		var hit: Dictionary = (entry["mesh"] as TriangleMesh).intersect_ray(
			to_mesh * (point + normal * FACE_RAY_START_M), (to_mesh.basis * -normal).normalized()
		)
		if not hit.is_empty():
			var reached: Vector3 = (entry["to_model"] as Transform3D) * (hit["position"] as Vector3)
			var distance: float = (reached - point).dot(normal)
			if absf(distance) < absf(gap):
				gap = distance
	return gap


## 模型調の家具を、物の箱に合わせて置いた時、モデルの範囲が箱とそろい (大きさが同じ・底が 0・中心が原点)、
## モデルの無い種別では作らないか
func _check_furniture_models_fit_box() -> void:
	var box: Vector3 = Vector3(1.2, 0.7, 0.5)
	var fits_ok: bool = true
	var detail: PackedStringArray = []
	var scaled_parts: PackedStringArray = []
	for kind: StringName in FurnitureModels.SCENE_PATHS:
		var fitted: Node3D = FurnitureModels.instantiate_fitted(kind, box)
		var bounds: AABB = fitted.transform * FurnitureModels.merged_mesh_aabb(fitted)
		var center: Vector3 = bounds.get_center()
		if (
			not bounds.size.is_equal_approx(box)
			or absf(bounds.position.y) > POSITION_TOLERANCE_M
			or absf(center.x) > POSITION_TOLERANCE_M
			or absf(center.z) > POSITION_TOLERANCE_M
		):
			fits_ok = false
			detail.append("%s: %s" % [kind, bounds])
		# 木目と織り目は頂点の座標で貼るため、頂点が m でないと模様がつぶれて見えなくなる
		for part: Node in fitted.find_children("*", "MeshInstance3D", true, false):
			var to_model: Transform3D = FurnitureModels.transform_to_ancestor(
				part as Node3D, fitted.get_child(0) as Node3D
			)
			var part_size: Vector3 = (part as MeshInstance3D).mesh.get_aabb().size
			if (
				not to_model.basis.is_equal_approx(Basis.IDENTITY)
				or part_size[part_size.max_axis_index()] > PART_SIZE_LIMIT_M
			):
				scaled_parts.append("%s/%s" % [kind, part.name])
		fitted.free()
	_check(
		FurnitureModels.SCENE_PATHS.size() == 4 and fits_ok,
		"家具のモデル 4 種は、物の箱にちょうど収まり、底が床で中心が原点にそろう (ずれ: %s)" % ", ".join(detail),
	)
	_check(
		scaled_parts.is_empty(),
		"家具のモデルの頂点は m で、部品のノードは縮尺を持たない (違反: %s)" % ", ".join(scaled_parts),
	)
	# 範囲の合わせ方を、手で求めた範囲と比べる: 位置 (1, 0, 0)・倍率 2 の 1 m の箱 (範囲 x 0..2, y -1..1, z -1..1) と、
	# 位置 (0, 3, 0) の親の下の 1 m の箱 (範囲 x -0.5..0.5, y 2.5..3.5, z -0.5..0.5) を合わせると
	# x -0.5..2, y -1..3.5, z -1..1
	var probe_root: Node3D = Node3D.new()
	var scaled_box: MeshInstance3D = MeshInstance3D.new()
	scaled_box.mesh = BoxMesh.new()
	scaled_box.position = Vector3(1.0, 0.0, 0.0)
	scaled_box.scale = Vector3.ONE * 2.0
	probe_root.add_child(scaled_box)
	var raised_parent: Node3D = Node3D.new()
	raised_parent.position = Vector3(0.0, 3.0, 0.0)
	probe_root.add_child(raised_parent)
	var raised_box: MeshInstance3D = MeshInstance3D.new()
	raised_box.mesh = BoxMesh.new()
	raised_parent.add_child(raised_box)
	_check(
		FurnitureModels.merged_mesh_aabb(probe_root).is_equal_approx(
			AABB(Vector3(-0.5, -1.0, -1.0), Vector3(2.5, 4.5, 2.0))
		),
		"モデルの範囲は、子孫の全部のメッシュを親の位置・倍率を辿って合わせた範囲になる (%s)"
		% FurnitureModels.merged_mesh_aabb(probe_root),
	)
	# 祖先に着く前に Node3D でない親に当たる時は、そこまでの変換で止まる (素の Node の下の位置 (0, 3, 0) の親 → 子の
	# 位置 (1, 0, 0) なら (1, 3, 0)。祖先 probe_root の位置 (5, 0, 0) は足さない)
	var plain_parent: Node = Node.new()
	var mid: Node3D = Node3D.new()
	mid.position = Vector3(0.0, 3.0, 0.0)
	plain_parent.add_child(mid)
	var leaf: Node3D = Node3D.new()
	leaf.position = Vector3(1.0, 0.0, 0.0)
	mid.add_child(leaf)
	probe_root.position = Vector3(5.0, 0.0, 0.0)
	_check(
		FurnitureModels.transform_to_ancestor(leaf, probe_root).origin.is_equal_approx(
			Vector3(1.0, 3.0, 0.0)
		)
		and FurnitureModels.transform_to_ancestor(raised_box, probe_root).origin.is_equal_approx(
			Vector3(0.0, 3.0, 0.0)
		),
		"祖先への変換は、祖先に着いたら祖先の位置を含めずに止まり、Node3D でない親に当たったらそこで止まる",
	)
	plain_parent.free()
	probe_root.free()
	var empty_node: Node3D = Node3D.new()
	_check(
		FurnitureModels.instantiate_fitted(&"carpet", box) == null
		and FurnitureModels.merged_mesh_aabb(empty_node).size == Vector3.ZERO,
		"モデルの無い種別 (カーペット) では作らず、メッシュの無いノードの範囲は大きさ 0",
	)
	empty_node.free()


## 自動化で走る掃除ロボットの前の緩衝材が、走る向き (局所の -Z) の側にあるか
func _check_robot_bumper_faces_forward() -> void:
	var controller: Node3D = AutomationControllerScript.new()
	var robot: Node3D = controller._build_robot(0)
	var bumper: Node3D = robot.get_node_or_null("Body/Bumper")
	_check(
		bumper != null
		and (FurnitureModels.transform_to_ancestor(bumper, robot).origin.z < 0.0),
		"自動化で走る掃除ロボットの緩衝材は、走る向き (局所の -Z) の側にある",
	)
	robot.free()
	controller.free()


## 買取業者の足元が床 (立つ位置の原点) にあり、猫の耳を除いた背の高さが 1.6 m で、札の字が耳の上にあり、
## 顔が部屋の中を向き、影を落とすか
func _check_trader_body() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 1
	tuning.object_count = 0
	var world: MansionWorld = MansionWorldScript.new()
	# 毛は買取業者の形に関わらないため、進行状態を渡さず毛 0 本で組み立てる
	var layout: MansionLayout = MansionBuilderScript.build_layout(tuning)
	world.rebuild(layout, null)
	var trader: Node3D = world.get_node("Trader")
	var room: MansionLayout.RoomDef = layout.rooms[0]
	_check(
		trader.position.is_equal_approx(
			room.center + Vector3(-room.size.x * 0.5 + 0.8, 0.0, room.size.z * 0.5 - 0.22)
		),
		"買取業者は最初の部屋の南西の隅 (西の壁から 0.8 m・南の壁から 0.22 m) に立つ (%s)" % trader.position,
	)
	var body: Node3D = trader.get_node("Body")
	var bounds: AABB = body.transform * FurnitureModels.merged_mesh_aabb(body)
	_check(
		absf(bounds.position.y) < POSITION_TOLERANCE_M and is_equal_approx(
			MansionWorldScript.TRADER_HEIGHT_M, 1.6
		),
		"買取業者の足元は立つ位置の原点 (床の高さ) にある (下端 %.4f)" % bounds.position.y,
	)
	_check(
		bounds.end.z < MansionWorldScript.TRADER_SOUTH_OFFSET_M,
		"買取業者の背中は南の壁の裏へ抜けない (背中 %.3f m)" % bounds.end.z,
	)
	var hood_top: float = (body.get_node("Hood") as MeshInstance3D).mesh.get_aabb().end.y
	_check(
		absf(hood_top - 1.6) < POSITION_TOLERANCE_M,
		"買取業者のフードの上端は背の高さ 1.6 m にある (%.4f)" % hood_top,
	)
	_check(
		MansionWorldScript.TRADER_AIM_HEIGHT_M > hood_top
		and MansionWorldScript.TRADER_AIM_HEIGHT_M < bounds.end.y,
		"買取業者を狙える範囲の上端は、フードの上端より上で猫の耳の先より下にある",
	)
	var sign_label: Label3D = trader.get_node("Sign")
	var sign_bottom: float = sign_label.position.y - sign_label.pixel_size * (
		sign_label.font_size * 0.5 + sign_label.outline_size
	)
	_check(
		bounds.end.y > hood_top and bounds.end.y < sign_bottom and sign_label.text == "買取業者 (裏口)",
		"買取業者の猫の耳の先 %.3f m は、フードより高く札の下端 %.3f m より低い" % [bounds.end.y, sign_bottom],
	)
	# 札はカメラの方へ回るため、幅の半分が南の壁と西の壁に届くと、見る向きによって字が壁にめり込む
	var sign_half_width: float = sign_label.pixel_size * (
		sign_label.font.get_string_size(
			sign_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, sign_label.font_size
		).x * 0.5 + sign_label.outline_size
	)
	_check(
		sign_label.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y
		and sign_half_width < MansionWorldScript.TRADER_SOUTH_OFFSET_M - sign_label.position.z
		and sign_half_width < MansionWorldScript.TRADER_WEST_OFFSET_M,
		"買取業者の札はカメラの方を向き、どの向きでも南と西の壁に届かない (幅の半分 %.3f m)" % sign_half_width,
	)
	_check(
		absf(bounds.get_center().x) < TRADER_BODY_CENTER_TOLERANCE_M
		and absf(bounds.get_center().z) < TRADER_BODY_CENTER_TOLERANCE_M,
		"買取業者の体の中心は、立つ位置の真上にある (%s)" % bounds.get_center(),
	)
	_check(
		(body.transform * (body.get_node("Face") as MeshInstance3D).mesh.get_aabb()).get_center().z < 0.0,
		"買取業者の顔は、部屋の中 (立つ位置の局所の -Z) を向く",
	)
	var shadows_on: bool = true
	for mesh_node: Node in body.get_children():
		if (mesh_node as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadows_on = false
	_check(shadows_on, "買取業者の体は影を落とす")
	world.free()
