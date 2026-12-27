class_name FloorFur
extends MeshInstance3D
## 床に埋もれた毛をひとつの層の面で描く。表面に見える 1 本の配置と照準にも同じ三角形の高さを使う。
## 層は上から降り積もった形にし、物の無い所と低い物 (敷物・スーツ掛けの台) の上は平らな層の厚み LAYER_HEIGHT_M に
## 吹きだまりの倍率 (FloorDrift。壁際・家具の脇で厚く、扉の通り道で薄い。issue #135) を掛け、高い物の下は 0 にする。
## 下に物の無い盛り上がりは、上限まで積もった床にわざと置く毛の山 (FloorMounds。issue #146) だけにする。
## 格子の頂点ごとの縦の列に、その頂点の高さの体積の分の毛が積もっているものとし、描いている毛を 1 本取るとその列の高さを
## 1 本分の体積だけ下げ、列の上から何本目かと水平位置から決まる下の毛を取った所のすぐ脇に出す (issue #136)。
## まとめて取った毛は、厚い所も薄い所も同じ厚みだけ層の上から剥がす。薄い所 (通り道・模様の薄い所) から床板が見え始め、
## 壁際の吹きだまりが最後まで残るため、取った量が床板の見える広さに出る (issue #237)。

## 猫の毛の見た目 (床の毛の山の絵)
const HairLook := preload("res://scripts/hair_look.gd")

## 房の輪郭と家具の縁を表せる格子の間隔 (m)。1 辺 6 m の部屋で約 3,600 頂点。
const SPACING: float = 0.1
## 傾きは格子間隔の 1 割だけ横の高さで測る。根元を更新する範囲にもこの分を含める。
const SLOPE_SAMPLE_M: float = SPACING * 0.1
## 積もった毛の、物の無い所の平らな層の厚み (m)。床に置くスーツ掛けの台 (0.04 m) と敷物を埋める。
## 屋敷全体で同じ厚みにし、部屋の床と扉の開口の床の継ぎ目に段を作らない。吹きだまりはこれに FloorDrift の倍率を掛ける
const LAYER_HEIGHT_M: float = 0.08
## 1 m² にこの本数が埋もれているとき、層が LAYER_HEIGHT_M の厚みになる (これより少ない床は本数の割合で薄くする)
const FULL_DENSITY: float = 14000.0
## 埋もれた毛を取った (範囲にかける道具・掃除ロボットが描いている毛で足りない分を取った) 体積を、まず半径 60 cm の房に
## 配る (1 か所でまとめて取るため、1 列に寄せると細い穴が並ぶ)。描いている毛を 1 本取った体積は取った位置の列 (半径 0)
## から引き、列が空になってから外へ広げる (issue #136)
const PICK_RADIUS_CELLS: int = 6
## 描いている毛を取った後に、真下に埋もれていた毛を出す、取った根元からの水平の距離の上限 (m)。issue #136 の完了条件
## 「取った位置から水平に 5 cm 以内」に、層の範囲へ収める丸めの分の余裕を残した
const REVEAL_MAX_M: float = 0.045
## 出す毛の根元を取った根元から離す、水平の距離の下限 (m)。同じ所にすぐ次の毛が出ると、取れなかったように見えるため、
## 毛の太さ (数 mm) より十分に離す
const REVEAL_MIN_M: float = 0.015
## 出す場所が物の下・層の無い所に当たった時に、同じ乱数の列で選び直す回数
const REVEAL_RETRY_LIMIT: int = 8
## 掘り切って高さが 0 になった頂点を床板より下へ沈める深さ (m)。0 の頂点を床板のすぐ下に置くと、まわりの頂点との
## 三角形が床板の上に残って床がほとんど見えないため、格子の半分の幅まで沈めて、空の列のまわりに床板を見せる
const EMPTY_SINK_M: float = SPACING * 0.5
## 層がこれより薄い所では、残りの厚みの割合だけ毛の間に床板を透かす (m)。層は不透明な面のため、透かさないと厚みが
## 1 mm でも床が毛で埋まって見える。最初の厚みがこれより薄い所は最初の厚みを使い、始めた時の床は透けない (issue #237)
const FULL_COVER_M: float = 0.03
## 取った後に列に残った体積を 0 とみなす、1 本分の体積に対する割合。1 本分ずつ引いた和と列の体積は浮動小数の丸めで
## わずかにずれ、取り切ったのに 0 にならず床が見えない列が残るため、1 本の 100 万分の 1 未満の残りは 0 にする
const EMPTY_EPSILON_HAIRS: float = 0.000001
## 頂点の高さを描き直す最小の変化 (m)。掃除ロボットが 1 本取った時に房の頂点が下がる量 (FULL_DENSITY の床で 0.02 mm ほど) では
## 描き直さず、溜まってから描く。手で 1 本取った列の変化 (FULL_DENSITY の床で 0.57 mm) より小さくし、取った跡はすぐ見せる。
## 毎秒の回収のたびに周りの毛を置き直すと、9,999,999 本の屋敷で画面が 1 秒ごとに止まるため (issue #201)
const REDRAW_STEP_M: float = 0.0001
## 1 フレームに層の高さへ反映する、取った所 (_cuts のキー) の数の上限。掘り切った列の多い床では 1 か所の配り直しに約 0.2 ms
## かかり (毛を 80% 取った既定の本数の玄関ホールで、370 か所に 61〜71 ms。GPU のある Mac の実測)、約 3 ms に収まる数 (issue #243)
const CUTS_PER_FRAME: int = 15
## 1 フレームに置き直す、描いている毛の本数の目安。この本数に達した区画で次のフレームへ回す。1 本の置き直しに約 9 μs かかり
## (同じ Mac で 41,730 本に 369 ms)、約 4 ms に収まる本数 (issue #243)
const REDRAPES_PER_FRAME: int = 400
## まとめて描き直す区画の 1 辺の頂点数。大きいと最後の区画で REDRAPES_PER_FRAME を大きく超え、小さいと区画の境目の毛を
## 何度も置き直す。4 (0.4 m) なら、既定の本数の玄関ホール (1 m2 に約 1,200 本) で 1 区画が約 300 本になる
const REDRAW_BLOCK: int = 4
## 回収位置を持たない、部屋全体にかかる道具を表す格子外の位置。
const WHOLE_FLOOR := Vector2i(-1, -1)
## 層の面の材質。頂点の色の不透明度 = 毛が床を覆う割合で、割合が減るほど絵の暗い所 (毛の間の奥) から抜いて床板を
## 見せ、明るい毛の線を最後まで残す。threshold は絵 (floor_fur_wisp.png) の明るさの分布の近似で、割合 0.5 で画素の
## 約半分が残る。粗い倍率の同じ絵で割合をずらし、縮小で線がつぶれる遠くでも縁をまばらにする
const SHADER_CODE: String = """
shader_type spatial;
uniform sampler2D strands : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 tint = texture(strands, UV).rgb;
	if (COLOR.a < 0.999) {
		float clump = pow(dot(texture(strands, UV * 0.23).rgb, vec3(0.299, 0.587, 0.114)), 0.4545);
		float cover = COLOR.a + (clump - 0.33) * 4.0 * COLOR.a * (1.0 - COLOR.a);
		float gap = 1.0 - clamp(cover, 0.0, 1.0);
		float threshold = 0.14 + 0.3 * gap + 0.18 * pow(gap, 4.0);
		float light = pow(dot(tint, vec3(0.299, 0.587, 0.114)), 0.4545);
		if (COLOR.a < 0.01 || light < threshold) {
			discard;
		}
	}
	ALBEDO = tint * COLOR.rgb;
	ROUGHNESS = 0.98;
}
"""

