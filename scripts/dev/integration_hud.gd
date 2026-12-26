extends RefCounted
## 遊んでいる間の画面の表示の入力統合テスト (scripts/dev/integration_tools.gd から呼ぶ)。
## 持っていない道具を選んだ時の知らせが照準の周りに重ならず面付きで出ること、道具の枠が持っている道具だけを絵付きで並べること、
## 部屋に入ると住人の機嫌と掃除代を短く知らせて消えること、道具の結果の知らせが他の表示に重ならないことを確かめる。

## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 道具の結果の知らせの文言
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 建物の順
const BuildingRulesScript := preload("res://scripts/building/building_rules.gd")
## 建物ごとの部屋の名前を得るための間取りの組み立て
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 右下の道具の様子の行を出す文言
const ToolShopPanelScript := preload("res://scripts/ui/tool_shop_panel.gd")
## 道具の結果の知らせの重なりを確かめる画面の大きさ (project.godot の既定)
const BASE_SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)
## 道具の結果の知らせの重なりを確かめる 7 桁の本数 (触れた本数と取れた本数。割合が 2 桁になる組)
const SEVEN_DIGIT_TOUCHED: int = 9999999
const SEVEN_DIGIT_REMOVED: int = 1111111
## 照準 (画面の中央) の周りとして、知らせが重なってはいけない四角の半分の大きさ (px)。毛を狙う照準と、
## その周りで手・道具をかける毛の山 (画面の中央の 1/3 ほど) を覆う大きさ
const CROSSHAIR_CLEAR_HALF_SIZE_PX: Vector2 = Vector2(240.0, 140.0)
## 部屋の外 (屋敷の原点から十分離れた所) の位置
const OUTSIDE_MANSION_POSITION: Vector3 = Vector3(500.0, 0.0, 500.0)

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null


## 画面の表示の検証をすべて実行する (main はプレイ中のメインシーン。手だけを持っている状態で呼ぶ)
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_hud.gd").new()
	suite._checker = checker
	await suite._verify_unowned_tool_notice(main)
	suite._verify_owned_tool_slots(main)
	await suite._verify_full_tool_slots_clear_guide(main)
	await suite._verify_room_status(main, game_state)
	await suite._verify_tool_result_clear(main, game_state)


## 操作の一覧を開いたまま持っていないゴム手袋とスポンジを選ぶと、知らせが面付きで、照準の周り・右下の道具の行・
## 操作の一覧に重ならずに出るか
func _verify_unowned_tool_notice(main: Node3D) -> void:
	main.tool_message_label.text = ""
	await _checker.process_frame
	_check(
		not main.tool_message_label.is_visible_in_tree(),
		"道具の知らせが空の間は面ごと隠れている",
	)
	main.play_guide.set_controls_guide_open(true)
	main.tools.select_tool(ToolCatalogScript.TOOL_RUBBER_GLOVE)
	await _checker.process_frame
	await _checker.process_frame
	var controls_rect: Rect2 = (main.play_guide.get_node("ControlsGuide") as Control).get_global_rect()
	var guide_open: bool = main.play_guide.is_controls_guide_visible()
	var notice: Label = main.tool_message_label
	var viewport_size: Vector2 = main.get_viewport().get_visible_rect().size
	var crosshair_area: Rect2 = Rect2(
		viewport_size * 0.5 - CROSSHAIR_CLEAR_HALF_SIZE_PX, CROSSHAIR_CLEAR_HALF_SIZE_PX * 2.0
	)
	var notice_rect: Rect2 = notice.get_global_rect()
	var detail_rect: Rect2 = main.tool_detail_label.get_global_rect()
	_check(
		notice.is_visible_in_tree() and notice.text.contains("持っていない")
		and notice.has_theme_stylebox_override("normal")
		and not notice_rect.intersects(crosshair_area)
		and not notice_rect.intersects(detail_rect)
		and guide_open and not notice_rect.intersects(controls_rect),
		"持っていない道具を選んだ知らせは面付きで、照準の周り %s・右下の道具の行 %s・開いた操作の一覧 %s に重ならない"
		% [crosshair_area, detail_rect, controls_rect] + " (知らせ: %s)" % notice_rect,
	)
	main.play_guide.set_controls_guide_open(false)
	main.tool_message_label.text = ""


