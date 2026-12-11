extends RefCounted
## 手に持つ道具の撮影 (scripts/dev/screenshot.gd から呼ぶ)。道具ごとに、選んだ直後 (手元の姿・届く範囲の輪・使い方の 1 行) と
## 使った直後を、床の毛を狙って撮る。粘着ローラーは、転がす前・転がしている途中・転がした後を撮る。

## 道具の定義
const ToolCatalogScript := preload("res://scripts/tools/tool_catalog.gd")
## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 撮る絵を毎回同じにする、取りこぼしの抽選の乱数のシード
const RNG_SEED: int = 20261211
## 狙う床の、道具の届く範囲に要る毛の本数 (取れた毛と残った毛の両方が写る本数)
const MIN_HAIRS: int = 40
## 撮る前に待つフレーム数 (選んだ・使った後の手元の姿・輪・案内の文字が描き直されるまで)
const SETTLE_FRAMES: int = 3


## 手に持つ道具 (手を除く) の場面を順に撮る。shooter は screenshot.gd の SceneTree (_capture_frozen を使う)。
## 道具は買ってある前提。撮れたら空文字、失敗したら理由を返す
static func capture_all(shooter: SceneTree, main: Node3D) -> String:
	main.tools.set_rng_seed(RNG_SEED)
	for tool_def: Dictionary in ToolCatalogScript.hand_held_tools():
		var tool_id: StringName = tool_def["id"]
		if tool_id == ToolCatalogScript.TOOL_HAND:
			continue
		var error: String = await _capture_tool(shooter, main, tool_id)
		if not error.is_empty():
			return error
	main.tools.select_tool(ToolCatalogScript.TOOL_HAND)
	main.tool_message_label.text = ""
	return ""


## 道具 tool_id を選んで床の毛を狙った直後と、1 回使った直後を撮る。撮れたら空文字、失敗したら理由を返す
static func _capture_tool(shooter: SceneTree, main: Node3D, tool_id: StringName) -> String:
	var tool_def: Dictionary = ToolCatalogScript.find_tool(tool_id)
	if not main.tools.select_tool(tool_id):
		return "%s を選べない" % tool_def["name"]
	var radius: float = maxf(0.3, float(tool_def["radius_m"]))
	if await HandAim.aim_at_floor_hairs(shooter, main, radius, MIN_HAIRS) < 0:
		return "%s をかける床の毛を狙える位置が見つからない" % tool_def["name"]
	await _settle(shooter)
	if not await shooter._capture_frozen(main, "tmp/screenshot-held-%s-selected.png" % tool_id):
		return "%s を選んだ直後を保存できない" % tool_def["name"]
	main.tools.use_selected_tool()
	await _settle(shooter)
	if not await shooter._capture_frozen(main, "tmp/screenshot-held-%s-used.png" % tool_id):
		return "%s を使った直後を保存できない" % tool_def["name"]
	if tool_id == ToolCatalogScript.TOOL_GLOW_LIGHT and main.tools.is_glow_light_on():
		main.tools.use_selected_tool()
	return ""


## 手元の姿・輪・案内が今の状態に描き直されるまで待つ
static func _settle(shooter: SceneTree) -> void:
	for _i: int in range(SETTLE_FRAMES):
		await shooter.process_frame
