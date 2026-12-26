class_name ResidentMoodPanel
extends PanelContainer
## 遊んでいる間の画面の右上 (在庫の下) に出す、住人の機嫌の一覧。部屋ごとに、あと何本片付けるか・待てばよいか・
## もうご機嫌かを並べ、一番下に今いる部屋のきれいさと機嫌を出す。開いたまま歩いて掃除できる。
## 住人の表示を常に出す枠は owner が要らないとした (issue #95) ため、K キーで開くまで出さない。

## 掃除代・機嫌の計算 (住人の状態・取る本数・待つ秒数)
const EconomyRulesScript := preload("res://scripts/economy/economy_rules.gd")
## 面の上端の、画面の上端からの高さ (px)。main.tscn の残り本数の枠 (上端 18 px) と、58 px 下の在庫の枠 (高さ 50 px) の下に間隔を空けた位置
const TOP_PX: float = 134.0
## 面の最小の幅 (px)。上の残り本数と在庫の枠の幅 (302 px) にそろえる
const MIN_WIDTH_PX: float = 302.0

## 遊ぶ人が一覧を開いているか (メニューを開いている間は開いたまま隠す)
var is_open: bool = false
## ご機嫌の住人の数の見出し
var _heading: Label = null
## 部屋ごとの行 (部屋の名前・状態・あとどれだけ、の 3 列)
var _grid: GridContainer = null
## 今いる部屋のきれいさと機嫌
var _current_room_label: Label = null
## 本数を 3 桁区切りの文字列にする関数 (main.gd の format_hair_count)
var _format_count: Callable
## 片付けが足りない部屋の行の書体
var _strong: Font = UiTheme.strong_font()
## それ以外の行の書体
var _body: Font = UiTheme.body_font()


## format_count で本数を整形する一覧の、見出し・部屋の行・今いる部屋の行を組み立てる
func _init(format_count: Callable) -> void:
	_format_count = format_count
	name = "ResidentMoodPanel"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = MIN_WIDTH_PX
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -LookPrototypeHud.SCREEN_MARGIN_PX
	offset_right = -LookPrototypeHud.SCREEN_MARGIN_PX
	offset_top = TOP_PX
	offset_bottom = TOP_PX
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_theme_stylebox_override("panel", UiTheme.hud_style())
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", UiTheme.SPACE_XS)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	_heading = _make_label(UiTheme.SIZE_BODY, _strong)
	layout.add_child(_heading)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", UiTheme.SPACE_S)
	_grid.add_theme_constant_override("v_separation", 0)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(_grid)
	_current_room_label = _make_label(UiTheme.SIZE_SMALL, _strong)
	layout.add_child(_current_room_label)


## 一覧を開いていて allowed (メニューなどに隠されない) の時だけ、今の屋敷の様子で描き直して出す。
## current_room は今いる部屋 (部屋の外なら null)
func refresh(game_state: Node, current_room: MansionLayout.RoomDef, allowed: bool) -> void:
	visible = is_open and allowed and game_state.current_layout != null
	if not visible:
		return
	var rooms: Array[MansionLayout.RoomDef] = game_state.current_layout.rooms
	_resize_grid(rooms.size())
	var happy_count: int = 0
	for index: int in range(rooms.size()):
		var status: Dictionary = game_state.get_room_status(rooms[index].room_id)
		var cells: PackedStringArray = row_cells(status, _format_count)
		var state: StringName = EconomyRulesScript.resident_state(
			status["mood"], status["cleanliness"]
		)
		if state == EconomyRulesScript.RESIDENT_HAPPY:
			happy_count += 1
		var room_label: Label = _grid.get_child(index * _grid.columns)
		var state_label: Label = _grid.get_child(index * _grid.columns + 1)
		var amount_label: Label = _grid.get_child(index * _grid.columns + 2)
		room_label.text = rooms[index].display_name
		state_label.text = cells[0]
		amount_label.text = cells[1]
		# 手を動かす必要がある部屋だけを濃く太く出し、一覧から先に見つけさせる
		var needs_cleaning: bool = state == EconomyRulesScript.RESIDENT_NEEDS_CLEANING
		for label: Label in [room_label, state_label, amount_label]:
			_emphasize(label, needs_cleaning)
	_heading.text = "住人の機嫌   ご機嫌 %d / %d 人 (K: 閉じる)" % [happy_count, rooms.size()]
	_current_room_label.visible = current_room != null
	if current_room != null:
		var here: Dictionary = game_state.get_room_status(current_room.room_id)
		_current_room_label.text = "今いる部屋   きれいさ %d%%   機嫌 %d%%" % [
			percent(here["cleanliness"]), percent(here["mood"])
		]


