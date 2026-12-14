extends RefCounted
## 大型の道具の見た目 (吸引車の運転席・床一面の粘着シート・アンドロイド・毛の加工機・ダンプカー) を、
## 箱・円柱・輪の組み合わせで組み立てる。実在の車や機械の意匠に似せない、色の付いた単純な形にする
## (DIRECTION.md「決めたこと」: 実在の商品名・メーカー名・意匠を使わない)。状態は持たない。
## 寸法と色は、CI の撮影 (tmp/screenshot-*.png) で、部屋の家具 (1 m 前後) と並べて道具と分かる大きさ・色を目で見て決めた値で、
## ゲームの計算には使わない

## 運転席に付ける装備の識別子
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")

## 運転席の内装の色 (濃い灰色。部屋の暖かい色の前で、運転席の枠と分かる色)
const COCKPIT_COLOR: Color = Color(0.18, 0.19, 0.21)
## 吸引車の車体と計器の差し色 (黄色。作業車と分かり、部屋の床と壁の茶色と見分けやすい色)
const WORK_VEHICLE_COLOR: Color = Color(0.92, 0.72, 0.16)
## 計器の文字盤の色 (クリーム色。濃い灰色の計器盤の上で丸い計器と分かる明るさ)
const DIAL_FACE_COLOR: Color = Color(0.93, 0.9, 0.8)
## 計器の針の色 (朱色。文字盤のクリーム色の上で向きが読める色)
const DIAL_NEEDLE_COLOR: Color = Color(0.85, 0.2, 0.1)
## 計器の表示窓の色 (緑。暗い運転席の中で光る液晶の表示と分かる色)
const DISPLAY_COLOR: Color = Color(0.35, 0.95, 0.55)
## 粘着シートの色 (薄い黄色の半透明。下の床と、捕まった毛が透けて見える)
const SHEET_COLOR: Color = Color(1.0, 0.95, 0.7, 0.35)
## 粘着シートの縁とつなぎ目の色 (濃い琥珀色。シートの端と床の境、シートを並べた継ぎ目が見える色)
const SHEET_EDGE_COLOR: Color = Color(0.62, 0.42, 0.12)
## めくれた角から見える剥離紙の色 (白に近い紙の色。シートの裏の紙と分かる色)
const RELEASE_PAPER_COLOR: Color = Color(0.95, 0.93, 0.88)
## 粘着シートの縁の幅 (m)。部屋の入口に立って 3〜5 m 先の端が 1 画素より太く見える幅
const SHEET_EDGE_WIDTH_M: float = 0.06
## 粘着シート 1 枚の幅 (m)。この幅ごとに継ぎ目を入れ、ロール状のシートを並べて床を覆った見た目にする
const SHEET_STRIP_WIDTH_M: float = 1.2
## 粘着シートを床から浮かせる高さ (m)。カーペットの上面から 2 mm 離し、重なる部分の縞を防ぐ
const SHEET_LIFT_M: float = 0.032
## アンドロイドの外装の色 (明るい灰色。住人 (焦げ茶の作業着の買取業者) と見分けられ、日なたでも白く飛ばずに陰が残る明るさ)
const ANDROID_COLOR: Color = Color(0.68, 0.71, 0.74)
## アンドロイドの関節の色 (黒に近い灰色。明るい外装の間に挟まり、首・肩・肘・腰・膝の位置が見える色)
const ANDROID_JOINT_COLOR: Color = Color(0.13, 0.14, 0.16)
## アンドロイドの目の色 (水色。人でなく機械と分かる印)
const ANDROID_EYE_COLOR: Color = Color(0.3, 0.85, 1.0)
## アンドロイドの背の高さ (m。住人と同じくらい)
const ANDROID_HEIGHT_M: float = 1.6
## 毛の加工機の箱の大きさ (m。膝の高さほどの箱で、部屋の隅に並べても通り道をふさがない大きさ)
const PROCESSOR_SIZE_M: Vector3 = Vector3(0.5, 0.6, 0.5)
## 毛の加工機の色 (青緑。家具の木の色・壁紙と見分けやすい色)
const PROCESSOR_COLOR: Color = Color(0.2, 0.55, 0.55)
## ダンプカーの荷台の色
const DUMP_BED_COLOR: Color = Color(0.75, 0.35, 0.18)


