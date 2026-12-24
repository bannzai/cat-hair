extends RefCounted
## 道具の定義 (値段・レベルごとの取りこぼし・得意な表面・消耗品・探し物を傷めるか)。手に持って使う道具 8 つと、
## 大型の道具 (業務用の吸引車・建物を覆う粘着シート・アンドロイド・毛の加工機・毛を運ぶダンプカー) を持つ。
## 買う値段 (price) は自動テストプレイ (make simulate。issue #13) の結果で、最初に書いた値の 5 倍にし、手で取る段階を
## 10〜15 分にするため最初に買うピンセットだけ最初の値の約 8 倍にした。屋敷の毛が 120,000 本に増えて全員ご機嫌までが
## 短くなったため、手で取る段階の後に買う掃除機・粘着シート・吸引車はさらに 3 倍にした (DIRECTION.md「決めたこと」)。
## ピンセットの 1 回で触れる本数と取りこぼしは、買った直後 (レベル 1) に床・カーペット・ニットのどれでも
## 1 回で手 (強化前 1 本) の 5 倍以上を取り、ガムテープを超えない値 (7 本・15%) にした (issue #120)。
## 消耗品の値段 (refill_price) とほかの値は、触れる版の感想を取るための仮の値のまま
## (消耗品は 1 回で取れる毛の売値と釣り合わせてあり、上げると道具を使うほど損になるため変えない)。
## 掃除ロボットは issue #11 が足す。

## 屋敷レイアウト型スクリプト (表面の種類の定数を使う)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")

## 道具の id: 手 (無料。最初から持っている。保存データの owned_tools には入れない)
const TOOL_HAND: StringName = &"hand"
## 道具の id: ピンセット
const TOOL_TWEEZERS: StringName = &"tweezers"
## 道具の id: ガムテープ
const TOOL_PACKING_TAPE: StringName = &"packing_tape"
## 道具の id: ゴム手袋とスポンジ
const TOOL_RUBBER_GLOVE: StringName = &"rubber_glove"
## 道具の id: 粘着ローラー
const TOOL_LINT_ROLLER: StringName = &"lint_roller"
## 道具の id: 掃除機
const TOOL_VACUUM: StringName = &"vacuum"
## 道具の id: 毛を光らせるライト
const TOOL_GLOW_LIGHT: StringName = &"glow_light"
## 道具の id: ブラシ
const TOOL_BRUSH: StringName = &"brush"
## 道具の id: 業務用の吸引車
const TOOL_SUCTION_TRUCK: StringName = &"suction_truck"
## 道具の id: 建物を覆う粘着シート
const TOOL_ADHESIVE_SHEET: StringName = &"adhesive_sheet"
## 道具の id: アンドロイド
const TOOL_ANDROID: StringName = &"android"
## 道具の id: 毛の加工機
const TOOL_HAIR_PROCESSOR: StringName = &"hair_processor"
## 道具の id: 毛を運ぶダンプカー
const TOOL_DUMP_TRUCK: StringName = &"dump_truck"

## 建物専用の道具
const TOOL_LINEN_MACHINE: StringName = &"linen_machine"
const TOOL_WAGON: StringName = &"wagon"
const TOOL_BOAT: StringName = &"boat"
const TOOL_NET: StringName = &"net"
const TOOL_SWEEPER: StringName = &"sweeper"
const TOOL_CONVOY: StringName = &"convoy"
const TOOL_SKY_ROLLER: StringName = &"sky_roller"

