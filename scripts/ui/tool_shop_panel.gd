class_name ToolShopPanel
extends PanelContainer
## 道具を買う画面。道具ごとに値段・得意な表面・消耗品・探し物を傷めるかを出し、買う・レベルを上げる・消耗品を買い足す。
## 手の強化もここで買う。毛を売るのは、裏口の買取業者の近くにいる時だけ押せる。
## 住人全員がご機嫌の時は、ここから次の建物へ進む。
## 表示は GameState を受け取って描き直し、押した操作はシグナルで main へ渡す。

## 買う操作をした時 (kind は GameState.PURCHASE_*、item_id は道具の id か手の強化の id)
signal purchase_requested(kind: StringName, item_id: StringName)
## 毛を売る操作をした時
signal sell_requested
## 毛を運ぶダンプカーを呼ぶ操作をした時
signal haul_requested
## 次の建物へ進む操作をした時
signal advance_requested
## 画面を閉じる操作をした時
signal close_requested

## ゲーム状態のスクリプト (買う物の種類の定数を使う)
const GameStateScript := preload("res://scripts/state/game_state.gd")
## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 手に持って使う道具のルールの計算
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 手で毛を取る時のルールの計算 (手の強化の種類)
const HandRulesScript := preload("res://scripts/hand/hand_rules.gd")
## 選ばずに働く大型の道具 (アンドロイドの掃除の間隔を使う)
const BigToolSiteScript := preload("res://scripts/tools/big_tool_site.gd")
## 毛の加工機とダンプカーの計算 (在庫の売値)
const ProcessingRulesScript := preload("res://scripts/economy/processing_rules.gd")
## 毛・加工品在庫データ型スクリプト (形の定数を使う)
const HairStockScript := preload("res://scripts/data/hair_stock.gd")
## 次の建物へ進む決まりの計算 (建物の並びと表示名)
const BuildingRulesScript := preload("res://scripts/building/building_rules.gd")
## 掃除代・機嫌の計算 (ご機嫌の線)
const EconomyRulesScript := preload("res://scripts/economy/economy_rules.gd")
## 加工した物の形の表示名 (毛のままは含めない)
const PRODUCT_NAMES: Dictionary = {
	HairStockScript.FORM_BALL: "毛玉",
	HairStockScript.FORM_FELT: "フェルト",
	HairStockScript.FORM_DOLL: "人形",
}
## 屋敷レイアウト型スクリプト (表面の種類の定数を使う)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 道具の札の左に出す道具の絵の 1 辺 (px)。札の 2 段 (名前と説明) の高さに収まる大きさ
const TOOL_ICON_SIZE_PX: float = 40.0
## 道具の行のボタンの文言 (%d は値段)
const BUY_TEXT: String = "買う (%d 円)"
const ADD_TEXT: String = "もう 1 台並べる (%d 円)"
const LEVEL_UP_TEXT: String = "レベルを上げる (%d 円)"
## 道具の行のボタンのいちばん狭い幅 (px)
const TOOL_BUTTON_MIN_WIDTH_PX: float = 190.0
## 道具の説明の項目どうしの区切り (describe_tool が並べ、card_lines が札の 2 段に分ける)
const DESCRIPTION_SEPARATOR: String = " / "
## 表面の種類の表示名
const SURFACE_NAMES: Dictionary = {
	MansionLayoutScript.SURFACE_FLOOR: "床",
	MansionLayoutScript.SURFACE_LINEN: "リネン",
	MansionLayoutScript.SURFACE_PIER: "桟橋",
	MansionLayoutScript.SURFACE_ROAD: "道路",
	MansionLayoutScript.SURFACE_CARPET: "カーペット",
	MansionLayoutScript.SURFACE_SOFA: "ソファ",
	MansionLayoutScript.SURFACE_KNIT: "ニット",
	MansionLayoutScript.SURFACE_SUIT: "スーツ",
	MansionLayoutScript.SURFACE_FURNITURE: "家具",
}
## 手の強化の表示名 (並び順が画面の並び)
const HAND_UPGRADE_NAMES: Dictionary = {
	HandRulesScript.UPGRADE_DEXTERITY: "手の強化: 指先の器用さ (狙える範囲が広がる)",
	HandRulesScript.UPGRADE_GRAB_COUNT: "手の強化: 一度につまめる本数",
}

