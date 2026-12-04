extends RefCounted
## 開発者向けの画面 (F1) で毛の見た目を選び直す操作の入力統合テスト (scripts/dev/integration.gd から呼ぶ。issue #121)。

## 毛の見た目の候補と今選んでいる見た目
const HairLook := preload("res://scripts/hair_look.gd")
## 目線を床の毛へ向ける手順
const HandAim := preload("res://scripts/dev/hand_aim.gd")
## 試す見た目 (今までの見た目とも既定とも違い、頂点数で見分けられる、くるんと曲がる見た目の 11 頂点)
const TRY_LOOK: StringName = HairLook.LOOK_CURL
## TRY_LOOK の毛 1 本の頂点数
const TRY_LOOK_VERTICES: int = 11
## 比較の中で選び直す見た目 (ふわっとした毛束の 4 頂点)
const COMPARISON_LOOK: StringName = HairLook.LOOK_WISP
## COMPARISON_LOOK の毛 1 本の頂点数
const COMPARISON_LOOK_VERTICES: int = 4
## 比較で一本ずつの毛を描く方式 (ComparisonField.Mode.INDIVIDUAL)
const INDIVIDUAL_MODE: int = 1

## 検証結果を記録する integration の SceneTree 参照
var _checker: SceneTree = null


## 見た目を選び直す操作の検証をすべて実行し、既定の見た目に戻す (main はプレイ中のメインシーン)
static func run_all(checker: SceneTree, main: Node3D, game_state: Node) -> void:
	var suite: RefCounted = load("res://scripts/dev/integration_hair_look.gd").new()
	suite._checker = checker
	await suite._verify_switch_keeps_hairs(main, game_state)
	await suite._verify_pluck_after_switch(main, game_state)
	await suite._verify_comparison_uses_look(main)
	await suite._select(main, HairLook.DEFAULT_LOOK)
	if main.dev_tuning_panel.visible:
		await checker._press_physical_key(KEY_F1)


## 検証結果を integration 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## F1 の画面の見た目の欄で選ぶと、屋敷を作り直さずに落ちている毛の形と拾った毛の表示が置き換わり、
## 残り本数と毛の位置は変わらないか
func _verify_switch_keeps_hairs(main: Node3D, game_state: Node) -> void:
	if not main.dev_tuning_panel.visible:
		await _checker._press_physical_key(KEY_F1)
	var option: OptionButton = main.dev_tuning_panel.hair_look_option
	_check(
		option != null and option.item_count == HairLook.LOOK_IDS.size()
		and option.selected == HairLook.LOOK_IDS.find(HairLook.current),
		"F1 の画面に毛の見た目を選ぶ欄があり、%d 個の候補と今の見た目が出る" % HairLook.LOOK_IDS.size(),
	)
	var field: Node3D = main.mansion_world.get_hair_field()
	var total: int = game_state.get_total_remaining_hairs()
	var hair_id: int = field.get_hair_id_at_slot(0, 0)
	var xform: Transform3D = field.get_hair_transform(hair_id)
	await _select(main, TRY_LOOK)
	_check(
		_vertex_count((field._buckets[0]["multimesh"] as MultiMesh).mesh) == TRY_LOOK_VERTICES,
		"見た目の欄で「くるんと曲がる」を選ぶと、落ちている毛の形がその場で置き換わる",
	)
	_check(
		main.mansion_world.get_hair_field() == field
		and game_state.get_total_remaining_hairs() == total
		and field.get_hair_transform(hair_id) == xform,
		"見た目を選び直しても屋敷は作り直されず、残り本数 (%d) と毛の位置は変わらない" % total,
	)
	var lifted: MeshInstance3D = main.player.get_camera().get_node_or_null("PluckedHair")
	_check(
		lifted != null and _vertex_count(lifted.mesh) == TRY_LOOK_VERTICES,
		"見た目を選び直すと、拾った毛を手前に見せる表示の形も置き換わる",
	)


## 見た目を選び直した後も、床の毛を 1 本拾え、残り本数が 1 減るか
func _verify_pluck_after_switch(main: Node3D, game_state: Node) -> void:
	if main.dev_tuning_panel.visible:
		await _checker._press_physical_key(KEY_F1)
	var allow: bool = main.hand.allow_uncaptured_pluck
	main.hand.allow_uncaptured_pluck = true
	var hair: int = await HandAim.aim_at_floor_hair(_checker, main)
	_check(hair >= 0, "見た目を選び直した後も床の毛に照準が合う")
	if hair < 0:
		main.hand.allow_uncaptured_pluck = allow
		return
	var total: int = game_state.get_total_remaining_hairs()
	await _checker._press_physical_key(KEY_E)
	_check(
		not main.mansion_world.get_hair_field().has_hair(hair)
		and game_state.get_total_remaining_hairs() == total - 1,
		"見た目を選び直した後も、狙った毛を E で 1 本拾え、残り本数が 1 減る",
	)
	main.hand.allow_uncaptured_pluck = allow


## 四つの描き方の比較が選んだ見た目で描かれ、比較の中で選び直すとその場で置き換わるか
func _verify_comparison_uses_look(main: Node3D) -> void:
	if not main.dev_tuning_panel.visible:
		await _checker._press_physical_key(KEY_F1)
	main.dev_tuning_panel.comparison_mode.select(INDIVIDUAL_MODE)
	main.dev_tuning_panel.compare_button.pressed.emit()
	await _checker.process_frame
	var session: Node = main.comparison
	_check(session != null and session.field != null, "一本ずつ描く方式の比較を始められる")
	if session == null or session.field == null:
		return
	_check(
		_vertex_count(session.field._hair_mesh) == TRY_LOOK_VERTICES,
		"比較の毛は、選んでいた見た目 (くるんと曲がる) で描かれる",
	)
	if not main.dev_tuning_panel.visible:
		await _checker._press_physical_key(KEY_F1)
	await _select(main, COMPARISON_LOOK)
	var drawn: bool = false
	for instance: MultiMeshInstance3D in session.field.find_children(
		"*", "MultiMeshInstance3D", true, false
	):
		drawn = drawn or _vertex_count(instance.multimesh.mesh) == COMPARISON_LOOK_VERTICES
	_check(
		_vertex_count(session.field._hair_mesh) == COMPARISON_LOOK_VERTICES and drawn,
		"比較の中で「ふわっとした毛束」を選ぶと、比較の毛がその場で置き換わる",
	)
	if not main.dev_tuning_panel.visible:
		await _checker._press_physical_key(KEY_F1)
	main.dev_tuning_panel.return_button.pressed.emit()
	await _checker.process_frame


## F1 の画面の見た目の欄で look_id を人が選んだ時と同じように選ぶ
func _select(main: Node3D, look_id: StringName) -> void:
	var option: OptionButton = main.dev_tuning_panel.hair_look_option
	var index: int = HairLook.LOOK_IDS.find(look_id)
	option.select(index)
	option.item_selected.emit(index)
	await _checker.process_frame


## mesh の 1 つ目のサーフェスの頂点数 (メッシュが無ければ 0)
static func _vertex_count(mesh: Mesh) -> int:
	if mesh == null or mesh.get_surface_count() == 0:
		return 0
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
