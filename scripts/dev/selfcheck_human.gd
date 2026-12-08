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
## 長さを同じとみなす誤差 (m)。モデルを合わせる寸法 (cm 単位) より十分小さく、浮動小数の丸めより大きい値
const POSITION_TOLERANCE_M: float = 0.001
## 買取業者の体の中心と立つ位置の水平のずれの許容 (m)。立った人の体は腕や靴で左右前後に非対称なため、
## 人の肩幅の 1/4 ほどの 0.1 m まで許す
const TRADER_BODY_CENTER_TOLERANCE_M: float = 0.1
## 自動化で走る掃除ロボットを作るスクリプト
const AutomationControllerScript := preload("res://scripts/automation/automation_controller.gd")
## 買取業者のモデル (顔・頭・耳・口・目の材質に写真のテクスチャが残っていないかを確かめる)
const TRADER_SCENE: PackedScene = preload("res://assets/models/buyer.glb")
## 体ごと作り直した買取業者のモデル (肌の材質が写真を貼らず生成した画像であることと、顔の部品があることを確かめる)
const TRADER_REMADE_SCENE: PackedScene = preload("res://assets/models/buyer_remade.glb")
## 作り直したモデルに要る物の名前 (scripts/assets/convert_models.py の REMADE_BODY_NAME・REMADE_PARTS の名前を、
## 実装の定数を読まずにここに書く)。顔の目・眉・まつ毛と、髪・スーツ・靴
const TRADER_REMADE_PART_NAMES: Array[String] = [
	"Body", "Eyes", "Eyebrows", "Eyelashes", "Hair", "Suit", "Shoes"
]
## 作り直したモデルの肌の材質の名前 (convert_models.py の remade_skin_material が付ける名前)
const TRADER_REMADE_SKIN_MATERIAL_NAME: String = "skin"
## 作り直したモデルの肌の画像の一辺 (px。convert_models.py の REMADE_SKIN_TEXTURE_SIZE)。MakeHuman の写真由来かも
## しれない肌の画像 (2048 四方) と取り違えていないことを、大きさと色の数で見分ける
const TRADER_REMADE_SKIN_TEXTURE_SIZE: int = 1024
## 肌の画像の色が、肌の色と唇の色を結ぶ線から外れてよい距離 (色の各成分は 0〜1)。画像を 8 bit (1/255 ≒ 0.004 刻み) で
## 持つための丸めと、glb の取り込みでの画像の圧縮によるずれを許し、色の揃っていない画像 (写真の肌) は外れる幅
const TRADER_REMADE_SKIN_COLOR_TOLERANCE: float = 0.02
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
	suite._check_remade_trader_model()
	suite._check_remade_trader_placement()
	suite._check_trader_eyes_hidden_by_hat()
	suite._check_furniture_models_fit_box()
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


## 体ごと作り直した買取業者のモデルに、体・目・眉・まつ毛・髪・スーツ・靴があり、肌の画像が写真ではなく
## 肌と唇の 2 色だけで作った画像か (issue #157。MakeHuman の肌の画像が実在の人の写真から作られたかを確かめられ
## なかったため、肌に写真を貼らない)。2 色だけかは、画像の 1/8 の間隔の点の色が肌の色と唇の色のどちらか
## (縁のなじみの中間色を含む) の線の上に乗るかで見る
func _check_remade_trader_model() -> void:
	var model: Node3D = TRADER_REMADE_SCENE.instantiate() as Node3D
	var missing: Array[String] = []
	for part_name: String in TRADER_REMADE_PART_NAMES:
		if model.find_child(part_name, true, false) == null:
			missing.append(part_name)
	_check(missing.is_empty(), "作り直した買取業者に体と顔の部品と服がある (無い物: %s)" % ", ".join(missing))
	var skin: StandardMaterial3D = null
	var body: Node = model.find_child("Body", true, false)
	var body_meshes: Array[Node] = []
	if body != null:
		body_meshes.append(body)
		body_meshes.append_array(body.find_children("*", "MeshInstance3D", true, false))
	for mesh_node: Node in body_meshes:
		if not mesh_node is MeshInstance3D:
			continue
		var mesh: Mesh = (mesh_node as MeshInstance3D).mesh
		for surface: int in range(mesh.get_surface_count()):
			var material: StandardMaterial3D = mesh.surface_get_material(surface) as StandardMaterial3D
			if material != null and material.resource_name == TRADER_REMADE_SKIN_MATERIAL_NAME:
				skin = material
	var image: Image = (
		null if skin == null or skin.albedo_texture == null else skin.albedo_texture.get_image()
	)
	var off_line: int = -1
	if image != null:
		if image.is_compressed():
			image.decompress()
		off_line = 0
		var step: int = maxi(1, image.get_width() / 8)
		var first: Color = image.get_pixel(0, 0)
		var colors: Array[Color] = [first]
		for y: int in range(0, image.get_height(), step):
			for x: int in range(0, image.get_width(), step):
				var color: Color = image.get_pixel(x, y)
				if not color.is_equal_approx(first) and colors.size() == 1:
					colors.append(color)
		# 2 色目が無ければ (唇が型の点に当たらなければ) 全部の点が 1 色で、写真ではない
		for y: int in range(0, image.get_height(), step):
			for x: int in range(0, image.get_width(), step):
				var color: Color = image.get_pixel(x, y)
				if colors.size() == 2 and not _on_segment(color, colors[0], colors[1]):
					off_line += 1
				elif colors.size() == 1 and not color.is_equal_approx(colors[0]):
					off_line += 1
	_check(
		image != null and image.get_width() == TRADER_REMADE_SKIN_TEXTURE_SIZE and off_line == 0,
		"作り直した買取業者の肌は、肌と唇の 2 色で作った %d 四方の画像 (写真ではない。大きさ %s・2 色の外の点 %d)"
		% [TRADER_REMADE_SKIN_TEXTURE_SIZE, "無し" if image == null else str(image.get_width()), off_line],
	)
	model.free()


