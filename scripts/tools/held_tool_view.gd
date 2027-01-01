extends RefCounted
## カメラに持たせた道具と照準の届く輪。道具を当てた位置から手元へ毛を運ぶ様子を描く。

## 手に持つ道具の手元の姿
const HandToolModelsScript := preload("res://scripts/tools/hand_tool_models.gd")

## 道具の識別子
const Tools := preload("res://scripts/tools/tool_catalog.gd")
## 採取中に照準に合わせ続ける道具の判定
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 床と同じ毛色の抽選
const HairFieldScript := preload("res://scripts/hair_field.gd")
## 貼る・つまむ瞬間を短いクリックでも見せるための片道の時間
const REACH_SECONDS: float = 0.17
## ピンセットの先が閉じるところを床の上で見せる時間
const PINCH_SECONDS: float = 0.15
## 手首を返す途中で粘着面が見えるよう、戻りには押し当てる時の約 2 倍の秒数を取る
const LIFT_SECONDS: float = 0.32
## 紙1枚で触れる最大本数まで描き、スポンジをこすり続けても増え続けないようにする。
const MAX_VISIBLE_HAIRS: int = 240

## 届く範囲の輪の色 (木目や毛を透かす淡い象牙色)
const RING_COLOR: Color = Color(0.98, 0.89, 0.69, 0.64)
## 届く範囲の輪の線の太さ (m)。輪の内側の毛を隠さず、部屋の床・家具の上で線と分かる太さ
const RING_WIDTH_M: float = 0.007
## 届く範囲の輪を表面から浮かせる距離 (m。跡の円盤 (SweepBand.TRACE_LIFT_M) より上に置き、重なってもちらつかないように)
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
## 道具を離すときの戻り先。構える角度は道具によって異なる。
var _rest: Transform3D


## 手元に表示している道具の識別子
var _tool_id: StringName
## 表面に当たる道具の先端・粘着面の中心
var _contact: Marker3D
## この押下で取れた毛束の親
var _hairs: Node3D
## 現在触れている表面のワールド座標
var _point: Vector3
## 接触面から外に向く単位法線
var _normal: Vector3
## 今回の接触を始めてからの秒数
var _contact_age: float = 0.0
## 手元 (0) から表面 (1) までの進み具合
var _reach: float = 0.0
## 手を伸ばしている間と表面に触れている間は true
var _using: bool = false
## 接触を始めた後で入力を離したか、照準を外したか
var _released: bool = false
## 生えていた毛を見せる向きに道具を戻しているか
var _lifted: bool = false
## スポンジのひねりと粘着ローラーの回転に使う、表面を動いた距離 (m)
var _sweep_distance: float = 0.0
## 採取の抽選とは独立した見た目の乱数。操作順が同じなら撮影でも同じ毛筋になる。
var _hair_rng := RandomNumberGenerator.new()
## 色は毛束ごとの頂点に持たせ、素材はすべての道具で共有する。
var _hair_material := HairFieldScript.HairLook.build_mansion_material()


## 取った毛の出発点と、手元の道具のどこに付くか
class CaughtHair extends MeshInstance3D:
	## 取る前に毛が生えていたワールド座標
	var start: Vector3
	## 毛を付ける親から見た位置
	var landing: Vector3
	## 毛を取ってからの秒数
	var age: float = 0.0


## カメラ camera に届く範囲の輪を付ける (同じカメラで 2 回呼んでも輪は 1 つ)
func setup(camera: Camera3D) -> void:
	_camera = camera
	if _ring != null:
		return
	_hair_rng.seed = 20261222
	# 道具だけを手前へ描くと、道具に付いた毛が道具の面の奥に隠れる
	HandToolModelsScript.draw_over_world(_hair_material)
	_ring = MeshInstance3D.new()
	_ring.name = "RangeRing"
	_ring.mesh = TorusMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = RING_COLOR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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
	_contact = null
	_hairs = null
	_tool_id = tool_id
	_using = false
	_lifted = false
	_reach = 0.0
	_jab_remaining = 0.0
	_sweep_distance = 0.0
	if _camera == null:
		return
	_model = HandToolModelsScript.build(tool_id)
	if _model != null:
		_camera.add_child(_model)
		_rest = _model.transform
		_contact = _model.get_node_or_null("Contact")
		if _contact != null or tool_id == Tools.TOOL_BRUSH:
			_hairs = Node3D.new()
			_hairs.name = "Hairs"
			var parent: Node3D = _contact if _contact != null else _model
			if tool_id == Tools.TOOL_LINT_ROLLER:
				parent = _model.get_node("Roll")
			parent.add_child(_hairs)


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


