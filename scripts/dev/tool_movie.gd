extends RefCounted
## 手元の道具を実際のクリックで使うところを、道具名を隠して同じ床で撮る。

const HandAim := preload("res://scripts/dev/hand_aim.gd")
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
const GameStateScript := preload("res://scripts/state/game_state.gd")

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
		if await HandAim.aim_at_floor_hairs(tree, main, float(tool["radius_m"]), 5) < 0:
			push_error("%s が届く床の毛を狙えない" % tool_id)
			return false
		var start: Vector3 = main.hand.aim_target()["point"]
		var toward: Vector3 = main.player.global_position - start
		toward.y = 0.0
		await tree.create_timer(0.35).timeout
		_mark(tool_id, "before")
		var before: int = state.get_total_remaining_hairs()
		mouse_button.call(true)
		if tool_id == ToolCatalogScript.TOOL_RUBBER_GLOVE:
			for step: int in range(1, 7):
				main.player.look_at_point(start + toward.normalized() * float(step) * 0.05)
				await tree.create_timer(0.08).timeout
				if step == 3:
					_mark(tool_id, "during")
		else:
			var delay: float = 0.09 if tool_id == ToolCatalogScript.TOOL_TWEEZERS else 0.23
			await tree.create_timer(delay).timeout
			_mark(tool_id, "during")
		await tree.create_timer(0.45).timeout
		mouse_button.call(false)
		await tree.create_timer(0.35).timeout
		_mark(tool_id, "after")
		if state.get_total_remaining_hairs() >= before:
			push_error("録画中に %s で毛が取れなかった" % tool_id)
			return false
		await tree.create_timer(0.5).timeout
	return true


## 直前に描いたフレームを静止画の保存対象にする
static func _mark(tool_id: StringName, stage: String) -> void:
	print("PULL_FRAME %s-%s %d" % [tool_id, stage, Engine.get_frames_drawn() - 1])
