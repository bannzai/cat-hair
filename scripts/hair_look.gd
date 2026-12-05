extends RefCounted
## 毛の見た目の候補 (毛 1 本の形と素材、床に積もった毛の山の絵) の定義と、今選んでいる見た目 (issue #121)。
## 屋敷の毛 (HairField)・床の毛の山 (FloorFur)・描き方の比較 (ComparisonField)・拾った毛の表示 (HandController) が
## 作る時に current の見た目を使い、開発者向けの画面で選び直すと GROUP の全員が apply_hair_look() で置き換える。
## 選んだ見た目は保存せず、起動するたびに DEFAULT_LOOK から始める (見比べるための開発者向けの切り替えのため)。

## 見た目の id: 今までの見た目 (2 セグメントの先細りの板と、太めの毛を描いた山の絵)
const LOOK_CLASSIC: StringName = &"classic"
## 見た目の id: 細くしなやか (細い 3 セグメントの弧と、長く細い毛を重ねた山の絵)
const LOOK_SOFT: StringName = &"soft"
## 見た目の id: くるんと曲がる (S 字に曲がる 5 セグメントの毛と、縮れた毛を重ねた山の絵)
const LOOK_CURL: StringName = &"curl"
## 見た目の id: ふわっとした毛束 (数本の細い毛を描いた透明な板と、ごく細い毛をぼかして重ねた山の絵)
const LOOK_WISP: StringName = &"wisp"
## 開発者向けの画面に並べる順の見た目の id
const LOOK_IDS: Array[StringName] = [LOOK_CLASSIC, LOOK_SOFT, LOOK_CURL, LOOK_WISP]
## 開発者向けの画面に出す見た目の名前 (LOOK_IDS と同じ順)
const LOOK_NAMES: PackedStringArray = [
	"今までの見た目", "細くしなやか", "くるんと曲がる", "ふわっとした毛束",
]
## 切り替えていない時の見た目
const DEFAULT_LOOK: StringName = LOOK_SOFT
## 見た目を選び直した時に apply_hair_look() を呼ぶ、見た目を描いているノードのグループ
const GROUP: StringName = &"hair_look_holders"

## 1 本の毛の基準長 (m。猫の一般的な抜け毛 4〜5 cm を写実寄りスケールで再現)
const HAIR_LENGTH_M: float = 0.048
## 今までの見た目の毛の先端のローカル座標
const HAIR_TIP: Vector3 = Vector3(0.0042, 0.0018, HAIR_LENGTH_M)
## 今までの見た目の毛の根元幅 (m。1280x720 でカメラから約 1 m の距離で 2〜3 px になり視認できる太さ)
const HAIR_BASE_WIDTH_M: float = 0.0028
## 新しい見た目の毛の根元の z (m)。根元の幅が斜めに張り出しても、今までの見た目の境界 (z の下限 -0.37 mm) の
## 内側に収まるよう、中心線を少し先から始める
const RIBBON_START_Z: float = 0.0006
## ふわっとした毛束の 1 本の板の半幅 (m)。今までの見た目の境界の幅 (約 8.9 mm) に収まる幅
const WISP_HALF_WIDTH_M: float = 0.004
## 今までの見た目の境界の幅 (x が -1.35〜7.56 mm) の中央の x (m)。ふわっとした毛束の板と、くるんと曲がる毛の
## 波の中心をここに置き、横へ振れても境界の内側に収まるようにする
const BOX_CENTER_X: float = 0.0031
## ふわっとした毛束の先端の高さ (m)。根元を床に付け、先を少し浮かせて空気を含んで見せる
const WISP_TIP_HEIGHT_M: float = 0.004

## 今選んでいる見た目 (起動ごとに DEFAULT_LOOK から始める。保存しない)
static var current: StringName = DEFAULT_LOOK


## look_id が候補にある見た目か
static func is_look(look_id: StringName) -> bool:
	return LOOK_IDS.has(look_id)