## 道具の枠は持っている道具 (手だけ) の枠を絵付きで並べ、手に持っている道具の行にも絵が出るか
func _verify_owned_tool_slots(main: Node3D) -> void:
	var row: HFlowContainer = main.look_hud.get_tool_slot_row()
	var icon_rect: TextureRect = (
		row.get_child(0).get_node("Layout/ToolIcon") as TextureRect if row.get_child_count() > 0
		else null
	)
	_check(
		main.look_hud.get_tool_slot_texts() == ["手"]
		and main.look_hud.get_selected_tool_slot_index() == 0
		and icon_rect != null and icon_rect.texture != null
		and main.look_hud.get_selected_tool_icon().texture != null,
		"手だけを持っている時、道具の枠は手の 1 つで絵が付き、手に持っている道具の行にも絵が出る (実際: %s)"
		% str(main.look_hud.get_tool_slot_texts()),
	)


## 道具を全部持った時の道具の枠の並び (開発者向けの表示) が、開いた操作の一覧と右下の手に持っている道具の行・所持金に
## 重ならず、全部の枠が画面の中に収まるか
func _verify_full_tool_slots_clear_guide(main: Node3D) -> void:
	var all_ids: Array[StringName] = ToolCatalogScript.selectable_tool_ids()
	main.set_debug_hud_visible(true)
	main.play_guide.set_controls_guide_open(true)
	main.look_hud.set_tools(all_ids, all_ids, all_ids[0])
	await _checker.process_frame
	await _checker.process_frame
	var controls_rect: Rect2 = (main.play_guide.get_node("ControlsGuide") as Control).get_global_rect()
	var detail_rect: Rect2 = main.tool_detail_label.get_global_rect()
	var money_rect: Rect2 = main.look_hud.get_node("MoneyLabel").get_global_rect()
	var screen: Rect2 = main.get_viewport().get_visible_rect()
	var overlaps: Array[String] = []
	for slot: Node in main.look_hud.get_tool_slot_row().get_children():
		var rect: Rect2 = (slot as Control).get_global_rect()
		if (
			rect.intersects(controls_rect) or rect.intersects(detail_rect)
			or rect.intersects(money_rect) or not screen.encloses(rect)
		):
			overlaps.append("%s %s" % [slot.name, rect])
	_check(
		main.look_hud.get_tool_slot_count() == all_ids.size() and overlaps.is_empty(),
		"道具を全部持った時の道具の枠 %d 個は、開いた操作の一覧 %s・右下の様子・所持金に重ならず画面に収まる (重なった枠: %s)"
		% [all_ids.size(), controls_rect, overlaps],
	)
	main.set_debug_hud_visible(false)
	main.play_guide.set_controls_guide_open(false)
	main._refresh_hud()
	await _checker.process_frame


## 部屋の外から部屋に入ると、左上に住人の機嫌と掃除代が出て、決まった秒数で消え、画面を開くと消えるか
func _verify_room_status(main: Node3D, game_state: Node) -> void:
	var status_label: Label = main.notices.room_status_label
	main.player.set_spawn(OUTSIDE_MANSION_POSITION, 0.0)
	await _checker.process_frame
	await _checker.process_frame
	_check(not status_label.is_visible_in_tree(), "部屋の外では住人の様子を出さない")
	var room: MansionLayout.RoomDef = game_state.current_layout.rooms[0]
	main.player.set_spawn(room.center, 0.0)
	await _checker.physics_frame
	await _checker.physics_frame
	await _checker.process_frame
	_check(
		status_label.is_visible_in_tree() and status_label.text.contains(room.display_name)
		and status_label.text.contains("機嫌") and status_label.text.contains("掃除代"),
		"部屋に入ると住人の機嫌と掃除代が出る (実際: %s)" % status_label.text,
	)
	main.notices._process(HudNotices.ROOM_STATUS_SECONDS + 0.1)
	_check(not status_label.visible, "住人の様子は %.0f 秒で消える" % HudNotices.ROOM_STATUS_SECONDS)
	main.player.set_spawn(OUTSIDE_MANSION_POSITION, 0.0)
	await _checker.process_frame
	main.player.set_spawn(room.center, 0.0)
	await _checker.physics_frame
	await _checker.physics_frame
	await _checker.process_frame
	_check(status_label.visible, "部屋の外へ出てから入り直すと、住人の様子がまた出る")
	main.open_tool_shop()
	await _checker.process_frame
	_check(not status_label.visible, "道具を買う画面を開くと住人の様子を消す")
	main.close_tool_shop()
	await _checker.process_frame
	# 画面を開いたまま部屋に入った時は知らせず、閉じてから知らせる
	main.player.set_spawn(OUTSIDE_MANSION_POSITION, 0.0)
	await _checker.process_frame
	await _checker.process_frame
	main.open_tool_shop()
	main.player.set_spawn(room.center, 0.0)
	await _checker.physics_frame
	await _checker.physics_frame
	await _checker.process_frame
	var hidden_while_open: bool = not status_label.visible
	main.close_tool_shop()
	await _checker.process_frame
	await _checker.process_frame
	_check(
		hidden_while_open and status_label.visible,
		"道具を買う画面を開いたまま部屋に入ると住人の様子を出さず、閉じると出す",
	)


