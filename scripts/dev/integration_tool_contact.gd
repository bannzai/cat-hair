extends RefCounted
## 毛の採取・手元に付いた毛・押したままの操作を、屋敷の入力から確かめる。

const Catalog := preload("res://scripts/tools/tool_catalog.gd")
const HandAim := preload("res://scripts/dev/hand_aim.gd")


## すべての手持ち道具を買った後に、床の毛を取る道具の接触を確かめる。
static func verify(tree: SceneTree, main: Node3D) -> void:
	for tool_id: StringName in [
		Catalog.TOOL_PACKING_TAPE, Catalog.TOOL_RUBBER_GLOVE, Catalog.TOOL_VACUUM, Catalog.TOOL_TWEEZERS
	]:
		main.tools.select_tool(tool_id)
		var radius: float = Catalog.find_tool(tool_id)["radius_m"]
		if await HandAim.aim_at_floor_hairs(tree, main, radius, 8) < 0:
			tree._check(false, "%s で狙える毛がある" % tool_id)
			continue
		await tree.process_frame
		var hairs: Node3D = main.tools.held_view.get_model().get_node_or_null("Contact/Hairs")
		if hairs == null:
			tree._check(false, "%s で毛が触れる部分がある" % tool_id)
			continue
		var state: Node = main.get_game_state()
		var before: int = state.get_total_remaining_hairs()
		Input.action_press(HandController.ACTION_PLUCK)
		await tree.process_frame
		await tree.process_frame
		var on_press: int = state.get_total_remaining_hairs()
		match tool_id:
			Catalog.TOOL_PACKING_TAPE:
				await tree.create_timer(0.3).timeout
				tree._check(before == state.get_total_remaining_hairs() and hairs.get_child_count() == 0,
					"テープを押し当てている間は床の毛が取れず、貼った面にも毛が付かない")
			Catalog.TOOL_RUBBER_GLOVE:
				await _swipe(tree, main, on_press)
			Catalog.TOOL_VACUUM:
				tree._check(hairs.get_child_count() > 0, "掃除機に向かって吸い込まれる毛がある")
				await tree.create_timer(1.1).timeout
				tree._check(state.get_total_remaining_hairs() < on_press, "押し続ける間に掃除機が再び吸う")
		Input.action_release(HandController.ACTION_PLUCK)
		await tree.create_timer(0.65).timeout
		tree._check(state.get_total_remaining_hairs() < before, "%s で床の毛が取れた" % tool_id)
		if tool_id == Catalog.TOOL_VACUUM:
			tree._check(hairs.get_child_count() == 0, "吸い終えた毛が吸い口から消える")
		else:
			tree._check(hairs.get_child_count() > 0, "%s の先に取れた毛が残る" % tool_id)
		if tool_id == Catalog.TOOL_PACKING_TAPE:
			var empty: Dictionary = main.hand.aim_target().duplicate()
			empty["point"] += Vector3.RIGHT * 100.0
			var result: Dictionary = main.tools.use_selected_tool_at(empty)
			await tree.create_timer(0.65).timeout
			tree._check(int(result.get("removed", 0)) == 0 and hairs.get_child_count() == 0,
				"毛の無い所に使い直すとテープに毛が付かない")


## 視点の静止中・横移動中・解放後の毛の本数を比べる。
static func _swipe(tree: SceneTree, main: Node3D, on_press: int) -> void:
	var state: Node = main.get_game_state()
	await tree.create_timer(0.5).timeout
	tree._check(state.get_total_remaining_hairs() == on_press, "スポンジを静止させると追加で毛が減らない")
	main.player.allow_uncaptured_look = true
	for motion: int in range(12):
		await tree._send_mouse_motion(Vector2(10.0, 0.0))
	await tree.create_timer(1.6).timeout
	tree._check(state.get_total_remaining_hairs() < on_press, "押したまま横にこすると通った帯の毛が取れる")
	Input.action_release(HandController.ACTION_PLUCK)
	var released: int = state.get_total_remaining_hairs()
	await tree._send_mouse_motion(Vector2(-60.0, 0.0))
	await tree.create_timer(0.3).timeout
	tree._check(state.get_total_remaining_hairs() == released, "スポンジを離して視点を戻しても毛は取れない")
	main.player.allow_uncaptured_look = false
