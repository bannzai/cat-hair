extends RefCounted
## 同じ起動で開発者画面から 4 方式を選び、照準・在庫・実際に残る個体を検証しながら同じ場面を撮る。
## 比較の最中の買取業者の見た目の切り替えも確かめる。

## 接写時は 1.55 m の目線から約 28 cm の範囲を写し、中心の毛と隣の色を比較できるようにする。
const CLOSEUP_FOV: float = 10.0
## 既存の個別描画の色分類。
const HairField := preload("res://scripts/hair_field.gd")
## 通常の手で床の毛を取る半径。
const HandRules := preload("res://scripts/hand/hand_rules.gd")
## 初期本数は issue #99〜102 の比較条件。
const INITIAL_COUNTS: Array[int] = [99999, 9999999999, 9999999999, 9999999999]


## 通常の保存先を検証用の目印にし、4 方式の結果と比較終了後の通常データを照合する。
static func run(tree: SceneTree, main: Node3D, normal_path: String,
		snapshot: Callable = Callable()) -> String:
	var state: Node = main.get_game_state()
	var old_clock: bool = main.auto_advance_time
	main.auto_advance_time = false
	var old_hand: bool = main.hand.allow_uncaptured_pluck
	main.hand.allow_uncaptured_pluck = true
	if state.save_current_state() != OK:
		return "比較前の通常セーブを作れない"
	var original := FileAccess.get_file_as_bytes(normal_path)
	var memory: Dictionary = state.save_data.to_dict()
	var error := await _compare_modes(tree, main, snapshot)
	if main.comparison != null:
		if not main.dev_tuning_panel.visible:
			await _key(tree, KEY_F1)
		main.dev_tuning_panel.return_button.pressed.emit()
		await tree.process_frame
	main.hand.allow_uncaptured_pluck = old_hand
	main.auto_advance_time = old_clock
	if main.comparison != null or state.save_data.to_dict() != memory:
		return "比較から戻った通常プレイの状態が変わった " + error
	if FileAccess.get_file_as_bytes(normal_path) != original:
		return "比較の操作で通常の保存ファイルが変わった " + error
	if error.is_empty():
		error = await verify_trader_look(tree, main)
	return error


## 通常プレイの未保存分を残して比較を開始し、終了通知が通常の進行だけを書き出すか確かめる。
static func close_during_comparison(tree: SceneTree, main: Node3D, normal_path: String) -> bool:
	var state: Node = main.get_game_state()
	state.save_data.building_progress.money += 1
	var expected: Dictionary = state.save_data.to_dict()
	await _key(tree, KEY_F1)
	main.dev_tuning_panel.comparison_mode.select(1)
	main.dev_tuning_panel.compare_button.pressed.emit()
	state.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var restored := SaveStorage.load_from_path(normal_path)
	return main.comparison != null and restored != null and restored.to_dict() == expected


## 比較の最中に買取業者の見た目を選ぶと見えている比較の屋敷の体が替わり、比較の屋敷を作り直しても
## 選んだ見た目が残り、帽子の見た目に戻すと比較の屋敷と通常の屋敷の両方が戻るかを確かめる。
## 失敗の内容を返し、成功なら空の文字列を返す
static func verify_trader_look(tree: SceneTree, main: Node3D) -> String:
	var panel: Node = main.dev_tuning_panel
	await _key(tree, KEY_F1)
	panel.comparison_mode.select(1)
	panel.compare_button.pressed.emit()
	await tree.process_frame
	if main.comparison == null:
		return "比較を始められない"
	var error := ""
	await _select_trader_look(tree, main, MansionWorld.TraderLook.CAT_HOOD)
	if not _has_trader_model(main.comparison.world, "buyer_cat_hood"):
		error = "比較の最中に猫耳のフードを選んでも、見えている比較の屋敷の買取業者が替わらない"
	if error.is_empty():
		if not panel.visible:
			await _key(tree, KEY_F1)
		panel.compare_button.pressed.emit()
		await tree.process_frame
		if not _has_trader_model(main.comparison.world, "buyer_cat_hood"):
			error = "比較の屋敷を作り直すと、選んだ猫耳のフードが残らない"
	await _select_trader_look(tree, main, MansionWorld.TraderLook.HAT)
	if error.is_empty() and not _has_trader_model(main.comparison.world, "buyer"):
		error = "比較の最中に帽子の見た目に戻しても、比較の屋敷の買取業者が戻らない"
	if not panel.visible:
		await _key(tree, KEY_F1)
	panel.return_button.pressed.emit()
	await tree.process_frame
	if error.is_empty() and main.comparison != null:
		error = "比較から通常の屋敷に戻れない"
	if error.is_empty() and not _has_trader_model(main.mansion_world, "buyer"):
		error = "比較から戻った通常の屋敷の買取業者が帽子の見た目でない"
	return error


