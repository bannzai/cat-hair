extends RefCounted
## 手元の道具を実際のクリックで使うところを、屋敷の床と猫島の桟橋で撮る。

## シーン内の床にある毛へ照準を合わせる。
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 撮影する道具の識別子を参照する。
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 押しながら床を往復する道具の判定。
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 撮影を始める時のゲーム状態を用意する。
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 録画用の進行で次の建物へ進む条件を満たす。
const SelfcheckNextBuildingScript := preload("res://scripts/dev/selfcheck_next_building.gd")
## 床の毛のある所の隣に、毛の無い所を作る。
const BarePatch := preload("res://scripts/dev/bare_patch.gd")

## 毛の途切れる所を撮る時の、押した所から毛の端までの距離と、振り切るまでの距離 (m)
const HAIR_EDGE_M: float = 0.25
const SWING_M: float = 0.8
## 振り切るまでのフレーム数。30 fps で 0.2 秒 (4 m / 秒) は、道具の進む速さの上限より速い、勢いよく振る速さ
const SWING_FRAMES: int = 6
## 接触中と採取後で床の毛を見比べられるよう、初めの範囲に残す最低本数。
const MIN_HAIRS: int = 5
## 往復中に道具の先と照準が離れてよい距離 (m)。毛の層の床では、先を当てた後に毛が取れて層が下がり、同じフレームの照準が
## その分だけ低くなる (CI run 51301566756 で最大 0.0018 m)。見た目で離れて見えない 5 mm までを許す
const MAX_CONTACT_GAP_M: float = 0.005
## 床に先を当て、接触中と採取後を撮る道具
const TOOL_IDS: Array[StringName] = [
	ToolCatalogScript.TOOL_PACKING_TAPE, ToolCatalogScript.TOOL_RUBBER_GLOVE,
	ToolCatalogScript.TOOL_VACUUM, ToolCatalogScript.TOOL_TWEEZERS,
]


## 同じ初期状態・同じ乱数から道具ごとに床の毛を取り、動画から切り出すフレーム番号を残す
static func record(tree: SceneTree, main: Node3D, mouse_button: Callable) -> bool:
	var state: Node = main.get_game_state()
	var tuning: MansionTuning = MansionTuning.from_cmdline_args(
		OS.get_cmdline_user_args(), state.get_tuning()
	)
	main.auto_advance_time = false
	var tools := ToolCatalogScript.hand_held_tools()
	tools.append(ToolCatalogScript.find_tool(ToolCatalogScript.TOOL_NET))
	for tool: Dictionary in tools:
		var tool_id: StringName = tool["id"]
		if tool_id == ToolCatalogScript.TOOL_HAND:
			continue
		main.hud.visible = ToolRulesScript.sweeps_along_path(tool_id)
		state.apply_tuning_and_rebuild(tuning, false)
		while not ToolCatalogScript.available(tool, state.current_layout.building_id):
			SelfcheckNextBuildingScript.make_everyone_happy(state)
			if state.next_building.advance() == null:
				push_error("録画する道具の売り場に進めない: %s" % tool_id)
				return false
		state.save_data.building_progress.money = int(tool["price"])
		state.purchase(GameStateScript.PURCHASE_TOOL, tool_id)
		if not main.tools.select_tool(tool_id):
			push_error("録画する道具を選べない: %s" % tool_id)
			return false
		main.tools.set_rng_seed(20261211)
		var radius: float = float(tool["radius_m"])
		if tool_id == ToolCatalogScript.TOOL_GLOW_LIGHT:
			radius = 0.3
		if tool_id == ToolCatalogScript.TOOL_BRUSH:
			if not await aim_for_brushing(tree, main):
				push_error("ブラシが届く猫を狙えない")
				return false
		elif tool_id == ToolCatalogScript.TOOL_NET:
			if await HandAim.aim_at_first_room_hair(tree, main, MansionLayout.SURFACE_PIER) < 0:
				push_error("網が届く桟橋の毛を狙えない")
				return false
		elif await HandAim.aim_at_floor_hairs(tree, main, radius, MIN_HAIRS) < 0:
			push_error("%s が届く床の毛を狙えない" % tool_id)
			return false
		await tree.create_timer(0.35).timeout
		_mark("before", tool_id)
		if not TOOL_IDS.has(tool_id) and tool_id != ToolCatalogScript.TOOL_LINT_ROLLER:
			mouse_button.call(true)
			await tree.create_timer(0.09).timeout
			if not main.tools.held_view.is_jabbing():
				push_error("%s を使えない" % tool_id)
				return false
			_mark("during", tool_id)
			mouse_button.call(false)
			await tree.create_timer(0.35).timeout
			_mark("after", tool_id)
		elif not await capture_contact(tree, main, tool_id, mouse_button, _mark.bind(tool_id)):
			return false
		await tree.create_timer(0.5).timeout
		if ToolRulesScript.sweeps_along_path(tool_id) and not await _record_hair_edge(
			tree, main, tuning, tool_id, mouse_button
		):
			return false
	return true


