extends RefCounted
## 建物の背景と表面。通り道の幅と区画の境は屋敷と同じにする。

const Models := preload("res://scripts/tools/big_tool_models.gd")


## 屋外の地面、低い柵と遠景を、作り直した区画の親に加える
static func outdoors(world: Node3D, parent: Node3D, layout: MansionLayout, room_idx: int) -> void:
	var room: MansionLayout.RoomDef = layout.rooms[room_idx]
	var island: bool = layout.building_id == &"cat_island"
	var span: float = room.size.x
	var floor_color := Color("99633f") if island else Color("404453")
	world._add_static_box(parent, "Deck" if island else "Road", Vector3(0, -0.05, 0),
		Vector3(span, 0.1, span), Models._material(floor_color, 0.87), true)
	var stripe := Models._material(Color("553624") if island else Color("efd995"), 0.7)
	if island:
		for i: int in range(1, 24):
			Models._add_box(parent, "Seam%d" % i, Vector3(0, 0, span * (i / 24.0 - 0.5)),
				Vector3(span, 0.002, 0.012), stripe)
	else:
		for i: int in range(4):
			Models._add_box(parent, "Line%d" % i, Vector3(0, 0, span * ((i + 0.5) / 4 - 0.5)),
				Vector3(0.1, 0.002, span * 0.14), stripe)
	var openings: Array[bool] = [room.open_north, room.open_west, room.open_south, room.open_east]
	var thickness: float = MansionWorld.WALL_THICKNESS_M
	for side: int in range(4):
		var edge := Node3D.new()
		edge.rotation.y = side * PI / 2
		edge.position = edge.basis * Vector3(0, 0, -(span - thickness) * 0.5)
		parent.add_child(edge)
		var gap: float = MansionWorld.door_opening_width(span) if openings[side] else 0.0
		var width: float = (span - gap) * 0.5
		for sign_x: int in [-1, 1]:
			var x: float = sign_x * (span + gap) * 0.25
			var height: float = 0.75 if island else 0.48
			var trim := Models._material(Color("583f32") if island else Color("8c9194"), 0.65)
			world._add_static_box(edge, "Rail%d" % sign_x, Vector3(x, height * 0.5, 0),
				Vector3(width, height, thickness), trim, true)
			Models._add_box(edge, "Cap%d" % sign_x, Vector3(x, height, 0),
				Vector3(width, 0.06, thickness), stripe)
			if island:
				_post(edge, Vector3(x - sign_x * width * 0.4, 0.45, 0), 0.09, 0.95, trim)
	if room_idx == 0:
		var bounds := AABB()
		for section: MansionLayout.RoomDef in layout.rooms:
			var center: Vector3 = section.center - room.center
			bounds = bounds.merge(AABB(center - section.size * 0.5, section.size))
		_horizon(parent, island, bounds)


