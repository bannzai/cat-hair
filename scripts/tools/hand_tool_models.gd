extends RefCounted
## 一人称で持つ道具。形は designs/tools/ の設計から作った glb (ADR 0005)、照準と毛を結ぶ接触点は m で指定する。

## 袖の生地の色の写真 (Poly Haven の CC0。出典は assets/CREDITS.md)
const SLEEVE_ALBEDO: Texture2D = preload(
	"res://assets/textures/poly_wool_herringbone/poly_wool_herringbone_diff_1k.jpg"
)
const HairLook := preload("res://scripts/hair_look.gd")
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")

## 道具の設計の glb の置き場
const DESIGN_PATH: String = "res://assets/models/tools/%s.glb"
## 照準と下端の知らせの間に、指から道具の先までが収まる構え
const HELD_OFFSET: Vector3 = Vector3(0.25, -0.145, -0.48)
const HELD_ROTATION_DEG: Vector3 = Vector3(9, 36, -14)
## 紙の外周を転がした距離から回転角を求める半径
const ROLLER_RADIUS_M: float = 0.045
## 手首から袖の最後の断面までの長さ。肘まで伸ばすときの基準にする。
const SLEEVE_LENGTH_M: float = 0.47
## 手元の物の奥行きを手前へ寄せて描く倍率 (BaseMaterial3D.z_clip_scale)。カメラの手前の端 0.05 m では、0.7 で手元の物がすべて
## 0.05 / (1 - 0.7) = 0.17 m より手前の奥行きになる。壁や家具は体の半径 0.35 m より近づかず、画面の端でも奥行きは 0.2 m を超える
const DEPTH_SCALE: float = 0.7
## 反射が強い窓際でも表情が残る、濃い灰色のゴムとつや消し金属
const RUBBER := Color("20252b")
const STEEL := Color("878e96")
const BRASS := Color("ad7038")


## 手・大型の道具には手元の模型を出さない。押さえる道具と握る道具で手の形を変える。
static func build(tool_id: StringName) -> Node3D:
	var model: Node3D = Node3D.new()
	model.name = "HeldTool_%s" % String(tool_id)
	match tool_id:
		ToolCatalogScript.TOOL_TWEEZERS:
			_build_tweezers(model)
		ToolCatalogScript.TOOL_PACKING_TAPE:
			_build_packing_tape(model)
		ToolCatalogScript.TOOL_RUBBER_GLOVE:
			_build_rubber_glove(model)
		ToolCatalogScript.TOOL_LINT_ROLLER:
			_build_lint_roller(model)
		ToolCatalogScript.TOOL_VACUUM:
			_build_vacuum(model)
		ToolCatalogScript.TOOL_GLOW_LIGHT:
			_build_glow_light(model)
		ToolCatalogScript.TOOL_NET:
			_build_net(model)
		ToolCatalogScript.TOOL_BRUSH:
			_build_brush(model)
		_:
			model.free()
			return null
	_build_hand(model, tool_id)
	model.position = HELD_OFFSET
	model.rotation_degrees = HELD_ROTATION_DEG
	if tool_id == ToolCatalogScript.TOOL_LINT_ROLLER:
		# 紙の幅と外側の金具が重ならない角度。
		model.rotation_degrees = Vector3(26, 6, -12)
		model.position.x -= 0.06
	return model


## 桟橋の網。柄の先の輪から奥に向けて網目をたわませる
static func _build_net(model: Node3D) -> void:
	_design(model, "Net", "net", {
		&"brass": _material(BRASS, 0.4), &"cord": _material(Color("aad3ca"), 0.9)
	})


