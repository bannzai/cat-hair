extends RefCounted
## 買取業者の体・家具・掃除ロボットのモデルの検証 (scripts/dev/selfcheck.gd から呼ぶ)。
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
## 毛の面と家具の表面のずれの許容 (m)。寝た毛の重なりの厚みに隠れ、毛が浮いて見えない差
const FACE_GAP_TOLERANCE_M: float = 0.025
## 毛の面のうち、家具の表面にそろっていなければならない点の割合。残りは丸い角と、引き出しの継ぎ目・取っ手の分
const FACE_TOUCH_RATIO: float = 0.85
## 角と継ぎ目の点でも超えてはならない、毛の面と家具の表面のずれ (m)
const FACE_GAP_LIMIT_M: float = 0.05
## 買取業者の体の中心と立つ位置の水平のずれの許容 (m)。立った人の体は腕や靴で左右前後に非対称なため、
## 人の肩幅の 1/4 ほどの 0.1 m まで許す
const TRADER_BODY_CENTER_TOLERANCE_M: float = 0.1
## 自動化で走る掃除ロボットを作るスクリプト
const AutomationControllerScript := preload("res://scripts/automation/automation_controller.gd")
## 買取業者のモデル (顔・頭・耳・口・目の材質に写真のテクスチャが残っていないかを確かめる)
const TRADER_SCENE: PackedScene = preload("res://assets/models/buyer.glb")
## 買取業者に話しかけられる距離 (TRADER_RANGE_M) を持つメインシーンのスクリプト
const MainScript := preload("res://scripts/main.gd")
## 遊ぶ人の目の高さ (EYE_HEIGHT_M) を持つスクリプト
const FirstPersonPlayerScript := preload("res://scripts/player/first_person_player.gd")
## 買取業者の目の穴と唇の材質の名前 (scripts/assets/convert_models.py の BUYER_FLAT_COLORS・FACE_PART_COLORS の鍵)
const TRADER_EYE_MATERIAL_NAME: String = "eye.000"
const TRADER_LIP_MATERIAL_NAME: String = "lip"
## 目元が帽子に隠れるかを確かめる、立つ位置から見る所までの水平距離 (m)。顔の寄りの撮影 (0.55 m。
## screenshot_props.gd の TRADER_FACE_DISTANCE_M)・斜めの撮影 (1.0 m)・話しかけられる距離の端・全身の撮影 (3 m)
const TRADER_VIEW_DISTANCES_M: Array[float] = [0.55, 1.0, MainScript.TRADER_RANGE_M, 3.0]
## 目元が帽子に隠れるかを確かめる、正面からの向きの角度 (度)。正面と左右の斜め前 (撮影と同じ 45 度)
const TRADER_VIEW_ANGLES_DEG: Array[float] = [0.0, 45.0, -45.0]
## 写真から作られていた顔・頭・耳・口・目の材質の名前 (scripts/assets/convert_models.py の BUYER_FLAT_COLORS の鍵と同じ
## 名前を、実装の定数を読まずにここに書く。変換で名前が変わると見つからず落ちる)
const TRADER_PHOTO_MATERIAL_NAMES: Array[String] = [
	"headHDmale.000", "ear", "mouth2.000", "eye.000"
]

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 人の形の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_human.gd").new()
	suite._checker = checker
	suite._check_trader_body()
	suite._check_trader_face_is_not_photo()
	suite._check_trader_looks_placement()
	suite._check_trader_eyes_hidden_by_hat()
	suite._check_furniture_models_fit_box()
	suite._check_furniture_faces_touch_model()
	suite._check_building_objects_touch_model()
	suite._check_robot_bumper_faces_forward()


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 買取業者のモデルの顔・頭・耳・口・目の材質に、写真のテクスチャが残っていないか (Steam で売る物に実在の人の顔を
## 出さないため単色に差し替えた。issue #15)
func _check_trader_face_is_not_photo() -> void:
	var model: Node3D = TRADER_SCENE.instantiate() as Node3D
	var found: Dictionary = {}
	var textured: Array[String] = []
	for mesh_node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mesh_node as MeshInstance3D).mesh
		for surface: int in range(mesh.get_surface_count()):
			var material: StandardMaterial3D = mesh.surface_get_material(surface) as StandardMaterial3D
			if material == null or not TRADER_PHOTO_MATERIAL_NAMES.has(material.resource_name):
				continue
			found[material.resource_name] = true
			if material.albedo_texture != null:
				textured.append(material.resource_name)
	_check(
		found.size() == TRADER_PHOTO_MATERIAL_NAMES.size() and textured.is_empty(),
		"買取業者の顔・頭・耳・口・目の材質 (%d / %d 個) に写真のテクスチャが無い (残っている: %s)"
		% [found.size(), TRADER_PHOTO_MATERIAL_NAMES.size(), ", ".join(textured)],
	)
	model.free()