## 全部の床の層で使い回す材質。最初に使う時に 1 回だけ作る
static var _coat: ShaderMaterial = null
## 床を覆う格子の範囲と頂点数。
var _bounds: Rect2
var _grid: Vector2i
## 頂点の列に残っている毛の体積の高さと、毛が積もれる上限。小さな変化を丸めずに積算する。
var _heights: PackedFloat64Array
var _full_heights: PackedFloat64Array
## 描いている層の面の頂点の高さ (掘り切った頂点は -EMPTY_SINK_M)。照準・根元・足元はこの面を 0 以上で使い、
## 描いた面と毛の乗る面をそろえる
var _surface: PackedFloat64Array
## 頂点の高さ 1 m が山の体積に寄与する面積 (接する三角形の面積の各 1/3)。
var _areas: PackedFloat64Array
## 1 本分の体積 (m³)。初期の各三角形の底面積 × 3 頂点の平均高さを合計し、床の初期本数で割る。
var _volume_per_hair: float
## この床に最初に割り当てた、描く毛と埋もれた毛を合わせた本数。
var _initial_count: int
## 積もった毛の平らな層の厚み (m。build で屋敷全体の床の埋もれた本数の密度から決める)。物を層に埋めるかの判定に使う
var _thickness: float = 0.0
## 層の面と、層に埋もれた低い物の上面のいちばん高い所 (m。照準が層を探し始める高さ)
var _max_height: float = 0.0
## 層が覆う低い物 (敷物・床置きのスーツ掛けの台) の範囲 (HairField の除外範囲の形。人物の足元 "keep_clear" を除く)。
## 層がこの上面より薄くなった所では、1 本ずつの毛の根元と照準を物の上面に乗せ、物の中に沈めない (issue #141)
var _low_objects: Array = []
## まだ _heights に反映していない、同じ場所から取った体積を、取った順に並べたもの。要素の中は取った分 (正) か猫が落とした分
## (負) のどちらかだけで、キーは (列の x, 列の z, 配り始める半径の格子数)。部屋全体の道具は格子外の列を使う。
var _cuts: Array[Dictionary] = []
## _heights が変わり、まだ描き直しを調べていない区画 (頂点の番号を REDRAW_BLOCK で割った位置) の集合
var _stale_blocks: Dictionary[Vector2i, bool] = {}
## この層の床の毛 (HairField の _buckets の要素)。残りの反映を次のフレームの _process で続けるために持ち、change_count が入れる
var _bucket: Dictionary = {}
## 描いている毛を取った列ごとの、取った本数 (列の上から何本目まで出したか)。取った列の分だけ持ち、毛の総本数に比例しない
var _dug: Dictionary[Vector2i, int] = {}
## 下の毛の位置と大きさを決める乱数の種 (屋敷の配置の種。HairField の "layer_seed")
var _seed: int = 0
## _cuts の最後の要素が、取った分 (true) か猫が落とした分か。回収と補充の順序を保つ。
var _removing: bool
var _remaining_after_cuts: int
## 頂点番号を高さの格子とそろえ、山肌を変えるときも同じ UV と三角形を使う。
var _arrays: Array = []


