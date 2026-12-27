extends RefCounted
## 毛の採取・手元に付いた毛・押したままの操作を、屋敷の入力から確かめる。

## 検証する道具の識別子と採取範囲。
const Catalog := preload("res://scripts/tools/tool_catalog.gd")
## 紙の筒の半径から床に触れる位置を測る。
const Models := preload("res://scripts/tools/hand_tool_models.gd")
## 再生を担当するオーディオマネージャー。
const Audio := preload("res://scripts/audio/audio_manager.gd")
## 道具ごとに期待する効果音。
const Sounds := preload("res://scripts/audio/audio_catalog.gd")
## 床の毛へ照準を合わせる入力テスト用の操作。
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 道具の時計を進める 1 回の秒数 (project.godot の max_fps と同じ 60 fps の 1 フレーム)
const STEP_SECONDS: float = 1.0 / 60.0


## すべての手持ち道具を買った後に、床の毛を取る道具の接触を確かめる。
## 動きの途中を決まった時刻で見るため、道具の _process は止めて _advance_tools だけで進める
static func verify(tree: SceneTree, main: Node3D) -> void:
	main.tools.set_process(false)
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
		var audio: Audio = Audio.resolve(tree) as Audio
		var sound_count: int = audio.get_sfx_play_count()
		var target: Dictionary = main.hand.aim_target()
		var start: Vector3 = target["point"]
		var initial_height: float = main.tools.held_view.get_model().position.y
		var before: int = state.get_total_remaining_hairs()
		Input.action_press(HandController.ACTION_PLUCK)
		_advance_tools(main, 2.0 * STEP_SECONDS)
		var on_press: int = state.get_total_remaining_hairs()
		match tool_id:
			Catalog.TOOL_PACKING_TAPE:
				_advance_tools(main, 0.3)
				tree._check(hairs.global_position.distance_to(start) < 0.02,
					"押し当てたテープの面が床の照準に届く")
				tree._check(before == state.get_total_remaining_hairs() and hairs.get_child_count() == 0,
					"テープを押し当てている間は床の毛が取れず、貼った面にも毛が付かない")
			Catalog.TOOL_RUBBER_GLOVE:
				await _swipe(tree, main, on_press, radius, hairs)
			Catalog.TOOL_TWEEZERS:
				_advance_tools(main, 0.24)
				tree._check(hairs.global_position.distance_to(start) < 0.02,
					"ピンセットの先が床の毛に届き、つまんだ瞬間が見える")
			Catalog.TOOL_VACUUM:
				_vacuum(tree, main, hairs, start, on_press)
		var on_release: int = state.get_total_remaining_hairs()
		# Godot は同じフレームの中の押下と離しを is_action_just_pressed と is_action_just_released の両方で true にし、
		# ToolController はそれを短いクリックとして扱う。進めた回数だけ使い直さないよう、離すのは次のフレームにする
		await tree.process_frame
		Input.action_release(HandController.ACTION_PLUCK)
		_advance_tools(main, 0.65)
		tree._check(state.get_total_remaining_hairs() < before, "%s で床の毛が取れた" % tool_id)
		var sound: String = {
			Catalog.TOOL_PACKING_TAPE: Sounds.SFX_PEEL, Catalog.TOOL_TWEEZERS: Sounds.SFX_PINCH,
			Catalog.TOOL_RUBBER_GLOVE: Sounds.SFX_SCRUB, Catalog.TOOL_VACUUM: Sounds.SFX_SUCTION,
		}[tool_id]
		tree._check(audio.get_sfx_play_count() > sound_count and audio.get_last_sfx_event_name() == sound,
			"%s の動作で専用の音 %s が鳴る" % [tool_id, sound])
		if tool_id == Catalog.TOOL_VACUUM:
			tree._check(state.get_total_remaining_hairs() == on_release, "離した後は掃除機が毛を取らない")
			tree._check(hairs.get_child_count() == 0, "吸い終えた毛が吸い口から消える")
		else:
			tree._check(hairs.get_child_count() > 0, "%s の先に取れた毛が残る" % tool_id)
		if tool_id == Catalog.TOOL_PACKING_TAPE:
			var to_eye: Vector3 = hairs.global_position.direction_to(
				main.player.get_camera().global_position
			)
			tree._check((-hairs.global_basis.y).dot(to_eye) > 0.5,
				"はがした後、毛が付いた粘着面はカメラの方を向く")
		if tool_id == Catalog.TOOL_TWEEZERS:
			var model: Node3D = main.tools.held_view.get_model()
			tree._check(absf((model.get_node("ArmLeft") as Node3D).rotation.y) < 0.01
				and model.position.y > initial_height,
				"ピンセットの先が閉じ、毛をつまんだまま手元へ引き上げる")

		var empty: Dictionary = target.duplicate()
		empty["point"] += Vector3.RIGHT * 100.0
		sound_count = audio.get_sfx_play_count()
		var result: Dictionary = main.tools.use_selected_tool_at(empty)
		tree._check(int(result["removed"]) == 0 and audio.get_sfx_play_count() == sound_count + 1
			and audio.get_last_sfx_event_name() == sound, "毛の無い所でも %s の動作音が鳴る" % tool_id)
		if tool_id == Catalog.TOOL_PACKING_TAPE:
			tree._check(hairs.get_child_count() == 0, "毛の無い所に使い直すとテープに毛が付かない")
			await _cancel_tape(tree, main)
		if tool_id == Catalog.TOOL_TWEEZERS:
			_check_hair_limit(tree, main, hairs)
			_check_fast_pinch(tree, main, hairs)
		if tool_id == Catalog.TOOL_VACUUM:
			_check_next_suction(tree, main, hairs, start)
			_check_suction_interval(tree, main, start)

	for tool_id: StringName in [
		Catalog.TOOL_RUBBER_GLOVE, Catalog.TOOL_LINT_ROLLER, Catalog.TOOL_VACUUM
	]:
		main.tools.select_tool(tool_id)
		if await HandAim.aim_at_floor_hairs(tree, main, 0.25, 5) < 0:
			tree._check(false, "%s の追従を測る床の毛がある" % tool_id)
			continue
		_check_tracking(tree, main, tool_id)
	main.tools.set_process(true)


