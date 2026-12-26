extends RefCounted
## 手に持つ道具の撮影 (scripts/dev/screenshot.gd から呼ぶ)。道具ごとに、選んだ直後 (手元の姿・届く範囲の輪・使い方の 1 行) と
## 使った直後を、床の毛を狙って撮る。粘着ローラーは、転がす前・転がしている途中・転がした後を撮る。

## 道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 転がす道具か・転がす速さ
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 4 道具の操作と接触の時点を録画とそろえる。
const ToolMovie := preload("res://scripts/dev/tool_movie.gd")
## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 撮る絵を毎回同じにする、取りこぼしの抽選の乱数のシード
const RNG_SEED: int = 20261211
## 狙う床の、道具の届く範囲に要る毛の本数 (取れた毛と残った毛の両方が写る本数)
const MIN_HAIRS: int = 40
## 撮る前に待つフレーム数 (選んだ・使った後の手元の姿・輪・案内の文字が描き直されるまで)
const SETTLE_FRAMES: int = 3
## 粘着ローラーを押したまま、狙いを動かす 1 回の距離 (m)。途中と転がした後の 2 回で、紙 1 枚分 (0.45 m) を超えて転がす
const ROLL_SHOT_STEP_M: float = 0.3


## 手に持つ道具 (手を除く) の場面を順に撮る。shooter は screenshot.gd の SceneTree (_capture_frozen を使う)。
## 道具は買ってある前提。撮れたら空文字、失敗したら理由を返す
static func capture_all(shooter: SceneTree, main: Node3D) -> String:
	main.tools.set_rng_seed(RNG_SEED)
	for tool_def: Dictionary in ToolCatalogScript.hand_held_tools():
		var tool_id: StringName = tool_def["id"]
		if tool_id == ToolCatalogScript.TOOL_HAND:
			continue
		var error: String = await _capture_tool(shooter, main, tool_id)
		if not error.is_empty():
			return error
	main.tools.select_tool(ToolCatalogScript.TOOL_HAND)
	main.tool_message_label.text = ""
	main.tool_menu_panel.open()
	var menu_ok: bool = await shooter._capture_frozen(main, "tmp/screenshot-tool-menu.png")
	main.tool_menu_panel.close()
	return "" if menu_ok else "道具のメニューを開いた画面を保存できない"