## 山の上では毛の根元を山肌に乗せて傾ける。層に埋もれた低い物の上で層が上面より薄い所は、物の上面に乗せる。
## ほかの面の毛はそのまま返す。
static func drape(strand: Transform3D, fur: FloorFur) -> Transform3D:
	if fur == null or not fur.visible:
		return strand
	var h: float = fur._rest_height(Vector2(strand.origin.x, strand.origin.z), fur._surface)
	if h <= 0:
		return strand
	strand.basis = fur._slope_at(strand.origin, h, fur._surface) * strand.basis
	strand.origin.y += h
	return strand


## 露出している山肌の高さの差から、水平な床の法線を山の法線へ向ける回転を返す。height は _rest_height の値で、層より
## 高い (層に埋もれた物の上面に乗っている) 所は物の平らな上面に沿わせて傾けない
func _slope_at(point: Vector3, height: float, heights: PackedFloat64Array) -> Basis:
	var p: Vector2 = Vector2(point.x, point.z)
	if height <= 0.0 or height > _surface_height(p, heights):
		return Basis.IDENTITY
	var step: float = SLOPE_SAMPLE_M
	var dx: float = _surface_height(p + Vector2.RIGHT * step, heights) - height
	var dz: float = _surface_height(p + Vector2.DOWN * step, heights) - height
	return Basis(Quaternion(Vector3.UP, Vector3(-dx, step, -dz).normalized()))


## 床の上の物の範囲 footprint (HairField の除外範囲の形) を層が覆うか。物の高さ "height" が層の厚みより低い物
## (敷物・床置きのスーツ掛けの台) は層に埋もれ、その上にも層と 1 本ずつの毛が積もる。build の後に使う
func covers(footprint: Dictionary) -> bool:
	return float(footprint.get("height", INF)) < _thickness


## 層が覆う低い物の範囲 (_low_objects)。build の後に使う
func low_objects() -> Array:
	return _low_objects