## 描画のフレームの長さに関わらず、道具の時計を STEP_SECONDS ずつ、合わせて seconds 秒進める。
static func _advance_tools(main: Node3D, seconds: float) -> void:
	for _step: int in range(roundi(seconds / STEP_SECONDS)):
		main.tools._process(STEP_SECONDS)


## 採取が次の帯へ進む前に急に視点を振って戻し、毎回そのフレームの照準と道具の接触面を比べる。
static func _check_tracking(tree: SceneTree, main: Node3D, tool_id: StringName) -> void:
	var model: Node3D = main.tools.held_view.get_model()
	var rest: Transform3D = model.transform
	var start: Vector3 = main.hand.aim_target()["point"]
	var toward: Vector3 = (main.player.global_position - start).slide(Vector3.UP).normalized()
	Input.action_press(HandController.ACTION_PLUCK)
	main.tools._process(0.25)
	var remaining: int = main.get_game_state().get_total_remaining_hairs()
	var max_gap: float = 0.0
	var max_ring_gap: float = 0.0
	for distance: float in [0.3, 0.05, 0.4, 0.4, 0.0]:
		main.player.look_at_point(start + toward * distance)
		main.tools._process(0.01)
		var aim: Dictionary = main.hand.aim_target()
		if aim.is_empty():
			tree._check(false, "%s の移動中も床を狙える" % tool_id)
			break
		var tip: Vector3
		if tool_id == Catalog.TOOL_LINT_ROLLER:
			var roll: Node3D = model.get_node("Roll")
			var radius: float = Models.ROLLER_RADIUS_M * roll.global_basis.y.length()
			tip = roll.global_position - Vector3.UP * radius
		else:
			tip = model.get_node("Contact").global_position
		max_gap = maxf(max_gap, tip.distance_to(aim["point"]))
		var ring: MeshInstance3D = main.tools.held_view.get_ring()
		tree._check(ring.visible, "%s を当てている面に輪が出る" % tool_id)
		max_ring_gap = maxf(max_ring_gap, ring.global_position.distance_to(aim["point"]))
	print("integration: %s 照準との最大距離 道具 %.6f m 輪 %.6f m" % [tool_id, max_gap, max_ring_gap])
	tree._check(max_gap < 0.001 and max_ring_gap < 0.01,
		"%s の先と輪が、視点を速く振ったフレームで照準に付いてくる" % tool_id)
	tree._check(main.get_game_state().get_total_remaining_hairs() == remaining,
		"%s で視点を速く振っても 0.05 秒で追加の毛は取れない" % tool_id)
	if tool_id != Catalog.TOOL_VACUUM:
		main.player.look_at_point(main.player.get_camera().global_position + Vector3.UP)
		main.tools._process(0.25)
		tree._check(not main.tools.held_view.get_ring().visible, "%s が届かないと輪が消える" % tool_id)
		main.tools._process(0.4)
		tree._check(model.position.distance_to(rest.origin) < 0.05, "%s は照準を外すと手元に戻る" % tool_id)
		main.player.look_at_point(start)
		main.tools._process(0.01)
		var contact: Node3D = model.get_node("Contact")
		tree._check(contact.global_position.distance_to(main.hand.aim_target()["point"]) < 0.001,
			"%s は床へ照準を戻したフレームで接触し直す" % tool_id)
	Input.action_release(HandController.ACTION_PLUCK)
	main.tools._process(0.01)
	main.tools.held_view.animate(0.4)
	tree._check(model.position.distance_to(rest.origin) < 0.05, "%s を離すと手元に戻る" % tool_id)