## 道具の使い方: 狙った点の近くの毛をつまんで抜く (手。HandController が扱う)
const KIND_HAND: StringName = &"hand"
## 道具の使い方: 狙った点の周りの毛をまとめて取る
const KIND_SWEEP: StringName = &"sweep"
## 道具の使い方: 点けている間、毛を光らせて見つけやすくする
const KIND_LIGHT: StringName = &"light"
## 道具の使い方: 猫をブラッシングして、落ちる前の毛を取る
const KIND_CAT: StringName = &"cat"
## 道具の使い方: 建物の外から太いホースで、今いる部屋のすべての表面の毛を吸う (運転席から使う)
const KIND_ROOM: StringName = &"room"
## 道具の使い方: 今いる部屋の床一面に敷き、床とカーペットに落ちた毛を捕まえる (1 回敷くとシートを 1 枚使う)
const KIND_SHEET: StringName = &"sheet"
## 道具の使い方: 持っていると、毛のいちばん多い部屋を選んで自動で掃除し続ける
const KIND_AUTO: StringName = &"auto"
## 道具の使い方: 持っていると、在庫の毛を時間ごとに加工する (並べるほど多く加工できる)
const KIND_PROCESS: StringName = &"process"
## 道具の使い方: 在庫を積み、加工場と売り先へ運び出して売る (どこからでも呼べる)
const KIND_TRANSPORT: StringName = &"transport"
## 選んで使う道具の使い方 (Q・道具のメニューで選ぶ。アンドロイド・加工機・ダンプカーは選ばずに働く)
const SELECTABLE_KINDS: Array[StringName] = [
	KIND_HAND, KIND_SWEEP, KIND_LIGHT, KIND_CAT, KIND_ROOM, KIND_SHEET
]
## 道具の表の先頭から、手に持って使う道具 (手〜ブラシ) の数。後ろに大型の道具が並ぶ
const HAND_HELD_TOOL_COUNT: int = 8
## 毛を取る道具の使い方 (取りこぼしとレベルがある)
const HAIR_REMOVING_KINDS: Array[StringName] = [KIND_SWEEP, KIND_ROOM, KIND_SHEET, KIND_AUTO]

## 得意な表面で取りこぼしの割合に掛ける倍率。得意な表面にかけると残る毛が半分になり、表面ごとに道具を持ち替える理由が 1 回で見える
const GOOD_SURFACE_FACTOR: float = 0.5
## 不得意な表面で取りこぼしの割合に掛ける倍率。取りこぼしの多い道具 (45%) でも上限 90% を超えない最大の倍率に近い値
const BAD_SURFACE_FACTOR: float = 1.6