## ホテルの買取業者のそばに置くドラム式洗濯機と、畳んだリネンを載せたワゴン
static func build_laundry(machine: bool, wagon: bool) -> Node3D:
	var laundry := Node3D.new()
	laundry.name = "Laundry"
	var ivory := _material(Color("fff2dc"), 0.58)
	var blue := _material(Color("1f4855"), 0.29)
	var brass := _material(Color("dfac64"), 0.32)
	if machine:
		_add_box(laundry, "Washer", Vector3(0, 0.68, 0), Vector3(1.2, 1.36, 0.82), ivory)
		_add_box(laundry, "Dial", Vector3(0, 1.22, -0.42), Vector3(1.15, 0.14, 0.04), blue)
		for i: int in range(2):
			var drum := CylinderMesh.new()
			drum.top_radius = 0.48 - i * 0.06
			drum.bottom_radius = drum.top_radius
			drum.height = 0.09
			_add_mesh(laundry, "Drum%d" % i, drum, Vector3(0, 0.61, -0.43 - i * 0.04),
				brass if i == 0 else blue).rotation.x = PI / 2
	if wagon:
		var cart := Node3D.new()
		cart.name = "Wagon"
		cart.position.x = -1.2
		laundry.add_child(cart)
		for x: float in [-0.34, 0.34]:
			for z: float in [-0.21, 0.21]:
				_add_joint(cart, "Wheel", Vector3(x, 0.1, z), 0.1, blue)
		_add_box(cart, "Basket", Vector3(0, 0.43, 0), Vector3(0.9, 0.57, 0.64), brass)
		for i: int in range(4):
			_add_box(cart, "Towels", Vector3(0, 0.78 + i * 0.1, 0),
				Vector3(0.76, 0.095, 0.53), ivory if i % 2 else blue)
	return laundry


## 業務用の吸引車の運転席 (計器盤・ハンドル・窓の柱・屋根の縁・ホースの付け根) をカメラの手前に組み立てる。
## カメラの子にすると、前を向いたまま運転席の窓から部屋を眺める見え方になる
static func build_cockpit() -> Node3D:
	var cockpit: Node3D = Node3D.new()
	cockpit.name = "Cockpit"
	var body: StandardMaterial3D = _material(COCKPIT_COLOR, 0.7)
	var accent: StandardMaterial3D = _material(WORK_VEHICLE_COLOR, 0.5)
	# 計器盤は画面の下 3 分の 1 ほどを隠し、上の窓から部屋が見える高さ
	_add_box(cockpit, "Dashboard", Vector3(0.0, -0.42, -0.75), Vector3(1.9, 0.28, 0.5), body)
	# 計器盤の手前の上の角に差し色の縁を通し、平らな箱でなく角のある台と分かるようにする
	_add_box(cockpit, "DashboardTrim", Vector3(0.0, -0.285, -0.505), Vector3(1.9, 0.025, 0.03), accent)
	cockpit.add_child(_build_gauge_cluster(body, accent))
	_add_box(cockpit, "PillarLeft", Vector3(-0.92, 0.1, -0.85), Vector3(0.1, 1.2, 0.1), body)
	_add_box(cockpit, "PillarRight", Vector3(0.92, 0.1, -0.85), Vector3(0.1, 1.2, 0.1), body)
	_add_box(cockpit, "RoofEdge", Vector3(0.0, 0.62, -0.85), Vector3(1.94, 0.12, 0.12), accent)
	var wheel_mesh: TorusMesh = TorusMesh.new()
	wheel_mesh.inner_radius = 0.15
	wheel_mesh.outer_radius = 0.19
	var wheel: MeshInstance3D = _add_mesh(
		cockpit, "SteeringWheel", wheel_mesh, Vector3(-0.32, -0.28, -0.55), body
	)
	wheel.rotation_degrees = Vector3(65.0, 0.0, 0.0)
	# ハンドルの中心と、中心から輪へ伸びる 3 本の支え (輪の面は輪の局所の XZ 面)
	var hub_mesh: CylinderMesh = CylinderMesh.new()
	hub_mesh.top_radius = 0.045
	hub_mesh.bottom_radius = 0.045
	hub_mesh.height = 0.04
	_add_mesh(wheel, "Hub", hub_mesh, Vector3.ZERO, accent)
	_add_box(wheel, "SpokeLeft", Vector3(-0.1, 0.0, 0.0), Vector3(0.13, 0.02, 0.03), body)
	_add_box(wheel, "SpokeRight", Vector3(0.1, 0.0, 0.0), Vector3(0.13, 0.02, 0.03), body)
	_add_box(wheel, "SpokeLower", Vector3(0.0, 0.0, 0.1), Vector3(0.03, 0.02, 0.13), body)
	var hose_mesh: CylinderMesh = CylinderMesh.new()
	hose_mesh.top_radius = 0.07
	hose_mesh.bottom_radius = 0.07
	hose_mesh.height = 0.9
	var hose: MeshInstance3D = _add_mesh(
		cockpit, "Hose", hose_mesh, Vector3(0.82, -0.35, -0.9), accent
	)
	hose.rotation_degrees = Vector3(80.0, 0.0, 20.0)
	var equipment := Node3D.new()
	equipment.name = "Equipment"
	cockpit.add_child(equipment)
	var boat := Node3D.new()
	boat.name = ToolCatalogScript.TOOL_BOAT
	equipment.add_child(boat)
	var brushes := Node3D.new()
	brushes.name = ToolCatalogScript.TOOL_SWEEPER
	equipment.add_child(brushes)
	var sling := Node3D.new()
	sling.name = ToolCatalogScript.TOOL_SKY_ROLLER
	equipment.add_child(sling)
	var paper := _material(Color("fff1d2"), 0.8)
	var red := _material(Color("d74f32"), 0.6)
	var drum := CylinderMesh.new()
	drum.top_radius = 0.21
	drum.bottom_radius = 0.21
	drum.height = 2.4
	_add_mesh(sling, "Roll", drum, Vector3(0, -0.39, -2.1), paper).rotation.z = PI / 2
	for side: int in [-1, 1]:
		var at := Vector3(side * 1.26, -0.39, -2.1)
		_add_box(sling, "Axle", at, Vector3(0.16, 0.16, 0.16), red)
		_add_box(sling, "Cable", at + Vector3(0, 1.1, 0), Vector3(0.028, 2.2, 0.028), body)
		var prow := Vector3(side * 0.42, -0.36, -1.84)
		var rail := _add_box(boat, "Bow", prow, Vector3(0.09, 0.19, 1.94), paper)
		rail.rotation.y = 0.45 * side
		_add_box(rail, "Stripe", Vector3.UP * 0.1, Vector3(0.09, 0.03, 1.94), red)
		var brush := CylinderMesh.new()
		brush.top_radius = 0.24
		brush.bottom_radius = 0.34
		brush.height = 0.14
		var base := _add_mesh(brushes, "Broom", brush, Vector3(side * 0.76, -0.42, -1.7), body)
		_add_box(base, "Arm", Vector3(0, 0.1, 0.35), Vector3(0.15, 0.1, 0.84), accent)
	return cockpit


