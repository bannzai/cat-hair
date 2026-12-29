extends RefCounted
## 手に持つ道具の形の検証スイート (scripts/dev/selfcheck.gd から呼ぶ)。形は designs/ の設計で決まり、照準に当てる点・
## ローラーの半径・袖の長さはコードの数で決まるため、設計だけを変えた時の両者のずれと、glb に入れ忘れた部品を見つける。

## 手に持つ道具の組み立て
const HandToolModelsScript := preload("res://scripts/tools/hand_tool_models.gd")
## 道具の定義 (道具の識別子)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 設計の置き場。まとまりごとのディレクトリに <物>_<部品>.stl.gz がある
const DESIGNS_DIR: String = "res://designs"
## 照準に当てる点と道具の面の離れの上限 (m)。床の毛の厚みより小さく、離れていても画面では触れて見える
const CONTACT_GAP_M: float = 0.004
## 半径と長さの、設計とコードの数の差の上限 (m)。三角形を減らした時の面の動きを含む
const SIZE_GAP_M: float = 0.001

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 手に持つ道具の形の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_hand_tool_models.gd").new()
	suite._checker = checker
	suite._check_contacts()
	suite._check_sizes()
	suite._check_design_parts()


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 照準に当てる点が、その道具の面の上にあることを検証する
func _check_contacts() -> void:
	for tool_id: StringName in [
		ToolCatalogScript.TOOL_TWEEZERS, ToolCatalogScript.TOOL_PACKING_TAPE,
		ToolCatalogScript.TOOL_RUBBER_GLOVE, ToolCatalogScript.TOOL_LINT_ROLLER,
		ToolCatalogScript.TOOL_VACUUM,
	]:
		var model: Node3D = HandToolModelsScript.build(tool_id)
		if tool_id == ToolCatalogScript.TOOL_TWEEZERS:
			# 毛をつまむ時の、両側の先が接する向きで比べる
			for arm: String in ["ArmLeft", "ArmRight"]:
				(model.get_node(arm) as Node3D).rotation = Vector3.ZERO
		var contact: Vector3 = (model.get_node("Contact") as Node3D).position
		var gap: float = INF
		# 道具の下端 (y の最小) と前端 (z の最小)
		var tip := Vector3(0.0, INF, INF)
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if model.get_node("Hand").is_ancestor_of(part):
				continue
			var frame := Transform3D.IDENTITY
			var node: Node3D = part
			while node != model:
				frame = node.transform * frame
				node = node.get_parent() as Node3D
			gap = minf(gap, _distance_to_faces(contact, frame * part.mesh.get_faces()))
			if tool_id != ToolCatalogScript.TOOL_PACKING_TAPE or part.name == &"Wrap":
				tip = tip.min((frame * part.mesh.get_aabb()).position)
		_check(
			gap <= CONTACT_GAP_M,
			"%s の照準に当てる点は道具の面の上にある (離れ %.1f mm)" % [tool_id, gap * 1000.0]
		)
		# 面までの近さだけでは、点が角にある道具の底や先が伸びても、隣の面が近くに残って見つからない
		if tool_id not in [ToolCatalogScript.TOOL_TWEEZERS, ToolCatalogScript.TOOL_LINT_ROLLER]:
			_check(
				absf(tip.y - contact.y) <= CONTACT_GAP_M,
				"%s の下端は照準に当てる点の高さにある (差 %.1f mm)" % [
					tool_id, (tip.y - contact.y) * 1000.0
				]
			)
		if tool_id not in [ToolCatalogScript.TOOL_PACKING_TAPE, ToolCatalogScript.TOOL_LINT_ROLLER]:
			_check(
				absf(tip.z - contact.z) <= CONTACT_GAP_M,
				"%s の前端は照準に当てる点の位置にある (差 %.1f mm)" % [
					tool_id, (tip.z - contact.z) * 1000.0
				]
			)
		model.free()


## ローラーの筒の半径と袖の長さが、毛を付ける位置と腕を伸ばす計算に使う数と同じことを検証する
func _check_sizes() -> void:
	var model: Node3D = HandToolModelsScript.build(ToolCatalogScript.TOOL_LINT_ROLLER)
	var roll: AABB = (model.get_node("Roll") as MeshInstance3D).mesh.get_aabb()
	var sleeve: AABB = (model.get_node("Hand/Wrist/Sleeve") as MeshInstance3D).mesh.get_aabb()
	model.free()
	_check(
		absf(roll.end.y - HandToolModelsScript.ROLLER_RADIUS_M) <= SIZE_GAP_M
		and absf(roll.position.y + HandToolModelsScript.ROLLER_RADIUS_M) <= SIZE_GAP_M,
		"粘着ローラーの筒の半径は ROLLER_RADIUS_M と同じ (実際: %s)" % roll
	)
	_check(
		absf(sleeve.end.z - HandToolModelsScript.SLEEVE_LENGTH_M) <= SIZE_GAP_M,
		"袖の端までの長さは SLEEVE_LENGTH_M と同じ (実際: %s)" % sleeve
	)


## 設計から書き出した部品が、全部 glb に入っていることを検証する (欠けた部品は、ゲームでは黙って消えるため)
func _check_design_parts() -> void:
	var missing: Array[String] = []
	var count: int = 0
	for group: String in DirAccess.get_directories_at(DESIGNS_DIR):
		for file: String in DirAccess.get_files_at(DESIGNS_DIR.path_join(group)):
			if not file.ends_with(".stl.gz"):
				continue
			count += 1
			var names: PackedStringArray = file.trim_suffix(".stl.gz").split("_", true, 1)
			var parts: Dictionary = ModelBuilder._design_parts(
				"res://assets/models/%s/%s.glb" % [group, names[0]]
			)
			if not parts.has(StringName(names[1])):
				missing.append("%s/%s" % [group, file])
	_check(
		count > 0 and missing.is_empty(),
		"設計の部品 %d 個は全部 glb に入っている (足りない部品: %s)" % [count, missing]
	)


## 点 point から、3 点ずつの三角形の並び faces までの、いちばん近い距離
static func _distance_to_faces(point: Vector3, faces: PackedVector3Array) -> float:
	var nearest: float = INF
	for first: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[first]
		var b: Vector3 = faces[first + 1]
		var c: Vector3 = faces[first + 2]
		for edge: Array in [[a, b], [b, c], [c, a]]:
			nearest = minf(nearest, point.distance_to(
				Geometry3D.get_closest_point_to_segment(point, edge[0], edge[1])
			))
		var normal: Vector3 = (b - a).cross(c - a).normalized()
		if normal == Vector3.ZERO:
			# 面積の無い三角形。辺までの距離だけで足りる
			continue
		var foot: Vector3 = point - normal * normal.dot(point - a)
		if (
			(b - a).cross(foot - a).dot(normal) >= 0.0
			and (c - b).cross(foot - b).dot(normal) >= 0.0
			and (a - c).cross(foot - c).dot(normal) >= 0.0
		):
			nearest = minf(nearest, point.distance_to(foot))
	return nearest
