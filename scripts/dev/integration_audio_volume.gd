extends RefCounted
## 音の設定の画面の BGM と効果音の大きさのスライダーの入力統合テスト (scripts/dev/integration.gd から呼ぶ。issue #119)。

## メインシーンのスクリプト (設定ボタン・設定画面のパス)
const MainScript := preload("res://scripts/main.gd")
## 音の設定の画面のスクリプト (スライダー・トグルのパス)
const AudioSettingsPanelScript := preload("res://scripts/ui/audio_settings_panel.gd")
## AudioManager の型解決用スクリプト参照
const AudioManagerScript := preload("res://scripts/audio/audio_manager.gd")
## オン・オフと大きさの設定の保存・適用クラス
const AudioSettings := preload("res://scripts/audio/audio_settings.gd")
## バス名の定数を持つ音声カタログ
const AudioCatalog := preload("res://scripts/audio/audio_catalog.gd")
## dB の比較の許容差
const DB_EPSILON: float = 0.001


## 設定画面のスライダーで大きさを変えると、その場でバスの音量が変わり、保存され、開き直すと表示が戻るかを確かめる。
## main は設定画面を持つメインシーン。AudioManager とその設定ファイルは integration.gd が用意したものを使う。
## 終わる時は BGM・効果音ともオンで大きさ 1.0 に戻し、設定画面を閉じる
static func verify(checker: SceneTree, main: Node3D) -> void:
	var audio_manager: AudioManagerScript = (
		AudioManagerScript.resolve(checker) as AudioManagerScript
	)
	if audio_manager == null:
		checker._check(false, "大きさの検証に使う AudioManager がある")
		return
	var settings_path: String = audio_manager.settings_path
	var bgm_index: int = AudioServer.get_bus_index(AudioCatalog.BUS_BGM)
	var sfx_index: int = AudioServer.get_bus_index(AudioCatalog.BUS_SFX)
	var settings_button: Button = main.get_node_or_null(MainScript.SETTINGS_BUTTON_PATH)
	var panel: Control = main.get_node_or_null(MainScript.SETTINGS_PANEL_PATH)
	if settings_button == null or panel == null or bgm_index < 0 or sfx_index < 0:
		checker._check(false, "大きさの検証に使う設定ボタン・設定画面・BGM・SFX バスがある")
		return
	audio_manager.set_bus_enabled(AudioCatalog.BUS_BGM, true)
	audio_manager.set_bus_enabled(AudioCatalog.BUS_SFX, true)
	settings_button.pressed.emit()
	var bgm_slider: HSlider = panel.get_node_or_null(AudioSettingsPanelScript.BGM_VOLUME_SLIDER_PATH)
	var sfx_slider: HSlider = panel.get_node_or_null(AudioSettingsPanelScript.SFX_VOLUME_SLIDER_PATH)
	var sfx_toggle: CheckButton = panel.get_node_or_null(AudioSettingsPanelScript.SFX_TOGGLE_PATH)
	checker._check(
		bgm_slider != null and sfx_slider != null and sfx_toggle != null,
		"設定画面に BGM の大きさと効果音の大きさのスライダーが別々にある",
	)
	if bgm_slider == null or sfx_slider == null or sfx_toggle == null:
		return
	checker._check(
		bgm_slider.value == 1.0 and sfx_slider.value == 1.0
		and _db_is(bgm_index, -6.0) and _db_is(sfx_index, 0.0),
		"大きさを触っていない時はスライダーが最大で、バスは BGM -6 dB・SFX 0 dB のまま",
	)

	bgm_slider.value = 0.5
	checker._check(
		_db_is(bgm_index, -12.0206) and _db_is(sfx_index, 0.0),
		"BGM のスライダーを 0.5 にするとその場で BGM バスだけ -12.02 dB になる (実際: %s・%s)"
		% [AudioServer.get_bus_volume_db(bgm_index), AudioServer.get_bus_volume_db(sfx_index)],
	)
	var saved: RefCounted = AudioSettings.new()
	checker._check(
		saved.load_from_path(settings_path) == OK
		and is_equal_approx(saved.bgm_volume, 0.5) and saved.sfx_volume == 1.0,
		"スライダーで変えた BGM の大きさ 0.5 が設定ファイルに保存される",
	)

	sfx_slider.value = 0.0
	checker._check(
		AudioServer.is_bus_mute(sfx_index) and not AudioServer.is_bus_mute(bgm_index),
		"効果音のスライダーを最小にすると SFX バスだけ消音になる",
	)
	checker._check(
		sfx_toggle.button_pressed and audio_manager.is_bus_enabled(AudioCatalog.BUS_SFX),
		"効果音の大きさを最小にしても効果音のオン・オフはオンのまま",
	)
	sfx_slider.value = 1.0
	checker._check(
		(not AudioServer.is_bus_mute(sfx_index)) and _db_is(sfx_index, 0.0),
		"効果音のスライダーを最大に戻すと SFX バスの消音が解け 0 dB に戻る",
	)

	var close_button: Button = panel.get_node_or_null(AudioSettingsPanelScript.CLOSE_BUTTON_PATH)
	if close_button != null:
		close_button.pressed.emit()
	audio_manager.set_bus_volume(AudioCatalog.BUS_SFX, 0.3)
	settings_button.pressed.emit()
	checker._check(
		is_equal_approx(bgm_slider.value, 0.5) and is_equal_approx(sfx_slider.value, 0.3),
		"閉じた間に変わった大きさ (BGM 0.5・効果音 0.3) が設定画面を開き直した時に同期される",
	)

	audio_manager.set_bus_volume(AudioCatalog.BUS_BGM, AudioSettings.DEFAULT_VOLUME)
	audio_manager.set_bus_volume(AudioCatalog.BUS_SFX, AudioSettings.DEFAULT_VOLUME)
	if close_button != null:
		close_button.pressed.emit()


## バス bus_index の音量が expected_db (dB) か
static func _db_is(bus_index: int, expected_db: float) -> bool:
	return absf(AudioServer.get_bus_volume_db(bus_index) - expected_db) < DB_EPSILON