## 計器盤の上の計器 (Gauge): 丸い計器 2 つ (クリーム色の文字盤・差し色の縁・朱色の針) と、その間の光る表示窓。
## 計器盤の上に立てた板に並べ、運転席の目の高さ (カメラの原点) の方へ 18 度傾けて、文字盤を正面から読めるようにする
static func _build_gauge_cluster(body: StandardMaterial3D, accent: StandardMaterial3D) -> Node3D:
	var gauge: Node3D = Node3D.new()
	gauge.name = "Gauge"
	gauge.position = Vector3(0.3, -0.21, -0.66)
	gauge.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
	_add_box(gauge, "GaugePanel", Vector3(0.0, 0.0, -0.02), Vector3(0.5, 0.15, 0.03), body)
	var face: StandardMaterial3D = _material(DIAL_FACE_COLOR, 0.6)
	var needle_material: StandardMaterial3D = _material(DIAL_NEEDLE_COLOR, 0.5)
	var face_mesh: CylinderMesh = CylinderMesh.new()
	face_mesh.top_radius = 0.058
	face_mesh.bottom_radius = 0.058
	face_mesh.height = 0.01
	var bezel_mesh: TorusMesh = TorusMesh.new()
	bezel_mesh.inner_radius = 0.056
	bezel_mesh.outer_radius = 0.068
	# 針の向き (rad)。左の計器は速さ、右の計器は吸い込んだ毛の量の針として、違う向きにして 2 つが別の計器と分かるようにする
	var dials: Array = [["DialLeft", -0.16, 0.7], ["DialRight", 0.16, -0.5]]
	for dial_def: Array in dials:
		var dial: Node3D = Node3D.new()
		dial.name = dial_def[0]
		dial.position = Vector3(dial_def[1], 0.0, 0.0)
		gauge.add_child(dial)
		# 円柱と輪は局所の Y 軸が厚みの向きのため、X 軸で 90 度回して厚みの向きを運転席 (+Z) へ向ける
		var face_instance: MeshInstance3D = _add_mesh(dial, "Face", face_mesh, Vector3.ZERO, face)
		face_instance.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var bezel: MeshInstance3D = _add_mesh(dial, "Bezel", bezel_mesh, Vector3.ZERO, accent)
		bezel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		# 針先を囲む半周に目盛りを置き、運転席から針の傾きを読める間隔を空ける。
		for index: int in range(9):
			var angle: float = (index - 4) * PI / 8.0
			var tick: MeshInstance3D = _add_box(
				dial, "Tick%d" % index, Vector3.UP.rotated(Vector3.BACK, angle) * 0.05
				+ Vector3.BACK * 0.006, Vector3(0.003, 0.009, 0.001), body
			)
			tick.rotation.z = angle
		var needle_pivot: Node3D = Node3D.new()
		needle_pivot.name = "NeedlePivot"
		needle_pivot.rotation = Vector3(0.0, 0.0, dial_def[2])
		dial.add_child(needle_pivot)
		_add_box(
			needle_pivot, "Needle", Vector3(0.0, 0.022, 0.008), Vector3(0.008, 0.048, 0.004),
			needle_material
		)
	var display: StandardMaterial3D = _material(DISPLAY_COLOR, 0.4)
	display.emission_enabled = true
	display.emission = DISPLAY_COLOR
	_add_box(gauge, "Display", Vector3(0.0, -0.02, 0.0), Vector3(0.09, 0.05, 0.01), display)
	return gauge


