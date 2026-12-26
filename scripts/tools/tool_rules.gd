extends RefCounted
## 手に持って使う道具のルールの計算 (取りこぼしの割合・得意な表面・レベルを上げる値段・消耗品・手の強化の値段)。
## 状態を持たない純粋な計算だけを置き、selfcheck が入力と出力で検証する。値は仮の値 (ToolCatalog と同じ)。

## 手に持って使う道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")

## 道具のレベルの上限。取りこぼしが 1 の 0.75 倍を 4 回重ねて約 3 分の 1 になる所で止め、下限 (5%) に届く前に上げる余地を残す
const MAX_TOOL_LEVEL: int = 5
## レベルが 1 上がるごとに取りこぼしの割合に掛ける倍率。1 段上げると残る毛が 4 分の 3 になり、上げた差が 1 回で見える倍率
const MISS_FACTOR_PER_LEVEL: float = 0.75
## 取りこぼしの割合の下限。どの道具も 1 回では範囲内の毛を取り切れないようにする (PROJECT.md「道具」)
const MIN_MISS_RATIO: float = 0.05
## 取りこぼしの割合の上限 (不得意な表面でも 1 回で少しは取れる)
const MAX_MISS_RATIO: float = 0.9
## 手の強化 1 段目の値段 (円)。段 n から n + 1 へ上げる値段は (n + 1) 倍。最初の道具 (ピンセット) より
## 少し高く、手で取る段階の終わり頃に手を育てるか道具を買うかを選べる値段。issue #13 の make simulate で、
## ピンセットより安い 200 円にすると bot が先に手を育ててピンセットを飛ばし、手で取る段階が 20 分に伸びたため
## 300 円 (40 円の 7.5 倍) にした (DIRECTION.md「決めたこと」)
const HAND_UPGRADE_BASE_PRICE: int = 300
## 手の強化の段の上限 (一度につまめる本数が HandRules.MAX_GRAB_COUNT の 10 本になる段)
const MAX_HAND_UPGRADE_LEVEL: int = 9

## 埋もれた毛の取りこぼしを 1 本ずつ抽選する本数の上限。大型の道具は 1 回に数万本に触れ、1 本ずつ抽選すると画面が
## 止まるため、これより多い時はまとめて決める。この本数なら正規分布との差は 1 回の結果のばらつきに埋もれる
const EXACT_ROLL_LIMIT: int = 400

## 転がす道具 (粘着ローラー) を押している間、前に毛を取った所から照準の先へ転がってこの距離 (m) 進むたびに、
## 通った帯 (道具の半径の 2 倍の幅 × この長さ) の毛を 1 回取る。帯の面積が 1 回で触れる上限にほぼ収まる長さ (ToolCatalog の粘着ローラーの行)
const ROLL_STEP_M: float = 0.15
## 粘着ローラーで採取する帯が照準の先へ進む速さの上限 (m / 秒)。視点を速く振っても、手で粘着ローラーを転がす速さ
## (1 秒に腕を半分ほど動かす見当) を超えて取らない。bot は転がす秒をこの速さで見積もる
const ROLL_SPEED_M_S: float = 0.5
## スポンジで抵抗を感じながらこする速さ (m/秒)。ローラーよりゆっくり面に沿わせる
const SCRUB_SPEED_M_S: float = 0.3
## パックの容量 1 回分を吸う秒。押したままの吸引を連打と同程度の速さにする
const VACUUM_INTERVAL_SECONDS: float = 0.5
## 消耗品の残りが「少なくなった」とする境の、買い足し 1 回分に対する割合 (端数は切り上げ)。掃除機は押し続けると 0.5 秒に
## 1 回分減り、3 分の 1 の 9 回で約 4.5 秒残る (4 分の 1 では約 3.5 秒)。粘着ローラーは 7 枚で、転がし続けて約 6 秒残る。
## 粘着シートは最後の 1 枚になった時で、2 分の 1 にすると 1 枚使っただけで少ない扱いになる
const LOW_CONSUMABLE_RATIO: float = 1.0 / 3.0
## 転がす道具の紙 1 枚で取る回数 (押し始めの 1 回を含む)。押すたびに新しい紙を 1 枚使い、転がし続けると
## この回数ごとに次の紙を使う。紙 1 枚で 0.6 m ほど転がり、20 枚では 12 m (約 24 秒) で尽きる
## (PROJECT.md「道具」の「紙がすごい勢いで減り」)
const ROLL_STEPS_PER_SHEET: int = 4


## 表面の得意・不得意: 得意
const RATING_GOOD: int = 1
## 表面の得意・不得意: 得意でも不得意でもない
const RATING_NORMAL: int = 0
## 表面の得意・不得意: 不得意
const RATING_BAD: int = -1