## 所持金と在庫の見出し
var _money_label: Label = null
## 毛を売るボタン
var _sell_button: Button = null
## 毛を運ぶダンプカーを呼ぶボタン (ダンプカーを持っている時だけ見せる)
var _haul_button: Button = null
## 次の建物へ進むボタン (住人全員がご機嫌の時だけ押せる)
var _advance_button: Button = null
## 次の建物へ進むまでに、片付けと待ちのどちらが要るかの 1 行 (住人全員がご機嫌の間は隠す)
var _mood_summary_label: Label = null
## 道具の行と手の強化を縦に送って見る枠 (道具の行が画面の高さに収まらないため)
var _scroll: ScrollContainer = null
## 道具ごとの札の上の段の名前とレベル (tool_id -> Label)
var _tool_labels: Dictionary = {}
## 道具ごとの札の下の段の説明。できること・得意・不得意・消耗品 (tool_id -> Label)
var _tool_detail_labels: Dictionary = {}
## 道具ごとの買う / レベルを上げるボタン (tool_id -> Button)
var _tool_buttons: Dictionary = {}
## 消耗品を使う道具の買い足すボタン (tool_id -> Button)
var _refill_buttons: Dictionary = {}
## 手の強化ごとのボタン (upgrade_id -> Button)
var _hand_upgrade_buttons: Dictionary = {}
## 最後に描き直した時点で道具を持っていたか (tool_id -> bool。ボタンが買うかレベルを上げるかを決める)
var _owned_on_refresh: Dictionary = {}
## 最後に描き直した時の GameState (開いている間、次の建物へ進むボタンを住人の機嫌に合わせるために読む)
var _game_state: Node = null


## ツリーに入った時に画面の部品を組み立てる
func _ready() -> void:
	if _money_label == null:
		_build()


## 開いている間、次の建物へ進むボタンを今の住人の機嫌に合わせる。機嫌は時間とともに動くが、GameState.state_changed は
## 機嫌だけが変わった時には出ないため、refresh を待つと全員がご機嫌になっても押せないまま残る
func _process(_delta: float) -> void:
	if visible and _game_state != null:
		_refresh_advance_button(_game_state)