## 開発者調整画面を開いて、買取業者の見た目の欄で look を選ぶ
static func _select_trader_look(
	tree: SceneTree, main: Node3D, look: MansionWorld.TraderLook
) -> void:
	if not main.dev_tuning_panel.visible:
		await _key(tree, KEY_F1)
	var option: OptionButton = main.dev_tuning_panel.trader_look_option
	var index: int = option.get_item_index(look)
	option.select(index)
	option.item_selected.emit(index)
	await tree.process_frame


## 屋敷に選んだ買取業者の GLB が置かれているか。
static func _has_trader_model(world: MansionWorld, model: String) -> bool:
	var body: Node = world.get_node_or_null("Trader/Body")
	return (body != null and body.get_child_count() == 1
		and body.get_child(0).scene_file_path == "res://assets/models/%s.glb" % model)


## ボタンから毎回新品の比較用の屋敷に入り、同じ玄関のカメラで始まることを確かめる。
static func _compare_modes(tree: SceneTree, main: Node3D, snapshot: Callable) -> String:
	var camera: Camera3D = main.player.get_camera()
	var initial_view := Transform3D.IDENTITY
	for mode: int in range(INITIAL_COUNTS.size()):
		await _key(tree, KEY_F1)
		if not main.dev_tuning_panel.visible:
			return "F1 で方式を選べない"
		if mode == 0 and not await _shot(snapshot, "menu"):
			return "比較の選択画面の保存失敗"
		main.dev_tuning_panel.comparison_mode.select(mode)
		main.dev_tuning_panel.compare_button.pressed.emit()
		var session: Node = main.comparison
		if session == null or session.mode != mode or session.remaining() != INITIAL_COUNTS[mode]:
			return "方式 %d が所定の初期本数で始まらない" % mode
		if mode == 0:
			initial_view = camera.global_transform
			var perf_shown: bool = main.perf_overlay.visible
			await _key(tree, KEY_F3)
			if main.perf_overlay.visible == perf_shown:
				return "比較中に F3 で計測値の表示を切り替えられない"
			await _key(tree, KEY_F3)
			if main.perf_overlay.visible != perf_shown:
				return "比較中に F3 で計測値の表示を元に戻せない"
		elif not camera.global_transform.is_equal_approx(initial_view):
			return "方式 %d の初期視点がほかの方式と異なる" % mode
		var view_fov := camera.fov
		var error := await _verify_pick(tree, main, session, snapshot)
		main.player.set_physics_process(true)
		camera.fov = view_fov
		if not error.is_empty():
			return "方式 %d %s" % [mode, error]
	return ""