## 毛のある所から毛の無い所へ、押したまま勢いよく振る操作を撮る (issue #261)。振り切る直前と、振り切って押し続けた後の
## フレームを残す
static func _record_hair_edge(
	tree: SceneTree, main: Node3D, tuning: MansionTuning, tool_id: StringName, mouse_button: Callable
) -> bool:
	var state: Node = main.get_game_state()
	state.apply_tuning_and_rebuild(tuning, false)
	var tool: Dictionary = ToolCatalogScript.find_tool(tool_id)
	state.save_data.building_progress.money = int(tool["price"])
	state.purchase(GameStateScript.PURCHASE_TOOL, tool_id)
	main.tools.select_tool(tool_id)
	main.tools.set_rng_seed(20261211)
	if await HandAim.aim_at_floor_hairs(tree, main, float(tool["radius_m"]), MIN_HAIRS) < 0:
		push_error("%s で毛の途切れる所を撮る床の毛を狙えない" % tool_id)
		return false
	var start: Dictionary = main.hand.aim_target()
	var side: Vector3 = await _swing_direction(tree, main, start)
	if side == Vector3.ZERO:
		push_error("%s をどの向きに振っても床を外れる" % tool_id)
		return false
	BarePatch.clear_beyond(
		main.mansion_world.get_hair_field(), start["surface_index"], start["point"], side,
		HAIR_EDGE_M, SWING_M * 2.0
	)
	await tree.create_timer(0.5).timeout
	_mark("edge-before", tool_id)
	mouse_button.call(true)
	await tree.create_timer(0.25).timeout
	for step: int in range(1, SWING_FRAMES + 1):
		main.player.look_at_point(start["point"] + side * SWING_M * step / SWING_FRAMES)
		await tree.process_frame
	_mark("edge-swing", tool_id)
	# 粘着ローラーの帯の先端 (0.5 m / 秒) が、振り切った照準に追い付くまで押し続ける
	await tree.create_timer(1.8).timeout
	_mark("edge-held", tool_id)
	mouse_button.call(false)
	await tree.create_timer(0.35).timeout
	return true


## start から SWING_M 振り切るまで照準が同じ面に留まる向き。画面の右・左・手前の順に試し、どれも外れるなら Vector3.ZERO
static func _swing_direction(tree: SceneTree, main: Node3D, start: Dictionary) -> Vector3:
	var right: Vector3 = main.player.get_camera().global_basis.x.slide(Vector3.UP).normalized()
	var near: Vector3 = (main.player.global_position - start["point"]).slide(Vector3.UP).normalized()
	var found: Vector3 = Vector3.ZERO
	for side: Vector3 in [right, -right, near]:
		var stays: bool = true
		for part: int in range(1, 6):
			main.player.look_at_point(start["point"] + side * SWING_M * part / 5.0)
			await tree.process_frame
			await tree.process_frame
			stays = stays and main.hand.aim_target().get("surface_index", -1) == start["surface_index"]
		if stays:
			found = side
			break
	main.player.look_at_point(start["point"])
	await tree.process_frame
	await tree.process_frame
	return found


## 1 部屋の録画では猫同士が重なることがあるため、実際にブラシが届く猫を探す。
static func aim_for_brushing(tree: SceneTree, main: Node3D) -> bool:
	for route: Dictionary in main.get_game_state().automation.get_cat_routes():
		if await HandAim.aim_at_cat(tree, main, route["cat_id"]):
			return true
	return false