## 道具がその表面を得意か (RATING_GOOD)・不得意か (RATING_BAD)・どちらでもないか (RATING_NORMAL) を返す
static func surface_rating(tool_id: StringName, surface_type: StringName) -> int:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	if tool_def.is_empty():
		return RATING_NORMAL
	if (tool_def["good"] as Array).has(surface_type):
		return RATING_GOOD
	if (tool_def["bad"] as Array).has(surface_type):
		return RATING_BAD
	return RATING_NORMAL


## 毛を取る道具 (取りこぼしとレベルがある道具。ToolCatalog.HAIR_REMOVING_KINDS) か
static func removes_hair(tool_id: StringName) -> bool:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	return not tool_def.is_empty() and ToolCatalogScript.HAIR_REMOVING_KINDS.has(tool_def["kind"])


## 道具・レベル・表面の種類から、1 回かけた範囲に残る毛の割合 (取りこぼし。MIN_MISS_RATIO〜MAX_MISS_RATIO) を返す。
## 毛を取らない道具 (手・ライト・ブラシ・加工機・ダンプカー) と表に無い道具は 0
static func miss_ratio(tool_id: StringName, level: int, surface_type: StringName) -> float:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	if not removes_hair(tool_id):
		return 0.0
	var safe_level: int = clampi(level, 1, MAX_TOOL_LEVEL)
	var ratio: float = (
		float(tool_def["base_miss_ratio"]) * pow(MISS_FACTOR_PER_LEVEL, float(safe_level - 1))
	)
	match surface_rating(tool_id, surface_type):
		RATING_GOOD:
			ratio *= ToolCatalogScript.GOOD_SURFACE_FACTOR
		RATING_BAD:
			ratio *= ToolCatalogScript.BAD_SURFACE_FACTOR
	return clampf(ratio, MIN_MISS_RATIO, MAX_MISS_RATIO)


## 範囲に range_count 本ある所に道具を 1 回かけた時に、抽選する (取れる見込みのある) 本数を返す。
## 道具が 1 回で触れる上限 max_hairs までで、範囲の最後の 1 本は残す (PROJECT.md「道具」: どの道具も 1 回では
## 範囲内の毛を取り切れない。最後の 1 本は手でつまむか、別の所からかけ直す)
static func touchable_count(range_count: int, max_hairs: int) -> int:
	return clampi(mini(max_hairs, range_count - 1), 0, maxi(0, range_count))


## 範囲内の 1 本について、0 以上 1 未満の乱数 roll が取りこぼし (その毛が残る) になるか
static func is_missed(roll: float, ratio: float) -> bool:
	return roll < ratio


## count 本を 1 本ずつ確率 chance で抽選した時に当たる本数。EXACT_ROLL_LIMIT 本を超える時は、同じ平均と散らばりの
## 正規分布の乱数 1 つで決める
static func roll_count(count: int, chance: float, rng: RandomNumberGenerator) -> int:
	if count > EXACT_ROLL_LIMIT:
		return clampi(
			roundi(rng.randfn(count * chance, sqrt(count * chance * (1.0 - chance)))), 0, count
		)
	var hits: int = 0
	for _i: int in range(count):
		if rng.randf() < chance:
			hits += 1
	return hits


## total 本のうち group_count 本がある系統の毛の時、取った毛を戻さずに合わせて count 本取る抽選で、その系統から取る本数。
## 取る本数か系統の本数の少ない方が EXACT_ROLL_LIMIT 本を超える時は、同じ平均と散らばりの正規分布の乱数 1 つで決める
static func draw_count(
	total: int, group_count: int, count: int, rng: RandomNumberGenerator
) -> int:
	var fewer: int = mini(group_count, count)
	if fewer > EXACT_ROLL_LIMIT:
		var chance: float = float(group_count) / total
		# 下限は、ほかの系統の毛を全部取っても count 本に足りない分
		return clampi(
			roundi(rng.randfn(
				count * chance,
				sqrt(count * chance * (1.0 - chance) * float(total - count) / (total - 1)),
			)),
			maxi(0, count - (total - group_count)),
			fewer,
		)
	var more: int = maxi(group_count, count)
	var hits: int = 0
	for i: int in range(fewer):
		if rng.randi_range(1, total - i) <= more - hits:
			hits += 1
	return hits


## 系統ごとに available 本ある毛から合わせて count 本 (available の合計まで) を、取った毛を戻さない抽選で取る時の、
## 系統ごとの本数
static func split_by_group(
	available: PackedInt32Array, count: int, rng: RandomNumberGenerator
) -> PackedInt32Array:
	var taken: PackedInt32Array = PackedInt32Array()
	var rest: int = 0
	for group_count: int in available:
		rest += group_count
	var left: int = mini(count, rest)
	for group_count: int in available:
		taken.append(draw_count(rest, group_count, left, rng))
		rest -= group_count
		left -= taken[-1]
	return taken


