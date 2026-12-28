extends RefCounted
## 屋敷に置く家具 (ソファ・机・サイドボード・椅子) の模型調の形を、物の箱に合わせて置く関数。形は designs/furniture の
## 設計から `make models` で作った glb で、材質は部品の名前ごとに ModelMaterials を当てる (ADR 0004)。
## 毛の付く面の位置は MansionBuilder の比率の定数と ObjectFaceRules.measured_extra_specs が決めているため、設計の座面・
## 背もたれ・肘掛け・天板の表面をその位置にそろえる (ずれると毛が宙に浮くか家具に埋まる)。

## 屋敷のレイアウト定義スクリプト (物の種別の定数)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")

## 形をここで作る物の種別 -> 形の glb のパス。ほかの種別 (カーペット・スーツのラック) は MansionWorld が描く。
## preload にしないのは、まっさらな状態の初回の import で、Godot が glb の読み込み手を用意する前に autoload から
## このスクリプトを解析し、エラーになるため (Godot 4.7.2 で実測)
const SCENE_PATHS: Dictionary = {
	MansionLayoutScript.OBJECT_SOFA: "res://assets/models/furniture/sofa.glb",
	MansionLayoutScript.OBJECT_TABLE: "res://assets/models/furniture/table.glb",
	MansionLayoutScript.OBJECT_SIDEBOARD: "res://assets/models/furniture/sideboard.glb",
	MansionLayoutScript.OBJECT_KNIT_CHAIR: "res://assets/models/furniture/chair.glb",
}

## 物の種別 -> 読み込んだ glb の PackedScene。同じ種別の家具でメッシュを共有する
static var _scenes: Dictionary = {}


## 物の種別 object_kind の形をここで作るか
static func has_model(object_kind: StringName) -> bool:
	return SCENE_PATHS.has(object_kind)


## object_kind の家具を、底面の中心が原点で幅・高さ・奥行が box_size の箱にちょうど収まるように作る。
## 返すノードの名前は "Model"。ここで作らない種別では null
static func instantiate_fitted(object_kind: StringName, box_size: Vector3) -> Node3D:
	if not has_model(object_kind):
		return null
	if not _scenes.has(object_kind):
		_scenes[object_kind] = load(SCENE_PATHS[object_kind])
	var model: Node3D = (_scenes[object_kind] as PackedScene).instantiate() as Node3D
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (part as MeshInstance3D).mesh
		mesh.surface_set_material(0, _part_material(object_kind, part.name))
	var bounds: AABB = merged_mesh_aabb(model)
	var fitted: Node3D = Node3D.new()
	fitted.name = "Model"
	# 形は箱の大きさで設計してあり、丸みの分だけ箱より最大 2% 小さい所を箱にそろえる
	fitted.scale = Vector3(
		box_size.x / bounds.size.x, box_size.y / bounds.size.y, box_size.z / bounds.size.z
	)
	model.position = -bottom_center(bounds)
	fitted.add_child(model)
	return fitted


## glb の中のメッシュ part_name (家具 object_kind の部品) に当てる材質
static func _part_material(object_kind: StringName, part_name: StringName) -> Material:
	var is_sideboard: bool = object_kind == MansionLayoutScript.OBJECT_SIDEBOARD
	var is_chair: bool = object_kind == MansionLayoutScript.OBJECT_KNIT_CHAIR
	var dark_wood: bool = is_sideboard or object_kind == MansionLayoutScript.OBJECT_SOFA
	match part_name:
		&"cloth", &"piping":
			return ModelMaterials.fabric(
				&"coral" if is_chair else &"teal", ModelMaterials.WEAVE_WOOL
			)
		&"brass":
			return ModelMaterials.brass()
		&"top":
			return ModelMaterials.wood(&"honey_wood")
		&"apron", &"cabinet":
			return ModelMaterials.wood(&"walnut")
		&"drawer" when is_sideboard:
			return ModelMaterials.paint(ModelMaterials.PALETTE[&"teal"])
		&"drawer":
			return ModelMaterials.wood(&"honey_wood")
		&"frame", &"legs":
			return ModelMaterials.wood(&"walnut" if dark_wood else &"honey_wood", true)
	push_error("家具 %s の部品 %s に当てる材質が決まっていない" % [object_kind, part_name])
	return null


## 箱 bounds の底面の中心の位置を返す (モデルの足元の中心を原点へ動かす量に使う)
static func bottom_center(bounds: AABB) -> Vector3:
	return Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)


## root の下の全部の MeshInstance3D のメッシュの範囲を、root の局所座標で合わせた箱を返す (root がツリーの外でも測れる)。
## メッシュが 1 つも無い時は大きさ 0 の箱
static func merged_mesh_aabb(root: Node3D) -> AABB:
	var merged: AABB = AABB()
	var found: bool = false
	for mesh_node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var bounds: AABB = (
			transform_to_ancestor(mesh_instance, root) * mesh_instance.mesh.get_aabb()
		)
		merged = merged.merge(bounds) if found else bounds
		found = true
	return merged


## node の局所座標から祖先 ancestor の局所座標への変換を返す (ツリーの外でも使えるよう親を辿って掛け合わせる)
static func transform_to_ancestor(node: Node3D, ancestor: Node3D) -> Transform3D:
	var to_ancestor: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != ancestor and current is Node3D:
		to_ancestor = (current as Node3D).transform * to_ancestor
		current = current.get_parent()
	return to_ancestor