## 新しい押下は手元から伸ばし直し、前の押下で取った毛を外す
func start_use() -> void:
	_reach = 0.0
	_using = false
	_lifted = false
	_clear_caught_hairs()


## 手元の毛をすべて外す
func _clear_caught_hairs() -> void:
	if _hairs != null:
		for hair: Node in _hairs.get_children():
			_hairs.remove_child(hair)
			hair.queue_free()


## 照準の表面に手を伸ばす。押したまま別の面に触れ直した場合も、手元の毛は付いたまま動く
func begin_contact(point: Vector3, normal: Vector3) -> void:
	if _contact == null:
		return
	_point = point
	_normal = normal.normalized()
	_using = true
	_released = false
	_lifted = false
	_contact_age = 0.0
	_sweep_distance = 0.0
	if ToolRulesScript.sweeps_along_path(_tool_id):
		_reach = 1.0


## こすったり吸ったりしながら照準が移った時の接触位置
func move_contact(point: Vector3, normal: Vector3) -> void:
	if not _using or _released:
		begin_contact(point, normal)
	else:
		_sweep_distance += point.distance_to(_point)
		_point = point
		_normal = normal.normalized()


## 道具が今当たっている点。当たっていないか、手元へ戻る途中なら Vector3.INF
func contact() -> Vector3:
	return _point if _using and not _released else Vector3.INF


## 離した後は道具を手元に戻す。短く押した時も、表面に当たってから戻る
func end_contact() -> void:
	_released = true


## 猫から在庫に移った毛だけを、床に落ちる時と同じ毛色で植毛に絡ませる。
func brush_hairs(count: int, group: int) -> void:
	if _tool_id != Tools.TOOL_BRUSH or _hairs == null:
		return
	for i: int in range(mini(count, MAX_VISIBLE_HAIRS - _hairs.get_child_count())):
		var scale: Vector3 = HairFieldScript.random_hair_basis(_hair_rng).get_scale()
		_attach_hair(Vector3.ZERO, HairFieldScript.pick_hair_color_in_group(_hair_rng, group),
			Vector2(scale.x, scale.z))


## 実際に取れた毛を元の位置と色で描く。一度に表示する本数は道具の輪郭が隠れない範囲に抑える。
func collect_hairs(
	points: PackedVector3Array, colors: PackedColorArray, new_sheet: bool = false,
	sizes: PackedVector2Array = PackedVector2Array()
) -> void:
	if _hairs == null:
		return
	if new_sheet or (_tool_id == Tools.TOOL_VACUUM and not points.is_empty()):
		_clear_caught_hairs()
	for i: int in range(mini(points.size(), MAX_VISIBLE_HAIRS - _hairs.get_child_count())):
		_attach_hair(points[i], colors[i], sizes[i] if not sizes.is_empty() else Vector2.ONE)


## 一押しで複数回取れるため、一回の採取ごとに手元の表示に追加する。
func _attach_hair(start: Vector3, color: Color, size: Vector2) -> void:
	var hair := CaughtHair.new()
	hair.start = start
	hair.mesh = HandToolModelsScript.build_caught_hair(_tool_id, _hair_rng, color, size)
	hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hair.material_override = _hair_material
	match _tool_id:
		Tools.TOOL_PACKING_TAPE:
			# 毛の向きと独立に粘着面を端まで使い、長い毛は端から少しだけはみ出す。
			hair.rotation.y = _hair_rng.randf() * PI
			hair.landing = Vector3(
				_hair_rng.randf_range(-0.032, 0.032), -0.001, _hair_rng.randf_range(-0.031, 0.031)
			)
		Tools.TOOL_RUBBER_GLOVE:
			# こすり始めは前縁に集め、溜まるにつれて研磨面の奥まで広げる。
			var depth: float = minf(0.1, 0.022 + 0.0005 * _hairs.get_child_count())
			hair.landing = Vector3(
				_hair_rng.randf_range(-0.05, 0.05), 0, depth * pow(_hair_rng.randf(), 1.5)
			)
			hair.rotation.y = _hair_rng.randf_range(-1.45, 1.45)
		Tools.TOOL_TWEEZERS:
			hair.rotation.y = _hair_rng.randf_range(-0.85, 0.85)
		Tools.TOOL_VACUUM:
			hair.landing.x = _hair_rng.randf_range(-0.075, 0.075)
			hair.rotation.y = _hair_rng.randf() * TAU
		Tools.TOOL_LINT_ROLLER:
			hair.landing.x = _hair_rng.randf_range(-0.06, 0.06)
			# 少ない本数でも回転中に裏側へ偏らないよう、黄金角ずつずらして全周に散らす。
			hair.rotation.x = _hairs.get_child_count() * PI * (3.0 - sqrt(5.0)) + (
				_hair_rng.randf_range(-0.12, 0.12)
			)
		Tools.TOOL_BRUSH:
			hair.landing = Vector3(
				_hair_rng.randf_range(-0.043, -0.036), -0.037, _hair_rng.randf_range(-0.21, -0.143)
			)
	_hairs.add_child(hair)
	if _hairs.get_parent() != _contact:
		hair.position = hair.landing
	else:
		hair.global_position = start