## 一覧の文字列を、行ごとに空白でつないで返す (見出し・部屋の行・今いる部屋の行の順。検証用)
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray([_heading.text])
	for index: int in range(0, _grid.get_child_count(), _grid.columns):
		var cells: PackedStringArray = PackedStringArray()
		for column: int in range(_grid.columns):
			cells.append((_grid.get_child(index + column) as Label).text)
		lines.append(" ".join(cells).strip_edges())
	if _current_room_label.visible:
		lines.append(_current_room_label.text)
	return lines


## 部屋の様子 status (GameState.get_room_status) の行の、状態とあとどれだけの 2 つの文言を返す
static func row_cells(status: Dictionary, format_count: Callable) -> PackedStringArray:
	var hairs: int = EconomyRulesScript.hairs_to_clean(
		status["hair_count"], status["initial_hair_count"]
	)
	var hairs_text: String = "あと %s 本" % format_count.call(hairs)
	match EconomyRulesScript.resident_state(status["mood"], status["cleanliness"]):
		EconomyRulesScript.RESIDENT_NEEDS_CLEANING:
			return PackedStringArray(["片付け不足", hairs_text])
		EconomyRulesScript.RESIDENT_WAITING:
			return PackedStringArray([
				"待てばご機嫌", "約 %d 秒" % EconomyRulesScript.seconds_to_happy(status["mood"])
			])
	# 毛がまた溜まった部屋は、今ご機嫌でも機嫌が下がっていく
	return PackedStringArray(["ご機嫌", ""] if hairs == 0 else ["ご機嫌 (低下中)", hairs_text])


## 次の建物へ進むまでに、片付けと待ちのどちらが要るかの 1 行 (道具を買う画面の進むボタンの下に出す)
static func summary_text(game_state: Node) -> String:
	var dirty_count: int = 0
	var waiting_count: int = 0
	var wait_seconds: int = 0
	for room: MansionLayout.RoomDef in game_state.current_layout.rooms:
		var status: Dictionary = game_state.get_room_status(room.room_id)
		match EconomyRulesScript.resident_state(status["mood"], status["cleanliness"]):
			EconomyRulesScript.RESIDENT_NEEDS_CLEANING:
				dirty_count += 1
			EconomyRulesScript.RESIDENT_WAITING:
				waiting_count += 1
				wait_seconds = maxi(
					wait_seconds, EconomyRulesScript.seconds_to_happy(status["mood"])
				)
	var parts: PackedStringArray = PackedStringArray()
	if dirty_count > 0:
		parts.append("片付け不足 %d 部屋" % dirty_count)
	if waiting_count > 0:
		parts.append("待てばご機嫌 %d 部屋 (約 %d 秒)" % [waiting_count, wait_seconds])
	return "%s   部屋ごとの様子は、この画面を閉じて %s" % [
		"・".join(parts), PlayGuideHud.MOOD_KEY_TEXT
	]


## 0〜1 の値を百分率にする。切り捨てて、ご機嫌の線に届く前に届いた数字を見せない
static func percent(value: float) -> int:
	return floori(100.0 * value + 0.000001)


## label を、片付けが足りない部屋の行 (濃く太い) か、それ以外の行の見た目にする
func _emphasize(label: Label, strong: bool) -> void:
	var font: Font = _strong if strong else _body
	if label.get_theme_font("font") == font:
		return
	label.add_theme_font_override("font", font)
	label.add_theme_color_override(
		"font_color", UiTheme.TEXT_COLOR if strong else UiTheme.TEXT_MUTED_COLOR
	)


## 部屋の行のラベルを room_count 行分にそろえる (建物が変わると部屋の数が変わる)
func _resize_grid(room_count: int) -> void:
	while _grid.get_child_count() > room_count * _grid.columns:
		var extra: Node = _grid.get_child(-1)
		_grid.remove_child(extra)
		extra.free()
	while _grid.get_child_count() < room_count * _grid.columns:
		_grid.add_child(_make_label(UiTheme.SIZE_SMALL, _body, UiTheme.TEXT_MUTED_COLOR))


## 一覧の中の 1 行の文字
static func _make_label(
	font_size: int, font: Font, color: Color = UiTheme.TEXT_COLOR
) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
