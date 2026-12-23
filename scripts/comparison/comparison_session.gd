class_name ComparisonSession
extends Node3D
## 開発者画面から同じ玄関で描き方を試す間だけ、通常の屋敷に代わって操作を受ける。

const MODE_NAMES: Array[String] = [
	"99,999 本・個別描画", "9,999,999,999 本・区画ごとの個別描画",
	"9,999,999,999 本・山と表面の毛", "9,999,999,999 本・距離で切り替え",
]
## 個別描画の方式 (MODE_NAMES の先頭) の毛の本数
const LOOSE_HAIR_COUNT: int = 99999
const Builder := preload("res://scripts/mansion/mansion_builder.gd")
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
const HandRulesScript := preload("res://scripts/hand/hand_rules.gd")
const FieldScript := preload("res://scripts/comparison/comparison_field.gd")

var mode: int
var world: MansionWorld
var field: FieldScript
var inventory: Dictionary:
	get:
		return field.inventory if field != null else _loose_inventory
## 比較専用ファイル。方式の切り替えでは毎回初期状態に戻し、明示的な読込だけで復元する。
var save_path: String
var _loose_inventory: Dictionary = {}
var _host: Node
var _normal_position: Vector3
var _normal_forward: Vector3
var _using_tool: bool
var _guide: Label
var _hidden: Array[CanvasItem] = []


## 通常の屋敷は衝突体も含めて退避し、戻るまで同じ毛の ID と位置を保つ。
func begin(host: Node) -> void:
	_host = host
	_normal_position = host.player.global_position
	_normal_forward = -host.player.get_camera().global_basis.z
	host.remove_child(host.mansion_world)
	host.automation.playing = false
	host.automation.set_process(false)
	host.automation.hide()
	host.big_tools.hide()
	host.requests.hide()
	host.notices.hide_request_notice()
	host.dev_tuning_panel.set_comparing(true)
	for item: CanvasItem in [host.look_hud, host.play_guide,
			host.room_gauge_panel, host.tool_detail_label, host.tool_message_label]:
		if item.visible:
			_hidden.append(item)
			item.hide()
	host.pluck_popup_label.hide()
	host.crosshair.show()
	_guide = Label.new()
	host.hud.add_child(_guide)
	_guide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_guide.offset_top = -100.0
	_guide.offset_bottom = -14.0
	_guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guide.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_guide.add_theme_constant_override("outline_size", 4)
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE


## 比較ボタンは同じ方式でも最初から始め、在庫と視点をリセットする。
func start(new_mode: int) -> void:
	if world != null:
		world.free()
	field = null
	mode = new_mode
	_loose_inventory.clear()
	_using_tool = false
	save_path = "user://hair-comparison-%d.save" % mode
	var tuning := MansionTuning.new()
	tuning.hair_count = LOOSE_HAIR_COUNT if mode == 0 else 0
	var layout: MansionLayout = Builder.build_layout(tuning)
	world = MansionWorld.new()
	world.set_trader_look(_host.mansion_world.get_trader_look())
	add_child(world)
	world.rebuild(layout, Builder.build_initial_progress(layout, tuning))
	if mode != 0:
		field = FieldScript.new()
		world.add_child(field)
		field.is_view_blocked = _host.hand.is_view_blocked
		field.setup(mode, layout)
	_host.look_room.apply(layout, world)
	_host.player.set_spawn(layout.spawn_position, layout.spawn_yaw)
	if field != null:
		field.update_view(_host.player.global_position)
	_refresh()


## 通常プレイの場面とカメラを復元する。
func finish() -> void:
	world.free()
	world = null
	field = null
	_host.add_child(_host.mansion_world)
	_host.player.set_spawn(_normal_position, 0.0)
	_host.player.look_at_point(_host.player.get_camera().global_position + _normal_forward)
	_host.look_room.apply(_host.get_game_state().current_layout, _host.mansion_world)
	_host.automation.show()
	_host.automation.playing = true
	_host.automation.set_process(true)
	_host.big_tools.show()
	_host.requests.show()
	_host.dev_tuning_panel.set_comparing(false)
	for item: CanvasItem in _hidden:
		item.show()
	# 計測値の表示は比較中も F3 で切り替えられるため、住人の表示と道具の番号枠を戻った時の状態に合わせる
	_host.set_debug_hud_visible(_host.perf_overlay.visible)
	_guide.free()
	_host.crosshair.hide()