## 床で道具を使い、接触中と離した直後を capture_stage に渡す。入力と採取を静止画と録画でそろえる。
static func capture_contact(
	tree: SceneTree, main: Node3D, tool_id: StringName, mouse_button: Callable, capture_stage: Callable
) -> bool:
	var start: Vector3 = main.hand.aim_target()["point"]
	var state: Node = main.get_game_state()
	var before: int = state.get_total_remaining_hairs()
	var across: Vector3 = Vector3.ZERO
	if ToolRulesScript.sweeps_along_path(tool_id):
		across = await _side_on_floor(tree, main, start)
		if across == Vector3.ZERO:
			push_error("%s を左右どちらに振っても床を外れる" % tool_id)
			return false
	mouse_button.call(true)
	var during_ok: bool
	if ToolRulesScript.sweeps_along_path(tool_id):
		during_ok = await _wipe_floor(tree, main, start, across, capture_stage)
	else:
		await tree.create_timer(0.25 if tool_id == ToolCatalogScript.TOOL_TWEEZERS else 0.23).timeout
		during_ok = await capture_stage.call("during")
	await tree.create_timer(0.45).timeout
	mouse_button.call(false)
	await tree.create_timer(0.35).timeout
	var after_ok: bool = await capture_stage.call("after")
	if state.get_total_remaining_hairs() >= before:
		push_error("撮影中に %s で毛が取れなかった" % tool_id)
		return false
	return during_ok and after_ok


## 往復の travel (0〜1) で狙う点。start から手前に引きながら、across の側へ 5 往復する
static func _wipe_point(main: Node3D, start: Vector3, across: Vector3, travel: float) -> Vector3:
	return (
		start
		+ (main.player.global_position - start).slide(Vector3.UP).normalized() * 0.30 * travel
		+ across * 0.32 * absf(sin(5.0 * PI * travel))
	)


## 画面の左右のうち、往復で振り切る点のどれでも照準が start と同じ面に留まる側の向き。どちらも外れるなら Vector3.ZERO。
## 道具を使う前に呼ぶ (視点を動かして確かめ、終わったら start を狙い直す)
static func _side_on_floor(tree: SceneTree, main: Node3D, start: Vector3) -> Vector3:
	var surface_index: int = main.hand.aim_target()["surface_index"]
	var right: Vector3 = main.player.get_camera().global_basis.x.slide(Vector3.UP).normalized()
	var found: Vector3 = Vector3.ZERO
	for side: Vector3 in [right, -right]:
		var stays: bool = true
		for swing: int in range(5):
			main.player.look_at_point(_wipe_point(main, start, side, 0.1 + 0.2 * swing))
			await tree.process_frame
			await tree.process_frame
			var aim: Dictionary = main.hand.aim_target()
			stays = stays and not aim.is_empty() and aim["surface_index"] == surface_index
		if stays:
			found = side
			break
	main.player.look_at_point(start)
	await tree.process_frame
	await tree.process_frame
	return found


## スポンジと粘着ローラーを押し当て、手前に引きながら across の側へ速く往復する
static func _wipe_floor(
	tree: SceneTree, main: Node3D, start: Vector3, across: Vector3, capture_stage: Callable
) -> bool:
	await tree.create_timer(0.25).timeout
	await tree.process_frame
	# 30 fps で 2 秒間に 5 往復し、採取の上限より速く視点を振る。
	var ok: bool = false
	var contact: Node3D = main.tools.held_view.get_model().get_node("Contact")
	var max_gap: float = 0.0
	for step: int in range(1, 61):
		main.player.look_at_point(_wipe_point(main, start, across, step / 60.0))
		await tree.process_frame
		var aim: Dictionary = main.hand.aim_target()
		if aim.is_empty():
			push_error("往復中に照準が床を外れた (フレーム %d)" % step)
			return false
		max_gap = maxf(max_gap, contact.global_position.distance_to(aim["point"]))
		if step == 30:
			ok = await capture_stage.call("during")
	print("%s 往復中の60フレームで照準との最大距離 %.6f m" % [main.tools.get_selected_tool_id(), max_gap])
	return ok and max_gap < MAX_CONTACT_GAP_M


## 直前に描いたフレームを静止画の保存対象にする
static func _mark(stage: String, tool_id: StringName) -> bool:
	print("PULL_FRAME %s-%s %d" % [tool_id, stage, Engine.get_frames_drawn() - 1])
	return true
