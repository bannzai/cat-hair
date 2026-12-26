class_name SellGuidePanel
extends PanelContainer
## 初めて毛を取ってから 1 度売るまでの間だけ、次に売ることと買取業者のいる向き・距離を画面の左に出す案内。
## 出すかは SaveData.needs_sell_guide が決め、main が毎フレーム refresh を呼ぶ。

## 面の上端の、画面の上端からの高さ (px)。左上の部屋の様子の知らせ・開発者向けの住人の枠 (下端 170 px) の下で、
## 1280x720 の画面で操作の一覧の枠 (上端 約 294 px) の上に収まる高さ
const TOP_PX: float = 172.0
## 向きの矢印を描く枠の 1 辺 (px)。本文の 1 行の高さに収まる大きさ
const ARROW_SIZE_PX: float = 24.0
## 向きの名前。正面から時計回りに 45 度ずつ
const DIRECTION_NAMES: Array[String] = [
	"正面", "右前", "右", "右後ろ", "真後ろ", "左後ろ", "左", "左前",
]

## 買取業者のいる向きを指す矢印 (回転 0 が上 = 正面)
var _arrow: Polygon2D = null
## 買取業者のいる向き・距離・部屋の行
var _place_label: Label = null


## インスタンス生成時に、することの見出し・買取業者のいる所・話しかけ方の 3 行を組み立てる
func _init() -> void:
	name = "SellGuide"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	offset_left = LookPrototypeHud.SCREEN_MARGIN_PX
	offset_top = TOP_PX
	var style: StyleBoxFlat = UiTheme.hud_style()
	style.set_content_margin_all(UiTheme.SPACE_M)
	add_theme_stylebox_override("panel", style)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rows)
	rows.add_child(_make_row_label("Heading", "次は、取った毛を売る", UiTheme.SIZE_LARGE))

	var place_row: HBoxContainer = HBoxContainer.new()
	place_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place_row.add_theme_constant_override("separation", UiTheme.SPACE_S)
	rows.add_child(place_row)
	var arrow_box: Control = Control.new()
	arrow_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_box.custom_minimum_size = Vector2(ARROW_SIZE_PX, ARROW_SIZE_PX)
	place_row.add_child(arrow_box)
	_arrow = Polygon2D.new()
	_arrow.name = "Arrow"
	_arrow.color = UiTheme.ACCENT_COLOR
	_arrow.polygon = PackedVector2Array([
		Vector2(0.0, -11.0), Vector2(9.0, 9.0), Vector2(0.0, 4.0), Vector2(-9.0, 9.0),
	])
	_arrow.position = Vector2(ARROW_SIZE_PX, ARROW_SIZE_PX) * 0.5
	arrow_box.add_child(_arrow)
	_place_label = _make_row_label("Place", "", UiTheme.SIZE_BODY)
	place_row.add_child(_place_label)

	rows.add_child(_make_row_label(
		"HowToTalk", "近づいて狙い、E / 左クリックで話す", UiTheme.SIZE_SMALL
	))
	visible = false


## 案内が要り、allowed (ほかの画面に隠されない) の時だけ、player の立ち位置から見た買取業者の向きに合わせて出す
func refresh(
	game_state: Node, player: Node3D, mansion_world: MansionWorld, allowed: bool
) -> void:
	visible = game_state.save_data.needs_sell_guide() and allowed
	if visible:
		point_at(
			player.global_transform, mansion_world.get_trader_position(),
			game_state.current_layout.rooms[0].display_name
		)


## viewer (プレイヤーの体の位置と向き) から見た target (買取業者の足元) の向きと距離に、矢印と文字を合わせる
func point_at(viewer: Transform3D, target: Vector3, room_name: String) -> void:
	var angle: float = clockwise_angle(viewer, target)
	var to_target: Vector3 = target - viewer.origin
	_arrow.rotation = angle
	_place_label.text = "買取業者は%s 約 %d m (%s)" % [
		direction_name(angle), roundi(Vector2(to_target.x, to_target.z).length()), room_name
	]


## 買取業者のいる所の行の文字列
func get_place_text() -> String:
	return _place_label.text


## viewer の正面から target までの水平の角度 (rad。右回りが正、-PI〜PI)
static func clockwise_angle(viewer: Transform3D, target: Vector3) -> float:
	var forward: Vector3 = -viewer.basis.z
	var to_target: Vector3 = target - viewer.origin
	return Vector2(forward.x, forward.z).angle_to(Vector2(to_target.x, to_target.z))


## 正面から右回りの角度 angle (rad) を、8 方向の名前にする
static func direction_name(angle: float) -> String:
	return DIRECTION_NAMES[posmod(roundi(angle / (TAU / 8.0)), 8)]


## 焦げ茶の太い字の 1 行
static func _make_row_label(node_name: String, text: String, size_px: int) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UiTheme.strong_font())
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", UiTheme.TEXT_COLOR)
	return label