## 道具 tool_id を選んで床の毛を狙った直後と、1 回使った直後を撮る。撮れたら空文字、失敗したら理由を返す
static func _capture_tool(shooter: SceneTree, main: Node3D, tool_id: StringName) -> String:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	if not main.tools.select_tool(tool_id):
		return "%s を選べない" % tool_def["name"]
	var contact: bool = ToolMovie.TOOL_IDS.has(tool_id)
	var radius: float = float(tool_def["radius_m"])
	if not contact:
		radius = maxf(0.3, radius)
	var min_hairs: int = ToolMovie.MIN_HAIRS if contact else MIN_HAIRS
	if tool_id == ToolCatalogScript.TOOL_BRUSH:
		if not await ToolMovie.aim_for_brushing(shooter, main):
			return "ブラシが届く猫を狙えない"
	elif await HandAim.aim_at_floor_hairs(shooter, main, radius, min_hairs) < 0:
		return "%s をかける床の毛を狙える位置が見つからない" % tool_def["name"]
	await _settle(shooter)
	if not await shooter._capture_frozen(main, "tmp/screenshot-held-%s-selected.png" % tool_id):
		return "%s を選んだ直後を保存できない" % tool_def["name"]
	if (
		ToolRulesScript.uses_consumable(tool_id)
		and not await capture_consumable(shooter, main, tool_id)
	):
		return "%s の消耗品の残りの表示を保存できない" % tool_def["name"]
	if contact:
		var uncaptured: bool = main.tools.allow_uncaptured_use
		main.tools.allow_uncaptured_use = true
		await _settle(shooter)
		if tool_id == ToolCatalogScript.TOOL_RUBBER_GLOVE:
			# 長くこすった後と同じ手元の姿で、押し当てただけの時の量を見比べる。
			_press_tool(true)
			await shooter.create_timer(0.45).timeout
			_press_tool(false)
			await shooter.create_timer(0.35).timeout
			if not await _capture_contact_stage("pressed", shooter, main, tool_id):
				main.tools.allow_uncaptured_use = uncaptured
				return "スポンジを押し当てた直後を保存できない"
		var ok: bool = await ToolMovie.capture_contact(
			shooter, main, tool_id, _press_tool, _capture_contact_stage.bind(shooter, main, tool_id)
		)
		main.tools.allow_uncaptured_use = uncaptured
		return "" if ok else "%s を使っている途中と離した直後を保存できない" % tool_def["name"]
	if ToolRulesScript.rolls(tool_id):
		var roll_error: String = await _capture_roll(shooter, main, tool_id)
		return roll_error if not roll_error.is_empty() else await _capture_ran_out(shooter, main, tool_id)
	if not main.tools.use_selected_tool()["used"]:
		return "%s を使えない" % tool_def["name"]
	var view: ToolController.HeldToolViewScript = main.tools.held_view
	view.animate(view.JAB_SECONDS * 0.5)
	if not await shooter._capture_frozen(main, "tmp/screenshot-held-%s-during.png" % tool_id):
		return "%s を使っている途中を保存できない" % tool_def["name"]
	view.animate(view.JAB_SECONDS * 0.5)
	await _settle(shooter)
	if not await shooter._capture_frozen(main, "tmp/screenshot-held-%s-used.png" % tool_id):
		return "%s を使った直後を保存できない" % tool_def["name"]
	if tool_id == ToolCatalogScript.TOOL_GLOW_LIGHT and main.tools.is_glow_light_on():
		main.tools.use_selected_tool()
	return ""


## 選んでいる道具 tool_id の消耗品の残りの表示を、多い時 (買い足し 1 回分)・少なくなった時・尽きた時の順に撮り、残りを
## 元に戻す。撮れたら true
static func capture_consumable(
	shooter: SceneTree, main: Node3D, tool_id: StringName
) -> bool:
	var owned: OwnedTool = main.get_game_state().find_owned_tool(tool_id)
	var count_before: int = owned.consumable_count
	var refill_count: int = int(ToolCatalogScript.find_tool(tool_id)["refill_count"])
	var low_count: int = refill_count
	while not ToolRulesScript.is_consumable_low(tool_id, low_count):
		low_count -= 1
	var ok: bool = true
	for stage: Array in [["full", refill_count], ["low", low_count], ["empty", 0]]:
		owned.consumable_count = stage[1]
		main._refresh_hud()
		ok = ok and await shooter._capture_frozen(
			main, "tmp/screenshot-consumable-%s-%s.png" % [tool_id, stage[0]]
		)
	owned.consumable_count = count_before
	main._refresh_hud()
	return ok


## 道具 tool_id の消耗品の最後の 1 回を床の毛に使った直後を撮り、残りを元に戻す。撮れたら空文字、失敗したら理由を返す
static func _capture_ran_out(shooter: SceneTree, main: Node3D, tool_id: StringName) -> String:
	var owned: OwnedTool = main.get_game_state().find_owned_tool(tool_id)
	var count_before: int = owned.consumable_count
	if await HandAim.aim_at_floor_hairs(shooter, main, 0.3, MIN_HAIRS) < 0:
		return "消耗品の最後の 1 回を使う床の毛が見つからない"
	owned.consumable_count = 1
	var used: bool = main.tools.use_selected_tool()["used"]
	await _settle(shooter)
	var ok: bool = used and await shooter._capture_frozen(
		main, "tmp/screenshot-consumable-%s-ran-out.png" % tool_id
	)
	owned.consumable_count = count_before
	main.tool_message_label.text = ""
	main._refresh_hud()
	return "" if ok else "消耗品の最後の 1 回を使った直後を保存できない"


