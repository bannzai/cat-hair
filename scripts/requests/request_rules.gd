extends RefCounted
## 住人の依頼の計算 (純粋な計算。状態は RequestState、見た目は RequestController が持つ)。
## 依頼は 3 種類: 毛の山から出てくる探し物を返す、黒いスーツの服の毛を出かける前に取り切る、逃げた猫を連れ戻す。
## 値段・秒数は触れる版の感想を取るための仮の値で、自動テストプレイ (make simulate) の結果で調整する

## 探し物の状態の型 (Condition の定数)
const FoundItemProgressScript := preload("res://scripts/data/found_item_progress.gd")
## 道具の定義 (道具の id)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 道具のルールの計算 (探し物を傷める道具か)
const ToolRulesScript := preload("res://scripts/tools/tool_rules.gd")
## 屋敷レイアウト型スクリプト (表面の種類の定数)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 屋敷ビルダー (物の面の id)
const MansionBuilderScript := preload("res://scripts/mansion/mansion_builder.gd")
## 猫の通り道の計算 (猫の表と、部屋の中の空いた所)
const CatRulesScript := preload("res://scripts/automation/cat_rules.gd")

## 探し物の分類: 衣類のように毛が付きやすい物
const CATEGORY_CLOTH: StringName = &"cloth"
## 探し物の分類: 機械のように毛が入ると壊れやすい物
const CATEGORY_MACHINE: StringName = &"machine"
## 探し物の種類。置き場所の番号の順に繰り返して割り当てる。match_tool は丁寧に取れる道具
## (衣類は毛を巻き取る粘着ローラー、機械は隙間の毛を 1 本ずつ抜くピンセット。PROJECT.md「道具」)。
## id は屋敷に置く形 (FoundItemShapes) の名前
const ITEM_KINDS: Array[Dictionary] = [
	{
		"id": &"pocket_watch",
		"name": "懐中時計",
		"category": CATEGORY_MACHINE,
		"match_tool": ToolCatalogScript.TOOL_TWEEZERS,
	},
	{
		"id": &"silk_scarf",
		"name": "絹のスカーフ",
		"category": CATEGORY_CLOTH,
		"match_tool": ToolCatalogScript.TOOL_LINT_ROLLER,
	},
	{
		"id": &"earphones",
		"name": "イヤホン",
		"category": CATEGORY_MACHINE,
		"match_tool": ToolCatalogScript.TOOL_TWEEZERS,
	},
	{
		"id": &"knit_glove",
		"name": "毛糸の手袋",
		"category": CATEGORY_CLOTH,
		"match_tool": ToolCatalogScript.TOOL_LINT_ROLLER,
	},
]
## 探し物の種類と関係なく、見分けて丁寧に取る道具 (アンドロイド。PROJECT.md「道具」: 探し物の見分けと適切な掃除を自動でする)。
## 毛に埋もれたままの探し物も取る
const SORTING_TOOLS: Array[StringName] = [ToolCatalogScript.TOOL_ANDROID]
## きれいな状態で返した時のお礼 (円)。2 件返すと最初の道具 (ピンセット) の値段に届き、1 軒の探し物を全部返しても
## 手で取る段階の後の道具 (掃除機) の値段には届かない額。手で取る段階の寄り道の褒美にとどめ、道具を買う流れを飛ばさない
const REWARD_CLEAN: int = 200
## 傷めて返した時のお礼 (円)。持ち替えの手間を惜しんだ時との差がはっきり分かるよう、きれいな時の 4 分の 1 にする。
## 0 にしないのは、傷めても返す意味を残し、取り損ねた探し物を放っておかせないため
const REWARD_DAMAGED: int = 50
## 探し物が出てくる、置かれた面の毛の残りの割合 (面の最初の本数に対する割合。この値以下で出てくる)。
## 0 に近いと面を片付け切るまで出ず、合う道具へ持ち替える前に傷める道具で取り切ってしまうため、片付けの途中の半分にした
const REVEAL_REMAINING_RATIO: float = 0.5
## 毛を取る道具の範囲に探し物が入るとみなす余白 (m)。道具の半径にこの分を足した距離の中にあれば当たる。探し物の大きさの半分ほど
const ITEM_REACH_MARGIN_M: float = 0.1
## 道具が当たった点の下に、探し物が埋まっていても届くとみなす深さ (m)。敷物などの低い物は床の毛の層に埋もれ、その上を狙うと
## 床の面に当たるため、面の id ではなく深さで届くかを決める。床の毛が最も厚く積もる部屋の隅の層を覆う深さ
const ITEM_REACH_DEPTH_M: float = 0.5
## 黒いスーツの住人が出かけるまでの、建物で遊んだ時間 (秒)。この時間までにスーツの毛を取り切ると上乗せがある。
## 粘着ローラーを買ってスーツにかけ、最後の毛を手で抜く時間を見込んだ
const SUIT_DEADLINE_SECONDS: float = 1800.0
## スーツの毛を取り切った時の上乗せ (円)。既定の 9,999,999 本の屋敷ではスーツ 1 着に 2〜3 万本 (売ると 2〜3 万円) 付くため、
## 取った毛の売値の 2 割ほどにして、先に取り切る理由になる額にした。建物を覆う粘着シート (22,500 円) は 1 件では買えない (issue #239)
const SUIT_BONUS: int = 5000
## 猫が逃げ出す、建物で遊んだ時間 (秒)。手で取る段階 (DIRECTION.md「判定基準」の最初の道具までの時間) の途中で、屋敷を歩き回る理由になる時刻
const RUNAWAY_START_SECONDS: float = 300.0
## 逃げる猫 (猫の表の最初の 1 匹)。持ち主は猫が最初にいる部屋の住人
const RUNAWAY_CAT_INDEX: int = 0
## 逃げた猫を届けた時の、持ち主の住人の機嫌 (ご機嫌の最大)
const RUNAWAY_RETURN_MOOD: float = 1.0
## 跡の高さを床に合わせる間隔。起伏をまたいで毛先が浮かないよう猫の一歩ほどに区切る。
const TRAIL_SPACING_M: float = 0.16