## 入力で狙った ID のみが消えること、隣の異色を含む全可視 ID の位置と在庫を照合する。
static func _verify_pick(tree: SceneTree, main: Node3D, session: Node,
		snapshot: Callable) -> String:
	var player: FirstPersonPlayer = main.player
	var camera: Camera3D = player.get_camera()
	var target: int = await _aim(tree, session, main)
	if target < 0:
		return "玄関に異色の隣の毛が見える照準を作れない"
	player.set_physics_process(false)
	var visible := _hairs(session)
	var point: Vector3 = visible[target].origin
	var expected_color := _color(session, target)
	var neighbor := _other_color(session, visible, target)
	if neighbor < 0:
		return "異色の隣の毛が見えない"
	var neighbor_color := _color(session, neighbor)
	if snapshot.is_valid() and (_drawn_color(session, target) != expected_color
			or _drawn_color(session, neighbor) != neighbor_color):
		return "描画された照準の毛と隣の毛が回収に使う色と異なる"
	var mounds_before := _mounds(tree)
	var distant_before := {}
	if session.mode == 3:
		distant_before = await _visit_far(tree, player, point)
		if distant_before.is_empty():
			return "回収前に遠くから見える塊がない"
	camera.fov = CLOSEUP_FOV
	var position_before := camera.global_transform
	if not await _shot(snapshot, "%d-before" % session.mode):
		return "回収前の保存失敗"
	await _key(tree, KEY_E)
	if session.remaining() != INITIAL_COUNTS[session.mode] - 1:
		return "E を 1 回押した後の残り本数が合わない (%d)" % session.remaining()
	for color: StringName in SurfaceHair.STANDARD_COLORS:
		if session.inventory.get(color, 0) != int(color == expected_color):
			return "狙った色 %s の 1 本だけが在庫に入らなかった" % expected_color
	visible.erase(target)
	if visible != _hairs(session) or (snapshot.is_valid()
			and neighbor_color != _drawn_color(session, neighbor)):
		return "狙った個体以外の ID・位置・向き・隣の色が変わった"
	if not camera.global_transform.is_equal_approx(position_before):
		return "手で拾う前後でカメラが動いた"
	if not await _shot(snapshot, "%d-after" % session.mode):
		return "回収後の保存失敗"
	if session.mode == 1:
		return await _save_and_restore(tree, main, session, target, visible)
	if session.mode == 2:
		return await _sweep(tree, session, mounds_before, point, snapshot)
	if session.mode == 3:
		return await _round_trip(tree, player, session, point, visible, distant_before,
			expected_color, snapshot)
	return ""


## 玄関の実際に描いている毛から異なる色が隣り合う場所を選ぶ。床を遮る家具と別の毛に当たる候補は飛ばす。
static func _aim(tree: SceneTree, session: Node, main: Node3D) -> int:
	var player: FirstPersonPlayer = main.player
	var hairs := _hairs(session)
	var camera := player.get_camera()
	var origin := player.global_position
	var tried := 0
	for id: int in hairs:
		var point: Vector3 = hairs[id].origin
		if (Vector2(point.x, point.z).length() > 3.4
				or Vector2(point.x - origin.x, point.z - origin.z).length() > 3.0):
			continue
		if _other_color(session, hairs, id) < 0:
			continue
		player.set_spawn(Vector3(point.x, 0.0, point.z + 0.12), 0.0)
		await tree.physics_frame
		await tree.physics_frame
		player.look_at_point(point)
		await tree.process_frame
		var hit: int
		if session.field != null:
			hit = session.field.aimed_id(camera.global_position, -camera.global_basis.z)
		else:
			hit = _individual_hit(session, camera)
		if hit >= 0 and _other_color(session, _hairs(session), hit) >= 0:
			player.look_at_point(_hairs(session)[hit].origin)
			var confirmed: int = _individual_hit(session, camera) if session.field == null else (
				session.field.aimed_id(camera.global_position, -camera.global_basis.z))
			if confirmed == hit and not main.hand.is_view_blocked(_hairs(session)[hit].origin):
				return hit
		tried += 1
		if tried >= 40:
			break
	return -1


