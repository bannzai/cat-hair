class_name PlayGuideHud
extends Control
## プレイ中の画面に重ねる操作の案内。画面の左下 (今やることの案内の上) に、操作の一覧の枠と、マウスの捕捉の
## 案内 (取られている間は放すキー) の 1 行を出す。
## 操作の一覧は main が遊び始めに開き、H キーで閉じる・開く。画面 (道具を買う画面など) を開いている間は隠す。

## 毛を売るのと道具を買うのを兼ねる画面を開くキーの案内 (main.gd の TOGGLE_SHOP_KEY のキー。右下の道具の様子の行と操作の一覧で使う)
const SHOP_KEY_TEXT: String = "T: 毛を売る・道具を買う"
## 掃除ロボットの画面を開くキーの案内 (main.gd の TOGGLE_ROBOT_KEY のキー。右下の道具の様子の行と操作の一覧で使う)
const ROBOT_KEY_TEXT: String = "R: 掃除ロボット"
## 住人の機嫌の一覧を開くキーの案内 (main.gd の TOGGLE_MOOD_KEY のキー)
const MOOD_KEY_TEXT: String = "K: 住人の機嫌"
## 操作の一覧を閉じる・開くキーの案内 (main.gd の TOGGLE_GUIDE_KEY のキー)
const GUIDE_KEY_TEXT: String = "H: 操作の案内"
## マウスを放すキーの案内 (project.godot の入力アクション release_mouse のキー)
const RELEASE_MOUSE_TEXT: String = "Esc: マウスを放す"
## 操作の一覧の行 (キーは project.godot の入力アクションと main.gd・ToolController のキーの定数のとおり)
const CONTROLS_LINES: Array[String] = [
	GUIDE_KEY_TEXT + " (閉じる・開く)",
	"W A S D / 矢印キー: 歩く",
	"マウス: 視点を動かす",
	"左クリック / E: 毛を取る",
	"右クリック (押している間): 拡大して見る",
	"Q / ホイール: 持ち替え / Tab: 道具のメニュー",
	"左クリック / E: 手以外の道具を使う",
	SHOP_KEY_TEXT,
	ROBOT_KEY_TEXT,
	"J: 住人の依頼 / " + MOOD_KEY_TEXT,
	"B: 図鑑 / F5: セーブ",
	RELEASE_MOUSE_TEXT + " / 画面を閉じる",
]
## マウスの案内の行の下端の、画面の下端からの高さ (px)。今やることの案内 (LookPrototypeHud の GuideLabel。左下の
## 一番下の段) の上端から間隔を空けた高さに置く
const MOUSE_HINT_BOTTOM_PX: float = (
	LookPrototypeHud.SCREEN_MARGIN_PX + LookPrototypeHud.LABEL_LINE_HEIGHT_PX
	+ LookPrototypeHud.ROW_GAP_PX
)
## マウスの案内の文字の大きさ (px)。すぐ下の今やることの案内 (LookPrototypeHud の GuideLabel。20) より小さくして、
## 今やることの方を先に読ませる
const HINT_FONT_SIZE_PX: int = 16
## 操作の一覧の文字の大きさ (px)。操作一覧を、1280x720 の画面で左上の開発者向けの住人の枠と今やることの案内 (左下)
## の間に収めるため、マウスの案内より 1 小さい 15 にする
const CONTROLS_FONT_SIZE_PX: int = 15
## マウスの案内の行の高さ (px)。16 px の文字 1 行に上下の余白を足した高さ
const MOUSE_HINT_HEIGHT_PX: float = 26.0
## マウスの案内の行と操作の一覧の枠の幅 (px)。1280 px の幅で、画面の下の中央の道具の知らせ (HudNotices の ToolMessage)
## と、右下の手に持っている道具の行 (LookPrototypeHud の ToolDetail) に届かない幅
const LEFT_COLUMN_WIDTH_PX: float = 340.0
## 操作の一覧の枠の高さ (px)。15 px の文字と上下の余白が収まる高さ (収まらない時は上へ伸びる)
const CONTROLS_PANEL_HEIGHT_PX: float = 270.0

## 初めて毛を取ってから 1 度売るまでの案内
var sell_guide: SellGuidePanel = SellGuidePanel.new()
## 操作の一覧の枠
var _controls_panel: PanelContainer = null
## 操作の一覧の文字
var _controls_label: Label = null
## マウスの捕捉の案内の行
var _mouse_hint_label: Label = null
## 操作の一覧を開いているか (画面を開いている間は開いたまま隠す)
var _controls_open: bool = false
## 画面 (道具を買う画面など) を開いていて操作の一覧を隠すか
var _suppressed: bool = false