## 水平な床に残っている、1 本ずつは描かない毛の層を作る。spec["exclusions"] の各範囲の "height" (床の上の物の高さ) が
## 層より低い所は層が物を埋め、高い所は、縁から格子 1 つ分の内側 (物の足元の縁を埋める) より奥を 0 にする。
## 脚の間が開いた物 ("open_under") の下は 0 にしない
func build(spec: Dictionary, initial: int, initial_buried: int, remaining: int) -> void:
	var frame: Transform3D = spec["transform"]
	var corner: Vector2 = spec["rect_min"] + Vector2(frame.origin.x, frame.origin.z)
	_bounds = Rect2(corner, spec["rect_max"] - spec["rect_min"])
	_grid = Vector2i((_bounds.size / SPACING).ceil()) + Vector2i.ONE
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var noise: FastNoiseLite = FastNoiseLite.new()
	# 毛並みの向きと色の濃淡の模様 (高さには使わない)。ソファ幅ほどの間隔でまだらにする
	noise.frequency = 0.58
	noise.fractal_octaves = 2
	_initial_count = initial
	_seed = spec.get("layer_seed", 0)
	_heights.resize(_grid.x * _grid.y)
	_full_heights.resize(_heights.size())
	_surface.resize(_heights.size())
	_areas.resize(_heights.size())
	# 埋もれた本数が少ない床は薄くし、層が床板の下に隠れる。密度は屋敷全体の床の値 (HairField の layer_density) を使い、
	# 部屋の床と扉の開口の床で同じ厚みにして継ぎ目に段を作らない。無い時 (単体の検証) は面の密度
	var buried_density: float = spec.get("layer_density", initial_buried / _bounds.get_area())
	var density: float = minf(1.0, buried_density / FULL_DENSITY)
	var thickness: float = snappedf(density * LAYER_HEIGHT_M, 0.01)
	_thickness = thickness
	_low_objects = (spec.get("layer_exclusions", spec["exclusions"]) as Array).filter(
		func(footprint: Dictionary) -> bool:
			return not footprint.get("keep_clear", false) and covers(footprint)
	)
	for footprint: Dictionary in _low_objects:
		_max_height = maxf(_max_height, float(footprint["height"]))
	for z: int in range(_grid.y):
		for x: int in range(_grid.x):
			var uv: Vector2 = Vector2(x, z) / Vector2(_grid - Vector2i.ONE)
			var p: Vector2 = _bounds.position + uv * _bounds.size
			var relief: float = noise.get_noise_2dv(p)
			var drift: FloorDrift = spec.get("drift")
			var h: float = thickness * (1.0 if drift == null else drift.shape_at(p))
			for footprint: Dictionary in spec.get("layer_exclusions", spec["exclusions"]):
				# 脚の間が開いた物 (机) の下は 0 にせず、吹きだまり (FloorDrift) が奥ほど薄くした厚みにする (issue #140)
				if covers(footprint) or footprint.get("open_under", false):
					continue
				var local: Vector3 = footprint["inverse"] * Vector3(p.x, frame.origin.y, p.y)
				var inside: Vector2 = (footprint["half"] as Vector2) - Vector2(absf(local.x), absf(local.z))
				if minf(inside.x, inside.y) > SPACING:
					h = 0.0
			var index: int = z * _grid.x + x
			_full_heights[index] = h
			_max_height = maxf(_max_height, h)
			# 束ごとに毛並みの向きと色が少しずつ違う。隣り合う頂点の UV はつながったままにする。
			uvs.append(p * 1.5 + Vector2(relief, noise.get_noise_2dv(p + Vector2(7, 9))) * 0.06)
			var shade: float = clampf(0.83 + relief * 0.32, 0.65, 1.0)
			colors.append(Color(shade, shade, shade, 1))
			vertices.append(Vector3(p.x, h, p.y))
	var vertex_area: float = _bounds.get_area() / ((_grid.x - 1) * (_grid.y - 1) * 6.0)
	for z: int in range(_grid.y - 1):
		for x: int in range(_grid.x - 1):
			var i: int = z * _grid.x + x
			for idx: int in [i, i + 1, i + _grid.x, i + 1, i + _grid.x + 1, i + _grid.x]:
				indices.append(idx)
				_areas[idx] += vertex_area
				_volume_per_hair += _full_heights[idx] * vertex_area / initial
	_heights = _full_heights.duplicate()
	# 再開時は、減った本数の体積を部屋全体から剥がして復元する
	var gone: int = initial - clampi(remaining, 0, initial)
	var grid_rect := Rect2i(Vector2i.ZERO, _grid)
	if gone > 0:
		_distribute_volume(gone * _volume_per_hair, WHOLE_FLOOR, 0, grid_rect, true)
	for i: int in range(_heights.size()):
		_surface[i] = _drawn_height(i)
	_arrays.resize(Mesh.ARRAY_MAX)
	_arrays[Mesh.ARRAY_VERTEX] = vertices
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	_arrays[Mesh.ARRAY_NORMAL] = normals
	_arrays[Mesh.ARRAY_TEX_UV] = uvs
	_arrays[Mesh.ARRAY_COLOR] = colors
	_arrays[Mesh.ARRAY_INDEX] = indices
	_update_vertices(grid_rect)
	_commit_mesh()
	material_override = _coat_material()
	visible = remaining > 0 and _volume_per_hair > 0.0


## 床の層の面の材質
static func _coat_material() -> ShaderMaterial:
	if _coat == null:
		var shader: Shader = Shader.new()
		shader.code = SHADER_CODE
		_coat = ShaderMaterial.new()
		_coat.shader = shader
		_coat.set_shader_parameter("strands", HairLook.floor_texture())
	return _coat


## point (ワールド座標) の真上の列 (いちばん近い格子の頂点)。
func column_at(point: Vector3) -> Vector2i:
	var uv := (Vector2(point.x, point.z) - _bounds.position) / _bounds.size
	return Vector2i((uv * Vector2(_grid - Vector2i.ONE)).round()).clamp(
		Vector2i.ZERO, _grid - Vector2i.ONE)


## 列 column の上から depth 本目 (0 始まり) の毛の位置・向き・大きさ・色を決める乱数。同じ種・列・深さからは同じ列の
## 乱数になり、ほかの場所で取った順番に左右されない
func strand_rng(column: Vector2i, depth: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, column.x, column.y, depth])
	return rng


## point で取った毛の真下の毛を出すために、その列の次の深さの乱数を返し、列の取った本数を 1 進める
func take_strand_rng(point: Vector3) -> RandomNumberGenerator:
	var column: Vector2i = column_at(point)
	var depth: int = _dug.get(column, 0)
	_dug[column] = depth + 1
	return strand_rng(column, depth)