## 99,999 本の方式では既存 HairField の照準の交点で、床にある最も近い根元を選ぶ。
static func _individual_hit(session: Node, camera: Camera3D) -> int:
	var field: Node = session.world.get_hair_field()
	var hit: Dictionary = field.intersect_surfaces(
		camera.global_position, -camera.global_basis.z, HandController.REACH_M)
	if hit.is_empty() or hit.surface_index != 0:
		return -1
	var ids: PackedInt32Array = field.find_hairs_near(0, hit.point,
		HandRules.grab_radius(MansionLayout.SURFACE_FLOOR, 0), 1)
	return -1 if ids.is_empty() else ids[0]


## 回収で辞書が更新されても照合できるよう、描画された ID と変換を値として控える。
static func _hairs(session: Node) -> Dictionary:
	if session.field != null:
		return session.field.visible_hairs.duplicate()
	var field: Node = session.world.get_hair_field()
	var result := {}
	for slot: int in range(field.get_surface_visible_instance_count(0)):
		var id: int = field.get_hair_id_at_slot(0, slot)
		result[id] = field.get_hair_transform(id)
	return result


## 比較対象の個体に結び付いている在庫の色。
static func _color(session: Node, id: int) -> StringName:
	if session.field != null:
		return session.field.color_of(id)
	return session.world.get_hair_color_id(id)


## 描画付きの実行では照準の ID と同じスロットの GPU 向けの色を読み、在庫への割当と別に確かめる。
static func _drawn_color(session: Node, id: int) -> StringName:
	var color: Color
	if session.field == null:
		var field: Node = session.world.get_hair_field()
		color = field.get_multimesh_slot_color(0, field.get_hair_slot(id))
	else:
		for instance: MultiMeshInstance3D in session.field.find_children(
				"*", "MultiMeshInstance3D", true, false):
			var ids: PackedInt64Array = instance.get_parent().get_meta("ids")
			var slot := ids.find(id)
			if slot >= 0:
				color = instance.multimesh.get_instance_color(slot)
				return SurfaceHair.STANDARD_COLORS[HairField.classify_hair_color(color)]
		return &""
	return SurfaceHair.STANDARD_COLORS[HairField.classify_hair_color(color)]


## 8 cm の範囲で、別の色の根元が一つ以上あるかを調べる。
static func _other_color(session: Node, hairs: Dictionary, id: int) -> int:
	if not hairs.has(id):
		return -1
	var point: Vector3 = hairs[id].origin
	var color := _color(session, id)
	for other: int in hairs:
		if (point.distance_squared_to(hairs[other].origin) <= 0.08 * 0.08
				and _color(session, other) != color):
			return other
	return -1


## 画面にある塊の区画番号・色・変換・残量。非表示の塊を数えない。
static func _mounds(tree: SceneTree) -> Dictionary:
	var result := {}
	for node: MeshInstance3D in tree.get_nodes_in_group("comparison_mound"):
		if node.is_visible_in_tree():
			var key := "%d/%s" % [node.get_meta("tuft"), node.get_meta("color")]
			result[key] = [node.global_transform, node.get_meta("remaining")]
	return result