## 道具を使った結果の知らせが、7 桁の本数でも、選べるどの道具を持っていても、いちばん長い部屋の名前の住人の様子・
## 左下の案内 (使い方の 1 行・マウスの案内・開いた操作の一覧)・所持金・道具の行・消耗品の残りに 1280x720 で重ならないか
func _verify_tool_result_clear(main: Node3D, game_state: Node) -> void:
	var room_name: String = ""
	for building_id: StringName in BuildingRulesScript.BUILDING_ORDER:
		var layout: MansionLayout = MansionBuilderScript.build_layout(
			game_state.get_tuning(), building_id
		)
		for room: MansionLayout.RoomDef in layout.rooms:
			if room.display_name.length() > room_name.length():
				room_name = room.display_name
	var result: String = ToolRulesScript.sweep_message(SEVEN_DIGIT_REMOVED, SEVEN_DIGIT_TOUCHED)
	var messages: Array[String] = [
		result,
		ToolRulesScript.sweep_message(SEVEN_DIGIT_REMOVED, SEVEN_DIGIT_TOUCHED, "全客室"),
		ToolRulesScript.sweep_message(SEVEN_DIGIT_REMOVED, SEVEN_DIGIT_TOUCHED, "", true),
		ToolRulesScript.with_ran_out_notice(ToolCatalogScript.TOOL_ADHESIVE_SHEET, 0, result),
		"アンドロイドがパックを交換した\n%s" % result,
	]
	var hud: LookPrototypeHud = main.look_hud
	# main が毎フレーム今の道具の案内へ戻すのを止めて、道具ごとの案内を出したままにする
	main.set_process(false)
	main.play_guide.set_controls_guide_open(true)
	hud.set_money_digits(NumberText.grouped(999999999))
	var overlaps: Array[String] = []
	var checked_count: int = 0
	for tool_id: StringName in ToolCatalogScript.selectable_tool_ids():
		var owned: OwnedTool = OwnedTool.new()
		owned.tool_id = tool_id
		owned.level = 10
		hud.set_selected_tool(tool_id, ToolShopPanelScript.held_summary(tool_id, owned))
		hud.consumable_gauge.show_tool(tool_id, owned)
		hud.set_interaction_guide(false, false, ToolCatalogScript.usage(tool_id))
		main.notices.show_room_status(room_name, 1.0, 999999, 999999)
		for message: String in messages:
			main.tool_message_label.text = message
			await _checker.process_frame
			await _checker.process_frame
			var rect: Rect2 = main.tool_message_label.get_global_rect()
			var others: Array[Control] = [
				hud.get_node("MoneyLabel"), hud.get_node("ToolDetailSurface"), hud.get_node("GuideLabel"),
				hud.consumable_gauge, main.play_guide.get_node("MouseHint"),
				main.play_guide.get_node("ControlsGuide"), main.notices.room_status_label,
			]
			for other: Control in others:
				if other.is_visible_in_tree() and rect.intersects(other.get_global_rect()):
					overlaps.append("%s: 「%s」 %s と %s %s" % [
						tool_id, message, rect, other.name, other.get_global_rect()
					])
			if main.tool_message_label.is_visible_in_tree():
				checked_count += 1
	_check(
		main.get_viewport().get_visible_rect().size == BASE_SCREEN_SIZE
		and checked_count == messages.size() * ToolCatalogScript.selectable_tool_ids().size()
		and overlaps.is_empty(),
		"7 桁の本数の道具の結果は、どの道具でも・部屋「%s」でも、1280x720 で他の表示に重ならない (%d 通り。重なり: %s)"
		% [room_name, checked_count, overlaps],
	)
	main.set_process(true)
	main.notices.hide_room_status()
	main.play_guide.set_controls_guide_open(false)
	main.tool_message_label.text = ""
	main._refresh_hud()
	await _checker.process_frame


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)
