extends Node3D
## 部屋の表面ごとに MultiMesh で猫の毛を描画・管理するノード。
## MultiMesh はインスタンス単位のカリングを行わない (出典:
## https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html ) ため、
## 表面ごとに MultiMeshInstance3D を分けてフラスタムカリングが効くようにする。
## 手で 1 本抜く時は末尾インスタンスとの swap-remove で O(1) に消す。
## 表面は「面の枠 (Transform3D) の局所 XZ 平面上の矩形」で、局所 +Y が面の外向きの法線になる。
## 枠を回すと縦の面 (スーツの前身頃) や回転した家具の天面にも毛を置ける。
## 毛の総本数が draw_budget を超える時は、表面ごとに本数に比例した本数だけを 1 本ずつ描き、残りは
## 「埋もれた毛」として表面ごと・色の系統ごとの本数だけを持つ。描いている毛を消すと、埋もれた毛から 1 本を
## その表面のどこかに描き足す (本数は 1 本ずつ数え、描く本数と 1 本ずつの配列の大きさは draw_budget で頭打ちにする)。

## 毛の色の系統 (白・黒・三毛)
enum HairColorGroup {
	WHITE,
	BLACK,
	CALICO,
}

const SurfaceHit := preload("res://scripts/hair_surface_hit.gd")
## 猫の毛の見た目 (毛 1 本の形と素材)
const HairLook := preload("res://scripts/hair_look.gd")
## 毛の本数を面ごとに分ける計算
const HairShare := preload("res://scripts/hair_share.gd")

## 再現性のある配置に使う既定シード (試作決定日 2026-11-26 を採用し実行ごとにぶれない配置にする)
const DEFAULT_SEED: int = 20261126
## 表面との Z ファイトを防ぐ浮き量 (m。床・ソファのメッシュ面から 1.2 mm 浮かせる)
const SURFACE_LIFT_M: float = 0.0012
## 白系統の累積確率境界 (白 34% / 黒 33% / 三毛 33% のほぼ均等 3 分割にする)
const COLOR_WHITE_THRESHOLD: float = 0.34
## 黒系統の累積確率境界 (0.34〜0.67 の 33% を黒系統に割り当てる)
const COLOR_BLACK_THRESHOLD: float = 0.67
## 三毛系統内での茶オレンジの累積確率境界 (55% を茶オレンジにし、三毛らしさを際立たせる)
const CALICO_ORANGE_THRESHOLD: float = 0.55
## 三毛系統内でのこげ茶の累積確率境界 (0.55〜0.85 の 30% をこげ茶、残り 15% をクリームにする)
const CALICO_BROWN_THRESHOLD: float = 0.85
## 色分類で三毛 (有彩色) と判定する最小彩度差 (pick_hair_color の白 0.03・黒 0.02 と三毛最小 0.18 の中間)
const CALICO_MIN_CHROMA: float = 0.08
## 色分類で白と判定する最小最大チャンネル値 (pick_hair_color の黒最大 0.16 と白最小 0.89 の中間より白寄り)
const WHITE_MIN_CHANNEL: float = 0.75
## 削除済み・未登録の毛 ID または範囲外スロットを表す番兵値
const INVALID_SLOT: int = -1
## 存在しない毛 ID または範囲外スロットに対する番兵色 (透明黒。実在の毛は alpha=1.0 のため区別可能)
const INVALID_COLOR: Color = Color(0.0, 0.0, 0.0, 0.0)
## 家具が床の 6 割を覆っても配置を 64 回やり直せば全て外れる確率は約 6e-15。
## 上限に達した時は最後の候補にそのまま置く (配置本数を SurfaceHair の本数と必ず一致させるため)
const EXCLUSION_RETRY_LIMIT: int = 64
## 表面の向きを変えない時の面の局所基底 (+Y が上向きの法線)
const UPWARD_BASIS: Basis = Basis.IDENTITY
## 1 本ずつ描く毛の本数の既定の上限 (屋敷全体)。決めた計測は ADR 0002 の 2026-11-29 (issue #90) の追記
const DEFAULT_DRAW_BUDGET: int = 300000
## 描き足しの乱数のシードを、配置の乱数のシードからずらす幅。同じシードだと描き足す毛が配置の最初の毛と同じ位置・色の
## 列をたどるため、別の列にする。populate の同じシードで描き足しも同じになればよく、1 で足りる
const REFILL_SEED_OFFSET: int = 1
## 消した毛の ID を使い直すまでに、後から消す毛の本数。束を処理する時や、検証が消した直後に
## 「その ID の毛が無い」ことを確かめる間に、同じ ID が別の毛に付かないよう、その間に消える本数より十分多くする。
## 逆引き配列は描く本数とこの本数の合計ほどで頭打ちになる
const ID_REUSE_DELAY: int = 10000

## 1 本ずつ描く毛の本数の上限 (屋敷全体。0 以下は上限なし)。populate の前に設定する
var draw_budget: int = DEFAULT_DRAW_BUDGET
## 登録済みの配置表面定義 (name / transform / rect_min / rect_max / weight / exclusions)
var _surfaces: Array[Dictionary] = []
## 生成済みの表面ごとのバケット (instance / multimesh / hair_ids / transforms / colors / buried / draw_cap) と、
## slot ごとの毛の HairColorGroup (groups)。
## 表面ごとの描いている本数は multimesh.visible_instance_count を唯一の SSOT とする。
## buried は描いていない埋もれた毛の HairColorGroup ごとの本数、draw_cap は埋もれた毛を描き足して保つ描く本数
var _buckets: Array[Dictionary] = []
## 埋もれた毛を描き足す時の位置と色の乱数 (populate のシード + REFILL_SEED_OFFSET から決まる)
var _refill_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## hair_id -> 表面インデックスの逆引き配列 (INVALID_SLOT = -1 は削除済み)
var _id_to_surface: PackedInt32Array = PackedInt32Array()
## hair_id -> 表面内スロット番号の逆引き配列 (INVALID_SLOT = -1 は削除済み)
var _id_to_slot: PackedInt32Array = PackedInt32Array()
## hair_id -> その ID を別の毛に使い直した回数 (_id_to_slot と同じ長さ)。ID と組にして、使い直した前後の毛を見分ける
var _id_generation: PackedInt32Array = PackedInt32Array()
## 消した毛の ID を消した順に並べた列。_free_head より前は使い直し済み。新しく描く毛は、ID_REUSE_DELAY 本より前に
## 消した ID を使い直し、逆引き配列が取った本数に比例して伸び続けないようにする
var _freed_ids: PackedInt32Array = PackedInt32Array()
## _freed_ids のうち、次に使い直す ID の位置
var _free_head: int = 0
## 部屋全体にかける道具が取り、まだ画面から消していない毛。残り本数・毛の照会では既に無い毛として扱う
var _removal_queue: HairRemovalQueue = HairRemovalQueue.new()
## 全表面で共有する 1 本の毛メッシュ
var _hair_mesh: ArrayMesh = null
## 各インスタンスを床の上に置くための毛メッシュの境界。
var _hair_aabb: AABB = AABB()
## 全表面で共有する毛マテリアル
var _hair_material: StandardMaterial3D = null


