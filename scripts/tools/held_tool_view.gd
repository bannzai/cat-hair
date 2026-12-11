extends RefCounted
## 選んでいる道具の手元の見え方: カメラに付けた手に持つ道具の姿 (使うと前へ突き出し、粘着ローラーは転がした距離だけ
## 筒が回る) と、毛を取る道具の届く範囲を表面に示す輪。ToolController が選んでいる道具と照準の先を渡して描き直させる。

## 手に持つ道具の手元の姿
const HandToolModelsScript := preload("res://scripts/tools/hand_tool_models.gd")

## 届く範囲の輪の色 (黄色。跡の水色・毛の白・黒・三毛・床の茶色と見分けやすい色)
const RING_COLOR: Color = Color(1.0, 0.85, 0.25)
## 届く範囲の輪の線の太さ (m)。輪の内側の毛を隠さず、部屋の床・家具の上で線と分かる太さ
const RING_WIDTH_M: float = 0.012
## 届く範囲の輪を表面から浮かせる距離 (m。跡の円盤 (ToolController.TRACE_LIFT_M) より上に置き、重なってもちらつかないように)
const RING_LIFT_M: float = 0.008
## 使った時に手元の道具を前へ突き出して戻す秒
const JAB_SECONDS: float = 0.18
## 使った時に手元の道具を前へ突き出す距離 (m)
const JAB_DISTANCE_M: float = 0.06

## 手元の道具を付けるカメラ
var _camera: Camera3D = null
## 手に持つ道具の姿 (手・大型の道具では null)
var _model: Node3D = null
## 届く範囲の輪 (カメラに付けるが、置き場はカメラに付いて動かさず表面に合わせる)
var _ring: MeshInstance3D = null
## 使った時の突き出しの残りの秒
var _jab_remaining: float = 0.0
## 粘着ローラーの筒を回す、転がした距離の合計 (m)
var _roll_distance: float = 0.0


## カメラ camera に届く範囲の輪を付ける (同じカメラで 2 回呼んでも輪は 1 つ)
func setup(camera: Camera3D) -> void:
	_camera = camera
	if _ring != null:
		return
	_ring = MeshInstance3D.new()
	_ring.name = "RangeRing"
	_ring.mesh = TorusMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = RING_COLOR
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring.material_override = material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.visible = false
	camera.add_child(_ring)


## 手元の姿を道具 tool_id の姿に作り直す (手・大型の道具は姿を出さない)
func rebuild(tool_id: StringName) -> void:
	if get_model() != null:
		_model.queue_free()
	_model = null
	_jab_remaining = 0.0
	_roll_distance = 0.0
	if _camera == null:
		return
	_model = HandToolModelsScript.build(tool_id)
	if _model != null:
		_camera.add_child(_model)


## 手元の姿を見せるか (操作を受け付けている間だけ見せる)
func set_model_visible(value: bool) -> void:
	if get_model() != null:
		_model.visible = value


## 使った時に手元の道具を前へ突き出す
func jab() -> void:
	_jab_remaining = JAB_SECONDS


## 突き出して戻す途中か
func is_jabbing() -> bool:
	return _jab_remaining > 0.0


## 粘着ローラーを distance_m (m) 転がした分だけ筒を回す
func add_roll(distance_m: float) -> void:
	_roll_distance += distance_m


## 毎フレーム、突き出しと筒の回転を描き直す
func animate(delta: float) -> void:
	if get_model() == null:
		return
	_jab_remaining = maxf(0.0, _jab_remaining - delta)
	var push: float = JAB_DISTANCE_M * sin(PI * _jab_remaining / JAB_SECONDS)
	_model.position = HandToolModelsScript.HELD_OFFSET + Vector3(0.0, 0.0, -push)
	var roll: Node3D = _model.get_node_or_null("Roll")
	if roll != null:
		roll.rotation.x = -_roll_distance / HandToolModelsScript.ROLLER_RADIUS_M


## 届く範囲の輪を、表面の向き surface_basis の点 point に半径 radius (m) で置く。radius が 0 以下なら輪を隠す
func place_ring(surface_basis: Basis, point: Vector3, radius: float) -> void:
	if _ring == null:
		return
	_ring.visible = radius > 0.0
	if radius <= 0.0:
		return
	var ring_mesh: TorusMesh = _ring.mesh
	ring_mesh.outer_radius = radius
	ring_mesh.inner_radius = radius - RING_WIDTH_M
	var basis: Basis = surface_basis.orthonormalized()
	_ring.global_transform = Transform3D(basis, point + basis.y * RING_LIFT_M)


## 手元の姿を返す (手・大型の道具を選んでいる時は null)
func get_model() -> Node3D:
	return _model if _model != null and is_instance_valid(_model) else null


## 届く範囲の輪を返す (setup の前は null)
func get_ring() -> MeshInstance3D:
	return _ring