## 部屋 room の床一面を覆う、半透明の粘着シートを組み立てる (置く場所も決めて返す)。
## 四辺の縁、SHEET_STRIP_WIDTH_M ごとの継ぎ目、手前の角がめくれて見える剥離紙を子に持ち、床との境とシートの重なりが見える
static func build_floor_sheet(room: MansionLayout.RoomDef) -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(room.size.x, room.size.z)
	# 粗さ 0.45 は、窓の光を照り返してシート全体が白い一枚に見えず、半透明の下の床の色が残る値
	var material: StandardMaterial3D = _material(SHEET_COLOR, 0.45)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	plane.material = material
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.name = "AdhesiveSheet"
	sheet.mesh = plane
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position = room.center + Vector3(0.0, SHEET_LIFT_M, 0.0)
	var edge: StandardMaterial3D = _material(SHEET_EDGE_COLOR, 0.6)
	var half: Vector2 = Vector2(room.size.x, room.size.z) * 0.5
	# 縁とつなぎ目はシートの面よりわずかに上 (厚み 6 mm の中心) に置き、シートの面と重なってちらつかないようにする
	var edge_y: float = 0.003
	var edge_height: float = 0.006
	var width: float = SHEET_EDGE_WIDTH_M
	# 縁ごとの名前・中心の XZ・大きさの XZ
	for edge_def: Array in [
		["EdgeNorth", Vector2(0.0, -half.y + width * 0.5), Vector2(room.size.x, width)],
		["EdgeSouth", Vector2(0.0, half.y - width * 0.5), Vector2(room.size.x, width)],
		["EdgeWest", Vector2(-half.x + width * 0.5, 0.0), Vector2(width, room.size.z)],
		["EdgeEast", Vector2(half.x - width * 0.5, 0.0), Vector2(width, room.size.z)],
	]:
		var center: Vector2 = edge_def[1]
		var extent: Vector2 = edge_def[2]
		_add_box(
			sheet, edge_def[0], Vector3(center.x, edge_y, center.y),
			Vector3(extent.x, edge_height, extent.y), edge
		)
	# 継ぎ目は X の向きに SHEET_STRIP_WIDTH_M ごと。縁の半分の幅の細い線にし、縁より目立たせない
	var seam_count: int = maxi(0, ceili(room.size.x / SHEET_STRIP_WIDTH_M) - 1)
	for seam_index: int in range(seam_count):
		var seam_x: float = -half.x + SHEET_STRIP_WIDTH_M * float(seam_index + 1)
		_add_box(
			sheet, "Seam%d" % seam_index, Vector3(seam_x, edge_y, 0.0),
			Vector3(SHEET_EDGE_WIDTH_M * 0.5, edge_height, room.size.z), edge
		)
	sheet.add_child(_build_peeled_corner(half))
	return sheet