## 白・黒・三毛 (茶・こげ茶・クリーム白) の 3 系統から毛の色を 1 つ選ぶ
static func pick_hair_color(rng: RandomNumberGenerator) -> Color:
	var roll: float = rng.randf()
	if roll < COLOR_WHITE_THRESHOLD:
		return pick_hair_color_in_group(rng, HairColorGroup.WHITE)
	if roll < COLOR_BLACK_THRESHOLD:
		return pick_hair_color_in_group(rng, HairColorGroup.BLACK)
	return pick_hair_color_in_group(rng, HairColorGroup.CALICO)


## 指定した系統 (HairColorGroup) の中で毛の色を 1 つ選ぶ
static func pick_hair_color_in_group(rng: RandomNumberGenerator, group: int) -> Color:
	if group == HairColorGroup.WHITE:
		# 白 (完全な純白 1.0 を避け、自然な明度差 0.89〜0.96 を付ける)
		var brightness: float = rng.randf_range(0.89, 0.96)
		return Color(brightness, brightness - 0.01, brightness - 0.03, 1.0)
	if group == HairColorGroup.BLACK:
		# 黒 (影と完全に同化しないよう明度 0.07〜0.14 の濃いチャコールにする)
		var brightness: float = rng.randf_range(0.07, 0.14)
		return Color(brightness, brightness, brightness + 0.02, 1.0)
	# 三毛 (茶オレンジ・こげ茶・クリームの混在。床の茶・ソファの紺の両方で視認できる彩度帯を採用)
	var calico_roll: float = rng.randf()
	if calico_roll < CALICO_ORANGE_THRESHOLD:
		# 茶トラ寄りの暖色オレンジ (R 0.72〜0.84, G 0.38〜0.49, B 0.14〜0.22)
		return Color(
			rng.randf_range(0.72, 0.84),
			rng.randf_range(0.38, 0.49),
			rng.randf_range(0.14, 0.22),
			1.0
		)
	if calico_roll < CALICO_BROWN_THRESHOLD:
		# 濃い焦げ茶 (R 0.32〜0.42, G 0.18〜0.25, B 0.09〜0.14)
		return Color(
			rng.randf_range(0.32, 0.42),
			rng.randf_range(0.18, 0.25),
			rng.randf_range(0.09, 0.14),
			1.0
		)
	# クリーム白 (純白より黄味を帯びさせ、三毛の明るい毛と白猫の毛を区別しやすくする)
	return Color(0.93, 0.86, 0.74, 1.0)


## 色が白・黒・三毛のどの系統に属するかを判定する (テスト用。pick_hair_color の値域に対応)
static func classify_hair_color(color: Color) -> int:
	var max_channel: float = maxf(color.r, maxf(color.g, color.b))
	var min_channel: float = minf(color.r, minf(color.g, color.b))
	if max_channel - min_channel >= CALICO_MIN_CHROMA:
		return HairColorGroup.CALICO
	if max_channel >= WHITE_MIN_CHANNEL:
		return HairColorGroup.WHITE
	return HairColorGroup.BLACK


## field の指定した表面に残っている毛 (描いている毛と埋もれた毛) を色の系統ごとに数え、HairColorGroup 順の 3 要素で返す
static func count_surface_groups(field: Node3D, surface_index: int) -> PackedInt32Array:
	var counts: PackedInt32Array = field._buried_counts(surface_index).duplicate()
	var drawn: Dictionary = HairRemovalQueue.drawn_hairs(field, surface_index)
	for i: int in range(int(drawn["count"])):
		counts[(drawn["groups"] as PackedByteArray)[i]] += 1
	return counts


## field の表面 surface_index の埋もれた毛 (描いていない毛) から、色の系統 group の毛を最大 count 本消し、
## 消した本数を返す。描いている同じ色の毛が足りない時に、GameState と同じ本数を減らすために使う
## (掃除ロボットが取った毛・部屋ごとにかける道具)。公開の関数の数の上限に収めるため add_hair と同じく field を受け取る
## point を渡すロボットは回収位置の周りから、位置を省く部屋全体の道具は床全体から山の体積を引く。
static func remove_buried_hairs(
	field: Node3D, surface_index: int, group: int, count: int, point: Vector3 = Vector3.INF
) -> int:
	return field._remove_buried(surface_index, group, count, point)


## field の毛 hair_id (描いている毛) を、ID を使い直した後の別の毛と見分ける鍵 (ID と使い直した回数の組) を返す。
## 消した毛の ID は ID_REUSE_DELAY 本を消した後に別の毛に付くため、長く続く集計で同じ毛かを比べる時は ID でなくこの鍵で比べる。
## 公開の関数の数の上限に収めるため add_hair と同じく field を受け取る
static func hair_key(field: Node3D, hair_id: int) -> Vector2i:
	return Vector2i(hair_id, field._id_generation[hair_id])


## field の全部の表面で 1 本ずつ描いている毛の本数の合計 (埋もれた毛を含めない。ふだんは draw_budget 以下だが、毛のある面が
## draw_budget より多い時と、埋もれた毛の無い面に猫が毛を落とした時は超える)
static func count_drawn_hairs(field: Node3D) -> int:
	var drawn: int = 0
	for surface_index: int in range(field.get_surface_count()):
		drawn += field.get_surface_visible_instance_count(surface_index)
	return drawn


## field の表面 surface_index の埋もれた毛の HairColorGroup ごとの本数 (3 要素の複製。範囲外・未配置は 0)
static func buried_group_counts(field: Node3D, surface_index: int) -> PackedInt32Array:
	return field._buried_counts(surface_index).duplicate()


## 系統ごとの本数 counts (合計 1 以上) から、本数に比例した確率で系統を 1 つ選ぶ
static func pick_buried_group(counts: PackedInt32Array, rng: RandomNumberGenerator) -> int:
	var roll: int = rng.randi_range(0, _sum(counts) - 1)
	var group: int = 0
	while roll >= counts[group]:
		roll -= counts[group]
		group += 1
	return group