## 道具が表面に当たって戻る様子と毛の移動、粘着ローラーの筒の回転を進める
func animate(delta: float) -> void:
	if get_model() == null:
		return
	if _contact != null:
		_animate_contact(delta)
		_align_sleeve()
		return
	_jab_remaining = maxf(0.0, _jab_remaining - delta)
	var push: float = JAB_DISTANCE_M * sin(PI * _jab_remaining / JAB_SECONDS)
	_model.position = _rest.origin + Vector3(0.0, 0.0, -push)
	_align_sleeve()


## 手首から画面右下の外まで袖を伸ばす。手を返すときも袖口は手首と一緒に回る。
func _align_sleeve() -> void:
	var wrist: Node3D = _model.get_node("Hand/Wrist")
	var sleeve: Node3D = wrist.get_node("Sleeve")
	var elbow: Vector3 = wrist.to_local(_camera.to_global(Vector3(0.53, -0.48, -0.19)))
	sleeve.basis = Basis(Quaternion(Vector3.BACK, elbow.normalized()))
	sleeve.scale.z = elbow.length() / HandToolModelsScript.SLEEVE_LENGTH_M


## 接触点に道具を合わせる。掌は平らに貼り、ノズルは管を寝かせ、ピンセットは腕が床を貫かない傾斜で立てる。
## スポンジは短いひとこすりで手首が少しひねられる振幅にする。戻す位置は毛が見えるよう右下の構えより少し中央寄りにする
func _animate_contact(delta: float) -> void:
	if _using:
		_contact_age += delta
		if (
			_contact_age >= REACH_SECONDS + PINCH_SECONDS if _tool_id == Tools.TOOL_TWEEZERS
			else _released and (_reach >= 1.0 or _contact_age >= REACH_SECONDS)
		):
			_using = false
			_lifted = true
			_reach = 1.0
		else:
			_reach = minf(1.0, _reach + delta / REACH_SECONDS)
	else:
		_reach = maxf(0.0, _reach - delta / LIFT_SECONDS)
	var rest: Basis = _rest.basis
	var offset: Vector3 = _rest.origin
	if _lifted and _tool_id == Tools.TOOL_PACKING_TAPE:
		offset += Vector3(-0.048, 0.018, 0.034)
	elif _lifted and _tool_id == Tools.TOOL_TWEEZERS:
		rest = Basis.from_euler(rest.get_euler() + Vector3(6, 9, -15) * PI / 180.0)
		offset += Vector3(-0.034, 0.035, 0.03)
	elif _lifted and _tool_id == Tools.TOOL_RUBBER_GLOVE:
		offset += Vector3(-0.025, -0.025, 0.01)
	if _lifted and _tool_id == Tools.TOOL_PACKING_TAPE:
		# 粘着面は掌の -Y 側。掌の正面をカメラに向け、指先 (-Z) は画面の左上へ向ける
		var back_of_hand: Vector3 = offset.normalized()
		var wrist: Vector3 = Vector3(0.52, -1.0, 0.0).slide(back_of_hand).normalized()
		rest = Basis(back_of_hand.cross(wrist), back_of_hand, wrist)
	elif _lifted and _tool_id == Tools.TOOL_RUBBER_GLOVE:
		# 汚れを見せるように手首をひねり、スポンジの前縁 (-Z) に乗った毛を手前へ向ける
		rest = rest.rotated(Vector3.BACK, -1.78)
	_model.transform = Transform3D(rest, offset)
	if _reach > 0.0:
		var side: Vector3 = _camera.global_basis.x.slide(_normal)
		if side.length_squared() < 0.001:
			side = _camera.global_basis.y.slide(_normal)
		side = side.normalized()
		var surface: Basis = Basis(side, _normal, side.cross(_normal))
		var turn: float = 0.76
		match _tool_id:
			Tools.TOOL_RUBBER_GLOVE:
				turn += 0.22 * sin(_sweep_distance * 16.0)
			Tools.TOOL_VACUUM:
				surface = surface.rotated(side, -0.36)
			Tools.TOOL_TWEEZERS:
				turn = 1.02
				surface = surface.rotated(side, -0.46)
		# 床までの距離に比例させ、道具の先を表面に置く。
		var distance: float = _camera.global_position.distance_to(_point)
		var size: float = maxf(1.0, distance / (0.68 if _tool_id == Tools.TOOL_TWEEZERS else 0.78))
		surface = surface.rotated(_normal, turn).scaled(Vector3.ONE * size)
		var target := Transform3D(surface, _point - surface * _contact.position)
		_model.transform = _model.transform.interpolate_with(
			_camera.global_transform.affine_inverse() * target, smoothstep(0.0, 1.0, _reach)
		)
	if _tool_id == Tools.TOOL_LINT_ROLLER:
		var roll: Node3D = _model.get_node("Roll")
		roll.rotation.x = -_sweep_distance / HandToolModelsScript.ROLLER_RADIUS_M
		return
	# 床から飛んでくる毛は道具の拡大に巻き込まず、元の長さを保つ。
	_contact.scale = Vector3.ONE / _model.scale.x
	if _tool_id == Tools.TOOL_TWEEZERS:
		var open: float = 0.0 if _lifted else 1.0 - smoothstep(
			REACH_SECONDS * 0.9, REACH_SECONDS + PINCH_SECONDS * 0.6, _contact_age
		)
		(_model.get_node("ArmLeft") as Node3D).rotation.y = 0.12 * open
		(_model.get_node("ArmRight") as Node3D).rotation.y = -0.12 * open
	_animate_hairs(delta)