## 置き場所の番号 spot_index の探し物の種類 (ITEM_KINDS の 1 件) を返す
static func kind_for_index(spot_index: int) -> Dictionary:
	return ITEM_KINDS[posmod(spot_index, ITEM_KINDS.size())]


## 探し物の id ("found_item_<番号>") から種類を返す。番号が読めない時は最初の種類
static func kind_for_item_id(found_item_id: StringName) -> Dictionary:
	var text: String = String(found_item_id)
	var number_text: String = text.get_slice("_", text.get_slice_count("_") - 1)
	return kind_for_index(number_text.to_int() if number_text.is_valid_int() else 0)


## 道具 tool_id を、今の状態 condition の探し物 (種類 kind) にかけた後の状態を返す。
## 探し物を傷める道具 (ToolCatalog の damages_found_items) は、埋もれていても見つけた後でも吸い込んで傷める。
## 見分ける道具 (SORTING_TOOLS) は、埋もれていても見つけた後でも丁寧に取る。
## 種類に合う道具は、見つけた (毛の上に出てきた) 探し物だけを丁寧に取る (埋もれた物には届かない)。
## それ以外の道具と、取った後・返した後の探し物は状態を変えない
static func condition_after_tool(
	kind: Dictionary, tool_id: StringName, condition: FoundItemProgress.Condition
) -> FoundItemProgress.Condition:
	if condition not in [
		FoundItemProgressScript.Condition.HIDDEN, FoundItemProgressScript.Condition.FOUND
	]:
		return condition
	if ToolRulesScript.damages_found_items(tool_id):
		return FoundItemProgressScript.Condition.DAMAGED
	if SORTING_TOOLS.has(tool_id):
		return FoundItemProgressScript.Condition.CLEAN
	if condition == FoundItemProgressScript.Condition.FOUND and kind.get("match_tool") == tool_id:
		return FoundItemProgressScript.Condition.CLEAN
	return condition


## 状態 condition の探し物を返した時のお礼 (円)。取っていない探し物は 0
static func reward(condition: FoundItemProgress.Condition) -> int:
	match condition:
		FoundItemProgressScript.Condition.CLEAN:
			return REWARD_CLEAN
		FoundItemProgressScript.Condition.DAMAGED:
			return REWARD_DAMAGED
	return 0


## 面の毛の残り remaining (最初の本数 initial) の時に、その面に埋めた探し物が出てくるか
static func is_revealed(remaining: int, initial: int) -> bool:
	return float(maxi(0, remaining)) <= float(maxi(0, initial)) * REVEAL_REMAINING_RATIO


## 外向きの法線が normal の面の item_position に置いた探し物が、点 point に当てた半径 radius の道具の範囲に入るか。
## 面に沿った距離が半径に余白を足した中で、点が面の外側 ITEM_REACH_DEPTH_M まで (面の裏側は余白の分だけ) にあれば入る
static func is_in_reach(
	item_position: Vector3, normal: Vector3, point: Vector3, radius: float
) -> bool:
	var offset: Vector3 = point - item_position
	var height: float = offset.dot(normal)
	return (
		(offset - normal * height).length() <= maxf(0.0, radius) + ITEM_REACH_MARGIN_M
		and height >= -ITEM_REACH_MARGIN_M
		and height <= ITEM_REACH_DEPTH_M
	)


## 黒いスーツの服の毛の依頼の状態を返す: &"done" (取り切って上乗せを受け取った)、&"missed" (取り切る前に出かけた)、&"open" (受付中)
static func suit_status(already_cleared: bool, elapsed_seconds: float) -> StringName:
	if already_cleared:
		return &"done"
	if elapsed_seconds >= SUIT_DEADLINE_SECONDS:
		return &"missed"
	return &"open"


## スーツ 1 着の毛が remaining 本の時、遊んだ時間 elapsed_seconds で上乗せを受け取れるか (出かける前に 0 本)
static func suit_cleared_now(remaining: int, elapsed_seconds: float) -> bool:
	return remaining <= 0 and elapsed_seconds < SUIT_DEADLINE_SECONDS


