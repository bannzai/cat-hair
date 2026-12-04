class_name ComparisonField
extends Node3D
## 大量の毛の比較用の描画と照準。回収は表示中の毛に付いた ID と同じ区画を使う。

## 比較画面の並び順。先頭の方式だけ通常の HairField を使う。
enum Mode { BASELINE, INDIVIDUAL, MOUND, DISTANCE }

const HairField := preload("res://scripts/hair_field.gd")
## 毛の見た目の候補と今選んでいる見た目
const HairLook := preload("res://scripts/hair_look.gd")
## 手元では一本を見分け、玄関の反対側からは塊を見られる水平距離 (m)。
const NEAR_DISTANCE: float = 1.8
## 隣室まで見える範囲の床だけを展開する水平距離 (m)。
const VIEW_DISTANCE: float = 8.0
## 道具の一かけで複数の小区画を露出させ、約 1 m 離れた隣の山を残す半径 (m)。
const SWEEP_RADIUS: float = 0.26

## 通常プレイの手と共通の壁・家具の遮蔽判定。
var is_view_blocked: Callable
## レンダラーへ渡した毛のワールド変換。描画している一本を同じ座標で選ぶ。
var visible_hairs: Dictionary[int, Transform3D] = {}
## 色名をキーとする回収本数。
var inventory: Dictionary:
	get:
		return _population.inventory()

var _population := ComparisonPopulation.new()
var _mode: int
var _view := Vector3.INF
var _hair_mesh := HairLook.build_mesh(HairLook.current)
var _hair_material := HairLook.build_material(HairLook.current)
var _strand_triangles := _hair_mesh.get_faces()
var _mound_mesh := SphereMesh.new()
var _mound_faces := PackedVector3Array()
var _mound_bounds := AABB()
var _mound_materials: Array[StandardMaterial3D] = []
var _nodes: Dictionary[int, Node3D] = {}


## 比較ごとの初期配置を作る。三方式とも同じ ID・位置・色から開始する。
func setup(mode: int, layout: MansionLayout) -> void:
	_clear_view()
	_mode = mode
	_population.setup(layout)
	_mound_mesh.is_hemisphere = true
	_mound_mesh.height = 1.0
	_mound_mesh.radius = 1.0
	_mound_mesh.radial_segments = 16
	_mound_mesh.rings = 6
	_mound_faces = _mound_mesh.get_faces()
	_mound_bounds = AABB()
	for vertex: Vector3 in _mound_faces:
		_mound_bounds = _mound_bounds.expand(vertex)
	_mound_materials.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = HairField.DEFAULT_SEED
	for group: int in SurfaceHair.STANDARD_COLORS.size():
		var material := StandardMaterial3D.new()
		material.albedo_color = HairField.pick_hair_color_in_group(rng, group)
		material.albedo_texture = HairLook.floor_texture(HairLook.current)
		material.roughness = 1.0
		_mound_materials.append(material)
	_view = Vector3.INF


## 見た目を選び直した時に置き換えてもらうグループに入る。
func _enter_tree() -> void:
	add_to_group(HairLook.GROUP)


## 一本ずつの毛・照準に使う三角形・山の絵を HairLook.current の見た目に置き換え、展開中の区画を描き直す。
func apply_hair_look() -> void:
	_hair_mesh = HairLook.build_mesh(HairLook.current)
	_hair_material = HairLook.build_material(HairLook.current)
	_strand_triangles = _hair_mesh.get_faces()
	for material: StandardMaterial3D in _mound_materials:
		material.albedo_texture = HairLook.floor_texture(HairLook.current)
	_clear_view()
	var eye := _view
	_view = Vector3.INF
	if eye != Vector3.INF:
		update_view(eye)


## 屋敷の初期本数から取り去った本数を引く。
func remaining() -> int:
	var count := ComparisonPopulation.TOTAL
	for amount: int in inventory.values():
		count -= amount
	return count


## 一本の ID が属する色。
func color_of(id: int) -> StringName:
	return SurfaceHair.STANDARD_COLORS[_population.color_index(_population.tuft_of(id))]


## 屋敷全体の小区画数。
func tuft_count() -> int:
	return _population.centers.size()