## GameState の所持金・在庫・持っている道具で表示を描き直す。near_trader は買取業者の近くにいるか
func refresh(game_state: Node, near_trader: bool) -> void:
	_game_state = game_state
	if _money_label == null:
		_build()
	var money: int = game_state.get_money()
	var stocks: Array[HairStock] = game_state.save_data.building_progress.hair_stocks
	var owned_tools: Array[OwnedTool] = game_state.save_data.building_progress.owned_tools
	var stock_value: int = ProcessingRulesScript.stock_value(stocks)
	_money_label.text = "所持金: %d 円 / 在庫の毛: %d 本%s (売ると %d 円)" % [
		money, game_state.get_raw_hair_stock_count(), describe_products(stocks), stock_value
	]
	_sell_button.disabled = not near_trader or stock_value <= 0
	_sell_button.text = (
		"毛と加工品を売る (+%d 円)" % stock_value
		if near_trader
		else "毛と加工品を売る (裏口の買取業者の近くで売れる)"
	)
	var capacity: int = ProcessingRulesScript.haul_capacity(owned_tools)
	_haul_button.visible = capacity > 0
	_haul_button.disabled = stock_value <= 0
	_haul_button.text = "%sで運び出して売る (1 回 %d 本分まで。どこからでも)" % [
		"ダンプカーの車列" if game_state.find_owned_tool(ToolCatalogScript.TOOL_CONVOY) != null
		else "毛を運ぶダンプカー", capacity
	]
	_refresh_advance_button(game_state)
	for tool_def: Dictionary in ToolCatalogScript.TOOLS:
		var tool_id: StringName = tool_def["id"]
		if tool_id == ToolCatalogScript.TOOL_HAND:
			continue
		var card: Control = _tool_buttons[tool_id].get_parent().get_parent()
		card.visible = ToolCatalogScript.available(tool_def, game_state.current_layout.building_id)
		if not card.visible:
			continue
		var owned: OwnedTool = game_state.find_owned_tool(tool_id)
		var owned_count: int = ToolRulesScript.count_owned(owned_tools, tool_id)
		var can_add: bool = owned_count < ToolCatalogScript.max_owned(tool_id)
		# 並べて持てる道具 (加工機) は、上限まではもう 1 台買う操作にする
		_owned_on_refresh[tool_id] = owned != null and not can_add
		var button: Button = _tool_buttons[tool_id]
		button.custom_minimum_size.x = _tool_button_width(button, tool_id)
		if not is_visible_in_tree():
			(_tool_detail_labels[tool_id] as Label).custom_minimum_size.y = 0.0
		var lines: PackedStringArray = card_lines(
			describe_tool(tool_id, owned, owned_count, game_state.current_layout.building_id))
		(_tool_labels[tool_id] as Label).text = lines[0]
		(_tool_detail_labels[tool_id] as Label).text = lines[1]
		if owned == null or can_add:
			button.text = (BUY_TEXT if owned == null else ADD_TEXT) % int(tool_def["price"])
			button.disabled = not ToolRulesScript.can_afford(money, int(tool_def["price"]))
		else:
			var price: int = ToolRulesScript.level_up_price(tool_id, owned.level)
			if price >= 0:
				button.text = LEVEL_UP_TEXT % price
			elif ToolRulesScript.removes_hair(tool_id):
				button.text = "レベル上限"
			elif ToolCatalogScript.max_owned(tool_id) > 1:
				button.text = "%d 台並べた (上限)" % owned_count
			else:
				button.text = "持っている"
			button.disabled = not ToolRulesScript.can_afford(money, price)
		if _refill_buttons.has(tool_id):
			var refill: Button = _refill_buttons[tool_id]
			refill.text = (
				"%sを交換する (%d 円)" % [tool_def["consumable_name"], int(tool_def["refill_price"])]
				if ToolRulesScript.refill_replaces(tool_id)
				else "%sを %d %s買い足す (%d 円)" % [
					tool_def["consumable_name"],
					int(tool_def["refill_count"]),
					ToolRulesScript.consumable_unit(tool_id),
					int(tool_def["refill_price"]),
				]
			)
			# パックの空きが満タンの時は、交換しても変わらないので押せなくする
			refill.disabled = (
				not ToolRulesScript.can_afford(money, int(tool_def["refill_price"]))
				or owned == null
				or not ToolRulesScript.refill_changes_count(tool_id, owned.consumable_count)
			)
	for upgrade_id: StringName in _hand_upgrade_buttons.keys():
		var level: int = game_state.get_hand_upgrade_level(upgrade_id)
		var upgrade_price: int = ToolRulesScript.hand_upgrade_price(level)
		var upgrade_button: Button = _hand_upgrade_buttons[upgrade_id]
		upgrade_button.text = (
			"%s 段 %d → %d (%d 円)" % [HAND_UPGRADE_NAMES[upgrade_id], level, level + 1, upgrade_price]
			if upgrade_price >= 0
			else "%s 段 %d (上限)" % [HAND_UPGRADE_NAMES[upgrade_id], level]
		)
		upgrade_button.disabled = not ToolRulesScript.can_afford(money, upgrade_price)