## 指の付け根から手首へ絞った作業用手袋。太い柄は四指で包み、ピンセットは人差し指と親指だけで挟む。
static func _build_hand(model: Node3D, tool_id: StringName) -> void:
	var hand := Node3D.new()
	hand.name = "Hand"
	model.add_child(hand)
	var scrub: bool = tool_id == ToolCatalogScript.TOOL_RUBBER_GLOVE
	var flat: bool = scrub or tool_id == ToolCatalogScript.TOOL_PACKING_TAPE
	var shape: String = "handgrip"
	if flat:
		shape = "handflat"
	elif tool_id == ToolCatalogScript.TOOL_TWEEZERS:
		shape = "handpinch"
	if tool_id == ToolCatalogScript.TOOL_VACUUM:
		hand.position.y = 0.042
	_design(hand, "Glove", shape, {
		&"glove": _material(Color("ac5213") if scrub else Color("215053"), 0.52)
	})
	var wrist := Node3D.new()
	wrist.name = "Wrist"
	hand.add_child(wrist)
	wrist.position = Vector3(0, 0, 0.079) if flat else Vector3(0.019, 0.014, 0.079)
	_design(wrist, "Cuff", "wrist", {
		&"cuff": _material(Color("793910") if scrub else Color("122d31"), 0.74),
		&"hem": _material(Color("d39139"), 0.48),
	})
	_design(wrist, "Sleeve", "sleeve", {&"sleeve": _fabric(Color("657ca6"), 0.31)})


## 先端へ絞ったばね鋼。根元を支点に、閉じた時は両側の先が接する。
static func _build_tweezers(model: Node3D) -> void:
	var materials: Dictionary = {
		&"steel": _material(STEEL, 0.25, 0.72), &"grip": _material(Color("74351d"), 0.58)
	}
	for side: int in [-1, 1]:
		var pivot := Node3D.new()
		pivot.name = "ArmLeft" if side < 0 else "ArmRight"
		pivot.position = Vector3(side * 0.003, 0.0, 0.055)
		pivot.rotation.y = -side * 0.12
		model.add_child(pivot)
		_design(pivot, "Arm", "tweezerleft" if side < 0 else "tweezerright", materials)
	_add_contact(model, Vector3(0, -0.007, -0.16))


## 手に巻いたテープ。紙の小口・芯・粘着面を別の材質にする。
static func _build_packing_tape(model: Node3D) -> void:
	var materials: Dictionary = {
		&"tape": _material(Color("844015"), 0.5), &"paper": _material(Color("b28550"), 0.72)
	}
	var spool: MeshInstance3D = _design(model, "Spool", "taperoll", materials)
	spool.position = Vector3(-0.09, 0.007, 0.031)
	spool.rotation = Vector3(2.07, -0.28, 0)
	_design(model, "Wrap", "tape", materials)
	_add_contact(model, Vector3(0, -0.036, -0.008))


## スポンジの厚みと研磨面が上からも見えるよう、手袋の指先より前に出す。
static func _build_rubber_glove(model: Node3D) -> void:
	_design(model, "Sponge", "sponge", {
		&"foam": _material(Color("d99c2b"), 0.97), &"scrub": _fabric(Color("29ae89"), 0.58)
	})
	_add_contact(model, Vector3(0, -0.062, -0.144))


## 片側から曲げた金具で支える紙の筒。切れ目と小口も筒と一緒に回る。
static func _build_lint_roller(model: Node3D) -> void:
	var metal := _material(STEEL, 0.26, 0.65)
	var grip := _material(RUBBER, 0.63)
	_design(model, "Handle", "rollerhandle", {&"rubber": grip, &"steel": metal})
	# 窓際でも白い毛が紙の反射に紛れない生成りの紙。
	var roll: MeshInstance3D = _design(model, "Roll", "roll", {
		&"sheet": _material(Color("948975"), 0.92), &"edge": _material(Color("887355"), 0.84),
		&"rubber": grip, &"steel": metal,
	})
	roll.position.z = -0.201
	_add_contact(model, roll.position + Vector3.DOWN * ROLLER_RADIUS_M)


## 吸い口を包むゴム、空気の通る溝、首振りの軸、伸縮管。
static func _build_vacuum(model: Node3D) -> void:
	_design(model, "Vacuum", "vacuum", {
		&"body": _material(Color("86241e"), 0.31, 0.25), &"rubber": _material(RUBBER, 0.76),
		&"steel": _material(STEEL, 0.23, 0.8),
	})
	_add_contact(model, Vector3(0, -0.067, -0.258))


## 広がった反射鏡の縁と放熱フィン。光は道具の操作側にある光源を使う。
static func _build_glow_light(model: Node3D) -> void:
	_design(model, "Torch", "torch", {
		&"rubber": _material(Color("252c35"), 0.35, 0.54), &"brass": _material(BRASS, 0.32, 0.6),
		&"glass": _material(Color("8ebac7"), 0.16, 0.35),
	})