## 視点の範囲に入った区画と遠近の境界をまたいだ区画だけ作り直す。
func update_view(eye: Vector3) -> void:
	if eye == _view:
		return
	_view = eye
	for tuft: int in tuft_count():
		var level := _level(tuft)
		var old: Node3D = _nodes.get(tuft)
		if level != (0 if old == null else int(old.get_meta("level"))):
			_rebuild(tuft, level)


## 現在必要な描画 (0=範囲外、1=個別、2=山と表面、3=遠景の塊)。
func _level(tuft: int) -> int:
	var delta := _population.centers[tuft] - _view
	var distance := Vector2(delta.x, delta.z).length()
	if distance > VIEW_DISTANCE or _population.tuft_remaining(tuft) == 0:
		return 0
	if _mode == Mode.DISTANCE:
		return Mode.DISTANCE if distance > NEAR_DISTANCE else Mode.INDIVIDUAL
	return _mode


## 古い表示と照準対象を一緒に外し、同じ ID が距離の境界で重ならないようにする。
func _forget(tuft: int) -> void:
	if not _nodes.has(tuft):
		return
	var node := _nodes[tuft]
	for id: int in node.get_meta("ids"):
		visible_hairs.erase(id)
	_nodes.erase(tuft)
	node.free()


## 新しい比較の描画を始める前に、展開していた全区画を外す。
func _clear_view() -> void:
	for tuft: int in _nodes.keys():
		_forget(tuft)


## 区画を消費した後も描画元を回収履歴にそろえる。
func _rebuild(tuft: int, level: int) -> void:
	_forget(tuft)
	if level == 0:
		return
	var root := Node3D.new()
	root.set_meta("level", level)
	root.set_meta("ids", PackedInt64Array())
	_nodes[tuft] = root
	add_child(root)
	if level != Mode.INDIVIDUAL:
		_add_mound(root, tuft, level == Mode.DISTANCE)
	if level != Mode.DISTANCE:
		_add_strands(root, tuft)


## 一本ずつの表示に同じメッシュを使い、表面をつまんだ跡は残す。
func _add_strands(root: Node3D, tuft: int) -> void:
	var ids := _population.surface_ids(tuft)
	root.set_meta("ids", ids)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = _hair_mesh
	mesh.instance_count = ids.size()
	var rng := RandomNumberGenerator.new()
	var group := _population.color_index(tuft)
	for slot: int in ids.size():
		var id := ids[slot]
		var strand := _population.strand_transform(tuft, id)
		visible_hairs[id] = strand
		mesh.set_instance_transform(slot, strand)
		rng.seed = id
		mesh.set_instance_color(slot, HairField.pick_hair_color_in_group(rng, group))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mesh
	instance.material_override = _hair_material
	root.add_child(instance)


## 山の方式では輪郭を固定。距離方式の塊は同じ色の束の残量に合わせて高さを変える。
func _add_mound(root: Node3D, tuft: int, distant: bool) -> void:
	var count := _population.tuft_remaining(tuft)
	var fraction := float(count) / _population.initial_count(tuft) if distant else 1.0
	var mound := MeshInstance3D.new()
	mound.mesh = _mound_mesh
	mound.position = _population.centers[tuft]
	mound.scale = Vector3(ComparisonPopulation.TUFT_RADIUS,
		_population.height(tuft) * fraction, ComparisonPopulation.TUFT_RADIUS)
	mound.material_override = _mound_materials[_population.color_index(tuft)]
	mound.set_meta("tuft", tuft)
	mound.set_meta("remaining", count)
	mound.set_meta("color", SurfaceHair.STANDARD_COLORS[_population.color_index(tuft)])
	mound.add_to_group("comparison_mound")
	root.add_child(mound)
	root.set_meta("mound", mound)