## 粘着シートの南東の角 (シートの局所の +X・+Z の角) で、めくれて裏の剥離紙が見える三角の端を組み立てる。
## 角を結ぶ斜めの線を軸に 35 度持ち上げた薄い板で、平らな床一面のシートに厚みと重なりがあると分かるようにする
static func _build_peeled_corner(half: Vector2) -> Node3D:
	# めくれた端の 1 辺の長さ (m)。部屋の入口から見て 1 m の家具より小さく、角と分かる大きさ
	var flap_size: float = 0.35
	var pivot: Node3D = Node3D.new()
	pivot.name = "PeeledCorner"
	# 角から内側へ flap_size の半分ずつ入った、斜めの折り目の中点
	pivot.position = Vector3(half.x - flap_size * 0.5, 0.008, half.y - flap_size * 0.5)
	pivot.basis = Basis(Vector3(1.0, 0.0, -1.0).normalized(), deg_to_rad(-35.0))
	# 折り目から角の側へ広がる三角の板を、折り目の中点を中心にした 1 辺 flap_size の正方形の半分で表す。
	# 正方形の頂点の 2 つが折り目の両端に、1 つが部屋の角に重なる。残りの半分は床の下へ沈んで隠れる
	_add_box(
		pivot, "ReleasePaper", Vector3.ZERO, Vector3(flap_size, 0.004, flap_size),
		_material(RELEASE_PAPER_COLOR, 0.8)
	)
	return pivot


## アンドロイド (頭・目・首・胴・腰・腕・手・脚・足と、その間の関節) を足元を原点にして組み立てる。
## 外装 (明るい灰色) の部品の間に黒に近い関節の球と円柱を挟み、腕と脚の曲がる所が離れて見ても分かるようにする。
## 寸法は背の高さ ANDROID_HEIGHT_M (1.6 m) の人の比率 (膝 0.45 m・腰 0.8 m・肩 1.3 m) に合わせた値
static func build_android() -> Node3D:
	var android: Node3D = Node3D.new()
	android.name = "Android"
	var body: StandardMaterial3D = _material(ANDROID_COLOR, 0.35)
	body.metallic = 0.4
	var joint: StandardMaterial3D = _material(ANDROID_JOINT_COLOR, 0.6)
	var eye: StandardMaterial3D = _material(ANDROID_EYE_COLOR, 0.2)
	eye.emission_enabled = true
	eye.emission = ANDROID_EYE_COLOR
	var head_radius: float = 0.12
	var head_y: float = ANDROID_HEIGHT_M - head_radius
	for side: float in [-1.0, 1.0]:
		var suffix: String = "Left" if side < 0.0 else "Right"
		var leg_x: float = 0.09 * side
		_add_box(
			android, "Foot" + suffix, Vector3(leg_x, 0.025, -0.03), Vector3(0.11, 0.05, 0.18), joint
		)
		_add_box(
			android, "Shin" + suffix, Vector3(leg_x, 0.235, 0.0), Vector3(0.09, 0.37, 0.1), body
		)
		_add_joint(android, "Knee" + suffix, Vector3(leg_x, 0.45, 0.0), 0.055, joint)
		_add_box(
			android, "Thigh" + suffix, Vector3(leg_x, 0.61, 0.0), Vector3(0.11, 0.26, 0.12), body
		)
		_add_joint(android, "Hip" + suffix, Vector3(leg_x, 0.76, 0.0), 0.06, joint)
		var arm_x: float = 0.24 * side
		_add_joint(android, "Shoulder" + suffix, Vector3(arm_x, 1.28, 0.0), 0.06, joint)
		_add_box(
			android, "UpperArm" + suffix, Vector3(arm_x, 1.14, 0.0), Vector3(0.08, 0.22, 0.08), body
		)
		_add_joint(android, "Elbow" + suffix, Vector3(arm_x, 1.0, 0.0), 0.048, joint)
		_add_box(
			android, "Forearm" + suffix, Vector3(arm_x, 0.86, -0.02), Vector3(0.07, 0.22, 0.07), body
		)
		_add_joint(android, "Hand" + suffix, Vector3(arm_x, 0.71, -0.02), 0.045, joint)
	_add_box(android, "Pelvis", Vector3(0.0, 0.82, 0.0), Vector3(0.3, 0.12, 0.18), body)
	var waist_mesh: CylinderMesh = CylinderMesh.new()
	waist_mesh.top_radius = 0.11
	waist_mesh.bottom_radius = 0.11
	waist_mesh.height = 0.06
	_add_mesh(android, "Waist", waist_mesh, Vector3(0.0, 0.9, 0.0), joint)
	_add_box(android, "Torso", Vector3(0.0, 1.13, 0.0), Vector3(0.36, 0.4, 0.2), body)
	var neck_mesh: CylinderMesh = CylinderMesh.new()
	neck_mesh.top_radius = 0.04
	neck_mesh.bottom_radius = 0.045
	neck_mesh.height = 0.08
	_add_mesh(android, "Neck", neck_mesh, Vector3(0.0, 1.36, 0.0), joint)
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = head_radius
	head_mesh.height = head_radius * 2.0
	_add_mesh(android, "Head", head_mesh, Vector3(0.0, head_y, 0.0), body)
	_add_box(android, "Eyes", Vector3(0.0, head_y + 0.02, -0.11), Vector3(0.14, 0.03, 0.02), eye)
	return android


