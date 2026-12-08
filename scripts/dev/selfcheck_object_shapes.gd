extends RefCounted
## 形を自作する物 (ObjectShapes) の検証 (issue #147・#152)。足した形のどれも物の毛の面の毛を覆わないか、上着の縁取り・
## ボタンとニットの縁の丸みが毛の根元を埋めない浅さか、ハンガーのフックの筒が隣り合う断面で向きを入れ替えてくびれないか。

## 毛の根元が面から浮く高さ (SURFACE_LIFT_M) を持つスクリプト
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 毛 1 本の基準長 (HAIR_LENGTH_M) を持つスクリプト。面からこの長さより離れた形は、面に寝た毛に届かない
const HairLookScript := preload("res://scripts/hair_look.gd")
## 物の種類 -> その物に MansionWorld が足す ObjectShapes の形の名前 (mansion_world.gd の _add_shape の呼び出しと同じ組)
const SHAPES_BY_KIND: Dictionary = {
	MansionLayout.OBJECT_SUIT_RACK: [
		ObjectShapes.SHAPE_SUIT_SHOULDERS, ObjectShapes.SHAPE_SUIT_FRONT, ObjectShapes.SHAPE_SHIRT_COLLAR,
		ObjectShapes.SHAPE_SUIT_HANGER, ObjectShapes.SHAPE_RACK_BAR,
	],
	MansionLayout.OBJECT_KNIT_CHAIR: [ObjectShapes.SHAPE_KNIT_EDGES, ObjectShapes.SHAPE_KNIT_TASSELS],
	MansionLayout.OBJECT_CARPET: [ObjectShapes.SHAPE_CARPET_FRINGE],
}


## 検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	_check_every_shape_listed(checker)
	_check_shapes_clear_of_hair(checker)
	_check_suit_front(checker)
	_check_knit_edges(checker)
	_check_hanger_hook(checker)


## ObjectShapes の形の名前 (SHAPE_ で始まる定数) が、どれも SHAPES_BY_KIND に 1 回だけ載っていること
## (載っていない形は _check_shapes_clear_of_hair が確かめないため)
static func _check_every_shape_listed(checker: SceneTree) -> void:
	var listed: Array = []
	for shapes: Array in SHAPES_BY_KIND.values():
		listed.append_array(shapes)
	var constants: Dictionary = (ObjectShapes as Script).get_script_constant_map()
	for constant_name: String in constants:
		if constant_name.begins_with("SHAPE_"):
			checker._check(listed.count(constants[constant_name]) == 1,
				"形 %s が SHAPES_BY_KIND に 1 回だけ載っている (実際: %d 回)"
				% [constants[constant_name], listed.count(constants[constant_name])])


## 足した形の頂点が、同じ物の毛の面 (MansionBuilder.object_local_faces) の長方形の前で、毛の根元の浮き
## (SURFACE_LIFT_M) から毛 1 本の長さまでの間に無いこと (その間にあると、面の毛を形が覆い、根元が形の中に埋まる)。
## 面ごとに、長方形の内側の頂点が面から出る高さの最大をログに出す (通った時の余裕を PR の記録に使う)
static func _check_shapes_clear_of_hair(checker: SceneTree) -> void:
	for kind: StringName in SHAPES_BY_KIND:
		var size: Vector3 = MansionBuilder.preset_for_kind(kind)["size"]
		for shape: StringName in SHAPES_BY_KIND[kind]:
			var vertices: PackedVector3Array = _vertices(ObjectShapes.mesh(shape, size))
			for face: Dictionary in MansionBuilder.object_local_faces(kind, size):
				var highest: float = _highest_over_face(vertices, face)
				if highest == -INF:
					continue
				var face_name: String = String(face["name"]) if not String(face["name"]).is_empty() else "main"
				print("object_shapes %s %s: 面の長方形の内側で面から出る高さの最大 %.4f m" % [shape, face_name, highest])
				checker._check(highest < HairFieldScript.SURFACE_LIFT_M,
					"%s が %s の %s の面の毛を覆わない (面から出る高さ %.4f m が毛の根元の浮き %.4f m より低い)"
					% [shape, kind, face_name, highest, HairFieldScript.SURFACE_LIFT_M])