## 天井を向いて戻る間も押し続けた時の吸引と、吸い口へ動く毛を実際の位置で確かめる。
static func _vacuum(
	tree: SceneTree, main: Node3D, hairs: Node3D, start: Vector3, on_press: int,
) -> void:
	tree._check(hairs.get_child_count() > 0, "掃除機に向かって吸い込まれる毛がある")
	if hairs.get_child_count() > 0:
		var fur: Node3D = hairs.get_child(0)
		var from: Vector3 = fur.global_position
		_advance_tools(main, 0.24)
		tree._check(fur.get_parent() == hairs and fur.global_position.y > from.y + 0.05,
			"吸い込む途中の毛が床から浮き上がる")
		var distance: float = hairs.global_position.distance_to(
			main.hand.aim_target().get("point", Vector3.INF)
		)
		var tilt: float = hairs.global_basis.y.dot(Vector3.UP)
		tree._check(distance < 0.02 and tilt < 0.95,
			"掃除機は採取後の表面に先を傾けて当てる (現在の照準との差 %.3f m、法線の内積 %.2f)" % [distance, tilt])
		if fur.get_parent() == hairs:
			var middle_distance: float = fur.global_position.distance_to(hairs.global_position)
			_advance_tools(main, 0.18)
			tree._check(fur.get_parent() == hairs
				and fur.global_position.distance_to(hairs.global_position) < middle_distance,
				"床から浮いた毛が、消える前に吸い口へ近づく")
	var state: Node = main.get_game_state()
	_advance_tools(main, 0.65)
	tree._check(state.get_total_remaining_hairs() < on_press, "押し続ける間に掃除機が再び吸う")
	main.player.look_at_point(main.player.get_camera().global_position + Vector3.UP)
	var pack: OwnedTool = state.find_owned_tool(Catalog.TOOL_VACUUM)
	var pack_before: int = pack.consumable_count
	_advance_tools(main, 0.6)
	tree._check(main.hand.aim_target().is_empty() and pack.consumable_count == pack_before,
		"表面を外れた掃除機は、押したままでもパックを消費しない")
	pack.consumable_count = 1
	main.player.look_at_point(start)
	_advance_tools(main, 0.7)
	tree._check(pack.consumable_count == 0 and main.tools.get_last_message().contains("パック"),
		"照準を戻すと吸引が再開し、最後の1回を使った後はパックが一杯で止まる")
	var after_stop: int = state.get_total_remaining_hairs()
	pack.consumable_count = pack_before
	_advance_tools(main, 0.55)
	tree._check(state.get_total_remaining_hairs() == after_stop
		and pack.consumable_count == pack_before,
		"パック切れで停止した後は、押し直すまで再び吸わない")


## 貼った後の持ち替え・買い物・届く範囲の外への移動で、離しても毛を取らない。
static func _cancel_tape(tree: SceneTree, main: Node3D) -> void:
	var state: Node = main.get_game_state()
	for interruption: String in ["持ち替え", "買い物", "離れる"]:
		main.tools.select_tool(Catalog.TOOL_PACKING_TAPE)
		if await HandAim.aim_at_floor_hairs(tree, main, 0.18, 6) < 0:
			tree._check(false, "テープを押し当てる床の毛を狙える")
			return
		var before: int = state.get_total_remaining_hairs()
		var point: Vector3 = main.hand.aim_target()["point"]
		Input.action_press(HandController.ACTION_PLUCK)
		_advance_tools(main, 0.22)
		var contact: Node3D = main.tools.held_view.get_model().get_node("Contact")
		tree._check(contact.global_position.distance_to(point) < 0.02, "%sの前にテープが床に届く" % interruption)
		match interruption:
			"持ち替え":
				main.tools.select_tool(Catalog.TOOL_TWEEZERS)
				main.tools.select_tool(Catalog.TOOL_PACKING_TAPE)
			"買い物":
				main.open_tool_shop()
				main.close_tool_shop()
			"離れる":
				main.player.set_spawn(main.player.global_position + Vector3.RIGHT * 4.0, 0.0)
		await tree.physics_frame
		Input.action_release(HandController.ACTION_PLUCK)
		_advance_tools(main, 2.0 * STEP_SECONDS)
		tree._check(before == state.get_total_remaining_hairs(), "テープを貼った後に%sと、離しても採取しない" % interruption)


