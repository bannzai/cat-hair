extends RefCounted
## 大型の道具の見た目 (4 種の運転席・粘着シート・アンドロイド・加工機・ダンプカー・リネン用の機械) の形の検証スイート
## (scripts/dev/selfcheck.gd から呼ぶ)。運転席が照準を隠さず乗り物ごとに違うこと、シートが毛の層の上に乗ること、機械が
## 床に立ち、色が絵柄の決まり (documents/ART_STYLE.md「色」) を外れないことを確かめる。

## 大型の道具の見た目の組み立て
const BigToolModelsScript := preload("res://scripts/tools/big_tool_models.gd")
## 運転席の見た目の組み立て
const CockpitModelsScript := preload("res://scripts/tools/cockpit_models.gd")
## 道具の定義 (乗り物の識別子)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 屋敷レイアウト型スクリプト (部屋の定義を作る)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 照準の周りの空けておく範囲 (画面の中央からの傾き)。縦の画角 72 度の画面の高さの半分 (0.727) の約 7 分の 1
const AIM_CLEAR_SLOPE: float = 0.1

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 大型の道具の見た目の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_big_tool_models.gd").new()
	suite._checker = checker
	suite._check_cockpits()
	suite._check_floor_sheet_model()
	suite._check_machines()


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 4 種の乗り物それぞれに運転席があり、画面の中央の照準の周りを隠さず、使う色の組がどの 2 種でも違うことを検証する
func _check_cockpits() -> void:
	var cockpits: Node3D = CockpitModelsScript.build_cockpits()
	var palettes: Dictionary = {}
	for tool_id: StringName in [
		ToolCatalogScript.TOOL_SUCTION_TRUCK, ToolCatalogScript.TOOL_BOAT,
		ToolCatalogScript.TOOL_SWEEPER, ToolCatalogScript.TOOL_SKY_ROLLER,
	]:
		var cockpit: MeshInstance3D = cockpits.get_node_or_null(String(tool_id)) as MeshInstance3D
		_check(cockpit != null, "%s の運転席がある" % tool_id)
		if cockpit == null:
			continue
		_check(not _covers_aim(cockpit.mesh), "%s の運転席は画面の中央の照準の周りを隠さない" % tool_id)
		_check_colors(cockpit.mesh, "%s の運転席" % tool_id)
		var colors: Array[String] = []
		for index: int in range(cockpit.mesh.get_surface_count()):
			var material: StandardMaterial3D = cockpit.mesh.surface_get_material(index)
			colors.append(material.albedo_color.to_html())
		colors.sort()
		palettes[",".join(colors)] = tool_id
	_check(palettes.size() == 4, "4 種の運転席の色の組がすべて違う (%d 種)" % palettes.size())
	cockpits.free()


## 正面 (-Z の側) から見て、mesh の色 color の面が point (X と高さ) でいちばん手前になる Z。面が無ければ INF
func _front_z(mesh: Mesh, color: Color, point: Vector2) -> float:
	var front: float = INF
	for index: int in range(mesh.get_surface_count()):
		var material: StandardMaterial3D = mesh.surface_get_material(index)
		if not material.albedo_color.is_equal_approx(color):
			continue
		var part: ArrayMesh = ArrayMesh.new()
		part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(index))
		var hit: Dictionary = part.generate_triangle_mesh().intersect_ray(
			Vector3(point.x, point.y, -2.0), Vector3.BACK
		)
		if not hit.is_empty():
			front = minf(front, (hit["position"] as Vector3).z)
	return front


## カメラの原点から -Z を見た時に、mesh の三角形のどれかが中央から AIM_CLEAR_SLOPE の正方形に掛かるか。
## 三角形を囲む長方形で比べるため、掛かっていない斜めの三角形も掛かる側に数えることがある
func _covers_aim(mesh: Mesh) -> bool:
	var faces: PackedVector3Array = mesh.get_faces()
	var clear: Rect2 = Rect2(
		-Vector2.ONE * AIM_CLEAR_SLOPE, Vector2.ONE * AIM_CLEAR_SLOPE * 2.0
	)
	for first: int in range(0, faces.size(), 3):
		var bounds: Rect2 = Rect2()
		var in_front: int = 0
		for corner: int in range(3):
			var point: Vector3 = faces[first + corner]
			if point.z >= -0.05:
				continue
			var seen: Vector2 = Vector2(point.x, point.y) / -point.z
			bounds = Rect2(seen, Vector2.ZERO) if in_front == 0 else bounds.expand(seen)
			in_front += 1
		if in_front == 3 and bounds.intersects(clear):
			return true
	return false


## mesh の材質の色に、灰色のまま・真っ黒・真っ白が無いことを検証する
func _check_colors(mesh: Mesh, label: String) -> void:
	var bad: Array[String] = []
	for index: int in range(mesh.get_surface_count()):
		var color: Color = (mesh.surface_get_material(index) as StandardMaterial3D).albedo_color
		var highest: float = maxf(color.r, maxf(color.g, color.b))
		var spread: float = highest - minf(color.r, minf(color.g, color.b))
		if spread < 0.03 or highest < 0.15 or color.get_luminance() > 0.92:
			bad.append(color.to_html())
	_check(bad.is_empty(), "%s に灰色のまま・真っ黒・真っ白の面が無い (%s)" % [label, bad])