## 各候補に切り替えても帽子姿と同じ床に立ち、名札の字とかぶり物の間に隙間があるか。別の見た目から選ぶと体を作り直し、
## 同じ見た目を選び直しても作り直さないか。
func _check_trader_looks_placement() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 1
	tuning.object_count = 0
	var world: MansionWorld = MansionWorldScript.new()
	world.rebuild(MansionBuilderScript.build_layout(tuning), null)
	var trader: Node3D = world.get_node("Trader")
	var spot: Vector3 = trader.position
	_check(
		MansionWorld.TRADER_LOOK_CAPTIONS.keys() == MansionWorld.TraderLook.values()
		and MansionWorld.TRADER_SCENES.keys() == MansionWorld.TraderLook.values(),
		"買取業者の見た目ごとに、選ぶ欄の名前とモデルが 1 つずつあり、選ぶ欄の先頭は既定の帽子の見た目",
	)
	for look: MansionWorld.TraderLook in MansionWorld.TraderLook.values():
		var previous_body_id: int = trader.get_node("Body").get_instance_id()
		world.set_trader_look(look)
		var body: Node3D = trader.get_node("Body")
		var selected_body_id: int = body.get_instance_id()
		world.set_trader_look(look)
		_check(
			trader.get_node("Body").get_instance_id() == selected_body_id
			and (look == MansionWorld.TraderLook.HAT) == (selected_body_id == previous_body_id),
			"%s は、別の見た目から選ぶと体を作り直し、同じ見た目を選び直しても作り直さない"
			% MansionWorld.TRADER_LOOK_CAPTIONS[look],
		)
		var bounds: AABB = body.transform * FurnitureModels.merged_mesh_aabb(body)
		var sign_label: Label3D = trader.get_node("Sign")
		var sign_bottom: float = sign_label.position.y - sign_label.pixel_size * (
			sign_label.font_size * 0.5 + sign_label.outline_size
		)
		_check(
			trader.position.is_equal_approx(spot) and absf(bounds.position.y) < POSITION_TOLERANCE_M
			and bounds.size.y > 0.0 and bounds.end.y < sign_bottom and sign_label.text == "買取業者 (裏口)",
			"%s の足元は床にあり、体の上端 %.3f m より札の下端 %.3f m が高い (足元 %.4f m)"
			% [MansionWorld.TRADER_LOOK_CAPTIONS[look], bounds.end.y, sign_bottom, bounds.position.y],
		)
	world.free()


