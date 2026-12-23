extends RefCounted
## 猫の毛の見た目 (毛 1 本の形と素材、床に積もった毛の山の絵) の定義。数本の細い毛を描いた透明な板を 1 本の毛束として
## 並べ、床の山にはごく細い毛をぼかして重ねた絵を貼る (ふわっとした毛束。owner の決定 2026-12-05)。
## 屋敷の毛 (HairField)・床の毛の山 (FloorFur)・描き方の比較 (ComparisonField)・拾った毛の表示 (HandController) が使う。

## 1 本の毛の基準長 (m。猫の一般的な抜け毛 4〜5 cm を写実寄りスケールで再現)
const HAIR_LENGTH_M: float = 0.048
## 毛束の根元の z (m)。毛束の板の根元をわずかに先から始める
const CARD_START_Z: float = 0.0006
## 毛束の 1 枚の板の半幅 (m)。長さの 3 分の 1 の幅で、弓なりに曲がった毛束の絵が収まり、まっすぐな線に見えない幅 (issue #201)
const CARD_HALF_WIDTH_M: float = 0.008
## 毛束の板の中心の x (m)
const CARD_CENTER_X: float = 0.0031
## 毛束の先端の高さ (m)。根元を床に付け、先を少し浮かせて空気を含んで見せる
const CARD_TIP_HEIGHT_M: float = 0.004


## 1 本の毛束: 弓なりの細い毛を束ねた絵 (hair_wisp_card.png) を貼る 4 頂点・2 三角形の板。
## 絵の下端 (根元) を床に付け、上端 (先端) を CARD_TIP_HEIGHT_M 浮かせる。法線はすべて真上にし、
## どの向きから見ても同じ明るさに見せる
static func build_mesh() -> ArrayMesh:
	var x0: float = CARD_CENTER_X - CARD_HALF_WIDTH_M
	var x1: float = CARD_CENTER_X + CARD_HALF_WIDTH_M
	var vertices: PackedVector3Array = PackedVector3Array([
		Vector3(x0, 0.0, CARD_START_Z),
		Vector3(x1, 0.0, CARD_START_Z),
		Vector3(x0, CARD_TIP_HEIGHT_M, HAIR_LENGTH_M),
		Vector3(x1, CARD_TIP_HEIGHT_M, HAIR_LENGTH_M),
	])
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
		Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0),
	])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2])
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 毛束の素材。MultiMesh の 1 本ごとの色 (拾った毛の表示では albedo_color) を色に使う両面の素材
static func build_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.metallic = 0.0
	# 細い毛は光を透かして縁が明るく見えるため、縁を明るくして柔らかさを出し、艶を少し上げる。
	# rim 0.5 は Godot の既定 1.0 の半分で、縁の光で毛の色が白く飛ばないよう抑えた。rim_tint 0.6 は既定 0.5 より
	# 縁の光を毛の色に寄せる側。どちらも仮の値で、CI の撮影で白飛びが無いことを見た (値を振って比べてはいない)
	material.roughness = 0.6
	material.rim_enabled = true
	material.rim = 0.5
	material.rim_tint = 0.6
	material.albedo_texture = preload("res://assets/textures/hair_wisp_card.png")
	# 毛の無い透明な所を、画素ごとに乱数の閾値で抜く。決まった閾値で抜く方式 (alpha scissor 0.35) では、遠くで
	# 縮小した絵の細い毛の不透明度が閾値を下回り、ソファの座面の毛がほぼ消えた (余った Mac の hairbench で、
	# 座面の毛の画素の割合が 0.079。ほかの見た目は 0.42 以上)。乱数の閾値なら、縮小で薄まった分だけ点の密度が
	# 下がり、遠くでも毛が残る
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


## 屋敷の表面、そこから道具に移った毛、逃げた猫の毛の跡に共通の透け方と縁の光。
static func build_mansion_material() -> StandardMaterial3D:
	var material := build_material()
	# 窓下では縮小した毛束を画素ごとに抜くと点だけが残る。屋敷に置く毛は床と混ぜて毛先まで線をつなぎ、
	# 縁の光を毛色に寄せて、黒や三毛が木目の反射と同じ白に見えるのを抑える。
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.rim = 0.25
	material.rim_tint = 0.8
	return material


## 床に積もった毛の山の絵
static func floor_texture() -> Texture2D:
	return preload("res://assets/textures/floor_fur_wisp.png")
