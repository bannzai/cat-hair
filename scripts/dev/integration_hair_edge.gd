extends RefCounted
## 粘着ローラーとスポンジが、毛のある範囲でだけ転がる・こすること (issue #261) を、メインシーンの道具で確かめる。

## 道具の識別子と、半径・触れる上限
const Catalog := preload("res://scripts/tools/tool_catalog.gd")
## 1 歩の長さ・紙 1 枚で転がす回数・取りこぼしの割合
const Rules := preload("res://scripts/tools/tool_rules.gd")
## 道具を買う操作の種類
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 床の毛へ照準を合わせる操作
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 毛の無い所を作る手順
const BarePatch := preload("res://scripts/dev/bare_patch.gd")
## 毛の端の計算
const SweepBand := preload("res://scripts/tools/sweep_band.gd")
## 毛の長さ
const HairLook := preload("res://scripts/hair_look.gd")
## 押した所から毛の無くなる所までの距離 (m)。2 歩目の帯 (0.15〜0.30 m) の途中に置く
const EDGE_M: float = 0.20
## 毛を消す範囲 (m)。転がす先 (0.60 m) で、どちらの道具の半径 (最大 0.25 m) の中にも毛を残さない
const CLEAR_REACH_M: float = 1.2
## 毛のある所を続けて転がす歩数。押した回と合わせて 6 回で、紙 1 枚の 4 回を超えて 2 枚目に入る
const CONTINUOUS_STEPS: int = 5
## 狙う範囲に要る毛の最低の本数。1 回取った後にも、取りこぼしが 2 本以上残る見込みの数
const MIN_HAIRS: int = 12
## 取りこぼしの抽選のシード
const RNG_SEED: int = 20270101


## 2 つの道具で、毛のある所だけの転がしと、毛の途切れる所への転がしを確かめる。屋敷は tuning で組み直したまま返す
static func verify(tree: SceneTree, main: Node3D, state: Node, tuning: MansionTuning) -> void:
	for tool_id: StringName in [Catalog.TOOL_LINT_ROLLER, Catalog.TOOL_RUBBER_GLOVE]:
		if await _prepare(tree, main, state, tuning, tool_id):
			_verify_on_hair(tree, main, state, tool_id)
		if await _prepare(tree, main, state, tuning, tool_id):
			_verify_past_edge(tree, main, state, tool_id)
	state.apply_tuning_and_rebuild(tuning, false)
	await tree.process_frame


## 屋敷を組み直して道具を買い、床の毛を狙う。狙えなければ失敗にして false
static func _prepare(
	tree: SceneTree, main: Node3D, state: Node, tuning: MansionTuning, tool_id: StringName
) -> bool:
	state.apply_tuning_and_rebuild(tuning, false)
	await tree.process_frame
	var tool: Dictionary = Catalog.find_tool(tool_id)
	state.save_data.building_progress.money = int(tool["price"])
	state.purchase(GameStateScript.PURCHASE_TOOL, tool_id)
	main.tools.select_tool(tool_id)
	main.tools.set_rng_seed(RNG_SEED)
	var aimed: int = await HandAim.aim_at_floor_hairs(tree, main, float(tool["radius_m"]), MIN_HAIRS)
	await tree.process_frame
	tree._check(aimed >= 0, "%s で毛の途切れる所を試す床の毛を狙える" % tool["name"])
	return aimed >= 0


## 狙いの点からカメラへ近づく、表面に沿った向き (家具に遮られにくく、届く距離に収まる)
static func _toward_camera(main: Node3D, target: Dictionary) -> Vector3:
	var normal: Vector3 = main.mansion_world.get_surface_def(target["surface_index"]).basis.y
	return (
		(main.player.get_camera().global_position - target["point"]).slide(normal.normalized())
		.normalized()
	)