## look_id の見た目の 1 本の毛のメッシュを作る。候補に無い id は今までの見た目
static func build_mesh(look_id: StringName) -> ArrayMesh:
	match look_id:
		LOOK_SOFT:
			# 根元の半幅 0.9 mm は今までの見た目 (1.4 mm) より細く、1280x720 で 1 m 先から 1〜2 px に見える太さ。
			# 横へ 5.5 mm・高さ 4.5 mm の弧は、今までの見た目の中ほどの膨らみ (6.5 mm・5.2 mm) を少し抑えた、
			# 寝た毛のしなり。3 セグメントは弧が折れ線に見えない最少の数 (今までの 2 セグメントより 1 つ多い)
			return _ribbon(3, 0.0055, 0.0045, 0.0, 0.0009)
		LOOK_CURL:
			# 5 セグメントは S 字の 1 往復が角張らずに見える最少の数 (山と谷に 2 点ずつ)。振れ幅 3.0 mm は、
			# 波の中心を BOX_CENTER_X に置いた時に今までの見た目の境界の幅に収まる大きさ。半幅 1.1 mm は、
			# 縮れた毛が細い見た目と見分けられるよう少し太くした値
			return _ribbon(5, 0.0030, 0.0040, 1.0, 0.0011)
		LOOK_WISP:
			return _wisp_card()
	return _classic_mesh()


## look_id の見た目の素材を作る。どれも MultiMesh の 1 本ごとの色 (拾った毛の表示では albedo_color) を色に使う両面の素材
static func build_material(look_id: StringName) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.metallic = 0.0
	# 獣毛の控えめな艶 (完全マット 1.0 を避け、鏡面ギラつきを抑える 0.72)
	material.roughness = 0.72
	if look_id == LOOK_SOFT or look_id == LOOK_CURL or look_id == LOOK_WISP:
		# 細い毛は光を透かして縁が明るく見えるため、縁を明るくして柔らかさを出し、艶を少し上げる。
		# rim 0.5 は Godot の既定 1.0 の半分で、縁の光で毛の色が白く飛ばないよう抑えた。rim_tint 0.6 は既定 0.5 より
		# 縁の光を毛の色に寄せる側。どちらも見比べのための仮の値で、CI の撮影 (screenshot-look-*) で白飛びが無いことを見た
		# (値を振って比べてはいない)
		material.roughness = 0.6
		material.rim_enabled = true
		material.rim = 0.5
		material.rim_tint = 0.6
	if look_id == LOOK_WISP:
		material.albedo_texture = preload("res://assets/textures/hair_wisp_card.png")
		# 毛の無い透明な所を、画素ごとに乱数の閾値で抜く。決まった閾値で抜く方式 (alpha scissor 0.35) では、遠くで
		# 縮小した絵の細い毛の不透明度が閾値を下回り、ソファの座面の毛がほぼ消えた (余った Mac の hairbench で、
		# 座面の毛の画素の割合が 0.079。ほかの見た目は 0.42 以上)。乱数の閾値なら、縮小で薄まった分だけ点の密度が
		# 下がり、遠くでも毛が残る
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


## look_id の見た目の、床に積もった毛の山の絵。候補に無い id は今までの見た目
static func floor_texture(look_id: StringName) -> Texture2D:
	match look_id:
		LOOK_SOFT:
			return preload("res://assets/textures/floor_fur_soft.png")
		LOOK_CURL:
			return preload("res://assets/textures/floor_fur_curl.png")
		LOOK_WISP:
			return preload("res://assets/textures/floor_fur_wisp.png")
	return preload("res://assets/textures/floor_fur.png")


## look_id を今の見た目にし、tree の GROUP のノードに見た目を置き換えさせる。候補に無い id は何もせず false
static func select(tree: SceneTree, look_id: StringName) -> bool:
	if not is_look(look_id):
		return false
	current = look_id
	if tree != null:
		tree.call_group(GROUP, "apply_hair_look")
	return true


## 今までの見た目の 1 本の猫の毛のメッシュ (2 セグメント・5 頂点・3 三角形の細い曲がった先細り形状) を作る。
## 3 セグメント・5 三角形だった形から真ん中の点を抜き、毛 1 本の三角形を 4 割減らした
## (issue #56 の CI の計測で、毛 24 万本の部屋に入った直後の 1 フレームが 411 ms から 353 ms に減った)
static func _classic_mesh() -> ArrayMesh:
	# 根元 (p0) から先端 (p2) へ弧を描く制御点 (直線ではなく曲がった抜け毛として 1 本ずつ視認でき、先端は床近くへ
	# 戻る形状)。中ほどの p1 は、3 セグメントの時の 2 つの中間点 (長さの 35%・70% で横 4.5/8.0 mm・高さ 4.2/5.6 mm)
	# のあいだで弧の膨らみが減らないよう、長さの 50% で両者の平均よりわずかに外側に置き、根元と先端は前と同じにした
	var p0: Vector3 = Vector3(0.0, 0.0, 0.0)
	var p1: Vector3 = Vector3(0.0065, 0.0052, HAIR_LENGTH_M * 0.5)
	var p2: Vector3 = HAIR_TIP

	# 先細りの幅。中ほどの幅は、3 セグメントの時の 1/3 (0.44)・2/3 (0.30) の幅の平均に近い値にし、
	# 長さの 50% での太さを前の形と揃えた
	var w0: float = HAIR_BASE_WIDTH_M * 0.5
	var w1: float = HAIR_BASE_WIDTH_M * 0.38

	var right0: Vector3 = (p1 - p0).cross(Vector3.UP).normalized()
	var right1: Vector3 = (p2 - p0).cross(Vector3.UP).normalized()

	var vertices: PackedVector3Array = PackedVector3Array([
		p0 - right0 * w0,
		p0 + right0 * w0,
		p1 - right1 * w1,
		p1 + right1 * w1,
		p2,
	])
	var indices: PackedInt32Array = PackedInt32Array([
		0, 1, 2,
		1, 3, 2,
		2, 3, 4,
	])
	return _mesh_from(vertices, indices, PackedVector2Array())