## 床にあった毛をスポンジの縁や吸い口へ運ぶ。テープとピンセットの毛は接触した瞬間から道具に付く
func _animate_hairs(delta: float) -> void:
	for hair: CaughtHair in _hairs.get_children():
		hair.age += delta
		if _tool_id == Tools.TOOL_VACUUM or _tool_id == Tools.TOOL_RUBBER_GLOVE:
			var progress: float = smoothstep(0.0, 0.38, hair.age)
			if _tool_id == Tools.TOOL_VACUUM:
				progress = smoothstep(0.0, 0.52, hair.age)
			hair.global_position = hair.start.lerp(_hairs.to_global(hair.landing), progress)
			if _tool_id == Tools.TOOL_RUBBER_GLOVE:
				# 床の木目から離し、こすった毛がスポンジの縁へ巻き上がるところを見せる
				hair.global_position += _normal * sin(progress * PI) * 0.055
			if _tool_id == Tools.TOOL_VACUUM:
				var arc: float = sin(progress * PI)
				hair.global_position += _normal * arc * 0.16
				hair.rotation.z = arc * 1.4
				hair.scale = Vector3.ONE * (1.0 - 0.95 * smoothstep(0.7, 1.0, progress))
				if progress >= 1.0:
					_hairs.remove_child(hair)
					hair.queue_free()
		elif _reach < 1.0 and _using:
			hair.global_position = hair.start
		else:
			hair.position = hair.landing


## 届く範囲の輪を、表面の向き surface_basis の点 point に半径 radius (m) で置く。radius が 0 以下なら輪を隠す
func place_ring(surface_basis: Basis, point: Vector3, radius: float) -> void:
	if _ring == null:
		return
	_ring.visible = radius > 0.0
	if radius <= 0.0:
		return
	var ring_mesh: TorusMesh = _ring.mesh
	# TorusMesh は半径を 1 つ変えるたびに形を作り直し、内と外が同じ半径だとエラーになるため、先に内側を今と次の小さい方へ縮める
	ring_mesh.inner_radius = minf(ring_mesh.inner_radius, radius - RING_WIDTH_M)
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