## 毛のある所を続けて転がした時に取れる本数を、同じシードの乱数と取りこぼしの割合から求めた本数と比べる。
## 紙は 4 回ごとに 1 枚減る
static func _verify_on_hair(
	tree: SceneTree, main: Node3D, state: Node, tool_id: StringName
) -> void:
	var tools: ToolController = main.tools
	var tool: Dictionary = Catalog.find_tool(tool_id)
	var target: Dictionary = main.hand.aim_target()
	var side: Vector3 = _toward_camera(main, target)
	var origin: Vector3 = target["point"]
	var owned: OwnedTool = state.find_owned_tool(tool_id)
	var paper_before: int = owned.consumable_count
	var results: Array[Dictionary] = []
	var on_used: Callable = func(result: Dictionary) -> void: results.append(result)
	tools.tool_used.connect(on_used)
	tools.use_selected_tool_at(target)
	for step: int in range(1, CONTINUOUS_STEPS + 1):
		target["point"] = origin + side * Rules.ROLL_STEP_M * step
		tools.stroke_toward(target, INF)
	tools.tool_used.disconnect(on_used)
	var surface_type: StringName = (
		main.mansion_world.get_surface_def(target["surface_index"]).surface_type
	)
	var ratio: float = Rules.miss_ratio(tool_id, owned.level, surface_type)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = RNG_SEED
	var removed: Array[int] = []
	var expected: Array[int] = []
	for result: Dictionary in results:
		removed.append(int(result["removed"]))
		var hits: int = 0
		for _hair: int in range(mini(int(result["in_range"]) - 1, int(tool["max_hairs"]))):
			hits += 1 if rng.randf() >= ratio else 0
		expected.append(hits)
	var uses: int = CONTINUOUS_STEPS + 1
	var paper: int = (
		ceili(float(uses) / Rules.ROLL_STEPS_PER_SHEET)
		if tool_id == Catalog.TOOL_LINT_ROLLER else 0
	)
	tree._check(
		removed.size() == uses and removed.min() > 0 and removed == expected
		and paper_before - owned.consumable_count == paper,
		"%sを毛のある所で %d 回分続けて動かすと、毎回毛が取れ、紙は %d 枚減る (取れた本数 %s・見込み %s・紙 %d 枚)"
		% [tool["name"], uses, paper, removed, expected, paper_before - owned.consumable_count],
	)
	tree._check(
		tools.get_trace().get_child_count() == CONTINUOUS_STEPS,
		"%sを毛のある所で続けて動かすと、跡の帯が途切れずに %d 本並ぶ" % [tool["name"], CONTINUOUS_STEPS],
	)


## 毛の途切れる所へ転がすと、跡は毛のあった範囲で止まり、その先では跡も紙も転がせる残りも変わらず、道具は手元に戻るか
static func _verify_past_edge(
	tree: SceneTree, main: Node3D, state: Node, tool_id: StringName
) -> void:
	var tools: ToolController = main.tools
	var label: String = Catalog.find_tool(tool_id)["name"]
	var target: Dictionary = main.hand.aim_target()
	var side: Vector3 = _toward_camera(main, target)
	var origin: Vector3 = target["point"]
	var bare: Vector3 = origin + side * Rules.ROLL_STEP_M * 4.0
	var owned: OwnedTool = state.find_owned_tool(tool_id)
	BarePatch.clear_beyond(
		main.mansion_world.get_hair_field(), target["surface_index"], origin, side, EDGE_M,
		CLEAR_REACH_M
	)
	tools.use_selected_tool_at(target)
	main.player.look_at_point(bare)
	tools._update_aim()
	_verify_stops_at_edge(tree, main, target, bare, label)
	target["point"] = origin + side * Rules.ROLL_STEP_M
	tools.stroke_toward(target, INF)
	_verify_partial_band(tree, main, target, side, label)
	var bands: int = tools.get_trace().get_child_count()
	var paper: int = owned.consumable_count
	var steps_left: int = tools._roll_steps_left
	for step: int in [3, 4]:
		target["point"] = origin + side * Rules.ROLL_STEP_M * step
		tools.stroke_toward(target, INF)
	tree._check(
		tools.get_trace().get_child_count() == bands and owned.consumable_count == paper
		and tools._roll_steps_left == steps_left and tools._stroking,
		"%sを毛の無い所へ 2 歩動かしても、跡・紙・転がせる残りは変わらない (跡 %d → %d 本・残り %d → %d 回)"
		% [label, bands, tools.get_trace().get_child_count(), steps_left, tools._roll_steps_left],
	)
	tools._update_aim()
	tree._check(tools.held_view._released, "%sが毛のある所を通り終えると手元に戻る" % label)
	main.player.look_at_point(origin)
	tools._update_aim()
	tree._check(
		not tools.held_view._released and tools.held_view._point.distance_to(origin) < 0.05,
		"%sを押したまま毛のある所へ照準を戻すと、また毛に当たる" % label,
	)
	var result: Dictionary = tools.use_selected_tool_at(target)
	tree._check(
		bool(result["used"]) and int(result["touched"]) == 0 and owned.consumable_count == paper
		and tools.get_trace().mesh == null,
		"毛の無い所で%sを押しても、跡が出ず紙も減らない" % label,
	)