## point で取った毛の真下に埋もれていた毛を、取った根元から水平に REVEAL_MIN_M〜REVEAL_MAX_M 離れた所に置いた姿勢を返す。
## basis は面の局所座標の向きと大きさ、lift は面から根元を持ち上げる高さで、rng は take_strand_rng の乱数。物の下と
## 層の無い所・今取った 1 本で空になる列は選び直し、見つからなければ origin が Vector3.INF の姿勢を返す (呼ぶ側は
## 層の無い所と同じに表面のどこかへ出す)。高さは今の層の面に乗せる
func reveal(
	spec: Dictionary, point: Vector3, basis: Basis, lift: float, rng: RandomNumberGenerator
) -> Transform3D:
	var frame: Transform3D = spec["transform"]
	var center: Vector3 = frame.affine_inverse() * point
	center.y = lift
	var root_column: Vector2i = column_at(point)
	for _attempt: int in range(REVEAL_RETRY_LIMIT):
		var angle: float = rng.randf_range(0.0, TAU)
		var distance: float = rng.randf_range(REVEAL_MIN_M, REVEAL_MAX_M)
		var local: Vector3 = center + Vector3(cos(angle), 0.0, sin(angle)) * distance
		local.x = clampf(local.x, spec["rect_min"].x, spec["rect_max"].x)
		local.z = clampf(local.z, spec["rect_min"].y, spec["rect_max"].y)
		var candidate: Transform3D = frame * Transform3D(basis, local)
		# 面の端で範囲に収めると取った根元に近づくため、収めた後の水平の距離で下限を確かめる
		var moved: float = Vector2(local.x - center.x, local.z - center.z).length()
		if (
			moved >= REVEAL_MIN_M
			and height_at(candidate.origin) > 0.0
			and _left_after_cuts(column_at(candidate.origin), root_column)
				> _volume_per_hair * EMPTY_EPSILON_HAIRS
			and not LooseHairPiles.is_excluded(candidate.origin, spec["exclusions"])
		):
			return drape(candidate, self)
	return Transform3D(basis, Vector3.INF)


## 列 column に、これから引く体積 (_cuts の半径 0 の分) と、取った列 taken_column なら今取った 1 本の体積を引いた後に
## 残る体積。高さは _cuts を反映するまで下がらないため、今取った 1 本で空になる列に真下の毛を出さないよう、引いた後で確かめる
func _left_after_cuts(column: Vector2i, taken_column: Vector2i) -> float:
	var i: int = column.y * _grid.x + column.x
	var left: float = _heights[i] * _areas[i]
	for cuts: Dictionary in _cuts:
		left -= cuts.get(Vector3i(column.x, column.y, 0), 0.0)
	return left - (_volume_per_hair if column == taken_column else 0.0)


## 実際に床から減った本数を 1 回だけ山へ反映する。猫の落とした毛は負の本数で同じ体積を戻す。
## dig は描いている毛を 1 本取った時で、取った位置の列から引く (ほかは半径 PICK_RADIUS_CELLS の房に配る)。
func change_count(
	point: Vector3, removed: int, remaining: int, bucket: Dictionary, dig: bool = false
) -> void:
	var represented: int = mini(remaining + removed, _initial_count) - mini(remaining, _initial_count)
	if represented == 0 or _volume_per_hair == 0.0:
		return
	_bucket = bucket
	set_process(true)
	if _cuts.is_empty() or _removing != (represented > 0):
		_cuts.append({})
	_removing = represented > 0
	_remaining_after_cuts = remaining
	var cell: Vector2i = column_at(point) if point.is_finite() else WHOLE_FLOOR
	var key := Vector3i(cell.x, cell.y, 0 if dig and _removing else PICK_RADIUS_CELLS)
	_cuts[-1][key] = _cuts[-1].get(key, 0.0) + represented * _volume_per_hair


## 取った分をすべて層の高さに反映し、描いた面と毛をその高さに置き直し終えているか
func is_settled() -> bool:
	return _cuts.is_empty() and _stale_blocks.is_empty()


## _process を持つノードは tree に入ると毎フレーム動き始めるため、反映する分が無ければ止めておく
func _ready() -> void:
	set_process(not is_settled())


## 取った分をフレームごとに反映する。残りがある間だけ動く
func _process(_delta: float) -> void:
	_apply_cuts()


## 取った分を 1 フレーム分だけ層と毛に反映し、残りがあれば次のフレームの _process に続ける。部屋全体の道具が 1 度に
## 数百か所から取ると、まとめて反映する間に画面が約 0.4 秒止まるため (issue #243)。毛が無くなった床は 1 度に反映する。
func _apply_cuts() -> void:
	if is_settled():
		return
	visible = _remaining_after_cuts > 0
	if visible:
		for _i: int in range(CUTS_PER_FRAME):
			if _cuts.is_empty():
				break
			_apply_next_cut()
	else:
		_cuts.clear()
		_heights.fill(0.0)
		_mark_stale(Rect2i(Vector2i.ZERO, _grid))
	_redraw_stale()
	set_process(not is_settled())


