extends RefCounted
## タイトルの三つの入口から、住人の依頼と屋敷の操作に移る順を確かめる。


## 「はじめる」を押した直後から、最後の半秒の前後をフレームの速さによらず確かめる
static func verify_timeout(tree: SceneTree, main: Node3D) -> void:
	main.intro._process(6.5)
	tree._check(main.intro.visible and main.intro.is_processing() and not main.hud.visible,
		"7 秒より前は住人の依頼を読める")
	main.intro._process(0.5)
	tree._check(main.player.controls_enabled and not main.intro.visible
		and not main.intro.is_processing(), "7 秒で自動的に操作に移る")


## 新しく始め、操作が有効になるまでの入力を実際に送る
static func verify_start(tree: SceneTree, main: Node3D) -> void:
	main.start_button.pressed.emit()
	await tree.process_frame
	tree._check(main.intro.is_visible_in_tree() and not main.title_overlay.visible
		and not main.hud.visible and not main.player.controls_enabled
		and not main.hand.enabled and not main.automation.playing, "依頼中は操作と自動化を止める")
	await tree._press_physical_key(KEY_F1)
	tree._check(main.intro.visible and not main.dev_tuning_panel.visible, "依頼中は F1 を無視する")
	await tree._press_physical_key(KEY_ENTER)

	tree._check(main.hud.visible and not main.intro.visible and main.hand.enabled
		and main.get_current_room().room_id == &"hall", "Enter で依頼を飛ばして玄関ホールに立つ")
	main._set_title_mode()
	main.start_button.pressed.emit()
	await tree._press_physical_key(KEY_ESCAPE)
	tree._check(main.player.controls_enabled and not main.intro.visible, "Esc でも依頼を飛ばせる")


## 保存済みの進行を再開した時と、初期化した時を区別する
static func verify_saved_game(tree: SceneTree, main: Node3D, game_state: Node) -> void:
	tree._check(main.start_button.text == "続きから" and main.new_game_button.visible,
		"保存データあり起動時は『続きから』と『はじめから』が表示される")
	var saved_money: int = game_state.get_money()
	main.start_button.pressed.emit()
	tree._check(main.player.controls_enabled and not main.intro.visible
		and game_state.get_money() == saved_money, "続きからは依頼を挟まず保存した進行で操作できる")
	main._set_title_mode()
	main.new_game_button.pressed.emit()
	tree._check(main.intro.visible and not main.hud.visible
		and game_state.get_money() == 0, "はじめからは初期化して住人の依頼を出す")
	var click := InputEventMouseButton.new()
	var hairs: int = game_state.get_total_remaining_hairs()
	click.button_index = MOUSE_BUTTON_LEFT
	tree.root.push_input(click)
	tree._check(main.intro.visible, "ボタンを離しただけでは依頼を飛ばさない")
	click.pressed = true
	tree.root.push_input(click)
	tree._check(main.player.controls_enabled and main.hud.visible and not main.intro.visible
		and game_state.get_total_remaining_hairs() == hairs, "左クリックで毛を取らずに依頼を飛ばす")