## 木の背を先に向けて広げ、縁の内側から植毛の列が見えるように傾ける。
static func _build_brush(model: Node3D) -> void:
	_design(model, "Brush", "brush", {
		&"wood": _material(Color("76401e"), 0.46), &"brass": _material(BRASS, 0.32, 0.62),
		&"rubber": _material(Color("371c11"), 0.75), &"bristle": _material(Color("ac8651"), 0.88),
	})


## 設計 title の形を、部品の名前 -> 材質の表 materials で足す。手元の影が離れた床に落ちるのを避ける。
static func _design(
	parent: Node3D, label: String, title: String, materials: Dictionary
) -> MeshInstance3D:
	var builder := ModelBuilder.new()
	builder.design(DESIGN_PATH % title, materials)
	var part: MeshInstance3D = builder.build(label)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


## 手元で動く布や研磨面の繊維。屋敷にある布目を部品の座標で投影する。
static func _fabric(color: Color, repeat_m: float) -> StandardMaterial3D:
	var material := _material(color, 0.94)
	material.albedo_texture = SLEEVE_ALBEDO
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE / repeat_m
	return material


## 同じ室内光での色、表面の粗さ、金属の反射。
static func _material(color: Color, roughness: float, metallic: float = 0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	draw_over_world(material)
	return material


## 手元の物の材質 material を、形と位置を変えずに壁や家具より手前へ描く。壁際で袖や手が壁の奥に入っても途切れずに見える。
static func draw_over_world(material: StandardMaterial3D) -> void:
	material.use_z_clip_scale = true
	material.z_clip_scale = DEPTH_SCALE


## 床で見えていた毛束の絵を、道具の面や毛の垂れ方に合わせて曲げた帯に貼る。
static func build_caught_hair(
	tool_id: StringName, rng: RandomNumberGenerator, color: Color, size: Vector2
) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(color)
	var curl: float = rng.randf_range(-0.006, 0.006)
	var tilt: float = rng.randf_range(-0.85, 0.85)
	# 紙の丸みに沿うよう、毛の長さを約5 mmずつに分ける。
	for i: int in range(11):
		var t: float = i / 10.0
		var wave: float = sin(t * PI)
		var along: float = (t - 0.5) * HairLook.HAIR_LENGTH_M * size.y
		for side: int in [0, 1]:
			var across: float = (2 * side - 1) * HairLook.CARD_HALF_WIDTH_M * size.x
			var bend: float = curl * wave
			var point := Vector3(across + bend, -0.001 * wave, along)
			match tool_id:
				ToolCatalogScript.TOOL_LINT_ROLLER:
					var flat := Vector2(across + bend, along).rotated(tilt)
					var r: float = ROLLER_RADIUS_M + 0.0008 + 0.0005 * wave
					point = Vector3(flat.x, r * cos(flat.y / r), r * sin(flat.y / r))
				ToolCatalogScript.TOOL_TWEEZERS:
					point = Vector3(across + bend + tilt * 0.028 * t,
						-t * HairLook.HAIR_LENGTH_M * size.y, -0.012 * wave + curl * t)
				ToolCatalogScript.TOOL_RUBBER_GLOVE:
					point = Vector3(across + bend, -0.001 - 0.002 * wave, along)
				ToolCatalogScript.TOOL_BRUSH:
					point = Vector3(-0.01 * wave, across - 0.014 * wave + tilt * along, along)
				ToolCatalogScript.TOOL_VACUUM:
					# 吸い上げる途中で帯が真横を向かないよう、回転と逆に傾けておく。
					point = Vector3(bend, wave * 0.006, along) + Vector3(across, 0, 0).rotated(
						Vector3.BACK, -0.7
					)
			surface.set_uv(Vector2(side, 1.0 - t))
			surface.add_vertex(point)
		if i > 0:
			var a: int = (i - 1) * 2
			for index: int in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
				surface.add_index(index)
	surface.generate_normals()
	return surface.commit()


## 表面に当てる点。粘着ローラーは筒が回転しても接触点は真下にある。
static func _add_contact(model: Node3D, point: Vector3) -> void:
	var contact: Marker3D = Marker3D.new()
	contact.name = "Contact"
	contact.position = point
	model.add_child(contact)