## 道具 tool_id の行のボタンが、買う・もう 1 台並べる・レベルを上げるのどの文言になっても変わらない幅 (px)。
## 買って文言が変わった時に、説明の幅と折り返しが変わって下の行が動くことを防ぐ
static func _tool_button_width(button: Button, tool_id: StringName) -> float:
	var price: int = int(ToolCatalogScript.find_tool(tool_id)["price"])
	var texts: PackedStringArray = PackedStringArray([BUY_TEXT % price])
	if ToolCatalogScript.max_owned(tool_id) > 1:
		texts.append(ADD_TEXT % price)
	for level: int in range(1, ToolRulesScript.MAX_TOOL_LEVEL):
		var level_up_price: int = ToolRulesScript.level_up_price(tool_id, level)
		if level_up_price >= 0:
			texts.append(LEVEL_UP_TEXT % level_up_price)
	var text_width: float = 0.0
	for text: String in texts:
		text_width = maxf(text_width, button.get_theme_font("font").get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")
		).x)
	return maxf(
		TOOL_BUTTON_MIN_WIDTH_PX,
		ceilf(text_width) + button.get_theme_stylebox("normal").get_minimum_size().x
	)


## 次の建物へ進むボタンの文言と押せるかを、住人の機嫌と今いる建物で描き直す
func _refresh_advance_button(game_state: Node) -> void:
	_mood_summary_label.visible = not game_state.next_building.everyone_happy()
	_mood_summary_label.text = ResidentMoodPanel.summary_text(game_state)
	var index: int = game_state.next_building.building_index()
	if not BuildingRulesScript.has_next_building(index):
		_advance_button.text = "最後の建物 (%s) にいる" % BuildingRulesScript.building_name(
			BuildingRulesScript.building_id_at(index)
		)
		_advance_button.disabled = true
		return
	var next_name: String = BuildingRulesScript.building_name(
		BuildingRulesScript.building_id_at(index + 1)
	)
	if game_state.next_building.can_advance():
		_advance_button.text = (
			"次の建物 (%s) へ進む (手の強化・図鑑・成績を持ち越し、お金・道具・在庫は置いていく)" % next_name
		)
		_advance_button.disabled = false
		return
	var moods: Array[float] = game_state.next_building.resident_moods()
	var happy_resident_count: int = 0
	for mood: float in moods:
		if EconomyRulesScript.is_happy(mood):
			happy_resident_count += 1
	_advance_button.text = "次の建物 (%s) へ進む (住人全員がご機嫌になると進める。今 %d / %d 人)" % [
		next_name, happy_resident_count, moods.size()
	]
	_advance_button.disabled = true