## プレイヤーが移動した区画と距離に合わせて描画を更新する。
func _process(_delta: float) -> void:
	if field != null:
		field.update_view(_host.player.global_position)


## 比較している屋敷に残る毛の総本数。
func remaining() -> int:
	return field.remaining() if field != null else world.get_hair_field().get_remaining_count()


## 通常の道具・手動セーブの入力には渡さず、比較用の在庫と保存先だけを扱う。
func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(HandController.ACTION_PLUCK) and _host.hand.can_use_mouse():
		var camera: Camera3D = _host.player.get_camera()
		if field != null:
			field.update_view(_host.player.global_position)
			field.pick(camera.global_position, -camera.global_basis.z, _using_tool)
		else:
			_pick_loose(camera)
		_refresh()
	elif event.is_action_pressed("save_game") and field != null:
		_refresh("比較を保存しました" if _save() else "比較を保存できません")
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_2:
				_using_tool = event.physical_keycode == KEY_2
				_refresh()
			KEY_F9:
				if field != null:
					_refresh("比較を読み込みました" if _load() else "読める比較データがありません")


## 99,999 本の方式は既存の屋敷の照準・回収・色の判定と同じ毛を使う。
## 回収は一度につき在庫を増やし、同じ ID の毛は既存の HairField から消える。
func _pick_loose(camera: Camera3D) -> void:
	var hairs: Node3D = world.get_hair_field()
	var hit: Dictionary = hairs.intersect_surfaces(
		camera.global_position, -camera.global_basis.z, HandController.REACH_M)
	if hit.is_empty() or _host.hand.is_view_blocked(hit.point):
		return
	var surface: MansionLayout.SurfaceDef = world.get_surface_def(hit.surface_index)
	var radius: float = HandRulesScript.grab_radius(surface.surface_type, 0)
	var limit: int = 1
	if _using_tool:
		var roller: Dictionary = ToolCatalogScript.find_tool(ToolCatalogScript.TOOL_LINT_ROLLER)
		radius = roller.radius_m
		limit = roller.max_hairs
	for id: int in hairs.find_hairs_near(hit.surface_index, hit.point, radius, limit):
		var color: StringName = world.get_hair_color_id(id)
		if hairs.remove_hair(id):
			_loose_inventory[color] = int(_loose_inventory.get(color, 0)) + 1


## 同じディレクトリの一時ファイルを書き終えた時だけ置き換える。
func _save() -> bool:
	var temporary: String = save_path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null or not file.store_var(field.snapshot()):
		return false
	file.flush()
	var written: bool = file.get_error() == OK
	file.close()
	return written and DirAccess.rename_absolute(
		ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(save_path)) == OK


## 64 ビットの整数を保つ Variant を読み、型と内容の整合が取れた時だけ反映する。
func _load() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return false
	var saved: Variant = file.get_var(false)
	return saved is Dictionary and field.restore(saved)


## 色別在庫と、比較中に使える入力を通常の屋敷と同じ HUD に出す。
func _refresh(message: String = "") -> void:
	_host.remaining_hair_label.text = "残り毛本数: %s 本" % _host.format_hair_count(remaining())
	_host.stock_label.text = "在庫　白 %d　黒 %d　三毛 %d" % [
		inventory.get(SurfaceHair.COLOR_WHITE, 0), inventory.get(SurfaceHair.COLOR_BLACK, 0),
		inventory.get(SurfaceHair.COLOR_CALICO, 0)]
	var action: String = "道具" if _using_tool else "手"
	_guide.text = "%s　%s\n1 手　2 道具　E / クリックで回収　F1 切替" % [
		MODE_NAMES[mode], action]
	if field != null:
		_guide.text += "　F5 保存　F9 読込"
	if not message.is_empty():
		_guide.text += "\n" + message