## 屋敷の黒いスーツ (服の毛の依頼の対象) を物の順に返す。要素は {"object_id", "room_id", "surface_ids"}。
## surface_ids は上着の面 (前身頃・背・左右の袖) で、掛けている金属の台の面は含めない
static func suits(layout: MansionLayout) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if layout == null:
		return found
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.object_kind != MansionLayoutScript.OBJECT_SUIT_RACK:
			continue
		var surface_ids: Array[StringName] = []
		var main_id: String = String(MansionBuilderScript.object_surface_id(obj.object_id))
		for surface: MansionLayout.SurfaceDef in layout.surfaces:
			if (
				surface.surface_type == MansionLayoutScript.SURFACE_SUIT
				and String(surface.surface_id).begins_with(main_id)
			):
				surface_ids.append(surface.surface_id)
		if not surface_ids.is_empty():
			found.append(
				{"object_id": obj.object_id, "room_id": obj.room_id, "surface_ids": surface_ids}
			)
	return found


## 逃げる猫の id
static func runaway_cat_id() -> StringName:
	return CatRulesScript.CATS[RUNAWAY_CAT_INDEX]["id"]


## 逃げる猫の持ち主の部屋 (猫が最初にいる部屋。CatRules.build_routes と同じく猫の番号を部屋の数で割った余り)。部屋が無ければ null
static func runaway_owner_room(layout: MansionLayout) -> MansionLayout.RoomDef:
	if layout == null or layout.rooms.is_empty():
		return null
	return layout.rooms[RUNAWAY_CAT_INDEX % layout.rooms.size()]


## 逃げた猫の状態を返す: &"home" (まだ逃げていない)、&"escaped" (隠れている)、&"carried" (抱えている)、&"returned" (届けた)
static func runaway_status(returned: bool, carried: bool, elapsed_seconds: float) -> StringName:
	if returned:
		return &"returned"
	if elapsed_seconds < RUNAWAY_START_SECONDS:
		return &"home"
	return &"carried" if carried else &"escaped"


## 持ち主の部屋から、ドアでつながった部屋をたどって最も遠い部屋までの部屋の並び (持ち主の部屋から隠れる部屋まで) を返す。
## 同じ遠さの部屋が並ぶ時は、部屋の表で後の部屋に隠れる。部屋が無ければ空
static func runaway_path(layout: MansionLayout) -> Array[MansionLayout.RoomDef]:
	var path: Array[MansionLayout.RoomDef] = []
	var owner_room: MansionLayout.RoomDef = runaway_owner_room(layout)
	if owner_room == null:
		return path
	var previous: Dictionary = {owner_room.room_id: null}
	var queue: Array[MansionLayout.RoomDef] = [owner_room]
	var farthest: MansionLayout.RoomDef = owner_room
	while not queue.is_empty():
		var here: MansionLayout.RoomDef = queue.pop_front()
		farthest = here
		for other: MansionLayout.RoomDef in layout.rooms:
			if not previous.has(other.room_id) and _rooms_connected(here, other):
				previous[other.room_id] = here
				queue.append(other)
	var step: MansionLayout.RoomDef = farthest
	while step != null:
		path.push_front(step)
		step = previous[step.room_id]
	return path


## 逃げた猫が隠れている所 (隠れる部屋の、猫が立ち止まる所と同じずれの空いた所)。部屋が無ければ原点
static func runaway_hiding_point(layout: MansionLayout) -> Vector3:
	var path: Array[MansionLayout.RoomDef] = runaway_path(layout)
	if path.is_empty():
		return Vector3.ZERO
	return CatRulesScript.free_point(
		layout, path[path.size() - 1], CatRulesScript.CATS[RUNAWAY_CAT_INDEX]["offset"]
	)


## 持ち主の部屋からドアを通り、隠れ場所まで抜け毛が続くよう曲がり角と終点も含める。
static func trail_points(layout: MansionLayout) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var path: Array[MansionLayout.RoomDef] = runaway_path(layout)
	if path.is_empty():
		return points
	var corners: Array[Vector3] = []
	for room: MansionLayout.RoomDef in path:
		corners.append(room.center)
	corners.append(runaway_hiding_point(layout))
	for index: int in range(corners.size() - 1):
		var from: Vector3 = corners[index]
		var span: Vector3 = corners[index + 1] - from
		var steps: int = ceili(span.length() / TRAIL_SPACING_M)
		for step: int in range(steps):
			points.append(from + span * (float(step) / steps))
	points.append(corners.back())
	return points


## 部屋 room と other が隣り合い、room の側からその壁にドアがあるか
static func _rooms_connected(room: MansionLayout.RoomDef, other: MansionLayout.RoomDef) -> bool:
	if other.grid_x == room.grid_x + 1 and other.grid_z == room.grid_z:
		return room.open_east
	if other.grid_x == room.grid_x - 1 and other.grid_z == room.grid_z:
		return room.open_west
	if other.grid_z == room.grid_z + 1 and other.grid_x == room.grid_x:
		return room.open_south
	if other.grid_z == room.grid_z - 1 and other.grid_x == room.grid_x:
		return room.open_north
	return false