## 道具 1 つの説明 (名前・レベル・得意・不得意な表面・消耗品の残り・探し物を傷めるか) を返す。
## owned_count は並べて持てる道具 (加工機) の持っている台数
static func describe_tool(tool_id: StringName, owned: OwnedTool, owned_count: int = 1,
		building: StringName = &"mansion") -> String:
	var names: Dictionary = MansionLayoutScript.LOCAL_NAMES.get(building, {})
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	var parts: PackedStringArray = PackedStringArray([str(tool_def["name"])])
	if owned != null and ToolCatalogScript.max_owned(tool_id) > 1:
		parts.append("%d 台 (%d 台まで)" % [owned_count, ToolCatalogScript.max_owned(tool_id)])
	elif owned != null:
		parts.append("Lv %d" % owned.level)
	elif tool_id != ToolCatalogScript.TOOL_HAND:
		# 手は最初から持っていて owned_tools に入れないため、買っていない印を出さない
		parts.append("未購入")
	match tool_def["kind"]:
		ToolCatalogScript.KIND_ROOM:
			parts.append(tool_def.get("effect", "運転席から今いる部屋をまるごと吸う"))
		ToolCatalogScript.KIND_SHEET:
			parts.append("今いる部屋の床一面に敷き、%sの毛を捕まえる" % MansionLayout.walkable_names(building))
		ToolCatalogScript.KIND_AUTO:
			parts.append(
				"毛のいちばん多い部屋を %d 秒ごとに自動で掃除する" % int(
					BigToolSiteScript.ANDROID_INTERVAL_SECONDS
				)
			)
		ToolCatalogScript.KIND_PROCESS:
			parts.append(
				"%d 秒ごとに毛を毛玉・フェルト・人形にする。1 台は白と黒を混ぜ、3 台で色を分ける"
				% int(ProcessingRulesScript.PROCESS_INTERVAL_SECONDS)
			)
		ToolCatalogScript.KIND_TRANSPORT:
			parts.append(tool_def.get("effect", "在庫を売り先へ運び出す"))
	if ToolRulesScript.removes_hair(tool_id):
		# 使った結果の知らせ (ToolRules.sweep_message) と同じ「触れた毛」を分母にした割合で書く (issue #231)
		# 割合は表面で変わるため、得意でも不得意でもない表面の割合を出し、得意・不得意な表面の割合を添える
		var level: int = owned.level if owned != null else 1
		var miss_text: String = "触れた毛の %d%% を取り逃す" % roundi(
			100.0 * ToolRulesScript.miss_ratio(tool_id, level, &"")
		)
		var by_rating: PackedStringArray = PackedStringArray()
		for rating: Array in [["good", "得意な表面"], ["bad", "不得意な表面"]]:
			if not (tool_def[rating[0]] as Array).is_empty():
				by_rating.append("%s %d%%" % [
					rating[1],
					roundi(
						100.0 * ToolRulesScript.miss_ratio(tool_id, level, tool_def[rating[0]][0])
					),
				])
		if not by_rating.is_empty():
			miss_text += " (%s)" % "・".join(by_rating)
		parts.append(miss_text)
		if tool_def["kind"] == ToolCatalogScript.KIND_SWEEP:
			var limit_text: String = "1 回に触れるのは %d 本まで"
			match tool_id:
				ToolCatalogScript.TOOL_LINT_ROLLER:
					limit_text = "押した所と転がす 1 歩ごとに触れるのは %d 本まで"
				ToolCatalogScript.TOOL_RUBBER_GLOVE:
					limit_text = "押した所とこする 1 歩ごとに触れるのは %d 本まで"
			parts.append(limit_text % int(tool_def["max_hairs"]))
		var good: String = _surface_list(tool_def["good"], names)
		var bad: String = _surface_list(tool_def["bad"], names)
		if not good.is_empty():
			parts.append("得意: %s" % good)
		if not bad.is_empty():
			parts.append("不得意: %s" % bad)
	elif tool_def["kind"] == ToolCatalogScript.KIND_LIGHT:
		parts.append("点けると毛が見つけやすくなる")
	elif tool_def["kind"] == ToolCatalogScript.KIND_CAT:
		parts.append("猫をブラッシングして落ちる前の毛を取る")
	_append_consumable(parts, tool_def, owned)
	if bool(tool_def["damages_found_items"]):
		parts.append("探し物を傷める")
	return DESCRIPTION_SEPARATOR.join(parts)


## 手元の表示には持ち替えに必要な情報だけを残す。消耗品の残りは ConsumableGauge が別の面で出す。
static func held_summary(tool_id: StringName, owned: OwnedTool) -> String:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	var parts := PackedStringArray([str(tool_def["name"])])
	if owned != null and ToolRulesScript.removes_hair(tool_id):
		parts.append("Lv %d" % owned.level)
	return "   ".join(parts)


## 購入前の初期量と購入後の残量を同じ単位で表す。
static func _append_consumable(
	parts: PackedStringArray, tool_def: Dictionary, owned: OwnedTool
) -> void:
	var tool_id: StringName = tool_def["id"]
	if ToolRulesScript.uses_consumable(tool_id):
		var unit: String = ToolRulesScript.consumable_unit(tool_id)
		parts.append(
			"%s: %s" % [
				ToolRulesScript.consumable_label(tool_id),
				"%d %s" % [owned.consumable_count, unit]
				if owned != null
				else "買うと %d %s" % [int(tool_def["initial_consumables"]), unit],
			]
		)


## 道具の説明 description (describe_tool の形) を、札の上の段 (名前と、レベル・台数・未購入の印) と下の段 (残り) に
## 分けた 2 行。下の段は説明の区切りのまま並べる
static func card_lines(description: String) -> PackedStringArray:
	var parts: PackedStringArray = description.split(DESCRIPTION_SEPARATOR)
	var heading_count: int = mini(2, parts.size())
	return PackedStringArray([
		"  ".join(parts.slice(0, heading_count)),
		DESCRIPTION_SEPARATOR.join(parts.slice(heading_count)),
	])


