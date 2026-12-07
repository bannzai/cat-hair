extends RefCounted
## 形を自作する物 (ObjectShapes) の検証 (issue #147)。上着の縁取り・ボタンとニットの縁の丸みが毛の根元を
## 埋めない浅さか、ハンガーのフックの筒が隣り合う断面で向きを入れ替えてくびれないか。

## 毛の根元が面から浮く高さ (SURFACE_LIFT_M) を持つスクリプト
const HairFieldScript := preload("res://scripts/hair_field.gd")


## 検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	_check_suit_front(checker)
	_check_knit_edges(checker)
	_check_hanger_hook(checker)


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