## ArrayMesh の頂点配列から直接ローカル AABB を計算する (headless の Dummy レンダラでも確実に動作)
static func compute_mesh_aabb(mesh: ArrayMesh) -> AABB:
	if mesh == null or mesh.get_surface_count() == 0:
		return AABB()
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		return AABB()
	var min_vec: Vector3 = vertices[0]
	var max_vec: Vector3 = vertices[0]
	for vertex: Vector3 in vertices:
		min_vec = min_vec.min(vertex)
		max_vec = max_vec.max(vertex)
	return AABB(min_vec, max_vec - min_vec)


## ローカル AABB を basis で変換した時の全頂点 Y 座標の厳密な下界を O(1) で計算する
static func compute_aabb_min_transformed_y(basis: Basis, local_aabb: AABB) -> float:
	var min_pt: Vector3 = local_aabb.position
	var max_pt: Vector3 = local_aabb.end
	return (
		minf(basis.x.y * min_pt.x, basis.x.y * max_pt.x)
		+ minf(basis.y.y * min_pt.y, basis.y.y * max_pt.y)
		+ minf(basis.z.y * min_pt.z, basis.z.y * max_pt.z)
	)


## 毛を配置する表面 (ワールド軸に沿った矩形の上面。高さは bounds_min.y) を登録する
func add_surface(
	surface_name: String, bounds_min: Vector3, bounds_max: Vector3, weight: float
) -> void:
	_surfaces.append({
		"name": surface_name,
		"transform": Transform3D(UPWARD_BASIS, Vector3(0.0, bounds_min.y, 0.0)),
		"rect_min": Vector2(bounds_min.x, bounds_min.z),
		"rect_max": Vector2(bounds_max.x, bounds_max.z),
		"weight": weight,
		"exclusions": [],
	})


## 向きの付いた表面を登録する。surface_transform の原点が面の中心、局所 +Y が面の外向きの法線、
## size が局所 X / Z の全幅。exclusions は毛を置かない範囲 (家具の下の床等) で、
## 各要素は {"inverse": ワールド → 範囲の局所の Transform3D, "half": 局所 X / Z の半幅 Vector2}。
## floor_like は床と同じ高さの面 (敷物) か。床と床と同じ高さの面には、描く上限を本数の比より多く割り当てない
## (HairShare.OBJECT_DRAW_BOOST。敷物は本数の多い屋敷で床の層に埋もれて見えないため。issue #140)
func add_oriented_surface(
	surface_name: String,
	surface_transform: Transform3D,
	size: Vector2,
	weight: float,
	exclusions: Array[Dictionary] = [],
	floor_fur: bool = false,
	drift_geometry: Dictionary = {},
	floor_like: bool = false,
) -> void:
	_surfaces.append({
		"name": surface_name,
		"transform": surface_transform,
		"rect_min": -size * 0.5,
		"rect_max": size * 0.5,
		"weight": weight,
		"exclusions": exclusions,
		"floor_fur": floor_fur,
		"drift_geometry": drift_geometry,
		"floor_like": floor_fur or floor_like,
	})


## 登録済みの表面へ、表面ごと・色の系統ごとに指定した本数の毛を配置し、配置できた本数を返す。
## counts_by_surface[i] は表面 i の HairColorGroup ごとの本数 (要素数 3)。足りない表面は 0 本にする
func populate_with_group_counts(
	counts_by_surface: Array[PackedInt32Array], seed_value: int = DEFAULT_SEED,
	initial_totals: PackedInt32Array = PackedInt32Array()
) -> int:
	clear()
	if _surfaces.is_empty():
		return 0
	var group_counts_by_surface: Array[PackedInt32Array] = []
	var totals: PackedFloat32Array = PackedFloat32Array()
	var total: int = 0
	for surface_idx: int in range(_surfaces.size()):
		var group_counts: PackedInt32Array = _zero_group_counts()
		if surface_idx < counts_by_surface.size():
			var given: PackedInt32Array = counts_by_surface[surface_idx]
			for group: int in range(mini(given.size(), HairColorGroup.size())):
				group_counts[group] = maxi(0, given[group])
		var surface_total: int = _sum(group_counts)
		group_counts_by_surface.append(group_counts)
		totals.append(float(surface_total))
		total += surface_total
	var drawn_by_surface: PackedInt32Array = _drawn_counts(totals, total)
	if initial_totals.is_empty():
		initial_totals = PackedInt32Array(Array(totals))
	var initial_drawn := _drawn_counts(PackedFloat32Array(Array(initial_totals)), _sum(initial_totals))
	_prepare_floor_layers(initial_totals, initial_drawn, seed_value)
	# 0 本の時も表面ごとの枠を作る (毛を取り切った屋敷を開き直した後も、猫が落とした毛を add_hair で足せるようにする)
	_prepare_shared_resources(_sum(drawn_by_surface))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	_refill_rng.seed = seed_value + REFILL_SEED_OFFSET
	var next_id: int = 0
	for surface_idx: int in range(_surfaces.size()):
		var group_counts: PackedInt32Array = group_counts_by_surface[surface_idx]
		var drawn: int = drawn_by_surface[surface_idx]
		# 描く本数を色の系統の本数に比例して分ける (全部描く時は系統の本数そのまま)
		var drawn_groups: PackedInt32Array = (
			group_counts
			if drawn >= int(totals[surface_idx])
			else HairShare.allocate_counts(drawn, PackedFloat32Array(Array(group_counts)))
		)
		var groups: PackedInt32Array = PackedInt32Array()
		var buried: PackedInt32Array = PackedInt32Array()
		for group: int in range(HairColorGroup.size()):
			for _i: int in range(drawn_groups[group]):
				groups.append(group)
			buried.append(group_counts[group] - drawn_groups[group])
		_buckets.append(_create_surface_bucket(
			surface_idx, _surfaces[surface_idx], groups.size(), rng, next_id, groups, buried,
			initial_totals[surface_idx], initial_drawn[surface_idx]
		))
		next_id += groups.size()
	return total


