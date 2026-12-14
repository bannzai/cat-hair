class_name ToolIcons
extends RefCounted
## 道具ごとの絵 (アイコン)。道具の枠・選んでいる道具の行・道具を買う画面に出す。
## 絵はこのプロジェクトで描いた線の絵の SVG (外から持ってきた素材ではない) で、どの道具も同じ太さの線 (3 px / 48 px 四方)
## の 1 組にそろえる。SVG は実行時に Image.load_svg_from_string で画像にする (素材のファイルを置かないので取り込みの設定が要らない)。
## 色は白で描き、使う側が modulate で色を付ける。

## 手に持って使う道具の定義 (道具の id)
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 画像にする時の 1 辺の画素数。枠の中に出す大きさ (32〜40 px) より大きくし、縮めて出しても線がにじまないようにする
const RASTER_SIZE_PX: int = 96
## SVG の描く範囲 (48 x 48) の 1 辺
const VIEWBOX_SIZE: float = 48.0
## 線の描き方 (全部の絵で共通)
const SVG_HEAD: String = (
	'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48" fill="none" stroke="#ffffff"'
	+ ' stroke-width="3" stroke-linecap="round" stroke-linejoin="round">'
)
## 道具の id -> 絵の中身 (SVG_HEAD と </svg> の間)
const SHAPES: Dictionary = {
	# 手: 指を開いた手のひら
	ToolCatalogScript.TOOL_HAND: (
		'<path d="M17 27V13a2.5 2.5 0 0 1 5 0v10M22 23V9a2.5 2.5 0 0 1 5 0v14'
		+ 'M27 23V11a2.5 2.5 0 0 1 5 0v13M32 25v-7a2.5 2.5 0 0 1 5 0v12'
		+ 'c0 8-5 13-12 13h-1c-5 0-8-2-11-6l-5-7a2.6 2.6 0 0 1 4-3.2L17 32"/>'
	),
	# ピンセット: 上でつながった 2 本の細い腕と、閉じた先
	ToolCatalogScript.TOOL_TWEEZERS: (
		'<path d="M20 5h8M20 5l-4 30l7 8M28 5l4 30l-7 8"/>'
	),
	# ガムテープ: 巻いた輪と、引き出したテープ
	ToolCatalogScript.TOOL_PACKING_TAPE: (
		'<circle cx="20" cy="22" r="14"/><circle cx="20" cy="22" r="6"/><path d="M20 36h22v-7"/>'
	),
	# ゴム手袋とスポンジ: 親指のある手袋と、四角いスポンジ
	ToolCatalogScript.TOOL_RUBBER_GLOVE: (
		'<path d="M8 42V16a5 5 0 0 1 10 0v10l4-5a3 3 0 0 1 5 3.5L19 36v6zM8 36h11"/>'
		+ '<rect x="29" y="28" width="15" height="12" rx="2"/><path d="M29 33h15"/>'
	),
	# 粘着ローラー: 横向きの筒と、真下の持ち手
	ToolCatalogScript.TOOL_LINT_ROLLER: (
		'<rect x="7" y="7" width="34" height="13" rx="3"/><path d="M24 20v7"/>'
		+ '<rect x="20.5" y="27" width="7" height="15" rx="2"/>'
	),
	# 掃除機: 床に置いた本体・ホース・柄・床の吸い口
	ToolCatalogScript.TOOL_VACUUM: (
		'<rect x="4" y="27" width="16" height="12" rx="4"/>'
		+ '<path d="M20 31c8 0 9-12 15-18M35 13l4 27M33 41h10"/>'
	),
	# 毛を光らせるライト: 懐中電灯と、前に広がる光
	ToolCatalogScript.TOOL_GLOW_LIGHT: (
		'<path d="M5 19h17l8-6v22l-8-6H5z"/><path d="M36 15l7-4M36 24h8M36 33l7 4"/>'
	),
	# ブラシ: 柄と、下に並ぶ毛
	ToolCatalogScript.TOOL_BRUSH: (
		'<path d="M6 20h24v8H6zM30 22h11a2 2 0 0 1 0 4H30"/>'
		+ '<path d="M9 28v9M14 28v9M19 28v9M24 28v9"/>'
	),
	# 業務用の吸引車: 丸いタンクを積んだ車と、上へ伸びるホース
	ToolCatalogScript.TOOL_SUCTION_TRUCK: (
		'<rect x="3" y="17" width="27" height="15" rx="7"/>'
		+ '<path d="M30 22h7l7 6v6H30zM3 32h27M11 17c0-7 5-10 11-10"/>'
		+ '<circle cx="11" cy="37" r="4"/><circle cx="36" cy="37" r="4"/>'
	),
	# 建物を覆う粘着シート: 家と、それに斜めに掛けたシートの線
	ToolCatalogScript.TOOL_ADHESIVE_SHEET: (
		'<path d="M7 22L24 8l17 14v19H7z"/><path d="M11 33l13-13M16 41l20-20M28 41l11-11"/>'
	),
	# アンドロイド: アンテナのある四角い頭と胴
	ToolCatalogScript.TOOL_ANDROID: (
		'<rect x="13" y="9" width="22" height="15" rx="3"/><path d="M24 9V4M19 16v1M29 16v1"/>'
		+ '<rect x="11" y="27" width="26" height="16" rx="3"/><path d="M18 35h12"/>'
	),
	# 毛の加工機: 上に投入口のある箱と、出てくる毛玉
	ToolCatalogScript.TOOL_HAIR_PROCESSOR: (
		'<path d="M11 13l3-7h12l3 7"/><rect x="5" y="13" width="30" height="27" rx="3"/>'
		+ '<path d="M12 22h16M35 31h3"/><circle cx="41" cy="33" r="4"/>'
	),
	# 毛を運ぶダンプカー: 荷台を傾けた車
	ToolCatalogScript.TOOL_DUMP_TRUCK: (
		'<path d="M3 14l24 6l-3 12H5zM27 22h9l7 6v6H24M5 32h19"/>'
		+ '<circle cx="11" cy="37" r="4"/><circle cx="36" cy="37" r="4"/>'
	),
	ToolCatalogScript.TOOL_LINEN_MACHINE: (
		'<path d="M6 5h36v38H6zM6 14h36M12 10h6M35 10h1M34 28a'
		+ '10 10 0 1 1-20 0a10 10 0 1 1 20 0M15 28q4-5 9 0t9 0"/>'
	),
	ToolCatalogScript.TOOL_WAGON: (
		'<path d="M4 9h6l5 24h24l4-19H12M19 14V8h18v6M19 39h2m'
		+ '13 0h2"/>'
	),
	ToolCatalogScript.TOOL_BOAT: (
		'<path d="M3 25h42l-9 12H12zM13 24l4-12h14l5 12M24 12V'
		+ '5M7 42q4-4 8 0t8 0t8 0t8 0"/>'
	),
	ToolCatalogScript.TOOL_NET: (
		'<path d="M5 44l16-16M42 17a13 13 0 1 1-26 0a13 13 0 1'
		+ ' 1 26 0M18 13h22M18 21h22M25 6v22M33 6v22"/>'
	),
	ToolCatalogScript.TOOL_SWEEPER: (
		'<path d="M5 32V13h21v19zM26 18h9l7 10v4H26M12 37h3m15'
		+ ' 0h3M40 33v6m-4 2h9"/>'
	),
	ToolCatalogScript.TOOL_CONVOY: (
		'<path d="M3 8h21v11H3zM24 11h7l4 8H24M7 23h2m17 0h2M1'
		+ '2 28h21v10H12zM33 31h7l4 7H33M17 42h2m17 0h2"/>'
	),
	ToolCatalogScript.TOOL_SKY_ROLLER: (
		'<path d="M12 5h26M25 5v6M16 11h15q14 1 12 11H16L4 12v'
		+ '-5M18 22l-5 10m22-10 4 10M7 32h37v10H7z"/>'
	),
}

## 画像にした絵 (道具の id -> Texture2D)。同じ道具の絵を何度も画像にしない
static var _cache: Dictionary = {}


## 道具 tool_id の絵。絵の無い道具・SVG を読めない時は null
static func icon(tool_id: StringName) -> Texture2D:
	if _cache.has(tool_id):
		return _cache[tool_id]
	if not SHAPES.has(tool_id):
		return null
	var image: Image = Image.new()
	var error: Error = image.load_svg_from_string(
		SVG_HEAD + str(SHAPES[tool_id]) + "</svg>", RASTER_SIZE_PX / VIEWBOX_SIZE
	)
	if error != OK:
		push_error("道具 %s の絵の SVG を読めない (%s)" % [tool_id, error_string(error)])
		return null
	var texture: Texture2D = ImageTexture.create_from_image(image)
	_cache[tool_id] = texture
	return texture


## 道具 tool_id の絵を size_px 四方で出す TextureRect (絵が無い道具は空の TextureRect)
static func make_icon_rect(tool_id: StringName, size_px: float) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.name = "ToolIcon"
	rect.texture = icon(tool_id)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(size_px, size_px)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