## インスタンス生成時に操作の一覧・マウスの案内を組み立てる (親の大きさいっぱいに広がる)
func _init() -> void:
	name = "PlayGuideHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_mouse_hint_label = LookPrototypeHud.make_label(
		"MouseHint", HINT_FONT_SIZE_PX, HORIZONTAL_ALIGNMENT_LEFT
	)
	_anchor_bottom_left(_mouse_hint_label, MOUSE_HINT_BOTTOM_PX, MOUSE_HINT_HEIGHT_PX)
	# 面を付けると、同じ段の中央に出る道具の知らせ (掃除機のパックを交換しなかった知らせは約 690 px) に 1280 px の画面で重なるため、縁取りだけにする
	UiTheme.make_floating(_mouse_hint_label)
	add_child(_mouse_hint_label)
	refresh_mouse_hint(false)

	_controls_panel = PanelContainer.new()
	_controls_panel.name = "ControlsGuide"
	_controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 面は遊んでいる間の知らせと同じ (屋敷のどの場所を背景にしても文字が読める濃さ)。内側の余白は上下左右 12 px
	var style: StyleBoxFlat = UiTheme.hud_style()
	style.set_content_margin_all(UiTheme.SPACE_M)
	_controls_panel.add_theme_stylebox_override("panel", style)
	# 文字が枠に収まらない時に、下の今やることの案内に重ならないよう上へ伸ばす
	_controls_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_anchor_bottom_left(
		_controls_panel,
		MOUSE_HINT_BOTTOM_PX + MOUSE_HINT_HEIGHT_PX + LookPrototypeHud.ROW_GAP_PX,
		CONTROLS_PANEL_HEIGHT_PX,
	)
	add_child(_controls_panel)
	_controls_label = LookPrototypeHud.make_label(
		"ControlsText", CONTROLS_FONT_SIZE_PX, HORIZONTAL_ALIGNMENT_LEFT
	)
	_controls_label.text = "\n".join(CONTROLS_LINES)
	_controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controls_panel.add_child(_controls_label)
	_controls_panel.visible = false
	add_child(sell_guide)


## 毎フレーム、マウスの捕捉の案内を今のマウスの状態に合わせる (捕捉は FirstPersonPlayer と main が切り替える)
func _process(_delta: float) -> void:
	refresh_mouse_hint(MouseCapture.get_mode() == Input.MOUSE_MODE_CAPTURED)


## マウスの捕捉の案内の文言を返す。取られている間は放すキー、取られていない間は取り方
static func mouse_hint_text(captured: bool) -> String:
	if captured:
		return "%s / %s" % [RELEASE_MOUSE_TEXT, GUIDE_KEY_TEXT]
	return "クリック: マウスを取る / %s" % GUIDE_KEY_TEXT


## マウスの捕捉の案内を captured (マウスがゲームに取られているか) に合わせる
func refresh_mouse_hint(captured: bool) -> void:
	_mouse_hint_label.text = mouse_hint_text(captured)


## マウスの捕捉の案内の文字列
func get_mouse_hint_text() -> String:
	return _mouse_hint_label.text


## 操作の一覧を開く・閉じる
func set_controls_guide_open(open: bool) -> void:
	_controls_open = open
	_controls_panel.visible = _controls_open and not _suppressed


## 操作の一覧の開閉を切り替える
func toggle_controls_guide() -> void:
	set_controls_guide_open(not _controls_open)


## 操作の一覧を開いているか (画面を開いていて隠している間も開いている扱い)
func is_controls_guide_open() -> bool:
	return _controls_open


## 画面 (道具を買う画面など) を開いている間は suppressed を true にして操作の一覧を隠す
func set_suppressed(suppressed: bool) -> void:
	_suppressed = suppressed
	set_controls_guide_open(_controls_open)


## 操作の一覧が画面に出ているか
func is_controls_guide_visible() -> bool:
	return _controls_panel.visible


## 操作の一覧の文字列
func get_controls_guide_text() -> String:
	return _controls_label.text


## control を画面の左下に、幅 LEFT_COLUMN_WIDTH_PX・高さ height_px で、下端を画面の下端から bottom_px 上げて置く
static func _anchor_bottom_left(control: Control, bottom_px: float, height_px: float) -> void:
	control.anchor_left = 0.0
	control.anchor_right = 0.0
	control.anchor_top = 1.0
	control.anchor_bottom = 1.0
	control.offset_left = LookPrototypeHud.SCREEN_MARGIN_PX
	control.offset_right = LookPrototypeHud.SCREEN_MARGIN_PX + LEFT_COLUMN_WIDTH_PX
	control.offset_bottom = -bottom_px
	control.offset_top = -bottom_px - height_px