## 親に関節の球を足す
static func _add_joint(
	parent: Node3D, node_name: String, local_position: Vector3, radius: float, material: Material
) -> MeshInstance3D:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	return _add_mesh(parent, node_name, sphere, local_position, material)


## 毛の加工機 1 台 (箱・毛を入れる口・出てくる口) を足元を原点にして組み立てる
static func build_processor() -> Node3D:
	var processor: Node3D = Node3D.new()
	processor.name = "HairProcessor"
	var dark: StandardMaterial3D = _material(COCKPIT_COLOR, 0.7)
	_add_box(
		processor, "Body", Vector3(0.0, PROCESSOR_SIZE_M.y * 0.5, 0.0), PROCESSOR_SIZE_M,
		_material(PROCESSOR_COLOR, 0.5)
	)
	_add_box(
		processor, "Hopper", Vector3(0.0, PROCESSOR_SIZE_M.y + 0.06, 0.0),
		Vector3(PROCESSOR_SIZE_M.x * 0.6, 0.12, PROCESSOR_SIZE_M.z * 0.6), dark
	)
	_add_box(
		processor, "Outlet", Vector3(0.0, 0.12, -PROCESSOR_SIZE_M.z * 0.5 - 0.04),
		Vector3(PROCESSOR_SIZE_M.x * 0.5, 0.1, 0.08), dark
	)
	return processor


## 毛を運ぶダンプカー (運転台・荷台・車輪) を、前を -Z に向けて足元を原点にして組み立てる
static func build_dump_truck() -> Node3D:
	var truck: Node3D = Node3D.new()
	truck.name = "DumpTruck"
	var tire: StandardMaterial3D = _material(Color(0.08, 0.08, 0.08), 0.9)
	_add_box(
		truck, "Cab", Vector3(0.0, 1.0, -1.3), Vector3(1.6, 1.3, 1.0),
		_material(WORK_VEHICLE_COLOR, 0.5)
	)
	_add_box(
		truck, "Bed", Vector3(0.0, 1.0, 0.6), Vector3(1.8, 0.9, 2.6), _material(DUMP_BED_COLOR, 0.6)
	)
	_add_box(truck, "Chassis", Vector3(0.0, 0.45, -0.2), Vector3(1.6, 0.25, 4.0), tire)
	# 屋敷の外には地面が無いため、停める所の舗装を敷いて宙に浮いて見えないようにする
	_add_box(
		truck, "ParkingPad", Vector3(0.0, -0.025, -0.2), Vector3(3.0, 0.05, 5.4),
		_material(Color(0.4, 0.4, 0.42), 0.9)
	)
	var wheel_mesh: CylinderMesh = CylinderMesh.new()
	wheel_mesh.top_radius = 0.4
	wheel_mesh.bottom_radius = 0.4
	wheel_mesh.height = 0.3
	var wheel_index: int = 0
	for wheel_z: float in [-1.3, 1.2]:
		for wheel_x: float in [-0.85, 0.85]:
			var wheel: MeshInstance3D = _add_mesh(
				truck, "Wheel%d" % wheel_index, wheel_mesh, Vector3(wheel_x, 0.4, wheel_z), tire
			)
			wheel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			wheel_index += 1
	return truck


## 色と粗さから不透明なマテリアルを作る
static func _material(albedo: Color, roughness_value: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = roughness_value
	return material


## 親に箱を足す
static func _add_box(
	parent: Node3D, node_name: String, local_position: Vector3, box_size: Vector3, material: Material
) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = box_size
	return _add_mesh(parent, node_name, box, local_position, material)


## 親にメッシュを足す (影は落とさない。大型の道具の影が部屋の毛を隠さないため)
static func _add_mesh(
	parent: Node3D, node_name: String, mesh: Mesh, local_position: Vector3, material: Material
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = local_position
	parent.add_child(instance)
	return instance