## 登録済みの表面へ合計 total_count 本の毛を配置し、配置できた本数を返す
func populate(total_count: int, seed_value: int = DEFAULT_SEED) -> int:
	clear()
	if total_count <= 0 or _surfaces.is_empty():
		return 0

	var weights: PackedFloat32Array = PackedFloat32Array()
	weights.resize(_surfaces.size())
	for i: int in range(_surfaces.size()):
		weights[i] = float(_surfaces[i]["weight"])

	var counts: PackedInt32Array = HairShare.allocate_counts(total_count, weights)
	var actual_total: int = _sum(counts)
	if actual_total <= 0:
		return 0
	var drawn_by_surface: PackedInt32Array = _drawn_counts(
		PackedFloat32Array(Array(counts)), actual_total)
	_prepare_floor_layers(counts, drawn_by_surface, seed_value)

	_prepare_shared_resources(_sum(drawn_by_surface))

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	_refill_rng.seed = seed_value + REFILL_SEED_OFFSET
	var next_id: int = 0
	# 描く毛の色は pick_hair_color の乱数で選び、埋もれた毛は同じ確率の比で系統に分ける
	var group_weights: PackedFloat32Array = PackedFloat32Array([
		COLOR_WHITE_THRESHOLD,
		COLOR_BLACK_THRESHOLD - COLOR_WHITE_THRESHOLD,
		1.0 - COLOR_BLACK_THRESHOLD,
	])

	for surface_idx: int in range(_surfaces.size()):
		var drawn: int = drawn_by_surface[surface_idx]
		_buckets.append(_create_surface_bucket(
			surface_idx, _surfaces[surface_idx], drawn, rng, next_id, PackedInt32Array(),
			HairShare.allocate_counts(counts[surface_idx] - drawn, group_weights), counts[surface_idx], drawn
		))
		next_id += drawn

	return actual_total


## 指定した毛 ID を 1 本だけ消す (O(1) swap-remove)。消せたら true。
## その表面に埋もれた毛があれば、1 本を表面のどこかに描き足す (残り本数は 1 減る)
func remove_hair(hair_id: int) -> bool:
	if not has_hair(hair_id):
		return false
	var plucked: Transform3D = get_hair_transform(hair_id)
	var surface_index: int = _erase_drawn(hair_id)
	_draw_buried_hair(surface_index, plucked)
	_change_floor_count(surface_index, plucked.origin, 1, true)
	return true


## _process を持つノードは tree に入ると毎フレーム動き始めるため、消す毛が無ければ止めておく
func _ready() -> void:
	set_process(not _removal_queue.is_empty())


## 取った毛をフレームごとに画面から消す。残りがある間だけ動く
func _process(_delta: float) -> void:
	if _removal_queue.added_frame != Engine.get_process_frames():
		_remove_queued_hairs()


## 取った毛を 1 フレーム分だけ画面から消す。処理が割り込まれて時間の上限を過ぎていても、残りがあれば 1 本は消す
func _remove_queued_hairs() -> void:
	var deadline: int = Time.get_ticks_usec() + HairRemovalQueue.FRAME_BUDGET_USEC
	for i: int in range(HairRemovalQueue.HAIRS_PER_FRAME):
		if _removal_queue.is_empty() or (i > 0 and Time.get_ticks_usec() >= deadline):
			break
		remove_hair(_removal_queue.take(_id_to_surface))
	set_process(not _removal_queue.is_empty())


## 描いている毛 hair_id (描いていることを確かめ済み) を末尾の毛との swap-remove で描かなくし、その表面の添字を返す。
## 埋もれた毛の本数は変えない (残り本数は描いている毛が減る分だけ 1 減る)
func _erase_drawn(hair_id: int) -> int:
	var slot: int = _id_to_slot[hair_id]
	var surface_index: int = _id_to_surface[hair_id]
	var bucket: Dictionary = _buckets[surface_index]
	var multimesh: MultiMesh = bucket["multimesh"]
	var hair_ids: PackedInt32Array = bucket["hair_ids"]
	var last_slot: int = multimesh.visible_instance_count - 1

	var nearby: HairNearby = bucket["nearby"]
	var transforms: Array[Transform3D] = bucket["transforms"]
	nearby.erase(slot, transforms[slot].origin)
	if slot != last_slot:
		nearby.erase(last_slot, transforms[last_slot].origin)
		nearby.put(slot, transforms[last_slot].origin)
		var last_id: int = hair_ids[last_slot]
		var colors: PackedColorArray = bucket["colors"]
		var moved_transform: Transform3D = transforms[last_slot]
		var moved_color: Color = colors[last_slot]
		transforms[slot] = moved_transform
		colors[slot] = moved_color
		var groups: PackedByteArray = bucket["groups"]
		groups[slot] = groups[last_slot]
		bucket["groups"] = groups
		multimesh.set_instance_transform(slot, moved_transform)
		multimesh.set_instance_color(slot, moved_color)
		hair_ids[slot] = last_id
		_id_to_slot[last_id] = slot
		bucket["colors"] = colors

	bucket["hair_ids"] = hair_ids
	multimesh.visible_instance_count = last_slot
	_id_to_slot[hair_id] = INVALID_SLOT
	_id_to_surface[hair_id] = INVALID_SLOT
	_freed_ids.append(hair_id)
	return surface_index


## 新しく描く毛の ID。ID_REUSE_DELAY 本より前に消した ID があれば使い直し、無ければ逆引き配列を 1 つ伸ばした ID
func _next_hair_id() -> int:
	if _freed_ids.size() - _free_head <= ID_REUSE_DELAY:
		_id_to_slot.append(INVALID_SLOT)
		_id_to_surface.append(INVALID_SLOT)
		_id_generation.append(0)
		return _id_to_slot.size() - 1
	var hair_id: int = _freed_ids[_free_head]
	_free_head += 1
	_id_generation[hair_id] += 1
	# 使い直し済みの先頭が列の半分を超えたら詰め、列が取った本数に比例して伸びないようにする
	if _free_head * 2 > _freed_ids.size():
		_freed_ids = _freed_ids.slice(_free_head)
		_free_head = 0
	return hair_id


## 表面 surface_index に埋もれた毛があり、描いている本数が draw_cap より少なければ、埋もれた毛から 1 本
## (系統は埋もれた毛の本数に比例した抽選) を表面のどこかに描き足す。床の毛の層が残っている所では、取った毛の真下の
## 毛を、層の列と深さから決まる乱数で取った根元のすぐ脇に描き足す (FloorFur.reveal)。残り本数は変えない
func _draw_buried_hair(surface_index: int, plucked: Transform3D) -> void:
	var bucket: Dictionary = _buckets[surface_index]
	var buried: PackedInt32Array = bucket["buried"]
	if (
		_sum(buried) <= 0
		or (bucket["multimesh"] as MultiMesh).visible_instance_count >= int(bucket["draw_cap"])
	):
		return
	var spec: Dictionary = _surfaces[surface_index]
	var fur: FloorFur = spec.get("fur")
	var rng: RandomNumberGenerator = _refill_rng
	var xform := Transform3D(Basis.IDENTITY, Vector3.INF)
	if fur != null and fur.height_at(plucked.origin) > 0.0:
		rng = fur.take_strand_rng(plucked.origin)
		var basis: Basis = random_hair_basis(rng)
		xform = fur.reveal(spec, plucked.origin, basis, hair_lift(basis, _hair_aabb, rng), rng)
	if not xform.origin.is_finite():
		# 取った直後の跡に別の根元を出さない。極小の検証用の面でも上限回数で描き足す。
		for _attempt: int in range(EXCLUSION_RETRY_LIMIT):
			xform = _random_hair_transform(spec, _hair_aabb, rng)
			if xform.origin.distance_to(plucked.origin) >= HairLook.HAIR_LENGTH_M:
				break
		# 家具の隙間で置き場が見つからなければ、今まで毛が見えていた根元を使い、表面で見える本数を保つ。
		xform = plucked if LooseHairPiles.is_excluded(xform.origin, spec["exclusions"]) else xform
	var group: int = pick_buried_group(buried, rng)
	buried[group] -= 1
	bucket["buried"] = buried
	_place_hair(surface_index, xform, pick_hair_color_in_group(rng, group), group)