## 買取業者の帽子が、頭の上 (背の高さ 1.6 m) から札の字の下の端までの間に収まり、目の穴 (白目・黒目・眉は無い) を、
## 遊ぶ人が見る距離・向き・高さのどれからも遮り、正面からは唇を遮らないか (issue #154)。高さは目の穴の上の端と
## 同じ高さ (顔の寄りの撮影) から遊ぶ人の目の高さまでを見る (買取業者は踏まれた毛の層の上に立ち、遊ぶ人の目は
## 床から EYE_HEIGHT_M にあるため、遊ぶ人の目は買取業者の目より少し上から目の高さまでの間に来る)
func _check_trader_eyes_hidden_by_hat() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 1
	tuning.object_count = 0
	var world: MansionWorld = MansionWorldScript.new()
	world.rebuild(MansionBuilderScript.build_layout(tuning), null)
	var trader: Node3D = world.get_node_or_null("Trader")
	var hat: MeshInstance3D = (
		null if trader == null
		else trader.find_child(MansionWorldScript.TRADER_HAT_NODE, true, false) as MeshInstance3D
	)
	_check(hat != null, "買取業者は帽子 (%s) をかぶる" % MansionWorldScript.TRADER_HAT_NODE)
	if hat == null:
		world.free()
		return
	var hat_to_trader: Transform3D = FurnitureModels.transform_to_ancestor(hat, trader)
	var hat_faces: PackedVector3Array = hat_to_trader * hat.mesh.get_faces()
	var hat_bounds: AABB = hat_to_trader * hat.mesh.get_aabb()
	var sign_label: Label3D = trader.get_node("Sign") as Label3D
	var sign_bottom: float = sign_label.position.y - sign_label.font_size * sign_label.pixel_size * 0.5
	_check(
		hat_bounds.end.y > MansionWorldScript.TRADER_HEIGHT_M and hat_bounds.end.y < sign_bottom,
		"買取業者の帽子のてっぺん (%.3f m) は頭の上 (%.2f m) より高く、札の字の下の端 (%.3f m) より低い"
		% [hat_bounds.end.y, MansionWorldScript.TRADER_HEIGHT_M, sign_bottom],
	)
	_check(
		absf(MansionWorld.TRADER_AIM_HEIGHT_M - hat_bounds.end.y - 0.01) < POSITION_TOLERANCE_M,
		"どの姿にも使う照準の上端は、既定の帽子の上端より 1 cm 高い",
	)
	var eyes: Array[AABB] = _trader_part_bounds(trader, TRADER_EYE_MATERIAL_NAME)
	var lips: Array[AABB] = _trader_part_bounds(trader, TRADER_LIP_MATERIAL_NAME)
	_check(
		eyes.size() == 2 and lips.size() > 0,
		"買取業者に目の穴が 2 つと唇がある (目 %d・唇 %d)" % [eyes.size(), lips.size()],
	)
	if eyes.size() == 2 and lips.size() > 0:
		var eye_top: float = maxf(eyes[0].end.y, eyes[1].end.y)
		var seen: PackedStringArray = []
		var lip_blocked: PackedStringArray = []
		for height: float in [eye_top, (eye_top + FirstPersonPlayerScript.EYE_HEIGHT_M) * 0.5,
				FirstPersonPlayerScript.EYE_HEIGHT_M]:
			for distance: float in TRADER_VIEW_DISTANCES_M:
				for angle: float in TRADER_VIEW_ANGLES_DEG:
					var view: Vector3 = (
						Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(angle)) * distance + Vector3.UP * height
					)
					for eye: AABB in eyes:
						# 目の穴の前の面 (局所の -Z の側) の中心と上下左右の端
						for offset: Vector2 in [Vector2.ZERO, Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
							var target: Vector3 = Vector3(
								eye.get_center().x + eye.size.x * 0.5 * offset.x,
								eye.get_center().y + eye.size.y * 0.5 * offset.y,
								eye.position.z,
							)
							if not _segment_hits(view, target, hat_faces):
								seen.append("高さ %.2f・距離 %.2f・角度 %d" % [height, distance, int(angle)])
					if angle == 0.0:
						var lip_front: Vector3 = Vector3(
							lips[0].get_center().x, lips[0].get_center().y, lips[0].position.z
						)
						if _segment_hits(view, lip_front, hat_faces):
							lip_blocked.append("高さ %.2f・距離 %.2f" % [height, distance])
		_check(seen.is_empty(), "買取業者の目の穴は、どの距離・向き・高さから見ても帽子に隠れる (見える所: %s)" % ", ".join(seen))
		_check(lip_blocked.is_empty(), "買取業者の唇は、正面から見て帽子に隠れない (隠れる所: %s)" % ", ".join(lip_blocked))
	world.free()


## 買取業者 trader の下の、面の材質の名前が material_name のメッシュごとの範囲 (trader の局所座標) を返す
func _trader_part_bounds(trader: Node3D, material_name: String) -> Array[AABB]:
	var parts: Array[AABB] = []
	for mesh_node: Node in trader.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = mesh_node as MeshInstance3D
		var material: Material = mesh_instance.mesh.surface_get_material(0)
		if material != null and material.resource_name == material_name:
			parts.append(
				FurnitureModels.transform_to_ancestor(mesh_instance, trader) * mesh_instance.mesh.get_aabb()
			)
	return parts


## from から to までの線分が、三角形の並び faces (3 頂点ずつ) のどれかに当たるか
static func _segment_hits(from: Vector3, to: Vector3, faces: PackedVector3Array) -> bool:
	for i: int in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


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


## 種類 kind・大きさ size の物の毛の面 (skipped を除く) に、面ごとに 9x9 の線を当て、model の表面とのずれを確かめる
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
		triangles.append({
			"mesh": (node as MeshInstance3D).mesh.generate_triangle_mesh(),
			"to_mesh": to_model.affine_inverse(), "to_model": to_model,
		})
	for face: Dictionary in MansionBuilderScript.object_local_faces(kind, size):
		if skipped.has(face["name"]):
			continue
		var touching: int = 0
		var worst: float = 0.0
		for step: int in range(81):
			var gap: float = _face_gap(
				face, Vector2(float(step % 9) / 8.0 - 0.5, float(step / 9) / 8.0 - 0.5) * 0.92, triangles
			)
			worst = maxf(worst, absf(gap))
			if absf(gap) <= FACE_GAP_TOLERANCE_M:
				touching += 1
		_check(
			float(touching) / 81.0 >= FACE_TOUCH_RATIO and worst <= FACE_GAP_LIMIT_M,
			"%s の毛の面 '%s' は物の表面にそろう (そろう点 %d / 81、最大のずれ %.3f m)"
			% [label, face["name"], touching, worst],
		)


## 毛の面 face の、中心からの比率 at の点から家具の表面までの、面の外向きのずれ (m)。表面が無ければ 1
static func _face_gap(face: Dictionary, at: Vector2, triangles: Array[Dictionary]) -> float:
	# 外側から当て始める距離 (m)。隣の部品 (座面の上の背もたれ等) に先に当たらない短さ
	var start: float = 0.06
	var basis: Basis = face["basis"]
	var size: Vector2 = face["size"]
	var normal: Vector3 = basis.y.normalized()
	var point: Vector3 = face["center"] + basis * Vector3(at.x * size.x, 0.0, at.y * size.y)
	var gap: float = 1.0
	for entry: Dictionary in triangles:
		var to_mesh: Transform3D = entry["to_mesh"]
		var hit: Dictionary = (entry["mesh"] as TriangleMesh).intersect_ray(
			to_mesh * (point + normal * start), (to_mesh.basis * -normal).normalized()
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
	for kind: StringName in FurnitureModels.KINDS:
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
		fitted.free()
	_check(
		FurnitureModels.KINDS.size() == 4 and fits_ok,
		"家具のモデル 4 種は、物の箱にちょうど収まり、底が床で中心が原点にそろう (ずれ: %s)" % ", ".join(detail),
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


## 買取業者がモデルで描かれ、足元が床 (立つ位置の原点) にあり、背の高さが 1.6 m で、影を落とすか
func _check_trader_body() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 1
	tuning.object_count = 0
	var world: MansionWorld = MansionWorldScript.new()
	# 毛は買取業者の形に関わらないため、進行状態を渡さず毛 0 本で組み立てる
	world.rebuild(MansionBuilderScript.build_layout(tuning), null)
	var body: Node3D = world.get_node_or_null("Trader/Body")
	var meshes: Array[Node] = (
		[] if body == null else body.find_children("*", "MeshInstance3D", true, false)
	)
	_check(meshes.size() > 0, "買取業者は体のモデルで描く")
	if meshes.size() > 0:
		# 立つ位置 (Trader) の局所座標での体の範囲。Trader の札は体の外のため含めない
		var bounds: AABB = (
			body.transform
			* FurnitureModels.merged_mesh_aabb(body, MansionWorldScript.TRADER_HAT_NODE)
		)
		_check(
			absf(bounds.position.y) < POSITION_TOLERANCE_M
			and absf(bounds.end.y - 1.6) < POSITION_TOLERANCE_M
			and is_equal_approx(MansionWorldScript.TRADER_HEIGHT_M, 1.6),
			"買取業者の足元は立つ位置の原点 (床の高さ) にあり、帽子を除いた頭の上端は背の高さ 1.6 m にある (下端 %.4f・上端 %.4f)"
			% [bounds.position.y, bounds.end.y],
		)
		_check(
			absf(bounds.get_center().x) < TRADER_BODY_CENTER_TOLERANCE_M
			and absf(bounds.get_center().z) < TRADER_BODY_CENTER_TOLERANCE_M,
			"買取業者の体の中心は、立つ位置の真上にある",
		)
		# モデルは glTF の +Z に顔を向ける。体の +Z が立つ位置の局所の -Z (部屋の中・札と同じ向き) を向いているか。
		# -0.5 は向きの単位ベクトルが -Z から 60 度以内にあることで、横 (90 度) や後ろを向いた時と見分けられる値
		_check(
			(body.basis * Vector3.BACK).normalized().z < -0.5,
			"買取業者のモデルの顔 (glTF の +Z) は、部屋の中 (立つ位置の局所の -Z) を向く",
		)
		var shadows_on: bool = true
		for mesh_node: Node in meshes:
			if (mesh_node as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadows_on = false
		_check(shadows_on, "買取業者の体は影を落とす")
	world.free()