## 道具を今のレベルから 1 上げる値段 (円) を返す。上限のレベルと表に無い道具・手は -1 (上げられない)
static func level_up_price(tool_id: StringName, current_level: int) -> int:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	if (
		not removes_hair(tool_id)
		or current_level < 1
		or current_level >= MAX_TOOL_LEVEL
	):
		return -1
	return int(tool_def["price"]) * current_level


## 部屋ごとにかける道具 (吸引車・粘着シート・アンドロイド) が、部屋の中の surface_type の表面の毛を取るか。
## 粘着シートは床一面に敷くため床とカーペットだけ、吸引車とアンドロイドは部屋のすべての表面。部屋ごとにかけない道具は false
static func covers_surface(tool_id: StringName, surface_type: StringName) -> bool:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	if tool_def.is_empty():
		return false
	match tool_id:
		ToolCatalogScript.TOOL_LINEN_MACHINE:
			return surface_type in [
				MansionLayout.SURFACE_LINEN, MansionLayout.SURFACE_SUIT,
				MansionLayout.SURFACE_KNIT, MansionLayout.SURFACE_SOFA
			]
		ToolCatalogScript.TOOL_BOAT:
			return surface_type in [MansionLayout.SURFACE_PIER, MansionLayout.SURFACE_CARPET]
		ToolCatalogScript.TOOL_SWEEPER:
			return surface_type == MansionLayout.SURFACE_ROAD
	match tool_def["kind"]:
		ToolCatalogScript.KIND_ROOM, ToolCatalogScript.KIND_AUTO:
			return true
		ToolCatalogScript.KIND_SHEET:
			return MansionLayout.WALKABLE.has(surface_type)
	return false


## 探し物にかけると傷める道具か (表に無い道具は false)
static func damages_found_items(tool_id: StringName) -> bool:
	return bool(ToolCatalogScript.find_tool(tool_id).get("damages_found_items", false))


## 買った道具の一覧 owned_tools のうち tool_id の道具の数 (加工機のように並べた台数) を返す
static func count_owned(owned_tools: Array[OwnedTool], tool_id: StringName) -> int:
	var count: int = 0
	for owned: OwnedTool in owned_tools:
		if owned != null and owned.tool_id == tool_id:
			count += 1
	return count


## 押している間、照準の先を転がって毛を取り続ける道具か (ToolCatalog の rolls)
static func rolls(tool_id: StringName) -> bool:
	return bool(ToolCatalogScript.find_tool(tool_id).get("rolls", false))


## 押したまま照準を動かすと通った帯の毛を取る道具か
static func sweeps_along_path(tool_id: StringName) -> bool:
	return rolls(tool_id) or tool_id == ToolCatalogScript.TOOL_RUBBER_GLOVE


## スポンジ・粘着ローラーで採取する帯が進む速さ (m/秒)
static func stroke_speed(tool_id: StringName) -> float:
	return SCRUB_SPEED_M_S if tool_id == ToolCatalogScript.TOOL_RUBBER_GLOVE else ROLL_SPEED_M_S


## 消耗品を使う道具か
static func uses_consumable(tool_id: StringName) -> bool:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	return not tool_def.is_empty() and not str(tool_def["consumable_name"]).is_empty()


## 消耗品を買い足すと、残りに足すのではなく決まった数に戻す (掃除機のパックの交換) 道具か
static func refill_replaces(tool_id: StringName) -> bool:
	return bool(ToolCatalogScript.find_tool(tool_id).get("refill_replaces", false))


## 消耗品の残りの数え方 (「枚」「回」。消耗品を使わない道具と表に無い道具も「枚」)
static func consumable_unit(tool_id: StringName) -> String:
	return str(ToolCatalogScript.find_tool(tool_id).get("consumable_unit", "枚"))


## 消耗品の残りの呼び方 (「紙」「シート」。掃除機は溜まった量と読み違えないよう「パックの空き」)
static func consumable_label(tool_id: StringName) -> String:
	return "%s%s" % [
		ToolCatalogScript.find_tool(tool_id)["consumable_name"],
		"の空き" if refill_replaces(tool_id) else "",
	]


## 消耗品の残り consumable_count が少なくなったか (尽きた時を含む)。境は買い足し 1 回分の LOW_CONSUMABLE_RATIO
static func is_consumable_low(tool_id: StringName, consumable_count: int) -> bool:
	return (
		uses_consumable(tool_id)
		and consumable_count <= ceili(
			float(ToolCatalogScript.find_tool(tool_id)["refill_count"]) * LOW_CONSUMABLE_RATIO
		)
	)


