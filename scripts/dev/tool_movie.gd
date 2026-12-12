extends RefCounted
## 手元の道具を実際のクリックで使うところを、道具名を隠して同じ床で撮る。

## シーン内の床にある毛へ照準を合わせる。
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 撮影する道具の識別子を参照する。
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 撮影を始める時のゲーム状態を用意する。
const GameStateScript := preload("res://scripts/state/game_state.gd")

## 接触中と採取後で床の毛を見比べられるよう、初めの範囲に残す最低本数。
const MIN_HAIRS: int = 5
## 貼る・こする・吸う・つまむ動きをこの順に撮る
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
	main.hud.hide()
	for tool_id: StringName in TOOL_IDS:
		state.apply_tuning_and_rebuild(tuning, false)
		var tool: Dictionary = ToolCatalogScript.find_tool(tool_id)
		state.save_data.building_progress.money = int(tool["price"])
		state.purchase(GameStateScript.PURCHASE_TOOL, tool_id)
		if not main.tools.select_tool(tool_id):
			push_error("録画する道具を選べない: %s" % tool_id)
			return false
		main.tools.set_rng_seed(20261211)
		if await HandAim.aim_at_floor_hairs(tree, main, float(tool["radius_m"]), MIN_HAIRS) < 0:
			push_error("%s が届く床の毛を狙えない" % tool_id)
			return false
		await tree.create_timer(0.35).timeout
		_mark("before", tool_id)
		if not await capture_contact(tree, main, tool_id, mouse_button, _mark.bind(tool_id)):
			return false
		await tree.create_timer(0.5).timeout
	return true


## 床で道具を使い、接触中と離した直後を capture_stage に渡す。入力と採取を静止画と録画でそろえる。
static func capture_contact(
	tree: SceneTree, main: Node3D, tool_id: StringName, mouse_button: Callable, capture_stage: Callable
) -> bool:
	var start: Vector3 = main.hand.aim_target()["point"]
	var state: Node = main.get_game_state()
	var before: int = state.get_total_remaining_hairs()
	mouse_button.call(true)
	var during_ok: bool
	if tool_id == ToolCatalogScript.TOOL_RUBBER_GLOVE:
		during_ok = await _wipe_floor(tree, main, start, capture_stage)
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


## スポンジを当ててから、立ち位置側に引きながら横へぬぐう。
## 左右のうち床の中心へ近づく側に振り、壁を越えずに同じ面をこする。
static func _wipe_floor(
	tree: SceneTree, main: Node3D, start: Vector3, capture_stage: Callable
) -> bool:
	var forward: Vector3 = main.player.global_position - start
	forward.y = 0.0
	forward = forward.normalized()
	var across: Vector3 = main.player.get_camera().global_basis.x.slide(Vector3.UP).normalized()
	var surface: MansionLayout.SurfaceDef = main.mansion_world.get_surface_def(
		main.hand.aim_target()["surface_index"]
	)
	if across.dot(surface.center - start) < 0.0:
		across = -across
	await tree.create_timer(0.25).timeout
	# 30 fps で 2 秒掛け、毛の間を横へ 32 cm 掃いてから戻る。最後は比較撮影と同じく手前 30 cm。
	var ok: bool = false
	for step: int in range(1, 61):
		var travel: float = float(step) / 60.0
		var lateral: float = 0.32 * sin(PI * travel)
		main.player.look_at_point(start + forward * 0.30 * travel + across * lateral)
		await tree.process_frame
		if step == 30:
			ok = await capture_stage.call("during")
	return ok


## 直前に描いたフレームを静止画の保存対象にする
static func _mark(stage: String, tool_id: StringName) -> bool:
	print("PULL_FRAME %s-%s %d" % [tool_id, stage, Engine.get_frames_drawn() - 1])
	return true