## いちばん古い 1 か所の体積を層の高さに反映する。房が空になったら対象を広げ、他の房へ残りを配る。上限と床の間で体積を
## 過不足なく動かす。
func _apply_next_cut() -> void:
	var key: Vector3i = _cuts[0].keys()[0]
	var volume: float = _cuts[0][key]
	_cuts[0].erase(key)
	if _cuts[0].is_empty():
		_cuts.remove_at(0)
	var grid_rect := Rect2i(Vector2i.ZERO, _grid)
	var center := Vector2i(key.x, key.y)
	var radius: int = key.z
	while absf(volume) > 0.0:
		var area := grid_rect
		if center != WHOLE_FLOOR:
			area = Rect2i(center, Vector2i.ONE).grow(radius).intersection(grid_rect)
		_mark_stale(area)
		var whole: bool = area == grid_rect
		volume = _distribute_volume(volume, center, radius, area, whole)
		if whole:
			break
		radius = maxi(1, radius * 2)


## 頂点の範囲 area にかかる区画を、描き直しを調べる区画に加える
func _mark_stale(area: Rect2i) -> void:
	var first: Vector2i = area.position / REDRAW_BLOCK
	var last: Vector2i = (area.end - Vector2i.ONE) / REDRAW_BLOCK
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			_stale_blocks[Vector2i(x, z)] = true


## _stale_blocks の区画を古い順に描き直し、置き直した毛が REDRAPES_PER_FRAME 本に達したら残りを次に回す。描いた面と、
## その上の毛・照準は区画ごとに同じ高さで切り替わる
func _redraw_stale() -> void:
	var redraped: int = 0
	var redrawn: bool = false
	for block: Vector2i in _stale_blocks.keys():
		if redraped >= REDRAPES_PER_FRAME:
			break
		_stale_blocks.erase(block)
		var old_surface := _surface.duplicate()
		var changed: Rect2i = _lower_surface(block)
		if changed.has_area():
			redrawn = true
			_update_vertices(changed.grow(1).intersection(Rect2i(Vector2i.ZERO, _grid)))
			redraped += _redrape(old_surface, changed)
	if redrawn:
		_commit_mesh()


## 区画 block の頂点のうち、描いた高さが REDRAW_STEP_M 以上ずれたものを今の高さにし、変えた頂点を囲む範囲を返す
func _lower_surface(block: Vector2i) -> Rect2i:
	var changed := Rect2i()
	var area: Rect2i = Rect2i(block * REDRAW_BLOCK, Vector2i.ONE * REDRAW_BLOCK).intersection(
		Rect2i(Vector2i.ZERO, _grid))
	for z: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var i: int = z * _grid.x + x
			var height: float = _drawn_height(i)
			if absf(height - _surface[i]) < REDRAW_STEP_M:
				continue
			_surface[i] = height
			var vertex := Rect2i(x, z, 1, 1)
			changed = changed.merge(vertex) if changed.has_area() else vertex
	return changed


## 中心ほど大きい重みで体積を配る。取る時は重みに比例する厚みを上から剥がし、戻す時は上限までの空きに比例して積む。
## 半径 0 は中心の列だけから引く。配り切れなかった体積だけ返す。
func _distribute_volume(
	volume: float, center: Vector2i, radius: int, area: Rect2i, whole: bool
) -> float:
	var columns := PackedInt32Array()
	var weights := PackedFloat64Array()
	for z: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var weight: float = 1.0
			if not whole and radius > 0:
				weight -= smoothstep(0.0, radius, Vector2(center).distance_to(Vector2(x, z)))
			var i: int = z * _grid.x + x
			if weight > 0.0 and (volume < 0.0 or _heights[i] > 0.0):
				columns.append(i)
				weights.append(weight)
	return _peel(volume, columns, weights) if volume > 0.0 else _pile(volume, columns, weights)


## 列 columns の上から、weights に比例する厚みを体積 volume になるまで剥がす。剥がす厚みより薄い列は空にし、足りない分を
## 残りの列から剥がし直す。取り切れなかった体積を返す
func _peel(volume: float, columns: PackedInt32Array, weights: PackedFloat64Array) -> float:
	while not columns.is_empty():
		var spread: float = 0.0
		for n: int in range(columns.size()):
			spread += weights[n] * _areas[columns[n]]
		var depth: float = volume / spread
		var thick := PackedInt32Array()
		var thick_weights := PackedFloat64Array()
		for n: int in range(columns.size()):
			var i: int = columns[n]
			if _heights[i] > depth * weights[n]:
				thick.append(i)
				thick_weights.append(weights[n])
			else:
				volume -= _heights[i] * _areas[i]
				_heights[i] = 0.0
		if thick.size() == columns.size():
			for n: int in range(columns.size()):
				var i: int = columns[n]
				_heights[i] -= depth * weights[n]
				if _heights[i] * _areas[i] < _volume_per_hair * EMPTY_EPSILON_HAIRS:
					_heights[i] = 0.0
			return 0.0
		columns = thick
		weights = thick_weights
	return maxf(0.0, volume)