## 在庫の加工した物の個数を「 / 毛玉 N 個・フェルト N 枚…」の形で返す (加工した物が無ければ空)
static func describe_products(stocks: Array[HairStock]) -> String:
	var counts: Dictionary = {}
	for stock: HairStock in stocks:
		if stock != null and PRODUCT_NAMES.has(stock.form):
			counts[stock.form] = int(counts.get(stock.form, 0)) + stock.count
	var parts: PackedStringArray = PackedStringArray()
	for form: Variant in PRODUCT_NAMES.keys():
		if int(counts.get(form, 0)) > 0:
			parts.append("%s %d 個" % [PRODUCT_NAMES[form], int(counts[form])])
	return " / " + "・".join(parts) if not parts.is_empty() else ""


## 次の建物へ進むボタンを返す (検証用)
func get_advance_button() -> Button:
	return _advance_button


## 片付けと待ちのどちらが要るかの 1 行を返す (検証用)
func get_mood_summary_label() -> Label:
	return _mood_summary_label


## 毛を運ぶダンプカーを呼ぶボタンを返す (検証用)
func get_haul_button() -> Button:
	return _haul_button


## 道具 tool_id の行が見える所まで、道具の行の枠を送る (画面を開いて並びが決まった後に呼ぶ)
func scroll_to_tool(tool_id: StringName) -> void:
	if _tool_buttons.has(tool_id):
		_scroll.ensure_control_visible(_tool_buttons[tool_id])


## 所持金と在庫の見出しの文言を返す (検証用)
func get_money_label_text() -> String:
	return _money_label.text


## 道具の買う / レベルを上げるボタンを返す (検証用)
func get_tool_button(tool_id: StringName) -> Button:
	return _tool_buttons.get(tool_id) as Button


## 消耗品を買い足すボタンを返す (検証用。消耗品を使わない道具は null)
func get_refill_button(tool_id: StringName) -> Button:
	return _refill_buttons.get(tool_id) as Button


## 手の強化のボタンを返す (検証用)
func get_hand_upgrade_button(upgrade_id: StringName) -> Button:
	return _hand_upgrade_buttons.get(upgrade_id) as Button


## 毛を売るボタンを返す (検証用)
func get_sell_button() -> Button:
	return _sell_button