## 消耗品の残り consumable_count が少ない・尽きた時に、残りの表示に添える知らせ。まだ多い時は空文字
static func consumable_low_notice(tool_id: StringName, consumable_count: int) -> String:
	if not is_consumable_low(tool_id, consumable_count):
		return ""
	var empty: bool = not can_use(tool_id, consumable_count)
	if refill_replaces(tool_id):
		return "%s (T で交換)" % ("一杯になった" if empty else "もうすぐ一杯")
	return "%s (T で買い足す)" % ("使い切った" if empty else "残りわずか")


## 道具をかけた結果の知らせ message に、その 1 回で消耗品が尽きた (残り consumable_count が 0) ことを 1 行目に足して返す。
## 結果だけを出すと、照準の下を見ている人には成功に見え、空でもう一度使うまで尽きたことに気付けないため (issue #226 の観察)。
## まだ残っている時と消耗品を使わない道具では message をそのまま返す
static func with_ran_out_notice(
	tool_id: StringName, consumable_count: int, message: String
) -> String:
	if can_use(tool_id, consumable_count):
		return message
	return "%s%s%s\n%s" % [
		ToolCatalogScript.find_tool(tool_id)["consumable_name"],
		"が" if refill_replaces(tool_id) else "を",
		consumable_low_notice(tool_id, consumable_count),
		message,
	]


## 消耗品の残り consumable_count に、消耗品を 1 回買い足した後の残りを返す
## (パックの交換の道具は refill_count に戻し、それ以外は refill_count を足す。表に無い道具は変えない)
static func refilled_count(tool_id: StringName, consumable_count: int) -> int:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	if tool_def.is_empty():
		return consumable_count
	if refill_replaces(tool_id):
		return int(tool_def["refill_count"])
	return consumable_count + int(tool_def["refill_count"])


## 消耗品の残り consumable_count の時に、買い足し (パックの交換) で残りが変わるか
## (満タンのパックは交換しても変わらないので false。消耗品を使わない道具と表に無い道具も false)
static func refill_changes_count(tool_id: StringName, consumable_count: int) -> bool:
	return (
		uses_consumable(tool_id)
		and refilled_count(tool_id, consumable_count) != consumable_count
	)


## 消耗品が尽きて道具を使えない時の文言 (パックの交換の道具は「パックが一杯」、それ以外は「紙が無い」の形)
static func consumable_empty_message(tool_id: StringName) -> String:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	if refill_replaces(tool_id):
		return "%s の%sが一杯 (T で交換する。アンドロイドがいれば自動で交換する)" % [
			tool_def["name"], tool_def["consumable_name"]
		]
	return "%s の%sが無い (T で買い足す)" % [tool_def["name"], tool_def["consumable_name"]]


## 消耗品の残り consumable_count でその道具を使えるか (消耗品を使う道具は 0 以下なら使えない)
static func can_use(tool_id: StringName, consumable_count: int) -> bool:
	if ToolCatalogScript.find_tool(tool_id).is_empty():
		return false
	return not uses_consumable(tool_id) or consumable_count > 0


## 所持金 money で値段 price の物を買えるか (値段が負 = 買えない物は false)
static func can_afford(money: int, price: int) -> bool:
	return price >= 0 and money >= price


## 手の強化を段 current_level から 1 上げる値段 (円) を返す。上限の段は -1 (上げられない)
static func hand_upgrade_price(current_level: int) -> int:
	if current_level < 0 or current_level >= MAX_HAND_UPGRADE_LEVEL:
		return -1
	return HAND_UPGRADE_BASE_PRICE * (current_level + 1)


## 道具をかけた結果の知らせ。取れた本数を先に出し、触れた毛のうち取り逃した割合を添える。割合の分母を道具を買う画面の
## 「触れた毛の N% を取り逃す」と同じ触れた毛にして、道具の説明と使った結果を見比べられるようにする (issue #231)。
## 道具の名前と今いる部屋は書かない (手に持っている道具は右下の行に出ており、書くと行が長くなって左右の表示に重なるため)。
## place は今いる部屋と違う所にかけた時の、かけた所の呼び方。repeated は同じ毛に何度も触れる使い方 (転がす・こする) の合計か
static func sweep_message(
	removed: int, touched: int, place: String = "", repeated: bool = false
) -> String:
	var gained: String = "%s+%s 本" % [
		"" if place.is_empty() else "%s: " % place, NumberText.grouped(removed)
	]
	if touched <= 0:
		return "%s (触れた毛が無い)" % gained
	return "%s (触れた毛 %s%s 本の %d%% を取り逃した)" % [
		gained,
		"のべ " if repeated else "",
		NumberText.grouped(touched),
		roundi(100.0 * float(touched - removed) / float(touched)),
	]