## 比較用の保存先で高位の個体 ID と 32 ビットをまたぐ各色の在庫の復元、壊れた履歴の拒否を検証する。
static func _save_and_restore(tree: SceneTree, main: Node3D, session: Node,
		target: int, visible_after: Dictionary) -> String:
	var normal_path: String = main.get_game_state().save_path
	session.save_path = "res://tmp/comparison-check-%s.save" % normal_path.get_file()
	var field: Node = session.field
	var picked: Dictionary = field.snapshot()
	await _key(tree, KEY_F5)
	if not FileAccess.file_exists(session.save_path):
		return "F5 で比較セーブを書けない"
	var full := {"picked": [], "swept": range(field.tuft_count())}
	if not field.restore(full) or field.remaining() != 0:
		return "全区画を掃除したデータを復元できない"
	await _key(tree, KEY_F9)
	if field.snapshot() != picked or not field.snapshot().picked.has(target):
		return "F9 で回収済み ID が復元されない"
	if field.visible_hairs != visible_after or session.remaining() != 9999999998:
		return "F9 で残りの毛・位置・向き・本数が復元されない"
	var large_id := -1
	for hair: int in visible_after:
		if hair > 2147483647:
			large_id = hair
			break
	if large_id < 0:
		return "描画中の ID で 32 ビット境界を検証できない"
	if not field.restore({"picked": [large_id], "swept": []}):
		return "32 ビット境界を超える個体 ID を復元できない"
	await _key(tree, KEY_F5)
	if not field.restore(full):
		return "全回収履歴を設定できない"
	await _key(tree, KEY_F9)
	if field.visible_hairs.has(large_id) or not field.snapshot().picked.has(large_id):
		return "高位 ID が F5/F9 で欠落した"
	if not field.restore(full):
		return "全回収履歴を設定できない"
	var stocks: Dictionary = field.inventory.duplicate()
	var sum := 0
	for color: StringName in SurfaceHair.STANDARD_COLORS:
		if stocks.get(color, 0) <= 2147483647:
			return "全回収した色 %s の本数が 32 ビットの範囲に収まっている" % color
		sum += int(stocks[color])
	if sum != 9999999999:
		return "全回収の在庫合計が初期本数と異なる"
	await _key(tree, KEY_F5)
	if not field.restore(picked):
		return "空でない途中経過を復元できない"
	await _key(tree, KEY_F9)
	if field.inventory != stocks or field.remaining() != 0 or not field.visible_hairs.is_empty():
		return "全回収状態と色別の 64 ビット在庫が F5/F9 で復元されない"
	for invalid: Dictionary in [
		{"picked": [-1], "swept": []}, {"picked": [ComparisonPopulation.TOTAL], "swept": []},
		{"picked": [0.5], "swept": []}, {"picked": [large_id, large_id], "swept": []},
		{"picked": [], "swept": [field.tuft_count()]}, {"picked": [], "swept": [0, 0]},
		{"picked": [ComparisonPopulation.TOTAL - 1], "swept": [0]}, {"picked": 0, "swept": []}
	]:
		if field.restore(invalid) or field.inventory != stocks:
			return "無効な比較履歴で保存済みの回収状態が変わった"
	return ""


## 手の回収で山の輪郭が変わらず、道具では照準に近い山の部分だけが消えるかを確かめる。
static func _sweep(tree: SceneTree, session: Node, before: Dictionary, point: Vector3,
		snapshot: Callable) -> String:
	if not _mound_blocks_strand(tree, session.field):
		return "山の手前の毛と、山に隠れた毛を区別できない"
	var hand_after := _mounds(tree)
	if hand_after.is_empty() or hand_after.size() != before.size():
		return "手の回収で山の数が変わったか、山が表示されていない"
	for key: String in before:
		if not hand_after.has(key) or hand_after[key][0] != before[key][0]:
			return "手の回収で山の輪郭が変わった"
	var remaining: int = session.remaining()
	await _key(tree, KEY_2)
	await _key(tree, KEY_E)
	if session.remaining() >= remaining - 1:
		return "道具でまとめて取れない"
	var swept := _mounds(tree)
	var changed_near := false
	var neighbor := false
	for key: String in hand_after:
		var center: Vector3 = hand_after[key][0].origin
		var distance := Vector2(center.x - point.x, center.z - point.z).length()
		if distance > 0.8:
			if swept.get(key) != hand_after[key]:
				return "道具をかけた所から離れた山も変わった"
			neighbor = true
		elif not swept.has(key):
			changed_near = true
	if not changed_near or not neighbor:
		return "道具で山に床の見える箇所ができて隣の山が残る状態を確認できない"
	return "" if await _shot(snapshot, "2-swept") else "道具の跡の保存失敗"