## 列 columns に、上限までの空きと weights の積に比例して体積 volume (負) を積む。積み切れなかった体積 (負) を返す
func _pile(volume: float, columns: PackedInt32Array, weights: PackedFloat64Array) -> float:
	var capacity: float = 0.0
	for n: int in range(columns.size()):
		var i: int = columns[n]
		capacity += (_full_heights[i] - _heights[i]) * weights[n] * _areas[i]
	if capacity <= 0.0:
		return volume
	var fraction: float = minf(1.0, -volume / capacity)
	for n: int in range(columns.size()):
		var i: int = columns[n]
		_heights[i] += (_full_heights[i] - _heights[i]) * weights[n] * fraction
	return minf(0.0, volume + capacity)


## 頂点 i の辺りで毛が床を覆う割合 (0〜1)。高い物の下 (毛の積もらない頂点) は物の足元の縁を透かさないよう 1
func _cover(i: int) -> float:
	if _full_heights[i] <= 0.0:
		return 1.0
	return clampf(_heights[i] / minf(FULL_COVER_M, _full_heights[i]), 0.0, 1.0)


## 頂点 i を描く高さ。高さ 0 の三角形は床板の裏に置き、同じ面でのちらつきを防ぐ。掘り切った所は沈めて床板を見せる
func _drawn_height(i: int) -> float:
	if _heights[i] > 0.0:
		return _heights[i]
	return -EMPTY_SINK_M if _full_heights[i] > 0.0 else -0.0001


## 格子の変更範囲の頂点と法線を _surface に、覆う割合を残りの厚みに合わせる。描く面には _commit_mesh で出す。
func _update_vertices(dirty: Rect2i) -> void:
	var step: Vector2 = _bounds.size / Vector2(_grid - Vector2i.ONE)
	var vertices: PackedVector3Array = _arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = _arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = _arrays[Mesh.ARRAY_COLOR]
	for z: int in range(dirty.position.y, dirty.end.y):
		for x: int in range(dirty.position.x, dirty.end.x):
			var i: int = z * _grid.x + x
			vertices[i].y = _surface[i]
			colors[i].a = _cover(i)
	# 法線は描いた面 (掘り切って沈めた頂点を含む) の傾きからとる。隣の頂点を先に描き直してから計る
	for z: int in range(dirty.position.y, dirty.end.y):
		for x: int in range(dirty.position.x, dirty.end.x):
			var i: int = z * _grid.x + x
			var dx: float = _surface[z * _grid.x + mini(x + 1, _grid.x - 1)]
			dx -= _surface[z * _grid.x + maxi(x - 1, 0)]
			var dz: float = _surface[mini(z + 1, _grid.y - 1) * _grid.x + x]
			dz -= _surface[maxi(z - 1, 0) * _grid.x + x]
			normals[i] = Vector3(-dx / (2.0 * step.x), 1.0, -dz / (2.0 * step.y)).normalized()
	_arrays[Mesh.ARRAY_VERTEX] = vertices
	_arrays[Mesh.ARRAY_NORMAL] = normals
	_arrays[Mesh.ARRAY_COLOR] = colors


## _arrays の頂点を、UV・面のつながりを保って描く面に出す
func _commit_mesh() -> void:
	var changed := ArrayMesh.new()
	changed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)
	mesh = changed


## 高さの変わった頂点の範囲 changed の周りに乗っている根元を、新しい山肌へ移し、調べた本数を返す。
func _redrape(old_surface: PackedFloat64Array, changed: Rect2i) -> int:
	var transforms: Array[Transform3D] = _bucket["transforms"]
	var strands: MultiMesh = _bucket["multimesh"]
	var step: Vector2 = _bounds.size / Vector2(_grid - Vector2i.ONE)
	# 高さの変わる根元は頂点の隣の格子まで。傾きは SLOPE_SAMPLE_M 先の高さで測るため、その分も広げる
	var area: Rect2 = Rect2(
		_bounds.position + Vector2(changed.position) * step, Vector2(changed.size - Vector2i.ONE) * step
	).grow(SPACING + SLOPE_SAMPLE_M)
	var examined: int = 0
	for slot: int in (_bucket["nearby"] as HairNearby).slots_in(area):
		var strand: Transform3D = transforms[slot]
		var p := Vector2(strand.origin.x, strand.origin.z)
		if not area.has_point(p):
			continue
		examined += 1
		var old_height: float = _rest_height(p, old_surface)
		var new_height: float = _rest_height(p, _surface)
		if old_height == 0.0 and new_height == 0.0:
			continue
		var old_slope: Basis = _slope_at(strand.origin, old_height, old_surface)
		var new_slope: Basis = _slope_at(strand.origin, new_height, _surface)
		if old_height == new_height and old_slope.is_equal_approx(new_slope):
			continue
		strand.basis = new_slope * old_slope.transposed() * strand.basis
		strand.origin.y += new_height - old_height
		transforms[slot] = strand
		strands.set_instance_transform(slot, strand)
	return examined