## 床の毛の層 (FloorFur) を作る面 (floor_fur の面) の spec に、屋敷全体の床の埋もれた本数の密度 (本/m2) を
## "layer_density" として入れる。FloorFur は面ごとの密度ではなくこの値で層の厚みを決め、部屋の床と扉の開口の床の
## 継ぎ目に段を作らない (issue #133)。initial_totals は面ごとの最初の本数、initial_drawn はそのうち描いた本数。
## 壁と通り道の形 ("drift_geometry") を持つ床の面には、種 seed_value の吹きだまり (FloorDrift) を "drift" に入れる
func _prepare_floor_layers(
	initial_totals: PackedInt32Array, initial_drawn: PackedInt32Array, seed_value: int
) -> void:
	var buried: float = 0.0
	var area: float = 0.0
	for index: int in range(_surfaces.size()):
		var spec: Dictionary = _surfaces[index]
		if spec.get("floor_fur", false):
			buried += maxi(0, initial_totals[index] - initial_drawn[index])
			var size: Vector2 = (spec["rect_max"] as Vector2) - (spec["rect_min"] as Vector2)
			area += absf(size.x * size.y)
	for spec: Dictionary in _surfaces:
		if spec.get("floor_fur", false):
			spec["layer_density"] = buried / area if area > 0.0 else 0.0
			spec["layer_seed"] = seed_value
			if not (spec.get("drift_geometry", {}) as Dictionary).is_empty():
				spec["drift"] = FloorDrift.new(spec, seed_value)


## field の床の毛の層 (FloorFur) の、point (ワールド座標) の真上の高さ (m)。層の無い所・層が見えない時は 0。
## 毛を置いた後に置く人物 (買取業者) の足元を決める
func floor_height_at(point: Vector3) -> float:
	var height: float = 0.0
	for spec: Dictionary in _surfaces:
		var fur: FloorFur = spec.get("fur")
		if fur != null and fur.visible:
			height = maxf(height, fur.height_at(point))
	return height


## 埋もれた毛を実際に取れた本数だけ、その回収位置の山から引く。
func _remove_buried(surface_index: int, group: int, count: int, point: Vector3) -> int:
	if (
		surface_index < 0 or surface_index >= _buckets.size()
		or group < 0 or group >= HairColorGroup.size()
	):
		return 0
	var bucket: Dictionary = _buckets[surface_index]
	var buried: PackedInt32Array = bucket["buried"]
	var removed: int = clampi(count, 0, buried[group])
	buried[group] -= removed
	bucket["buried"] = buried
	_change_floor_count(surface_index, point, removed)
	return removed


## field の表面 surface_index の、point (ワールド座標) から面に沿って spread 以内のどこかに、色の系統 group の毛を
## 1 本足し、足した毛の ID を返す (猫が落とした毛)。point は面の矩形の中に収め、置けない時 (表面が無い・未配置) は
## INVALID_SLOT。
## 埋もれた毛がある表面で描いている本数が draw_cap に達している時は、描いている毛を 1 本 (乱数で選ぶ) 埋もれた毛へ戻してから
## 落とした毛を描く (描く本数を draw_budget で頭打ちに保ち、落とした毛は見せるため)。
## 公開の関数の数の上限 (gdlint の max-public-methods) に収めるため、count_surface_groups と同じく field を受け取る形にする
static func add_hair(
	field: Node3D,
	surface_index: int,
	point: Vector3,
	spread: float,
	group: int,
	rng: RandomNumberGenerator,
) -> int:
	return field._add_hair(surface_index, point, spread, group, rng)


## add_hair の本体
func _add_hair(
	surface_index: int, point: Vector3, spread: float, group: int, rng: RandomNumberGenerator
) -> int:
	if surface_index < 0 or surface_index >= _buckets.size() or _hair_mesh == null:
		return INVALID_SLOT
	var bucket: Dictionary = _buckets[surface_index]
	var buried: PackedInt32Array = bucket["buried"]
	var multimesh: MultiMesh = bucket["multimesh"]
	# 描いている毛が 1 本も無い面 (上限の配分で描く本数が 0 になった面) は、戻す毛が無いので落とした毛をそのまま描く
	if (
		_sum(buried) > 0
		and multimesh.visible_instance_count > 0
		and multimesh.visible_instance_count >= int(bucket["draw_cap"])
	):
		# 描く本数を上限に保ったまま落とした毛を見せるため、描いている毛を 1 本 (乱数で選ぶ) 埋もれた毛へ戻す
		var swapped_slot: int = rng.randi_range(0, multimesh.visible_instance_count - 1)
		var swapped_id: int = (bucket["hair_ids"] as PackedInt32Array)[swapped_slot]
		# 取られて画面から消えるのを待つ毛は戻さない。待つ間だけ上限を 1 本超え、その毛が消える時に描き足さないので戻る
		if not _removal_queue.has(swapped_id):
			buried[(bucket["groups"] as PackedByteArray)[swapped_slot]] += 1
			bucket["buried"] = buried
			_erase_drawn(swapped_id)
	var spec: Dictionary = _surfaces[surface_index]
	var surface_transform: Transform3D = spec["transform"]
	var rect_min: Vector2 = spec["rect_min"]
	var rect_max: Vector2 = spec["rect_max"]
	var local_point: Vector3 = surface_transform.affine_inverse() * point
	var basis: Basis = random_hair_basis(rng)
	var local_xform: Transform3D = Transform3D(
		basis, Vector3(0.0, hair_lift(basis, _hair_aabb, rng), 0.0)
	)
	var xform: Transform3D = Transform3D()
	for _retry: int in range(EXCLUSION_RETRY_LIMIT + 1):
		var angle: float = rng.randf_range(0.0, TAU)
		var distance: float = spread * sqrt(rng.randf())
		local_xform.origin.x = clampf(local_point.x + cos(angle) * distance, rect_min.x, rect_max.x)
		local_xform.origin.z = clampf(local_point.z + sin(angle) * distance, rect_min.y, rect_max.y)
		xform = surface_transform * local_xform
		if not LooseHairPiles.is_excluded(xform.origin, spec["exclusions"]):
			break
	# 層より低い物 (敷物・床置きのスーツ掛けの台) の上に落ちた毛は、層の上か物の上面の高い方に乗せる (issue #133)
	var on_object: float = xform.origin.y + maxf(
		0.0, LooseHairPiles.covered_height(xform.origin, spec.get("low_objects", []))
	)
	xform = FloorFur.drape(xform, spec.get("fur"))
	xform.origin.y = maxf(xform.origin.y, on_object)
	var hair_id: int = _place_hair(
		surface_index, xform, pick_hair_color_in_group(rng, group), group
	)
	_change_floor_count(surface_index, xform.origin, -1)
	return hair_id