## 同じ照準で山の上の一本は選べ、山の中の一本は選べないことを、ほかの毛・家具から独立して試す。
static func _mound_blocks_strand(tree: SceneTree, field: ComparisonField) -> bool:
	var mound := tree.get_first_node_in_group("comparison_mound") as MeshInstance3D
	if mound == null:
		return false
	var original := field.visible_hairs
	var blocker := field.is_view_blocked
	var eye := mound.global_position + Vector3.UP
	field.is_view_blocked = Callable()
	field.visible_hairs = {}
	field.visible_hairs[0] = Transform3D(Basis.IDENTITY, mound.to_global(Vector3.UP * 1.5))
	var above := field.aimed_id(eye, Vector3.DOWN)
	field.visible_hairs[0].origin = mound.to_global(Vector3.UP * 0.25)
	var inside := field.aimed_id(eye, Vector3.DOWN)
	field.visible_hairs = original
	field.is_view_blocked = blocker
	return above == 0 and inside == -1


## 近景と遠景で位置を合わせて同じ塊の色別残量を照合し、戻った近景の全 ID を確認する。
static func _round_trip(tree: SceneTree, player: FirstPersonPlayer, session: Node,
		point: Vector3, visible: Dictionary, before: Dictionary, color: StringName,
		snapshot: Callable) -> String:
	var field: Node = session.field
	var start := player.global_position
	await _move_far(tree, player, point)
	for id: int in visible:
		if point.distance_to(visible[id].origin) <= 0.08 and field.visible_hairs.has(id):
			return "遠景に切り替わっても回収地点の個々の毛が見えている"
	var after := _mounds(tree)
	var delta := 0
	for key: String in before:
		if not after.has(key):
			return "遠景の塊が手の回収で消えた"
		var difference: int = before[key][1] - after[key][1]
		if difference == 0:
			continue
		if (difference != 1 or not key.ends_with("/" + String(color))
				or (after[key][0] as Transform3D).origin.distance_to(point) > 0.3):
			return "遠景で減った位置・色・本数が手で回収した毛と異なる"
		delta += difference
	if after.size() != before.size() or delta != 1 or not await _shot(snapshot, "3-far"):
		return "遠景の回収地点で、対応する色の塊だけが 1 本減らない"
	await _stand_and_look(tree, player, start, point)
	if field.visible_hairs != visible or session.remaining() != 9999999998:
		return "距離の境界を往復すると個体が復活するか入れ替わる"
	return ""


## 手の回収の前に同じ遠景で色別残量を控え、元の照準に戻す。
static func _visit_far(tree: SceneTree, player: FirstPersonPlayer, point: Vector3) -> Dictionary:
	var start := player.global_position
	await _move_far(tree, player, point)
	var mounds := _mounds(tree)
	await _stand_and_look(tree, player, start, point)
	return mounds


## 回収点から水平に 3 m 離れ、玄関の壁の内側から山のあった所を見る。
static func _move_far(tree: SceneTree, player: FirstPersonPlayer, point: Vector3) -> void:
	var far := player.global_position + Vector3.RIGHT * 3.0
	if far.x > 2.6:
		far.x -= 6.0
	await _stand_and_look(tree, player, far, point)


## 移動後のカメラに合わせた個体と塊が描き直されてから観察する。
static func _stand_and_look(tree: SceneTree, player: FirstPersonPlayer, at: Vector3,
		point: Vector3) -> void:
	player.set_spawn(at, 0.0)
	player.look_at_point(point)
	await tree.process_frame
	await tree.process_frame


## 実際のキーイベントを使い、押した状態がノードの処理に届いてから解放する。
static func _key(tree: SceneTree, code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await tree.process_frame
		await tree.process_frame


## 描画付きの実行でだけ同じ操作列の途中を PNG に出す。
static func _shot(snapshot: Callable, name: String) -> bool:
	if not snapshot.is_valid():
		return true
	return await snapshot.call("tmp/screenshot-comparison-%s.png" % name)