## 閉じた先をまだ引き上げていない時に押し直すと、開いた先は手元から再出発する。
static func _check_fast_pinch(tree: SceneTree, main: Node3D, hairs: Node3D) -> void:
	var target: Dictionary = main.hand.aim_target()
	if target.is_empty():
		tree._check(false, "ピンセットを続けて使える床を狙っている")
		return
	main.tools.use_selected_tool_at(target)
	main.tools.held_view.animate(0.33)
	var point: Vector3 = target["point"]
	tree._check(hairs.global_position.distance_to(point) < 0.02, "連打の直前にピンセットが床に届く")
	Input.action_press(HandController.ACTION_PLUCK)
	main.tools._process(0.01)
	tree._check(
		hairs.global_position.distance_to(point) > 0.15
		and main.tools.held_view.get_model().get_node("ArmLeft").rotation.y > 0.1,
		"すぐに押し直しても、ピンセットの先は手元で開いてから床へ向かう"
	)
	Input.action_release(HandController.ACTION_PLUCK)
	main.tools._process(0.01)


## 吸い始めた直後に天井へ照準を外して戻しても、次の吸引までは合計 0.5 秒を要する。
static func _check_suction_interval(tree: SceneTree, main: Node3D, point: Vector3) -> void:
	var pack: OwnedTool = main.get_game_state().find_owned_tool(Catalog.TOOL_VACUUM)
	var ceiling: Vector3 = main.player.get_camera().global_position + Vector3.UP
	var before: int = pack.consumable_count
	main.player.look_at_point(ceiling)
	Input.action_press(HandController.ACTION_PLUCK)
	main.tools._process(0.01)
	tree._check(main.hand.aim_target().is_empty() and pack.consumable_count == before,
		"掃除機を天井に向けて押すと、パックは減らない")
	main.player.look_at_point(point)
	main.tools._process(0.01)
	tree._check(pack.consumable_count == before - 1, "押したまま初めて床を向くとすぐに吸う")
	main.player.look_at_point(ceiling)
	main.tools._process(0.25)
	main.player.look_at_point(point)
	main.tools._process(0.24)
	tree._check(pack.consumable_count == before - 1, "床へ向き直っても前回から0.49秒では吸わない")
	main.tools._process(0.02)
	tree._check(pack.consumable_count == before - 2, "天井を向いた時間も含めて0.51秒で再び吸う")
	Input.action_release(HandController.ACTION_PLUCK)
	main.tools._process(0.01)


## 少量から紙1枚で取れる最大量まで毛が増え、上限を超えても表示を増やし続けない。
static func _check_hair_limit(tree: SceneTree, main: Node3D, hairs: Node3D) -> void:
	var points: PackedVector3Array = []
	var colors: PackedColorArray = []
	points.resize(40)
	colors.resize(40)
	colors.fill(Color("cf7131"))
	main.tools.held_view.collect_hairs(points, colors)
	tree._check(hairs.get_child_count() == 40, "取れた毛が40本ならすべて描く")
	var first: MeshInstance3D = hairs.get_child(0)
	tree._check(hairs.get_children().any(func(hair: MeshInstance3D) -> bool:
		return hair.mesh.get_aabb() != first.mesh.get_aabb()
	), "持ち上げた毛は向きや倍率だけでなく毛筋の形も異なる")
	var material: StandardMaterial3D = first.material_override
	var arrays: Array = first.mesh.surface_get_arrays(0)
	tree._check(material.vertex_color_use_as_albedo and arrays[Mesh.ARRAY_COLOR] != null
		and arrays[Mesh.ARRAY_COLOR][0].to_html() == "cf7131ff",
		"取った毛の色は床と同じく頂点色として渡す")
	tree._check(material.albedo_texture == preload("res://assets/textures/hair_wisp_card.png")
		and material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
		and material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL
		and arrays[Mesh.ARRAY_TEX_UV] != null,
		"手元でも床と同じ毛束を透かし、室内光を受ける")
	points.resize(200)
	colors.resize(200)
	colors.fill(Color.WHITE)
	main.tools.held_view.collect_hairs(points, colors)
	tree._check(hairs.get_child_count() == 240, "40本の後に200本取ると240本まで増える")
	main.tools.held_view.collect_hairs(
		PackedVector3Array([Vector3.ZERO]), PackedColorArray([Color.WHITE])
	)
	tree._check(hairs.get_child_count() == 240, "241本目で手元に描く毛の上限を超えない")