## 照準を固定した静止画ではマウスの捕捉を変えず、遊ぶ時と同じ採取アクションを押して離す。
static func _press_tool(pressed: bool) -> void:
	if pressed:
		Input.action_press(HandController.ACTION_PLUCK)
	else:
		Input.action_release(HandController.ACTION_PLUCK)


## 接触した場面を止めて保存する。使った直後の画像は従来と同じパスへ出す。
static func _capture_contact_stage(
	stage: String, shooter: SceneTree, main: Node3D, tool_id: StringName
) -> bool:
	var suffix: String = "used" if stage == "after" else stage
	return await shooter._capture_frozen(main, "tmp/screenshot-held-%s-%s.png" % [tool_id, suffix])


## 転がす道具 tool_id を、遊ぶ人と同じくつまむ操作を押したまま狙いを動かして転がし、押した直後・転がしている途中・
## 離した後を撮る。狙いは床の上を立っている所へ向けて動かす。撮れたら空文字、失敗したら理由を返す
static func _capture_roll(shooter: SceneTree, main: Node3D, tool_id: StringName) -> String:
	var start: Dictionary = main.hand.aim_target()
	var toward: Vector3 = main.player.global_position - (start["point"] as Vector3)
	toward.y = 0.0
	var direction: Vector3 = toward.normalized()
	var uncaptured: bool = main.tools.allow_uncaptured_use
	main.tools.allow_uncaptured_use = true
	# 捕捉した扱いになった次のフレームから押す (捕捉する最初のクリックでは道具を使わない決まりのため)
	await _settle(shooter)
	var game_state: Node = main.get_game_state()
	var total_before: int = game_state.get_total_remaining_hairs()
	Input.action_press(HandController.ACTION_PLUCK)
	await _settle(shooter)
	var total_pressed: int = game_state.get_total_remaining_hairs()
	var ok: bool = await shooter._capture_frozen(
		main, "tmp/screenshot-held-%s-used.png" % tool_id
	)
	main.player.look_at_point(start["point"] + direction * ROLL_SHOT_STEP_M)
	await _wait_roll(shooter)
	ok = ok and await shooter._capture_frozen(
		main, "tmp/screenshot-held-%s-rolling.png" % tool_id
	)
	main.player.look_at_point(start["point"] + direction * ROLL_SHOT_STEP_M * 2.0)
	await _wait_roll(shooter)
	Input.action_release(HandController.ACTION_PLUCK)
	await _settle(shooter)
	ok = ok and await shooter._capture_frozen(
		main, "tmp/screenshot-held-%s-rolled.png" % tool_id
	)
	main.tools.allow_uncaptured_use = uncaptured
	if not ok:
		return "粘着ローラーを転がす場面を保存できない"
	# 押しても転がしても毛が減らないまま撮った絵は、転がす場面の証拠にならないため失敗にする
	if total_pressed >= total_before or game_state.get_total_remaining_hairs() >= total_pressed:
		return (
			"粘着ローラーを押して転がしても毛が減らない (押す前 %d 本・押した後 %d 本・転がした後 %d 本)"
			% [total_before, total_pressed, game_state.get_total_remaining_hairs()]
		)
	return ""


## 転がっている点が ROLL_SHOT_STEP_M 先の狙いに追いつくまで (ToolRules.ROLL_SPEED_M_S で進む秒の 1.5 倍) 待つ。
## Godot は 1 フレームで進めるゲーム内の時間に上限を設けるため、描画が遅いと実時間ではローラーが進み切らない。
## ローラーと同じゲーム内の時間で数える create_timer で待つ
static func _wait_roll(shooter: SceneTree) -> void:
	await shooter.create_timer(1.5 * ROLL_SHOT_STEP_M / ToolRulesScript.ROLL_SPEED_M_S).timeout


## 手元の姿・輪・案内が今の状態に描き直されるまで待つ
static func _settle(shooter: SceneTree) -> void:
	for _i: int in range(SETTLE_FRAMES):
		await shooter.process_frame