## 頂点 vertices のうち、面 face の長方形の内側にあり面から毛 1 本の長さまでの頂点が、面から出る高さの最大
## (面の裏側は負)。当たる頂点が無ければ -INF
static func _highest_over_face(vertices: PackedVector3Array, face: Dictionary) -> float:
	var basis: Basis = face["basis"]
	var half: Vector2 = (face["size"] as Vector2) * 0.5
	var highest: float = -INF
	for vertex: Vector3 in vertices:
		var offset: Vector3 = vertex - (face["center"] as Vector3)
		var height: float = offset.dot(basis.y)
		if (
			absf(offset.dot(basis.x)) <= half.x and absf(offset.dot(basis.z)) <= half.y
			and height <= HairLookScript.HAIR_LENGTH_M
		):
			highest = maxf(highest, height)
	return highest


## 上着の縁取りとボタンが、前身頃の毛の面から毛の根元の浮きより低くしか出ないこと
static func _check_suit_front(checker: SceneTree) -> void:
	var size: Vector3 = MansionBuilder.preset_for_kind(MansionLayout.OBJECT_SUIT_RACK)["size"]
	var front: float = MansionBuilder.SUIT_JACKET_SIZE_RATIO.z * size.z * 0.5
	var highest: float = -INF
	for vertex: Vector3 in _vertices(ObjectShapes.suit_front(size)):
		highest = maxf(highest, vertex.z - front)
	checker._check(highest < HairFieldScript.SURFACE_LIFT_M,
		"上着の縁取りとボタンが前身頃の面から出る高さ (%.4f m) が毛の根元の浮きより低い" % highest)


## ニットの角と裾の丸みが、掛け布の上面と垂れの前の面から毛の根元の浮きより低くしか出ないこと
static func _check_knit_edges(checker: SceneTree) -> void:
	var size: Vector3 = MansionBuilder.preset_for_kind(MansionLayout.OBJECT_KNIT_CHAIR)["size"]
	var throw_center: Vector3 = MansionBuilder.KNIT_THROW_CENTER_RATIO * size
	var throw_size: Vector3 = MansionBuilder.KNIT_THROW_SIZE_RATIO * size
	var top: float = throw_center.y + throw_size.y * 0.5
	# 垂れの前の面は掛け布の前の端から、掛け布の厚み (高さの比率) だけ前にある (MansionBuilder の垂れの面と同じ)
	var drape_front: float = throw_center.z + throw_size.z * 0.5 + throw_size.y
	var above_top: float = -INF
	var before_drape: float = -INF
	for vertex: Vector3 in _vertices(ObjectShapes.knit_edges(size)):
		above_top = maxf(above_top, vertex.y - top)
		before_drape = maxf(before_drape, vertex.z - drape_front)
	checker._check(above_top < HairFieldScript.SURFACE_LIFT_M,
		"ニットの角の丸みが上面から出る高さ (%.4f m) が毛の根元の浮きより低い" % above_top)
	checker._check(before_drape < HairFieldScript.SURFACE_LIFT_M,
		"ニットの縁の丸みが垂れの前の面から出る高さ (%.4f m) が毛の根元の浮きより低い" % before_drape)


## ハンガーのフックの隣り合う断面で、最初の頂点が中心から見て同じ側にあること (逆を向くと筒がくびれて交差する)
static func _check_hanger_hook(checker: SceneTree) -> void:
	var size: Vector3 = MansionBuilder.preset_for_kind(MansionLayout.OBJECT_SUIT_RACK)["size"]
	var tool: SurfaceTool = SweptMesh.begin()
	ObjectShapes.add_hanger_hook(tool, size)
	# 断面ごとに RING_SEGMENTS 個ずつ足した順のまま読むため、finish の前の配列を使う
	var vertices: PackedVector3Array = tool.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	@warning_ignore("integer_division")
	var ring_count: int = vertices.size() / SweptMesh.RING_SEGMENTS
	checker._check(ring_count >= 2, "ハンガーのフックに断面が 2 つ以上ある")
	var offsets: Array[Vector3] = []
	for ring: int in range(ring_count):
		var center: Vector3 = Vector3.ZERO
		for segment: int in range(SweptMesh.RING_SEGMENTS):
			center += vertices[ring * SweptMesh.RING_SEGMENTS + segment]
		offsets.append(vertices[ring * SweptMesh.RING_SEGMENTS] - center / SweptMesh.RING_SEGMENTS)
	for ring: int in range(ring_count - 1):
		checker._check(offsets[ring].dot(offsets[ring + 1]) > 0.0,
			"ハンガーのフックの断面 %d と %d が向きを入れ替えない" % [ring, ring + 1])


## メッシュ mesh の最初の面の頂点
static func _vertices(mesh: ArrayMesh) -> PackedVector3Array:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