## 押した点 target から毛の無い点 bare へ 1 フレームで照準を振ると、道具は押した所に残らず、取れる毛がある最後の所まで
## 進んで止まるか。その点では半径の中に毛が 2 本以上あり、bare へ少し進むと 2 本未満になる
static func _verify_stops_at_edge(
	tree: SceneTree, main: Node3D, target: Dictionary, bare: Vector3, label: String
) -> void:
	var tools: ToolController = main.tools
	var field: Node3D = main.mansion_world.get_hair_field()
	var radius: float = float(Catalog.find_tool(tools.get_selected_tool_id())["radius_m"])
	var aim: Vector3 = main.hand.aim_target().get("point", Vector3.INF)
	var at: Vector3 = tools.held_view._point
	var counts: Array[int] = []
	for point: Vector3 in [at, at + (aim - at).normalized() * 0.04]:
		counts.append(field.find_hairs_near(target["surface_index"], point, radius, 2).size())
	var moved: float = at.distance_to(target["point"])
	tree._check(
		aim.distance_to(bare) < 0.05 and not tools.held_view._released and moved > 0.05
		and moved < EDGE_M + radius and counts[0] == 2 and counts[1] < 2,
		"%sを押したまま毛の無い所へ一気に振ると、道具は毛の端まで進んで止まる (押した所から %.2f m・毛 %s 本)"
		% [label, moved, counts],
	)
	# 端より先に当たっている時はそこに残り、照準より遠く・先端を挟んだ反対側・横に当たっている時は端へ移る
	var normal: Vector3 = main.mansion_world.get_surface_def(target["surface_index"]).basis.y
	var tip: Vector3 = target["point"]
	var ahead: Vector3 = at.lerp(aim, 0.5)
	var beside: Vector3 = tip + (ahead - tip).rotated(normal.normalized(), PI / 4.0)
	var edges: Array[Vector3] = []
	for held: Vector3 in [Vector3.INF, ahead, aim * 2.0 - at, tip * 2.0 - aim, beside]:
		edges.append(SweepBand.hair_edge(
			field, {"surface_index": target["surface_index"], "point": aim},
			target["surface_index"], tip, radius, held
		))
	tree._check(
		edges[0].distance_to(at) < 0.001 and edges[1] == ahead
		and edges.count(edges[0]) == 4,
		"%sの当たる点は、毛の端より先なら保たれ、照準より遠く・反対側・横にある時は毛の端へ移る (%s)" % [label, edges],
	)
	# 毛のある横の向きから毛の無い向きへ、照準を少しずつ回す
	var held: Vector3 = Vector3.INF
	var fewest: int = 2
	for step: int in range(31):
		var turned: Vector3 = (aim - tip).rotated(normal.normalized(), PI / 2.0 * (1.0 - step / 30.0))
		held = SweepBand.hair_edge(
			field, {"surface_index": target["surface_index"], "point": tip + turned},
			target["surface_index"], tip, radius, held
		)
		fewest = mini(
			fewest, field.find_hairs_near(target["surface_index"], held, radius, 2).size()
		)
	tree._check(fewest == 2, "%sの照準を横から毛の無い所へ少しずつ動かしても、道具は毛の無い所へ出ない" % label)
	tools.held_view.move_contact(ahead, normal)
	tools._update_aim()
	tree._check(
		tools.held_view._point.distance_to(ahead) < 0.001,
		"%sが毛の端より先に当たっている時、次のフレームで毛の端まで後戻りしない" % label,
	)


## target の点 (1 歩目の端) からもう 1 歩動かした帯の跡が、毛の根元のある範囲と毛の長さの分だけに付くか
static func _verify_partial_band(
	tree: SceneTree, main: Node3D, target: Dictionary, side: Vector3, label: String
) -> void:
	var tools: ToolController = main.tools
	var field: Node3D = main.mansion_world.get_hair_field()
	var radius: float = float(Catalog.find_tool(tools.get_selected_tool_id())["radius_m"])
	var from: Vector3 = target["point"]
	var farthest: float = -INF
	var count: int = 0
	for hair_id: int in field.find_hairs_near(
		target["surface_index"], from, 1.0, field.get_remaining_count()
	):
		var offset: Vector3 = field.get_hair_transform(hair_id).origin - from
		var along: float = offset.dot(side)
		if along >= 0.0 and along <= Rules.ROLL_STEP_M and (offset - side * along).length() <= radius:
			farthest = maxf(farthest, along)
			count += 1
	var bands: int = tools.get_trace().get_child_count()
	target["point"] = from + side * Rules.ROLL_STEP_M
	tools.stroke_toward(target, INF)
	var added: int = tools.get_trace().get_child_count() - bands
	var trace_end: float = -INF
	if added == 1:
		var band: MeshInstance3D = tools.get_trace().get_child(bands)
		var half: Vector2 = (band.mesh as PlaneMesh).size * 0.5
		for corner: Vector2 in [half, -half, Vector2(half.x, -half.y), Vector2(-half.x, half.y)]:
			var at: Vector3 = band.global_transform * Vector3(corner.x, 0.0, corner.y)
			trace_end = maxf(trace_end, (at - from).dot(side))
	tree._check(
		count >= 2 and absf(trace_end - (farthest + HairLook.HAIR_LENGTH_M)) < 0.001
		and trace_end < Rules.ROLL_STEP_M - 0.03,
		"%sの帯の途中で毛が途切れると、跡も毛のある所で終わる (毛 %d 本の端 %.3f m・跡の端 %.3f m・帯の長さ %.2f m)"
		% [label, count, farthest, trace_end, Rules.ROLL_STEP_M],
	)