## 色 color が、色 from と色 to を結ぶ線の上 (線からの距離が TRADER_REMADE_SKIN_COLOR_TOLERANCE 未満) にあるか
func _on_segment(color: Color, from: Color, to: Color) -> bool:
	var span: Vector3 = Vector3(to.r - from.r, to.g - from.g, to.b - from.b)
	var offset: Vector3 = Vector3(color.r - from.r, color.g - from.g, color.b - from.b)
	var ratio: float = clampf(offset.dot(span) / maxf(span.length_squared(), 0.000001), 0.0, 1.0)
	return (offset - span * ratio).length() < TRADER_REMADE_SKIN_COLOR_TOLERANCE


## 開発者調整画面で作り直した見た目に切り替えると、体が作り直したモデルに替わり、髪を除いた背の高さが帽子の見た目と
## 同じ 1.6 m で足元が床にあり、髪のてっぺんが札の字の下の端より低く、屋敷を作り直しても選んだ見た目のままか
func _check_remade_trader_placement() -> void:
	var tuning: MansionTuning = MansionTuningScript.new()
	tuning.room_count = 1
	tuning.object_count = 0
	var world: MansionWorld = MansionWorldScript.new()
	world.rebuild(MansionBuilderScript.build_layout(tuning), null)
	world.set_trader_look(MansionWorldScript.TraderLook.REMADE)
	var trader: Node3D = world.get_node("Trader") as Node3D
	var body: Node3D = trader.get_node("Body") as Node3D
	var hair: Node = body.find_child(MansionWorldScript.TRADER_HAIR_NODE, true, false)
	var hat: Node = body.find_child(MansionWorldScript.TRADER_HAT_NODE, true, false)
	_check(
		hair != null and hat == null,
		"作り直した見た目に切り替えると、体が髪のある作り直したモデルに替わり、帽子が残らない",
	)
	var bounds: AABB = (
		body.transform * FurnitureModels.merged_mesh_aabb(body, MansionWorldScript.TRADER_HAIR_NODE)
	)
	var top: float = (body.transform * FurnitureModels.merged_mesh_aabb(body)).end.y
	var sign_label: Label3D = trader.get_node("Sign") as Label3D
	var sign_bottom: float = sign_label.position.y - sign_label.font_size * sign_label.pixel_size * 0.5
	_check(
		absf(bounds.position.y) < POSITION_TOLERANCE_M
		and absf(bounds.end.y - MansionWorldScript.TRADER_HEIGHT_M) < POSITION_TOLERANCE_M
		and top >= bounds.end.y and top < sign_bottom,
		"作り直した買取業者の足元は床にあり、髪を除いた頭の上端は %.2f m、髪のてっぺん (%.3f m) は札の字の下の端 (%.3f m) より低い (下端 %.4f・上端 %.4f)"
		% [MansionWorldScript.TRADER_HEIGHT_M, top, sign_bottom, bounds.position.y, bounds.end.y],
	)
	world.rebuild(MansionBuilderScript.build_layout(tuning), null)
	_check(
		world.get_trader_look() == MansionWorldScript.TraderLook.REMADE
		and world.get_node("Trader/Body").find_child(
			MansionWorldScript.TRADER_HAIR_NODE, true, false
		) != null,
		"屋敷を作り直しても、作り直した見た目のまま置く",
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


## 既製のモデルで描く家具を、物の箱に合わせて置いた時、モデルの範囲が箱とそろい (大きさが同じ・底が 0・中心が原点)、
## モデルの無い種別では作らないか
func _check_furniture_models_fit_box() -> void:
	var box: Vector3 = Vector3(1.2, 0.7, 0.5)
	var fits_ok: bool = true
	var detail: PackedStringArray = []
	for kind: StringName in FurnitureModels.SCENES.keys():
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
		FurnitureModels.SCENES.size() == 4 and fits_ok,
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