## 実際の毛の三角形に当たるうち最も手前の ID。先細りの根元には既存の手と同じ余白を持たせる。
func aimed_id(eye: Vector3, direction: Vector3) -> int:
	var ray := direction.normalized()
	var best: int = -1
	var direct: int = -1
	var surface := _ground_point(eye, ray)
	var limit := eye.distance_to(surface) if surface.is_finite() else HandController.REACH_M
	var nearest := limit
	var smallest_gap := LooseHairPiles.HIT_RADIUS * LooseHairPiles.HIT_RADIUS
	for id: int in visible_hairs:
		var strand := visible_hairs[id]
		var along := (strand.origin - eye).dot(ray)
		if along < 0.0 or along > HandController.REACH_M:
			continue
		var gap := strand.origin.distance_squared_to(eye + ray * along)
		if gap > HairLook.HAIR_LENGTH_M * HairLook.HAIR_LENGTH_M * 1.1:
			continue
		if gap < smallest_gap and along <= limit:
			smallest_gap = gap
			best = id
		var inverse := strand.affine_inverse()
		var local_eye := inverse * eye
		var local_ray := inverse.basis * ray
		for index: int in range(0, _strand_triangles.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(local_eye, local_ray,
				_strand_triangles[index], _strand_triangles[index + 1], _strand_triangles[index + 2])
			if hit != null:
				var distance := local_eye.distance_to(hit)
				if distance <= nearest:
					direct = id
					nearest = distance
	var target := direct if direct >= 0 else best
	if target >= 0 and _blocked(visible_hairs[target].origin):
		return -1
	return target


## 検証用の床だけを組み立てた場合には障害物はない。
func _blocked(point: Vector3) -> bool:
	return is_view_blocked.is_valid() and bool(is_view_blocked.call(point))


## 手は照準の一本、道具は届く円に丸ごと収まる束を取る。回収そのものは入力一回分の操作。
func pick(eye: Vector3, direction: Vector3, tool: bool) -> int:
	if direction.is_zero_approx():
		return 0
	var id := aimed_id(eye, direction)
	if tool:
		var point := _tool_point(eye, direction.normalized(), id)
		return _sweep(point) if point.is_finite() and not _blocked(point) else 0
	if id < 0:
		return 0
	var tuft := _population.tuft_of(id)
	_population.take(id)
	_rebuild(tuft, _level(tuft))
	return 1


## 道具は照準にある毛・山・床のうち、最も近い位置にかける。
func _tool_point(eye: Vector3, ray: Vector3, id: int) -> Vector3:
	var point := _ground_point(eye, ray)
	if id >= 0 and (not point.is_finite()
			or eye.distance_squared_to(visible_hairs[id].origin) < eye.distance_squared_to(point)):
		return visible_hairs[id].origin
	return point


## 手と道具の両方で、描画している山の表面を突き抜けずに照準を止める。
func _ground_point(eye: Vector3, ray: Vector3) -> Vector3:
	var nearest := HandController.REACH_M
	var point := Vector3.INF
	if ray.y < 0.0:
		var floor_distance := -eye.y / ray.y
		if floor_distance >= 0.0 and floor_distance <= nearest:
			point = eye + ray * floor_distance
			nearest = floor_distance
	if _mode == Mode.INDIVIDUAL:
		return point
	for tuft: int in _nodes:
		var root := _nodes[tuft]
		if int(root.get_meta("level")) == Mode.INDIVIDUAL:
			continue
		var mound: MeshInstance3D = root.get_meta("mound")
		var local_eye := mound.to_local(eye)
		var local_end := mound.to_local(eye + ray * nearest)
		if _mound_bounds.intersects_segment(local_eye, local_end) == null:
			continue
		for i: int in range(0, _mound_faces.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(local_eye, local_end,
					_mound_faces[i], _mound_faces[i + 1], _mound_faces[i + 2])
			if hit != null:
				var world_hit := mound.to_global(hit)
				var distance := eye.distance_to(world_hit)
				if distance <= nearest:
					point = world_hit
					nearest = distance
	return point


## 掃除範囲の内側の区画だけを空にし、同じ場所の地肌が見えるようにする。
func _sweep(point: Vector3) -> int:
	var count := 0
	var reach := SWEEP_RADIUS - ComparisonPopulation.TUFT_RADIUS - HairLook.HAIR_LENGTH_M
	for tuft: int in _nodes.keys():
		var delta := _population.centers[tuft] - point
		if Vector2(delta.x, delta.z).length() <= reach:
			count += _population.sweep(tuft)
			_forget(tuft)
	return count


## 通常プレイの保存データと独立した比較記録。
func snapshot() -> Dictionary:
	return _population.snapshot()


## 保存時と同じ床に回収記録を戻し、復元した個体だけを描く。
func restore(data: Dictionary) -> bool:
	if not _population.restore(data):
		return false
	_clear_view()
	var eye := _view
	_view = Vector3.INF
	update_view(eye)
	return true