## 粘着シートが毛の層の起伏の上に乗り、部屋の床の四辺に縁、1.2 m ごとに継ぎ目、部屋の中にロールを持つことを検証する
func _check_floor_sheet_model() -> void:
	var room: MansionLayout.RoomDef = MansionLayoutScript.RoomDef.new()
	room.center = Vector3(4.0, 0.0, -2.0)
	room.size = Vector3(5.0, 3.2, 4.0)
	# 東へ行くほど高い毛の層 (部屋の西の端で 0 m、東の端で 0.25 m)
	var height_at: Callable = func(point: Vector3) -> float:
		return (point.x - 1.5) * 0.05
	var sheet: MeshInstance3D = BigToolModelsScript.build_floor_sheet(room, height_at)
	var on_fur: bool = true
	for point: Vector3 in sheet.mesh.get_faces():
		var world: Vector3 = room.center + sheet.position + point
		on_fur = on_fur and world.y > float(height_at.call(world)) and world.y < 0.3
	_check(on_fur, "粘着シートが毛の層の起伏に沿って、その上に乗る")
	var floor_bounds: Rect2 = Rect2(-2.5, -2.0, 5.0, 4.0)
	# 縁の名前 -> 部屋の床の端に揃うはずの範囲
	var edges: Dictionary = {
		"EdgeNorth": Rect2(-2.5, -2.0, 5.0, BigToolModelsScript.SHEET_EDGE_WIDTH_M),
		"EdgeWest": Rect2(-2.5, -2.0, BigToolModelsScript.SHEET_EDGE_WIDTH_M, 4.0),
		"EdgeSouth": Rect2(
			-2.5, 2.0 - BigToolModelsScript.SHEET_EDGE_WIDTH_M, 5.0, BigToolModelsScript.SHEET_EDGE_WIDTH_M
		),
		"EdgeEast": Rect2(
			2.5 - BigToolModelsScript.SHEET_EDGE_WIDTH_M, -2.0, BigToolModelsScript.SHEET_EDGE_WIDTH_M, 4.0
		),
	}
	var edges_ok: bool = true
	for edge_name: String in edges:
		var edge: MeshInstance3D = sheet.get_node_or_null(edge_name) as MeshInstance3D
		edges_ok = edges_ok and edge != null and _plan(edge).is_equal_approx(edges[edge_name])
	_check(edges_ok, "粘着シートの四辺に、部屋の床の端に揃った縁がある")
	# 幅 5 m の部屋は 1.2 m ごとに 4 本 (1.2・2.4・3.6・4.8 m) の継ぎ目
	var seams: int = 0
	for child: Node in sheet.get_children():
		if String(child.name).begins_with("Seam"):
			seams += 1
	_check(seams == 4, "幅 5 m の部屋の粘着シートには 1.2 m ごとに 4 本の継ぎ目がある (%d)" % seams)
	var roll: MeshInstance3D = sheet.get_node_or_null("SheetRoll") as MeshInstance3D
	_check(roll != null and floor_bounds.encloses(_plan(roll)), "粘着シートのロールが部屋の中にある")
	sheet.free()


## node のメッシュを、親の座標で上から見た範囲 (XZ)
func _plan(node: MeshInstance3D) -> Rect2:
	var bounds: AABB = node.transform * node.mesh.get_aabb()
	return Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)


## 機械が床に立ち、色が絵柄の決まりを外れず、アンドロイドの背の高さが変わらず、作り直しても形を組み直さないことを検証する
func _check_machines() -> void:
	var machines: Dictionary = {
		"アンドロイド": BigToolModelsScript.build_android(),
		"毛の加工機": BigToolModelsScript.build_processor(),
		"ダンプカー": BigToolModelsScript.build_dump_truck(),
		"リネン用の大型機械": BigToolModelsScript.build_laundry(true, false),
		"リネンワゴン": BigToolModelsScript.build_laundry(false, true).get_node("Wagon"),
	}
	for label: String in machines:
		var machine: Node3D = machines[label]
		var body: MeshInstance3D = machine.get_child(0) as MeshInstance3D
		var bounds: AABB = body.mesh.get_aabb()
		# ダンプカーは、厚み 0.1 m の舗装の上面が床の高さ
		var bottom: float = -0.1 if label == "ダンプカー" else 0.0
		_check(
			absf(bounds.position.y - bottom) < 0.01, "%s が床に立つ (下端 %.3f m)" % [label, bounds.position.y]
		)
		_check_colors(body.mesh, label)
	var android: Node3D = machines["アンドロイド"]
	var android_mesh: Mesh = (android.get_child(0) as MeshInstance3D).mesh
	_check(
		absf(android_mesh.get_aabb().end.y - BigToolModelsScript.ANDROID_HEIGHT_M) < 0.02,
		"アンドロイドの耳の先が背の高さにそろう (%.3f m)" % android_mesh.get_aabb().end.y,
	)
	# エプロンの下・腰・胸当て。ポケット (胴と同じ色) の高さは外す
	for point: Vector2 in [
		Vector2(-0.12, 0.6), Vector2(0.0, 0.6), Vector2(0.12, 0.6),
		Vector2(-0.12, 0.76), Vector2(0.0, 0.76), Vector2(0.12, 0.76), Vector2(0.0, 0.9),
	]:
		var apron_z: float = _front_z(android_mesh, ModelMaterials.PALETTE[&"coral"], point)
		var body_z: float = _front_z(android_mesh, ModelMaterials.PALETTE[&"cream"], point)
		_check(
			apron_z < body_z,
			"アンドロイドのエプロンが胴の前にある (%s: エプロン %.3f m、胴 %.3f m)" % [point, apron_z, body_z],
		)
	var again: Node3D = BigToolModelsScript.build_android()
	_check(
		(again.get_child(0) as MeshInstance3D).mesh == android_mesh,
		"アンドロイドを置き直しても、組み立てた形を使い回す",
	)
	again.free()
	for label: String in machines:
		var root: Node = machines[label]
		if root.get_parent() != null:
			root = root.get_parent()
		root.free()