## 道具の表。並び順が Q で持ち替える順・道具のメニューの並び・買う画面の並び。
## price は買う値段 (円)、radius_m は 1 回かけた時に届く狙いの点からの半径、max_hairs は 1 回で触れる本数の上限
## (部屋ごとにかける道具は表面 1 つあたり)、base_miss_ratio はレベル 1 で得意でも不得意でもない表面の取りこぼしの割合、
## good・bad は得意・不得意な表面、consumable_name が空でなければ消耗品を使う (initial_consumables は買った時の数、
## refill_price・refill_count は買い足す値段と増える数)、damages_found_items は探し物にかけると傷めるか。
## consumable_unit は消耗品の残りの数え方 (無い道具は「枚」)。refill_replaces が true の道具 (掃除機のパック) は、
## 消耗品の残りを「今のパックにあと何回吸えるか」で持ち、買い足すと足すのではなく refill_count 回分に戻す (パックの交換)。
## 掃除機のパックは、1 つのパックで部屋 1 つ分ほど (既定の本数が 12,000 本だった時に、
## 1 部屋の毛を掃除機の 1 回の上限で割って見当を付けた値) 吸える回数にし、
## 交換の値段は粘着ローラーの紙と同じく掃除機の値段の 1 割未満にして、交換のたびに止まる手間が主な負担になるようにした。
## max_owned がある道具は同じ物を max_owned 台まで並べて持てる (無い道具は 1 つ)。
## usage は選んでいる間に画面の左下に出す使い方の 1 行 (選んで使う道具だけ。手は狙った毛の案内を出すため空)。
## rolls が true の道具 (粘着ローラー) は、押している間、照準の先の表面を転がって通った所の毛を取り続ける
## (ToolRules.ROLL_STEP_M)。粘着ローラーの radius_m は転がす時の帯の幅の半分 (幅 30 cm) で、押した所で止めた時も
## その半径の中だけを取る。帯 1 歩の面積 (0.3 m × 0.15 m) は、owner が遊んだ 99,999 本の屋敷の床の密度 (約 1,400 本 / m²) で
## 触れる上限 (60 本) にほぼ収まる広さにし、転がした帯の毛がまとめて減って見えるようにした (issue #171)。
## 部屋ごとにかける大型の道具 (粘着シート・吸引車・アンドロイド) の値段は、手に持つ道具でいちばん高い掃除機より高くし、
## 取れる量の多い順に高くした
## (アンドロイドは買える道具の中でいちばん高い。PROJECT.md「道具」)。加工機とダンプカーは毛を取らない代わりに売値を上げる道具で、
## 加工機は人形 1 体を売ると元が取れる値段にした。表面 1 つあたりの max_hairs は、9,999,999 本の屋敷の
## 所要時間が目標に収まるように make simulate で合わせ (DIRECTION.md「決めたこと」の issue #201 の行)、アンドロイドは自動で
## 何度も働くため 1 回の量を小さくした。
## base_miss_ratio は手に持つ道具と同じ幅 (0.3〜0.4) にし、大型の道具も得意な表面でレベルを上げる意味が残るようにした。
## 粘着シートの枚数と買い足しは、粘着ローラーの紙より少ない枚数・高い値段にして、シートの交換が大がかりな消耗品になるようにした
## (PROJECT.md「道具」の粘着シートの行)。加工機の max_owned は、色ごとの加工の列を 2 台ずつ受け持てる数
const TOOLS: Array[Dictionary] = [
	{
		"id": TOOL_HAND,
		"usage": "",
		"name": "手",
		"kind": KIND_HAND,
		"price": 0,
		"radius_m": 0.0,
		"max_hairs": 0,
		"base_miss_ratio": 0.0,
		"good": [],
		"bad": [],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_TWEEZERS,
		"usage": "左クリック / E: 照準の先の毛を数本つまんで抜く",
		"name": "ピンセット",
		"kind": KIND_SWEEP,
		"price": 250,
		"radius_m": 0.12,
		"max_hairs": 7,
		"base_miss_ratio": 0.15,
		"good": [MansionLayoutScript.SURFACE_KNIT, MansionLayoutScript.SURFACE_CARPET],
		"bad": [MansionLayoutScript.SURFACE_FLOOR],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_PACKING_TAPE,
		"usage": "左クリック / E で貼る。離すとはがれて毛が付く",
		"name": "ガムテープ",
		"kind": KIND_SWEEP,
		"price": 300,
		"radius_m": 0.18,
		"max_hairs": 25,
		"base_miss_ratio": 0.45,
		"good": [MansionLayoutScript.SURFACE_SOFA, MansionLayoutScript.SURFACE_SUIT],
		"bad": [MansionLayoutScript.SURFACE_CARPET, MansionLayoutScript.SURFACE_KNIT],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": true,
	},
	{
		"id": TOOL_RUBBER_GLOVE,
		"usage": "左クリック / E を押したまま視点を動かして、毛をかき集める",
		"name": "ゴム手袋とスポンジ",
		"kind": KIND_SWEEP,
		"price": 600,
		"radius_m": 0.25,
		"max_hairs": 40,
		"base_miss_ratio": 0.4,
		"good": [MansionLayoutScript.SURFACE_SOFA, MansionLayoutScript.SURFACE_CARPET],
		"bad": [MansionLayoutScript.SURFACE_SUIT],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_LINT_ROLLER,
		"usage": "左クリック / E を押したまま視点を動かす: 転がした所の毛が取れる",
		"rolls": true,
		"name": "粘着ローラー",
		"kind": KIND_SWEEP,
		"price": 750,
		"radius_m": 0.15,
		"max_hairs": 60,
		"base_miss_ratio": 0.35,
		"good": [
			MansionLayoutScript.SURFACE_SUIT,
			MansionLayoutScript.SURFACE_SOFA,
			MansionLayoutScript.SURFACE_KNIT,
		],
		"bad": [MansionLayoutScript.SURFACE_FLOOR],
		"consumable_name": "紙",
		"initial_consumables": 20,
		"refill_price": 10,
		"refill_count": 20,
		"damages_found_items": false,
	},
	{
		"id": TOOL_VACUUM,
		"usage": "左クリック / E を押している間、照準の先の毛を吸い込む",
		"name": "掃除機",
		"kind": KIND_SWEEP,
		"price": 6000,
		"radius_m": 0.5,
		"max_hairs": 200,
		"base_miss_ratio": 0.4,
		"good": [MansionLayoutScript.SURFACE_FLOOR, MansionLayoutScript.SURFACE_CARPET],
		"bad": [MansionLayoutScript.SURFACE_KNIT, MansionLayoutScript.SURFACE_SUIT],
		"consumable_name": "パック",
		"initial_consumables": 25,
		"refill_price": 30,
		"refill_count": 25,
		"consumable_unit": "回",
		"refill_replaces": true,
		"damages_found_items": true,
	},
	{
		"id": TOOL_GLOW_LIGHT,
		"usage": "左クリック / E: ライトを点ける・消す (照らした所の毛が光る)",
		"name": "毛を光らせるライト",
		"kind": KIND_LIGHT,
		"price": 400,
		"radius_m": 0.0,
		"max_hairs": 0,
		"base_miss_ratio": 0.0,
		"good": [],
		"bad": [],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_BRUSH,
		"usage": "猫に近づいて狙い、左クリック / E: ブラッシングする",
		"name": "ブラシ",
		"kind": KIND_CAT,
		"price": 500,
		"radius_m": 0.0,
		"max_hairs": 0,
		"base_miss_ratio": 0.0,
		"good": [],
		"bad": [],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_SUCTION_TRUCK,
		"usage": "部屋の中で左クリック / E: 運転席から今いる部屋をまるごと吸う",
		"name": "業務用の吸引車",
		"kind": KIND_ROOM,
		"price": 3000000,
		"radius_m": 0.0,
		"max_hairs": 45000,
		"base_miss_ratio": 0.35,
		"good": [
			MansionLayoutScript.SURFACE_FLOOR,
			MansionLayoutScript.SURFACE_CARPET,
			MansionLayoutScript.SURFACE_SOFA,
		],
		"bad": [MansionLayoutScript.SURFACE_KNIT, MansionLayoutScript.SURFACE_SUIT],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": true,
	},
	{
		"id": TOOL_ADHESIVE_SHEET,
		"usage": "部屋の中で左クリック / E: 今いる部屋の床一面にシートを敷く",
		"name": "建物を覆う粘着シート",
		"kind": KIND_SHEET,
		"price": 22500,
		"radius_m": 0.0,
		"max_hairs": 45000,
		"base_miss_ratio": 0.3,
		"good": [MansionLayoutScript.SURFACE_FLOOR, MansionLayoutScript.SURFACE_CARPET],
		"bad": [],
		"consumable_name": "シート",
		"initial_consumables": 3,
		"refill_price": 15000,
		"refill_count": 3,
		"damages_found_items": false,
	},
	{
		"id": TOOL_ANDROID,
		"name": "アンドロイド",
		"kind": KIND_AUTO,
		"price": 7500000,
		"radius_m": 0.0,
		"max_hairs": 2250,
		"base_miss_ratio": 0.4,
		"good": [
			MansionLayoutScript.SURFACE_FLOOR,
			MansionLayoutScript.SURFACE_CARPET,
			MansionLayoutScript.SURFACE_SOFA,
			MansionLayoutScript.SURFACE_KNIT,
			MansionLayoutScript.SURFACE_SUIT,
			MansionLayoutScript.SURFACE_FURNITURE,
		],
		"bad": [],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_HAIR_PROCESSOR,
		"name": "毛の加工機",
		"kind": KIND_PROCESS,
		"price": 4000,
		"radius_m": 0.0,
		"max_hairs": 0,
		"base_miss_ratio": 0.0,
		"good": [],
		"bad": [],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": false,
		"max_owned": 6,
	},
	{
		"id": TOOL_DUMP_TRUCK,
		"name": "毛を運ぶダンプカー",
		"kind": KIND_TRANSPORT,
		"price": 12500,
		"radius_m": 0.0,
		"max_hairs": 0,
		"base_miss_ratio": 0.0,
		"good": [],
		"bad": [],
		"consumable_name": "",
		"initial_consumables": 0,
		"refill_price": 0,
		"refill_count": 0,
		"damages_found_items": false,
	},
	# 専用の道具は手持ちの次、巨大な粘着ローラーはアンドロイドの手前で買える値段にした。
	{
		"id": TOOL_LINEN_MACHINE, "name": "リネン用の大型機械", "building": &"hotel",
		"kind": KIND_ROOM, "price": 22500,
		"effect": "客室のリネンと布製品を洗う",
		"usage": "左クリック / E: 客室のリネンと布製品を洗う",
		"radius_m": 0.0, "max_hairs": 63000, "base_miss_ratio": 0.32,
		"good": [MansionLayoutScript.SURFACE_LINEN], "bad": [],
		"consumable_name": "", "initial_consumables": 0, "refill_price": 0, "refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_WAGON, "name": "リネンワゴン", "building": &"hotel",
		"kind": KIND_TRANSPORT, "price": 4300,
		"effect": "大型機械に全客室のリネンを運ぶ",
		"radius_m": 0.0, "max_hairs": 0, "base_miss_ratio": 0.0,
		"good": [], "bad": [],
		"consumable_name": "", "initial_consumables": 0, "refill_price": 0, "refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_BOAT, "name": "回収船", "building": &"cat_island",
		"kind": KIND_ROOM, "price": 22500,
		"effect": "桟橋と漁網から毛をすくう",
		"usage": "左クリック / E: 桟橋と漁網から毛をすくう",
		"radius_m": 0.0, "max_hairs": 80000, "base_miss_ratio": 0.32,
		"good": [MansionLayoutScript.SURFACE_PIER], "bad": [],
		"consumable_name": "", "initial_consumables": 0, "refill_price": 0, "refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_NET, "name": "網", "building": &"cat_island",
		"kind": KIND_SWEEP, "price": 3200,
		"effect": "狙った所の毛を広くすくう",
		"usage": "左クリック / E: 狙った所の毛を広くすくう",
		"radius_m": 0.44, "max_hairs": 105, "base_miss_ratio": 0.32,
		"good": [MansionLayoutScript.SURFACE_PIER], "bad": [],
		"consumable_name": "", "initial_consumables": 0, "refill_price": 0, "refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_SWEEPER, "name": "道路清掃車", "building": &"city",
		"kind": KIND_ROOM, "price": 22500,
		"effect": "道路を走って毛を吸う",
		"usage": "左クリック / E を押したまま走って道路の毛を吸う",
		"radius_m": 0.0, "max_hairs": 84000, "base_miss_ratio": 0.32,
		"good": [MansionLayoutScript.SURFACE_ROAD], "bad": [],
		"consumable_name": "", "initial_consumables": 0, "refill_price": 0, "refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_CONVOY, "name": "ダンプカーの車列", "building": &"city",
		"kind": KIND_TRANSPORT, "price": 31000,
		"effect": "ダンプカー3台分の在庫を運び出す",
		"radius_m": 0.0, "max_hairs": 0, "base_miss_ratio": 0.0,
		"good": [], "bad": [],
		"consumable_name": "", "initial_consumables": 0, "refill_price": 0, "refill_count": 0,
		"damages_found_items": false,
	},
	{
		"id": TOOL_SKY_ROLLER, "name": "ヘリで吊る巨大な粘着ローラー", "building": &"city",
		"kind": KIND_ROOM, "price": 3500000,
		"effect": "空から区画全体の毛を巻き取る",
		"usage": "左クリック / E: 空から区画全体の毛を巻き取る",
		"radius_m": 0.0, "max_hairs": 156000, "base_miss_ratio": 0.32,
		"good": [MansionLayoutScript.SURFACE_ROAD], "bad": [],
		"consumable_name": "", "initial_consumables": 0, "refill_price": 0, "refill_count": 0,
		"damages_found_items": false,
	},
]