## 道具を買う画面の部品を組み立てる
func _build() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_style())
	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override("separation", UiTheme.SPACE_S)
	add_child(layout)

	var title: Label = Label.new()
	title.name = "Title"
	title.text = "道具を買う"
	UiTheme.make_heading(title)
	layout.add_child(title)

	_money_label = Label.new()
	_money_label.name = "Money"
	_money_label.add_theme_font_override("font", UiTheme.strong_font())
	layout.add_child(_money_label)

	_sell_button = Button.new()
	_sell_button.name = "SellButton"
	UiTheme.make_action(_sell_button)
	_sell_button.pressed.connect(func() -> void: sell_requested.emit())
	layout.add_child(_sell_button)

	_haul_button = Button.new()
	_haul_button.name = "HaulButton"
	_haul_button.visible = false
	UiTheme.make_action(_haul_button)
	_haul_button.pressed.connect(func() -> void: haul_requested.emit())
	layout.add_child(_haul_button)

	_advance_button = Button.new()
	_advance_button.name = "AdvanceButton"
	UiTheme.make_action(_advance_button)
	_advance_button.pressed.connect(func() -> void: advance_requested.emit())
	layout.add_child(_advance_button)
	_mood_summary_label = Label.new()
	_mood_summary_label.name = "MoodSummary"
	_mood_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mood_summary_label.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL)
	layout.add_child(_mood_summary_label)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(_scroll)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "Rows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", UiTheme.SPACE_S)
	_scroll.add_child(rows)

	for tool_def: Dictionary in ToolCatalogScript.TOOLS:
		var tool_id: StringName = tool_def["id"]
		if tool_id == ToolCatalogScript.TOOL_HAND:
			continue
		# 道具 1 つを 1 枚の札にし、上の段に名前とレベル、下の段に説明を分けて、道具ごとの情報を区切って読ませる
		var card: PanelContainer = PanelContainer.new()
		card.name = "Card_%s" % String(tool_id)
		card.add_theme_stylebox_override("panel", UiTheme.card_style())
		rows.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.name = "Row_%s" % String(tool_id)
		row.add_theme_constant_override("separation", UiTheme.SPACE_M)
		card.add_child(row)
		var icon: TextureRect = ToolIcons.make_icon_rect(tool_id, TOOL_ICON_SIZE_PX)
		icon.modulate = UiTheme.TEXT_COLOR
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var text_column: VBoxContainer = VBoxContainer.new()
		text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		text_column.add_theme_constant_override("separation", 0)
		row.add_child(text_column)
		var label: Label = Label.new()
		label.name = "Name"
		label.add_theme_font_override("font", UiTheme.strong_font())
		text_column.add_child(label)
		_tool_labels[tool_id] = label
		var detail: Label = Label.new()
		detail.name = "Detail"
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.make_muted(detail)
		text_column.add_child(detail)
		_tool_detail_labels[tool_id] = detail
		var button: Button = Button.new()
		button.name = "ToolButton"
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.make_action(button)
		button.pressed.connect(_on_tool_button_pressed.bind(tool_id))
		_tool_buttons[tool_id] = button
		if ToolRulesScript.uses_consumable(tool_id):
			var refill: Button = Button.new()
			refill.name = "RefillButton"
			refill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			UiTheme.make_action(refill)
			refill.pressed.connect(
				func() -> void: purchase_requested.emit(GameStateScript.PURCHASE_CONSUMABLE, tool_id)
			)
			row.add_child(refill)
			_refill_buttons[tool_id] = refill
		row.add_child(button)

	for upgrade_id: StringName in HAND_UPGRADE_NAMES.keys():
		var upgrade_button: Button = Button.new()
		upgrade_button.name = "HandUpgrade_%s" % String(upgrade_id)
		UiTheme.make_action(upgrade_button)
		upgrade_button.pressed.connect(
			func() -> void: purchase_requested.emit(GameStateScript.PURCHASE_HAND_UPGRADE, upgrade_id)
		)
		rows.add_child(upgrade_button)
		_hand_upgrade_buttons[upgrade_id] = upgrade_button

	var close_button: Button = Button.new()
	close_button.name = "CloseButton"
	close_button.text = "閉じる (T / Esc)"
	close_button.pressed.connect(func() -> void: close_requested.emit())
	layout.add_child(close_button)


## 道具の行のボタンを押した時、最後に描き直した時点で持っていなければ買う、持っていればレベルを上げる操作を出す。
## 続けて同じ所を押して次の道具を買えるよう、説明が短くなっても札の高さを保ち、ダンプカーを買って一覧の上に
## ボタンが増えた時は、増えた高さだけ一覧を送って行を同じ位置に残す
func _on_tool_button_pressed(tool_id: StringName) -> void:
	var detail: Label = _tool_detail_labels[tool_id]
	detail.custom_minimum_size.y = detail.size.y
	var list_top: float = _scroll.global_position.y
	purchase_requested.emit(
		(
			GameStateScript.PURCHASE_LEVEL_UP
			if bool(_owned_on_refresh.get(tool_id, false))
			else GameStateScript.PURCHASE_TOOL
		),
		tool_id
	)
	if not is_visible_in_tree():
		return
	# 増えたボタンの配置は次のフレームの終わりまでに決まる
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll.scroll_vertical += roundi(_scroll.global_position.y - list_top)


## 表面の種類の一覧を表示名の並びにする
static func _surface_list(surface_types: Array, local: Dictionary) -> String:
	var names: PackedStringArray = PackedStringArray()
	for surface_type: Variant in surface_types:
		if surface_type == MansionLayout.SURFACE_FLOOR and (
			local.has(MansionLayout.SURFACE_PIER) or local.has(MansionLayout.SURFACE_ROAD)
		):
			continue
		names.append(local.get(surface_type, SURFACE_NAMES.get(surface_type, String(surface_type))))
	return "・".join(names)