## 上から見た範囲 area (XZ) に、縁が接する所も含めて層が掛かるか
func overlaps(area: Rect2) -> bool:
	return _bounds.intersects(area, true)


## 指でつまむ毛を床から持ち上げる高さ (m)。描いている層の面の高さで、層が床に埋まった所・掘り切って床板が見える所は 0。
func height_at(point: Vector3) -> float:
	return _surface_height(Vector2(point.x, point.z), _surface)


## point から縦横 reach (m) 以内にある層の面の、いちばん高い所の高さ (m)。層の無い所・床に埋まった所は 0。
## 範囲の縁にかかる格子は頂点ごと含めるため、範囲の外の格子 1 つ分までの高い所を返すことがある
func highest_within(point: Vector3, reach: float) -> float:
	var center: Vector2 = (Vector2(point.x, point.z) - _bounds.position) / _bounds.size
	var spread: Vector2 = Vector2.ONE * reach / _bounds.size
	var cells: Vector2 = Vector2(_grid - Vector2i.ONE)
	var first: Vector2i = Vector2i(((center - spread) * cells).floor()).maxi(0)
	var last: Vector2i = Vector2i(((center + spread) * cells).ceil()).min(_grid - Vector2i.ONE)
	var height: float = 0.0
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			height = maxf(height, _surface[z * _grid.x + x])
	return height


## 1 本ずつの毛の根元と照準が乗る、p の真上の高さ。層の面 (頂点の高さ surface) と、層に埋もれた低い物の上面の高い方
func _rest_height(p: Vector2, surface: PackedFloat64Array) -> float:
	var object_top: float = LooseHairPiles.covered_height(Vector3(p.x, 0.0, p.y), _low_objects)
	return maxf(_surface_height(p, surface), object_top)


## 層の面の頂点の高さ surface を p で内挿した、床板より上の高さ (床板より下に沈めた所は 0)
func _surface_height(p: Vector2, surface: PackedFloat64Array) -> float:
	return maxf(0.0, _sample(p, surface))


## 床への光線が最初に山 (層に埋もれた低い物の上面より薄い所は物の上面) に当たる距離。格子間隔の半分ずつ進み、交点を
## 二分探索する。
func hit_distance(from: Vector3, dir: Vector3, limit: float, floor_distance: float) -> float:
	var first: float = maxf(0.0, (_max_height - from.y) / dir.y)
	var last: float = minf(limit, floor_distance)
	var distance: float = first
	while distance < last:
		var previous: float = distance
		distance = minf(last, distance + SPACING * 0.5)
		var point: Vector3 = from + distance * dir
		if point.y > _rest_height(Vector2(point.x, point.z), _surface):
			continue
		for _i: int in range(8):
			var mid: float = (previous + distance) * 0.5
			point = from + mid * dir
			if point.y > _rest_height(Vector2(point.x, point.z), _surface):
				previous = mid
			else:
				distance = mid
		return distance
	return floor_distance


## 四角を描画と同じ対角線で 2 つに割り、各三角形の頂点から高さを内挿する。
func _sample(p: Vector2, heights: PackedFloat64Array) -> float:
	# 範囲の東と南の縁 (Rect2.has_point が含めない端) の格子も測る。壁際の吹きだまりの頂は縁にある (issue #135)
	if p.clamp(_bounds.position, _bounds.end) != p:
		return 0.0
	var grid_pos: Vector2 = (p - _bounds.position) / _bounds.size * Vector2(_grid - Vector2i.ONE)
	var cell: Vector2i = Vector2i(grid_pos).clamp(Vector2i.ZERO, _grid - Vector2i(2, 2))
	var t: Vector2 = grid_pos - Vector2(cell)
	var i: int = cell.y * _grid.x + cell.x
	var next_x_height: float = heights[i + 1]
	var next_z_height: float = heights[i + _grid.x]
	if t.x + t.y <= 1.0:
		return heights[i] * (1.0 - t.x - t.y) + next_x_height * t.x + next_z_height * t.y
	return (
		heights[i + _grid.x + 1] * (t.x + t.y - 1.0)
		+ next_x_height * (1.0 - t.y) + next_z_height * (1.0 - t.x)
	)