## 専用の道具を今いる建物で買えるか。共通の道具はどこでも買える
static func available(tool_def: Dictionary, building_id: StringName) -> bool:
	return not tool_def.is_empty() and tool_def.get("building", building_id) == building_id


## 道具の id から定義を返す (表に無い id は空の辞書)
static func find_tool(tool_id: StringName) -> Dictionary:
	for tool_def: Dictionary in TOOLS:
		if tool_def["id"] == tool_id:
			return tool_def
	return {}


## 道具の id を表の順に返す
static func all_tool_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for tool_def: Dictionary in TOOLS:
		ids.append(tool_def["id"])
	return ids


## 選んで使う道具の id を表の順に返す (Q で持ち替える順)
static func selectable_tool_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for tool_def: Dictionary in TOOLS:
		if SELECTABLE_KINDS.has(tool_def["kind"]):
			ids.append(tool_def["id"])
	return ids


## 手に持って使う道具 (表の先頭の HAND_HELD_TOOL_COUNT 個) の定義を表の順に返す
static func hand_held_tools() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in range(HAND_HELD_TOOL_COUNT):
		result.append(TOOLS[index])
	return result


## 同じ道具を並べて持てる数を返す (表に無い道具は 0)
static func max_owned(tool_id: StringName) -> int:
	var tool_def: Dictionary = find_tool(tool_id)
	return int(tool_def.get("max_owned", 1)) if not tool_def.is_empty() else 0


## 選んでいる間に画面に出す、道具 tool_id の使い方の 1 行 (手・選ばずに働く道具・表に無い道具は空)
static func usage(tool_id: StringName) -> String:
	return str(find_tool(tool_id).get("usage", ""))