## 床から毛を取ったり猫が毛を落としたりしたとき、山の体積を床の残り本数と合わせる。dig は描いている毛を 1 本取った時
func _change_floor_count(surface: int, point: Vector3, removed: int, dig: bool = false) -> void:
	var fur: FloorFur = _surfaces[surface].get("fur")
	if fur != null:
		# 層は画面から消えた毛の分だけ下げるため、消えるのを待つ毛も床に残っている本数に数える
		var on_floor: int = get_surface_remaining_count(surface) + _removal_queue.count_on(surface)
		fur.change_count(point, removed, on_floor, _buckets[surface], dig)


## 表面 surface_index の描いている毛の末尾に、xform と color (系統は group) の毛を 1 本描き、新しい毛 ID を返す (埋もれた毛の本数は変えない)。
## MultiMesh の枠が足りない時は枠を倍に広げて、CPU 側の配列から今の毛を置き直す
func _place_hair(surface_index: int, xform: Transform3D, color: Color, group: int) -> int:
	var bucket: Dictionary = _buckets[surface_index]
	var multimesh: MultiMesh = bucket["multimesh"]
	var slot: int = multimesh.visible_instance_count
	if slot >= multimesh.instance_count:
		# 倍に広げて置き直す回数を本数の log に抑える。0 本の面の最初の枠は、猫が 1 か所に立ち止まる間に落とす 4 本の
		# 数回分 (16 本) にし、立ち止まるたびに広げ直さない
		_grow_bucket(bucket, maxi(16, multimesh.instance_count * 2))
	var hair_id: int = _next_hair_id()
	_id_to_slot[hair_id] = slot
	_id_to_surface[hair_id] = surface_index
	var hair_ids: PackedInt32Array = bucket["hair_ids"]
	var colors: PackedColorArray = bucket["colors"]
	hair_ids[slot] = hair_id
	colors[slot] = color
	var groups: PackedByteArray = bucket["groups"]
	groups[slot] = group
	bucket["groups"] = groups
	(bucket["transforms"] as Array[Transform3D])[slot] = xform
	(bucket["nearby"] as HairNearby).put(slot, xform.origin)
	bucket["hair_ids"] = hair_ids
	bucket["colors"] = colors
	multimesh = bucket["multimesh"]
	multimesh.visible_instance_count = slot + 1
	multimesh.set_instance_transform(slot, xform)
	multimesh.set_instance_color(slot, color)
	return hair_id


## 毛 1 本の向きと大きさ (面の局所座標の Basis) を乱数で決める。
## 向きは水平 360 度、傾きは表面から不自然に立たない ±0.14〜0.18 rad、
## 長さ 0.75〜1.35 倍・幅 0.85〜1.25 倍で抜け毛の個体差を出す
static func random_hair_basis(rng: RandomNumberGenerator) -> Basis:
	var scale_len: float = rng.randf_range(0.75, 1.35)
	# 乱数を引く順 (長さ・傾き 3 つ・幅) を変えると同じ種で置く毛の位置が変わるため、引く順を文で固定する
	var basis: Basis = Basis.from_euler(Vector3(
		rng.randf_range(-0.14, 0.14),
		rng.randf_range(0.0, TAU),
		rng.randf_range(-0.18, 0.18)
	))
	return basis.scaled_local(Vector3(rng.randf_range(0.85, 1.25), scale_len, scale_len))


## basis で置いた毛の根元を、面 (局所 Y = 0) から持ち上げる高さ。回転・スケール後に先端や根元が表面の下へ
## 潜らないよう最小 Y 分だけ持ち上げ、重なり合う毛同士の Z ファイトを避けるため最大 1.8 mm の微差を乱数で付ける
static func hair_lift(basis: Basis, local_aabb: AABB, rng: RandomNumberGenerator) -> float:
	return (
		SURFACE_LIFT_M
		- minf(compute_aabb_min_transformed_y(basis, local_aabb), 0.0)
		+ rng.randf_range(0.0, 0.0018)
	)


## 表面の MultiMesh の枠を capacity 本に広げ、CPU 側の配列 (transforms / colors) から今の毛を置き直す。
## MultiMesh は instance_count を変えると中身が消えるため置き直す
func _grow_bucket(bucket: Dictionary, capacity: int) -> void:
	var multimesh: MultiMesh = bucket["multimesh"]
	var visible_count: int = multimesh.visible_instance_count
	var transforms: Array[Transform3D] = bucket["transforms"]
	var colors: PackedColorArray = bucket["colors"]
	var hair_ids: PackedInt32Array = bucket["hair_ids"]
	transforms.resize(capacity)
	colors.resize(capacity)
	hair_ids.resize(capacity)
	var groups: PackedByteArray = bucket["groups"]
	groups.resize(capacity)
	bucket["groups"] = groups
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = visible_count
	for slot: int in range(visible_count):
		multimesh.set_instance_transform(slot, transforms[slot])
		multimesh.set_instance_color(slot, colors[slot])
	bucket["colors"] = colors
	bucket["hair_ids"] = hair_ids


## すべての毛と生成済み MultiMeshInstance3D を解放する
func clear() -> void:
	for spec: Dictionary in _surfaces:
		spec.erase("fur")
	for bucket: Dictionary in _buckets:
		var instance: MultiMeshInstance3D = bucket["instance"]
		if is_instance_valid(instance):
			if instance.get_parent() == self:
				remove_child(instance)
			instance.free()
	_buckets.clear()
	_removal_queue.clear()
	_id_to_surface = PackedInt32Array()
	_id_to_slot = PackedInt32Array()
	_id_generation = PackedInt32Array()
	_freed_ids = PackedInt32Array()
	_free_head = 0


