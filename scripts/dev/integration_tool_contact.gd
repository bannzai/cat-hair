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
		var start: Vector3 = main.hand.aim_target()["point"]
		var rest: Transform3D = main.tools.held_view.get_model().transform
		var before: int = state.get_total_remaining_hairs()
		Input.action_press(HandController.ACTION_PLUCK)
		await tree.process_frame
		await tree.process_frame
		var on_press: int = state.get_total_remaining_hairs()
		match tool_id:
			Catalog.TOOL_PACKING_TAPE:
				await tree.create_timer(0.3).timeout
				tree._check(hairs.global_position.distance_to(start) < 0.02,
					"押し当てたテープの面が床の照準に届く")
				tree._check(before == state.get_total_remaining_hairs() and hairs.get_child_count() == 0,
					"テープを押し当てている間は床の毛が取れず、貼った面にも毛が付かない")
			Catalog.TOOL_RUBBER_GLOVE:
				await _swipe(tree, main, on_press, radius)
			Catalog.TOOL_TWEEZERS:
				await tree.create_timer(0.24).timeout
				tree._check(hairs.global_position.distance_to(start) < 0.02,
					"ピンセットの先が床の毛に届き、つまんだ瞬間が見える")
			Catalog.TOOL_VACUUM:
				tree._check(hairs.get_child_count() > 0, "掃除機に向かって吸い込まれる毛がある")
				await tree.create_timer(1.1).timeout
				tree._check(state.get_total_remaining_hairs() < on_press, "押し続ける間に掃除機が再び吸う")
		var on_release: int = state.get_total_remaining_hairs()
		Input.action_release(HandController.ACTION_PLUCK)
		await tree.create_timer(0.65).timeout
		tree._check(state.get_total_remaining_hairs() < before, "%s で床の毛が取れた" % tool_id)
		if tool_id == Catalog.TOOL_VACUUM:
			tree._check(state.get_total_remaining_hairs() == on_release, "離した後は掃除機が毛を取らない")
			tree._check(hairs.get_child_count() == 0, "吸い終えた毛が吸い口から消える")
		else:
			tree._check(hairs.get_child_count() > 0, "%s の先に取れた毛が残る" % tool_id)
		if tool_id == Catalog.TOOL_PACKING_TAPE:
			var eye: Vector3 = main.player.get_camera().global_position
			var to_eye: Vector3 = hairs.global_position.direction_to(eye)
			tree._check((-hairs.global_basis.y).dot(to_eye) > 0.5,
				"はがした後、毛が付いた粘着面はカメラの方を向く")
			var empty: Dictionary = main.hand.aim_target().duplicate()
			empty["point"] += Vector3.RIGHT * 100.0
			var result: Dictionary = main.tools.use_selected_tool_at(empty)
			await tree.create_timer(0.65).timeout
			tree._check(int(result.get("removed", 0)) == 0 and hairs.get_child_count() == 0,
				"毛の無い所に使い直すとテープに毛が付かない")
		if tool_id == Catalog.TOOL_TWEEZERS:
			var model: Node3D = main.tools.held_view.get_model()
			var jaw: Node3D = model.get_node("ArmLeft")
			tree._check(absf(jaw.rotation.y) < 0.01 and model.position.y > rest.origin.y,
				"ピンセットの先が閉じ、毛をつまんだまま手元へ引き上げる")


## 視点の静止中・横移動中・解放後の毛の本数を比べる。
static func _swipe(tree: SceneTree, main: Node3D, on_press: int, radius: float) -> void:
	var state: Node = main.get_game_state()
	var field: Node3D = main.mansion_world.get_hair_field()
	var start: Dictionary = main.hand.aim_target()
	var untouched: PackedInt32Array = field.find_hairs_near(
		start["surface_index"], start["point"], radius + 0.65, field.get_remaining_count()
	)
	var outside_start: Array[int] = []
	for hair_id: int in untouched:
		if field.get_hair_transform(hair_id).origin.distance_to(start["point"]) > radius:
			outside_start.append(hair_id)
	await tree.create_timer(0.5).timeout
	tree._check(state.get_total_remaining_hairs() == on_press, "スポンジを静止させると追加で毛が減らない")
	main.player.allow_uncaptured_look = true
	var moved: float = 0.0
	for motion: int in range(120):
		await tree._send_mouse_motion(Vector2(6.0, 0.0))
		var target: Dictionary = main.hand.aim_target()
		if target.get("surface_index", -1) != start["surface_index"]:
			break
		moved = target["point"].distance_to(start["point"])
		if moved >= 0.65:
			break
	tree._check(moved >= 0.65, "同じ床の上でスポンジを動かす入力が届く (%.2f m)" % moved)
	await tree.create_timer(2.5).timeout
	tree._check(state.get_total_remaining_hairs() < on_press, "押したまま横にこすると通った帯の毛が取れる")
	var removed_beyond_start: bool = outside_start.any(
		func(id: int) -> bool: return not field.has_hair(id)
	)
	tree._check(removed_beyond_start,
		"こすった帯で、押した円の外の毛も取れる (候補 %d 本、視点の移動 %.2f m)" % [outside_start.size(), moved])
	Input.action_release(HandController.ACTION_PLUCK)
	var released: int = state.get_total_remaining_hairs()
	await tree._send_mouse_motion(Vector2(-60.0, 0.0))
	await tree.create_timer(0.3).timeout
	tree._check(state.get_total_remaining_hairs() == released, "スポンジを離して視点を戻しても毛は取れない")
	main.player.allow_uncaptured_look = false