## 根元から先端へ segments 本の線分でつないだ中心線に沿って先細りの帯を張った毛のメッシュを作る。
## 中心線は、x = 0 から横へ sway (m) の弧 (wave が 0) か、BOX_CENTER_X を中心に振れ幅 sway の S 字の波
## (wave が 1 で 1 往復) を描き、高さ lift (m) の山なりに浮く。
## 根元の半幅は half_width (m) で、先端は 1 点に細る。頂点は segments × 2 + 1、三角形は segments × 2 − 1
static func _ribbon(
	segments: int, sway: float, lift: float, wave: float, half_width: float
) -> ArrayMesh:
	var centers: PackedVector3Array = PackedVector3Array()
	for i: int in range(segments + 1):
		var t: float = float(i) / segments
		# 横の振れは、弧なら先端の手前 (長さの 90%) で戻り切らず、先がわずかに外を向く寝た毛の形にする
		centers.append(Vector3(
			sway * sin(PI * t * 0.9) if wave == 0.0
			else BOX_CENTER_X + sway * sin(TAU * wave * t),
			lift * sin(PI * t),
			RIBBON_START_Z + (HAIR_LENGTH_M - RIBBON_START_Z) * t,
		))
	var vertices: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in range(segments):
		var along: Vector3 = centers[i + 1] - centers[maxi(i - 1, 0)]
		var right: Vector3 = Vector3(along.x, 0.0, along.z).cross(Vector3.UP).normalized()
		# 根元から先端の手前の点までで幅を 85% 細らせ、先端の 1 点へつなぐ (generate_fur_textures.py の毛の絵と同じ細り方)
		var width: float = half_width * (1.0 - 0.85 * float(i) / segments)
		vertices.append(centers[i] - right * width)
		vertices.append(centers[i] + right * width)
		if i > 0:
			var a: int = (i - 1) * 2
			indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	vertices.append(centers[segments])
	var last: int = (segments - 1) * 2
	indices.append_array([last, last + 1, last + 2])
	return _mesh_from(vertices, indices, PackedVector2Array())


## ふわっとした毛束の 1 本: 細い毛を扇形に描いた絵 (hair_wisp_card.png) を貼る 4 頂点・2 三角形の板。
## 絵の下端 (根元) を床に付け、上端 (先端) を WISP_TIP_HEIGHT_M 浮かせる
static func _wisp_card() -> ArrayMesh:
	var x0: float = BOX_CENTER_X - WISP_HALF_WIDTH_M
	var x1: float = BOX_CENTER_X + WISP_HALF_WIDTH_M
	var vertices: PackedVector3Array = PackedVector3Array([
		Vector3(x0, 0.0, RIBBON_START_Z),
		Vector3(x1, 0.0, RIBBON_START_Z),
		Vector3(x0, WISP_TIP_HEIGHT_M, HAIR_LENGTH_M),
		Vector3(x1, WISP_TIP_HEIGHT_M, HAIR_LENGTH_M),
	])
	var uvs: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0),
	])
	var indices: PackedInt32Array = PackedInt32Array([0, 1, 2, 1, 3, 2])
	return _mesh_from(vertices, indices, uvs)


## 頂点・三角形の番号・UV (空なら付けない) から、今までの見た目と同じく法線をすべて真上にした 1 サーフェスのメッシュを作る
static func _mesh_from(
	vertices: PackedVector3Array, indices: PackedInt32Array, uvs: PackedVector2Array
) -> ArrayMesh:
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