## 現在の残り毛本数 (全表面の get_surface_remaining_count の合計) を返す
func get_remaining_count() -> int:
	var total: int = 0
	for surface_index: int in range(_buckets.size()):
		total += get_surface_remaining_count(surface_index)
	return total


## 登録済み表面の数を返す
func get_surface_count() -> int:
	return _surfaces.size()


## 指定した表面の残り毛本数 (描いている毛と埋もれた毛の合計。取られて画面から消えるのを待つ毛を除く) を返す
func get_surface_remaining_count(surface_index: int) -> int:
	return (
		get_surface_visible_instance_count(surface_index) + _sum(_buried_counts(surface_index))
		- _removal_queue.count_on(surface_index)
	)


## 指定した表面の MultiMesh の visible_instance_count を返す
func get_surface_visible_instance_count(surface_index: int) -> int:
	if surface_index < 0 or surface_index >= _buckets.size():
		return 0
	return (_buckets[surface_index]["multimesh"] as MultiMesh).visible_instance_count


## 指定した表面の指定スロットにある毛 ID を返す (範囲外は INVALID_SLOT = -1)
func get_hair_id_at_slot(surface_index: int, slot: int) -> int:
	if surface_index < 0 or surface_index >= _buckets.size():
		return INVALID_SLOT
	var bucket: Dictionary = _buckets[surface_index]
	if slot < 0 or slot >= (bucket["multimesh"] as MultiMesh).visible_instance_count:
		return INVALID_SLOT
	return (bucket["hair_ids"] as PackedInt32Array)[slot]


## 指定した表面の MultiMesh 本体から指定スロットの Transform3D を直接読む (描画付き検証用)
func get_multimesh_slot_transform(surface_index: int, slot: int) -> Transform3D:
	if surface_index < 0 or surface_index >= _buckets.size():
		return Transform3D.IDENTITY
	var multimesh: MultiMesh = _buckets[surface_index]["multimesh"]
	if slot < 0 or slot >= multimesh.visible_instance_count:
		return Transform3D.IDENTITY
	return multimesh.get_instance_transform(slot)


## 指定した表面の MultiMesh 本体から指定スロットの色を直接読む (描画付き検証用)
func get_multimesh_slot_color(surface_index: int, slot: int) -> Color:
	if surface_index < 0 or surface_index >= _buckets.size():
		return INVALID_COLOR
	var multimesh: MultiMesh = _buckets[surface_index]["multimesh"]
	if slot < 0 or slot >= multimesh.visible_instance_count:
		return INVALID_COLOR
	return multimesh.get_instance_color(slot)


## 指定した毛 ID が現在存在していれば true (取られて画面から消えるのを待つ毛は false)
func has_hair(hair_id: int) -> bool:
	if hair_id < 0 or hair_id >= _id_to_slot.size():
		return false
	return _id_to_slot[hair_id] >= 0 and not _removal_queue.has(hair_id)


## 指定した毛 ID の現在の表面内スロット番号を返す (存在しない場合は INVALID_SLOT = -1)
func get_hair_slot(hair_id: int) -> int:
	if hair_id < 0 or hair_id >= _id_to_slot.size():
		return INVALID_SLOT
	return _id_to_slot[hair_id]


## 指定した毛 ID の現在の Transform3D を返す (存在しない場合は Identity)
func get_hair_transform(hair_id: int) -> Transform3D:
	if not has_hair(hair_id):
		return Transform3D.IDENTITY
	return (_buckets[_id_to_surface[hair_id]]["transforms"] as Array[Transform3D])[
		_id_to_slot[hair_id]
	]


## 指定した毛 ID の現在の色を返す (存在しない場合は INVALID_COLOR)
func get_hair_color(hair_id: int) -> Color:
	if not has_hair(hair_id):
		return INVALID_COLOR
	return (_buckets[_id_to_surface[hair_id]]["colors"] as PackedColorArray)[
		_id_to_slot[hair_id]
	]


## 光線が最初に当たる毛の表面と距離を返す。
func intersect_surfaces(from: Vector3, direction: Vector3, max_distance: float) -> Dictionary:
	return SurfaceHit.nearest(_surfaces, _buckets, from, direction, max_distance)


## 根元が半径内にある毛を近い順に返す。順番が不要な時は、指定本数が見つかったところで探索を終える。
func find_hairs_near(
	surface_index: int, point: Vector3, radius: float, max_count: int,
	nearest_first: bool = true, group: int = -1,
) -> PackedInt32Array:
	if surface_index < 0 or surface_index >= _buckets.size() or max_count <= 0:
		return PackedInt32Array()
	return (_buckets[surface_index]["nearby"] as HairNearby).find(
		_buckets[surface_index], point, radius, max_count, nearest_first, group, _removal_queue
	)


## 共有メッシュ・マテリアルを用意し、毛 ID の逆引き配列を total 本分確保する
func _prepare_shared_resources(total: int) -> void:
	if _hair_mesh == null:
		_hair_mesh = HairLook.build_mesh()
		_hair_aabb = compute_mesh_aabb(_hair_mesh)
	if _hair_material == null:
		_hair_material = HairLook.build_mansion_material()
	_id_to_surface.resize(total)
	_id_to_slot.resize(total)
	_id_generation.resize(total)


## 表面ごとの本数 totals (合計 total) から、表面ごとに 1 本ずつ描く本数を返す (分け方は HairShare.drawn_counts)
func _drawn_counts(totals: PackedFloat32Array, total: int) -> PackedInt32Array:
	var floor_flags: Array[bool] = []
	for surface: Dictionary in _surfaces:
		floor_flags.append(surface.get("floor_like", false))
	return HairShare.drawn_counts(draw_budget, totals, total, floor_flags)


## 表面 surface_index の埋もれた毛の HairColorGroup ごとの本数 (範囲外・未配置は 0 の 3 要素)
func _buried_counts(surface_index: int) -> PackedInt32Array:
	if surface_index < 0 or surface_index >= _buckets.size():
		return _zero_group_counts()
	return _buckets[surface_index]["buried"]


## HairColorGroup ごとの本数がすべて 0 の配列
static func _zero_group_counts() -> PackedInt32Array:
	var zeros: PackedInt32Array = PackedInt32Array()
	zeros.resize(HairColorGroup.size())
	return zeros


## 整数の列の合計
static func _sum(values: PackedInt32Array) -> int:
	var total: int = 0
	for value: int in values:
		total += value
	return total