## 波の光と赤白の灯台、または街路を取り囲む窓の灯り
static func _horizon(parent: Node3D, island: bool, bounds: AABB) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -32, 0)
	sun.light_color = Color("ffebce") if island else Color("ffbd8e")
	sun.shadow_enabled = true
	parent.add_child(sun)
	var light := Models._material(Color("fff2cb"), 0.35)
	light.emission_enabled = true
	light.emission = Color("ffdb88")
	var dark := Models._material(Color("28364a"), 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	if island:
		Models._add_box(parent, "Sea", Vector3(0, -0.58, 0), Vector3(460, 0.1, 460),
			Models._material(Color("148a9e"), 0.31))
		var foam := Models._material(Color("80cfd0"), 0.5)
		for i: int in range(130):
			Models._add_box(parent, "Wave%d" % i,
				Vector3(rng.randf_range(-55, 55), -0.52, rng.randf_range(-65, 40)),
				Vector3(rng.randf_range(0.4, 3.1), 0.04, 0.11), foam)
		var red := Models._material(Color("b3392a"), 0.5)
		# 通常の構図を保ち、広い桟橋では灯台の土台を北端より沖に置く。
		var base_radius: float = 4.6
		var tower := Vector3(-8, 0, minf(-26, bounds.position.z - base_radius - 1.0))
		_post(parent, tower, base_radius, 1.9, dark)
		for i: int in range(6):
			_post(parent, tower + Vector3.UP * (1.5 + i * 1.2), 1.6 - i * 0.13, 1.2,
				red if i % 2 else light)
		_post(parent, tower + Vector3.UP * 8, 1.35, 0.24, dark)
		_post(parent, tower + Vector3.UP * 8.8, 0.79, 1.4, light)
		_post(parent, tower + Vector3.UP * 9.6, 1.1, 0.27, red)
		return
	Models._add_box(parent, "Pavement", Vector3(0, -0.15, 0), Vector3(200, 0.1, 200), dark)
	# 街の外接円からビルの角と窓まで余裕があるように、道路の端から最低 10 m 離す。
	var radius: float = maxf(48, Vector2(bounds.size.x, bounds.size.z).length() * 0.5 + 10)
	for i: int in range(28):
		var tower := Node3D.new()
		tower.rotation.y = TAU * i / 28
		tower.position = bounds.get_center() + tower.basis * Vector3(0, 0, -radius)
		parent.add_child(tower)
		var levels: int = rng.randi_range(4, 14)
		var facade := Models._material(Color("40516b").lightened(rng.randf() * 0.35), 0.74)
		Models._add_box(tower, "Tower", Vector3.UP * levels * 1.5,
			Vector3(9.8, levels * 3, 8), facade)
		for floor_index: int in range(levels):
			Models._add_box(tower, "Windows%d" % floor_index,
				Vector3(0, 1.6 + floor_index * 3, 4), Vector3(8.7, 1.65, 0.1),
				light if rng.randf() < 0.26 else dark)
		for column: int in range(-2, 3):
			Models._add_box(tower, "Pier%d" % column,
				Vector3(column * 1.6, levels * 1.5, 4.1), Vector3(0.17, levels * 3, 0.2), facade)


## 灯台や柵の丸い支柱
static func _post(parent: Node3D, pos: Vector3, radius: float, height: float,
		mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	Models._add_mesh(parent, "Post%d" % parent.get_child_count(), mesh, pos, mat)


## 客室の真鍮の縁、深緑の腰壁と部屋番号、白いクロス
static func hotel(room: Node3D, number: int) -> void:
	var gold := Models._material(Color("cc9952"), 0.31)
	var green := Models._material(Color("123d42"), 0.69)
	for wall: Node in room.get_children():
		if not String(wall.name).begins_with("Wall"):
			continue
		for panel: Node in wall.get_children():
			if panel.name not in [&"Panel", &"LeftPanel", &"RightPanel"]:
				continue
			var collision := panel.get_child(0) as CollisionShape3D
			var size: Vector3 = (collision.shape as BoxShape3D).size
			var at := Vector3(panel.position.x, 0, 0)
			Models._add_box(wall, "Wainscot%s" % panel.name, at + Vector3.UP * 0.55,
				Vector3(size.x, 1.1, size.z + 0.018), green)
			Models._add_box(wall, "Trim%s" % panel.name, at + Vector3.UP * 1.1,
				Vector3(size.x, 0.04, size.z + 0.026), gold)
	var plate := Label3D.new()
	plate.text = "%d" % number
	plate.font_size = 80
	plate.modulate = Color("ffd280")
	plate.outline_modulate = Color("193539")
	plate.position = Vector3(0, 2.63, MansionWorld.WALL_THICKNESS_M * 0.5 + 0.02)
	room.get_node("WallNorth").add_child(plate)


## テーブルの表面に沿わせ、縁から布を垂らす
static func cloth(parent: Node3D, size: Vector3) -> void:
	var linen := Models._material(Color("fff5da"), 0.96)
	Models._add_box(parent, "Linen", Vector3.UP * (size.y - 0.002),
		Vector3(size.x + 0.01, 0.005, size.z + 0.01), linen)
	for side: int in [-1, 1]:
		Models._add_box(parent, "Hem%d" % side, Vector3(0, size.y - 0.11, side * size.z / 2),
			Vector3(size.x, 0.22, 0.01), linen)
