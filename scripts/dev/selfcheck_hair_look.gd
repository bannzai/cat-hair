extends RefCounted
## 毛の見た目の候補 (scripts/hair_look.gd) の形・素材・山の絵と、選び直した時に描いている毛と山が置き換わることの検証スイート
## (scripts/dev/selfcheck.gd から呼ぶ。issue #121)。

## 毛の見た目の候補と今選んでいる見た目
const HairLook := preload("res://scripts/hair_look.gd")
## 屋敷の毛の配置と描画
const HairFieldScript := preload("res://scripts/hair_field.gd")

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 見た目の検証をすべて実行し、今の見た目を検証の前の値に戻す。
## 選び直しの検証はノードを tree に入れて group で呼ぶため、tree の root が動き出す 1 フレーム後に行う
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_hair_look.gd").new()
	suite._checker = checker
	var before: StringName = HairLook.current
	suite._check_catalog()
	suite._check_shapes_fit_placement_box()
	suite._check_materials_and_textures()
	suite._check_placed_hairs_stay_above_surface()
	await checker.process_frame
	suite._check_select_swaps_drawn_hairs(checker)
	HairLook.current = before


## 検証結果を selfcheck に記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 候補が 4 つで名前と同じ数あり、切り替えていない時の見た目は細くしなやかか
func _check_catalog() -> void:
	_check(
		HairLook.LOOK_IDS.size() == 4 and HairLook.LOOK_NAMES.size() == HairLook.LOOK_IDS.size(),
		"毛の見た目の候補は 4 つで、画面に出す名前も 4 つある",
	)
	_check(HairLook.DEFAULT_LOOK == &"soft", "切り替えていない時の毛の見た目は細くしなやか")
	_check(not HairLook.is_look(&"unknown"), "候補に無い見た目の id は見た目として扱わない")