## 表面 spec の矩形のどこかに置く毛 1 本の Transform3D を乱数で決める (落ちる所の決め方は FloorDrift.land。除外範囲に
## 当たれば EXCLUSION_RETRY_LIMIT 回まで置き直す)。乱数を引く順 (向き・X・持ち上げ・Z、置き直しは X・Z) を変えると同じ種で置く毛の位置が変わるため、順を文で固定する
static func _random_hair_transform(
	spec: Dictionary, local_aabb: AABB, rng: RandomNumberGenerator
) -> Transform3D:
	var surface_transform: Transform3D = spec["transform"]
	var rect_min: Vector2 = spec["rect_min"]
	var rect_max: Vector2 = spec["rect_max"]
	var basis: Basis = random_hair_basis(rng)
	var local_xform: Transform3D = Transform3D(basis, Vector3(
		rng.randf_range(rect_min.x, rect_max.x),
		hair_lift(basis, local_aabb, rng),
		rng.randf_range(rect_min.y, rect_max.y)
	))
	var landed: Transform3D = FloorDrift.land(local_xform, spec, rng, EXCLUSION_RETRY_LIMIT)
	return FloorFur.drape(surface_transform * landed, spec.get("fur"))


## 1 表面分の MultiMeshInstance3D とバケットを生成し、乱数シードに従って count 本の毛を描く。
## groups が空なら色の系統も乱数で選び、空でなければ slot ごとに groups[slot] の系統で色を選ぶ。
## buried は描かない埋もれた毛の HairColorGroup ごとの本数で、描いている毛を消した時に描き足す元になる。
## MultiMesh.get_instance_transform/color は headless (Dummy レンダラ) で既定値を返すため、
## CPU 側の transforms / colors 配列にも同値を保持して swap-remove と照会を統一する。
func _create_surface_bucket(
	surface_idx: int,
	spec: Dictionary,
	count: int,
	rng: RandomNumberGenerator,
	start_id: int,
	groups: PackedInt32Array,
	buried: PackedInt32Array,
	initial_count: int,
	initial_drawn: int,
) -> Dictionary:
	var fur: FloorFur = null
	if spec.has("layer_exclusions"):
		spec["exclusions"] = spec["layer_exclusions"]
	if spec.get("floor_fur", false) and initial_count > initial_drawn:
		# 物の範囲の全部 (層が覆う低い物を含む) を "layer_exclusions" に残し、作り直しても同じ層になるようにする
		if not spec.has("layer_exclusions"):
			spec["layer_exclusions"] = spec["exclusions"]
		fur = FloorFur.new()
		fur.build(spec, initial_count, initial_count - initial_drawn, count + _sum(buried))
		spec["fur"] = fur
		# 層に埋もれた低い物 (敷物・台) の上にも 1 本ずつの毛を置き、層を手で取れるようにする (issue #133)。
		# 人物の足元 ("keep_clear") は層が覆っても避ける。層が物の上面より薄くなった後の毛の高さは FloorFur.drape が
		# 物の上面に乗せる (issue #141)
		var covered: Array = fur.low_objects()
		spec["low_objects"] = covered
		spec["exclusions"] = (spec["layer_exclusions"] as Array).filter(
			func(footprint: Dictionary) -> bool: return not covered.has(footprint)
		)
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _hair_mesh
	multimesh.instance_count = count
	multimesh.visible_instance_count = count

	var hair_ids: PackedInt32Array = PackedInt32Array()
	hair_ids.resize(count)
	var transforms: Array[Transform3D] = []
	transforms.resize(count)
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(count)
	var color_groups: PackedByteArray = PackedByteArray()
	color_groups.resize(count)

	# 山の面を作らない床 (描く上限に収まる本数の床) では、毛を床から LooseHairPiles.LAYER_HEIGHT_M (吹きだまりで最大 2 倍) までの層に重ねる
	var layered: bool = spec.get("floor_fur", false) and fur == null
	# 層より低い物 (敷物・床置きのスーツ掛けの台) の上にも毛を重ね、物を層に埋める。物の上では物の上面から層の上端までに
	# 置く。人物の足元 ("keep_clear") と層より高い物の下は今までどおり避ける (issue #133)
	var low_objects: Array = []
	if layered:
		if not spec.has("layer_exclusions"):
			spec["layer_exclusions"] = spec["exclusions"]
		low_objects = (spec["layer_exclusions"] as Array).filter(
			func(footprint: Dictionary) -> bool:
				return (
					not footprint.get("keep_clear", false)
					and float(footprint.get("height", INF)) < LooseHairPiles.LAYER_HEIGHT_M
				)
		)
		spec["exclusions"] = (spec["layer_exclusions"] as Array).filter(
			func(footprint: Dictionary) -> bool: return not low_objects.has(footprint)
		)
	# 後から足す毛 (猫が落とす毛) も低い物の上面に乗せる (_add_hair)。層の面の床は上の分岐で入れる
	if fur == null:
		spec["low_objects"] = low_objects
	if spec.has("layer_exclusions"):
		FloorDrift.split_open_under(spec)
	var nearby := HairNearby.new()
	for slot: int in range(count):
		var hair_id: int = start_id + slot
		hair_ids[slot] = hair_id
		_id_to_surface[hair_id] = surface_idx
		_id_to_slot[hair_id] = slot

		var xform: Transform3D = _random_hair_transform(spec, _hair_aabb, rng)
		if layered:
			var bottom: float = maxf(0.0, LooseHairPiles.covered_height(xform.origin, low_objects))
			var top: float = LooseHairPiles.LAYER_HEIGHT_M * FloorDrift.loose_scale(spec, xform.origin)
			xform.origin.y += bottom + rng.randf() * maxf(0.0, top - bottom)
		var color: Color = (
			pick_hair_color(rng)
			if groups.is_empty()
			else pick_hair_color_in_group(rng, groups[slot])
		)
		transforms[slot] = xform
		nearby.put(slot, xform.origin)
		colors[slot] = color
		color_groups[slot] = classify_hair_color(color)
		multimesh.set_instance_transform(slot, xform)
		multimesh.set_instance_color(slot, color)

	var multimesh_instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	multimesh_instance.name = "HairSurface_%s" % str(spec["name"])
	multimesh_instance.multimesh = multimesh
	multimesh_instance.material_override = _hair_material
	multimesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(multimesh_instance)
	if fur != null:
		multimesh_instance.add_child(fur)

	return {
		"instance": multimesh_instance,
		"multimesh": multimesh,
		"hair_ids": hair_ids,
		"transforms": transforms,
		"colors": colors,
		"groups": color_groups,
		"buried": buried,
		"draw_cap": count,
		"nearby": nearby,
		"piled": layered,
	}