## 吸い口に到着する直前に次の吸引が来ても、次に取った毛が床の位置に現れる。
static func _check_next_suction(
	tree: SceneTree, main: Node3D, hairs: Node3D, start: Vector3,
) -> void:
	var roots: PackedVector3Array = []
	var colors: PackedColorArray = []
	roots.resize(40)
	roots.fill(start)
	colors.resize(40)
	colors.fill(Color.WHITE)
	main.tools.held_view.collect_hairs(roots, colors)
	main.tools.held_view.animate(0.5)
	var next_root: Vector3 = start + Vector3.RIGHT * 0.2
	roots.fill(next_root)
	main.tools.held_view.collect_hairs(roots, colors)
	var new_roots: int = 0
	for hair: Node3D in hairs.get_children():
		if hair.global_position.is_equal_approx(next_root):
			new_roots += 1
	tree._check(new_roots == 40 and hairs.get_child_count() == 40,
		"40本を吸った0.5秒後に次の40本を吸うと、新しい毛が次の床の位置から動き出す")


## 視点の静止中・横移動中・解放後の毛の本数を比べる。
static func _swipe(
	tree: SceneTree, main: Node3D, on_press: int, radius: float, hairs: Node3D,
) -> void:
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
	var tuft: Node3D = hairs.get_child(0) if hairs.get_child_count() > 0 else null
	var fur_start: Vector3 = tuft.global_position if tuft != null else Vector3.ZERO
	_advance_tools(main, 0.5)
	tree._check(hairs.global_position.distance_to(start["point"]) < 0.02
		and hairs.global_basis.y.dot(Vector3.UP) > 0.99, "スポンジの面を床に平らに押し当てる")
	tree._check(tuft != null and tuft.global_position.distance_to(hairs.global_position) < 0.06
		and not tuft.global_position.is_equal_approx(fur_start), "床の毛がスポンジの前縁へ移動して残る")
	tree._check(state.get_total_remaining_hairs() == on_press, "スポンジを静止させると追加で毛が減らない")
	main.player.allow_uncaptured_look = true
	var moved: float = 0.0
	for motion: int in range(120):
		await tree._send_mouse_motion(Vector2(6.0, 0.0))
		_advance_tools(main, STEP_SECONDS)
		var target: Dictionary = main.hand.aim_target()
		if target.get("surface_index", -1) != start["surface_index"]:
			break
		moved = target["point"].distance_to(start["point"])
		if moved >= 0.65:
			break
	tree._check(moved >= 0.65, "同じ床の上でスポンジを動かす入力が届く (%.2f m)" % moved)
	_advance_tools(main, 2.5)
	tree._check(state.get_total_remaining_hairs() < on_press, "押したまま横にこすると通った帯の毛が取れる")
	var removed_beyond_start: bool = outside_start.any(
		func(id: int) -> bool: return not field.has_hair(id)
	)
	tree._check(removed_beyond_start,
		"こすった帯で、押した円の外の毛も取れる (候補 %d 本、視点の移動 %.2f m)" % [outside_start.size(), moved])
	var end: Vector3 = main.hand.aim_target()["point"]
	main.player.look_at_point(main.player.get_camera().global_position + Vector3.UP)
	_advance_tools(main, 0.55)
	tree._check(main.hand.aim_target().is_empty(), "押したままスポンジを表面から離す")
	main.player.look_at_point(end)
	_advance_tools(main, 0.3)
	tree._check(is_instance_valid(tuft) and tuft.get_parent() == hairs
		and hairs.global_position.distance_to(end) < 0.02, "床に触れ直したスポンジが集めた毛を持ち続ける")
	Input.action_release(HandController.ACTION_PLUCK)
	var released: int = state.get_total_remaining_hairs()
	await tree._send_mouse_motion(Vector2(-60.0, 0.0))
	_advance_tools(main, 0.3)
	tree._check(state.get_total_remaining_hairs() == released, "スポンジを離して視点を戻しても毛は取れない")
	main.player.allow_uncaptured_look = false