## 今までの見た目が前と同じ形 (5 頂点・3 三角形) で、どの見た目も今までの見た目の境界の内側に収まり、
## 新しい見た目は今までの見た目と違う形か (置く高さは今までの見た目の境界で決めるため、はみ出すと床にめり込む)
func _check_shapes_fit_placement_box() -> void:
	var classic: ArrayMesh = HairLook.build_mesh(HairLook.LOOK_CLASSIC)
	var classic_arrays: Array = classic.surface_get_arrays(0)
	_check(
		(classic_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == 5
		and (classic_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() == 9,
		"今までの見た目の毛は前と同じ 5 頂点・3 三角形",
	)
	var box: AABB = HairFieldScript.compute_mesh_aabb(classic).grow(0.00001)
	# 見た目ごとの頂点数・三角形の番号の数 (形を決めた値から手で数えた値)
	var expected_counts: Dictionary = {
		HairLook.LOOK_SOFT: [7, 15],
		HairLook.LOOK_CURL: [11, 27],
		HairLook.LOOK_WISP: [4, 6],
	}
	for look_id: StringName in HairLook.LOOK_IDS:
		var mesh: ArrayMesh = HairLook.build_mesh(look_id)
		var arrays: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var inside: bool = mesh.get_surface_count() == 1
		var max_z: float = 0.0
		for vertex: Vector3 in vertices:
			inside = inside and box.has_point(vertex)
			max_z = maxf(max_z, vertex.z)
		_check(inside, "見た目 %s の毛は 1 サーフェスで、今までの見た目の境界の内側に収まる" % look_id)
		_check(
			is_equal_approx(max_z, HairLook.HAIR_LENGTH_M),
			"見た目 %s の毛の長さは 4.8 cm (実際: %f)" % [look_id, max_z],
		)
		if expected_counts.has(look_id):
			var counts: Array = expected_counts[look_id]
			_check(
				vertices.size() == counts[0]
				and (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() == counts[1],
				"見た目 %s の毛は %d 頂点・番号 %d 個 (実際: %d・%d)"
				% [look_id, counts[0], counts[1], vertices.size(),
					(arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()],
			)


## 素材が 1 本ごとの色を使い、ふわっとした毛束だけ透明な絵を貼り、山の絵が見た目ごとに別の絵か
func _check_materials_and_textures() -> void:
	var paths: Dictionary = {}
	for look_id: StringName in HairLook.LOOK_IDS:
		var material: StandardMaterial3D = HairLook.build_material(look_id)
		_check(
			material.vertex_color_use_as_albedo and material.cull_mode == BaseMaterial3D.CULL_DISABLED,
			"見た目 %s の素材は 1 本ごとの色を使う両面の素材" % look_id,
		)
		var is_wisp: bool = look_id == HairLook.LOOK_WISP
		_check(
			(material.albedo_texture != null) == is_wisp
			and (material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR) == is_wisp,
			"見た目 %s の素材に毛束の絵と透明の切り抜きがあるのは、ふわっとした毛束だけ" % look_id,
		)
		var texture: Texture2D = HairLook.floor_texture(look_id)
		_check(texture != null, "見た目 %s の床の毛の山の絵を読める" % look_id)
		if texture != null:
			paths[texture.resource_path] = look_id
	_check(paths.size() == HairLook.LOOK_IDS.size(), "床の毛の山の絵は見た目ごとに別の絵 (%s)" % str(paths))
	_check(
		HairLook.floor_texture(HairLook.LOOK_CLASSIC).resource_path
		== "res://assets/textures/floor_fur.png",
		"今までの見た目の山の絵は前と同じ floor_fur.png",
	)


## どの見た目を選んでいても、配置した毛の全頂点が表面の高さ以上に収まるか。
## 見た目を毛を置く前に選び直した時 (hairbench の順) も、置く高さの境界が空にならず同じく収まるか
func _check_placed_hairs_stay_above_surface() -> void:
	for look_id: StringName in HairLook.LOOK_IDS:
		HairLook.current = look_id
		var field: Node3D = HairFieldScript.new()
		field.apply_hair_look()
		_check(
			field._hair_aabb.size.length() > 0.0,
			"見た目 %s を毛を置く前に選び直しても、置く高さの境界が空にならない" % look_id,
		)
		field.add_surface("floor", Vector3(-1.0, 0.0, -1.0), Vector3(1.0, 0.0, 1.0), 0.7)
		field.add_surface("sofa", Vector3(-0.5, 0.4, -0.5), Vector3(0.5, 0.4, 0.5), 0.3)
		field.populate(30, 12345)
		var vertices: PackedVector3Array = (
			HairLook.build_mesh(look_id).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		)
		var above: bool = true
		for hair_id: int in range(30):
			var surface_y: float = 0.4 if field.get_hair_transform(hair_id).origin.y > 0.2 else 0.0
			var xform: Transform3D = field.get_hair_transform(hair_id)
			for vertex: Vector3 in vertices:
				above = above and (xform * vertex).y >= surface_y - 0.00001
		_check(above, "見た目 %s で配置した毛の全頂点が表面の高さ以上に収まる" % look_id)
		field.free()


## 見た目を選び直すと、描いている毛の形と素材がその見た目に置き換わり、毛の位置と本数は変わらないか。
## 候補に無い id は何も変えないか
func _check_select_swaps_drawn_hairs(tree: SceneTree) -> void:
	HairLook.current = HairLook.LOOK_CLASSIC
	var field: Node3D = HairFieldScript.new()
	field.add_surface("floor", Vector3(-1.0, 0.0, -1.0), Vector3(1.0, 0.0, 1.0), 0.7)
	tree.root.add_child(field)
	_check(field.is_inside_tree(), "選び直しの検証に使う毛の配置が tree に入っている")
	field.populate(20, 777)
	var before_xform: Transform3D = field.get_hair_transform(5)
	var before_count: int = field.get_remaining_count()
	_check(HairLook.select(tree, HairLook.LOOK_CURL), "候補にある見た目は選べる")
	var multimesh: MultiMesh = field._buckets[0]["multimesh"]
	_check(
		(multimesh.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == 11,
		"くるんと曲がる見た目を選ぶと、描いている毛の形が 11 頂点の毛に置き換わる",
	)
	var instance: MultiMeshInstance3D = field._buckets[0]["instance"]
	_check(
		(instance.material_override as StandardMaterial3D).rim_enabled,
		"くるんと曲がる見た目を選ぶと、描いている毛の素材が縁の明るい素材に置き換わる",
	)
	_check(
		field.get_hair_transform(5) == before_xform and field.get_remaining_count() == before_count,
		"見た目を選び直しても毛の位置と本数は変わらない",
	)
	_check(
		not HairLook.select(tree, &"unknown") and HairLook.current == HairLook.LOOK_CURL,
		"候補に無い見た目は選べず、今の見た目も変わらない",
	)
	tree.root.remove_child(field)
	HairLook.current = HairLook.LOOK_SOFT
	tree.root.add_child(field)
	_check(
		(multimesh.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == 7,
		"tree から外れていた間に選び直された見た目 (細くしなやか) に、戻った時に追いつく",
	)
	tree.root.remove_child(field)
	field.free()

	var fur: FloorFur = FloorFur.new()
	fur.material_override = StandardMaterial3D.new()
	HairLook.current = HairLook.LOOK_WISP
	fur.apply_hair_look()
	_check(
		(fur.material_override as StandardMaterial3D).albedo_texture.resource_path
		== "res://assets/textures/floor_fur_wisp.png",
		"床の毛の山は、選んだ見た目 (ふわっとした毛束) の絵に置き換わる",
	)
	fur.free()
