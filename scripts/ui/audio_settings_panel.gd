extends Control
## BGM と効果音のオン・オフと大きさを個別に変える設定画面。
## 変えると同時に AudioManager を通じてバスの消音・音量へ反映し、ConfigFile へ保存する。

## AudioManager の型解決と実行時取得用スクリプト参照 (headless --script で autoload 名を静的参照しない)
const AudioManagerScript := preload("res://scripts/audio/audio_manager.gd")
## バス名の定数を持つ音声カタログ
const AudioCatalog := preload("res://scripts/audio/audio_catalog.gd")
## BGM トグルのパネル内ノードパス (UI とテストで共有する単一の正)
const BGM_TOGGLE_PATH: String = "CenterContainer/Panel/MarginContainer/VBoxContainer/BGMToggle"
## 効果音トグルのパネル内ノードパス (UI とテストで共有する単一の正)
const SFX_TOGGLE_PATH: String = "CenterContainer/Panel/MarginContainer/VBoxContainer/SFXToggle"
## BGM の大きさのスライダーのパネル内ノードパス (UI とテストで共有する単一の正)
const BGM_VOLUME_SLIDER_PATH: String = (
	"CenterContainer/Panel/MarginContainer/VBoxContainer/BGMVolumeRow/BGMVolumeSlider"
)
## 効果音の大きさのスライダーのパネル内ノードパス (UI とテストで共有する単一の正)
const SFX_VOLUME_SLIDER_PATH: String = (
	"CenterContainer/Panel/MarginContainer/VBoxContainer/SFXVolumeRow/SFXVolumeSlider"
)
## 見出しのパネル内ノードパス
const TITLE_LABEL_PATH: String = "CenterContainer/Panel/MarginContainer/VBoxContainer/TitleLabel"
## 設定保存失敗メッセージのパネル内ノードパス (UI とテストで共有する単一の正)
const SAVE_ERROR_LABEL_PATH: String = (
	"CenterContainer/Panel/MarginContainer/VBoxContainer/SaveErrorLabel"
)
## 閉じるボタンのパネル内ノードパス (UI とテストで共有する単一の正)
const CLOSE_BUTTON_PATH: String = "CenterContainer/Panel/MarginContainer/VBoxContainer/CloseButton"
## 設定ファイルの保存に失敗した時に表示するメッセージ
const SAVE_ERROR_MESSAGE: String = "設定の保存に失敗しました (今回のプレイ中のみ反映されます)"

## BGM のオン・オフを切り替えるチェックボタン
var _bgm_toggle: CheckButton = null
## 効果音のオン・オフを切り替えるチェックボタン
var _sfx_toggle: CheckButton = null
## BGM の大きさを変えるスライダー
var _bgm_volume_slider: HSlider = null
## 効果音の大きさを変えるスライダー
var _sfx_volume_slider: HSlider = null
## 設定保存失敗時にメッセージを表示するラベル
var _save_error_label: Label = null
## 設定画面を閉じるボタン
var _close_button: Button = null


## UI のシグナルを接続し、現在の音声設定を表示へ反映する
func _ready() -> void:
	# 面と見出しは、ほかのメニューと同じ UiTheme の決まりにする
	(get_node("CenterContainer/Panel") as PanelContainer).add_theme_stylebox_override(
		"panel", UiTheme.panel_style()
	)
	UiTheme.make_heading(get_node(TITLE_LABEL_PATH) as Label)
	# 後ろを暗くする幕は、ほかのメニューを開いている間の幕と同じ色にする (issue #148)
	($Backdrop as ColorRect).color = UiTheme.SCRIM_COLOR
	_bgm_toggle = get_node(BGM_TOGGLE_PATH) as CheckButton
	_sfx_toggle = get_node(SFX_TOGGLE_PATH) as CheckButton
	_bgm_volume_slider = get_node(BGM_VOLUME_SLIDER_PATH) as HSlider
	_sfx_volume_slider = get_node(SFX_VOLUME_SLIDER_PATH) as HSlider
	_save_error_label = get_node(SAVE_ERROR_LABEL_PATH) as Label
	_save_error_label.add_theme_color_override("font_color", UiTheme.TEXT_ERROR_COLOR)
	_close_button = get_node(CLOSE_BUTTON_PATH) as Button
	_bgm_toggle.toggled.connect(_on_bgm_toggled)
	_sfx_toggle.toggled.connect(_on_sfx_toggled)
	_bgm_volume_slider.value_changed.connect(_on_volume_changed.bind(AudioCatalog.BUS_BGM))
	_sfx_volume_slider.value_changed.connect(_on_volume_changed.bind(AudioCatalog.BUS_SFX))
	_close_button.pressed.connect(_on_close_pressed)
	_clear_save_error()
	_sync_from_audio_manager()


## 現在の設定値を読み直してから設定画面を表示する
func open() -> void:
	_clear_save_error()
	_sync_from_audio_manager()
	visible = true


## 設定画面を閉じる
func close() -> void:
	visible = false


## AudioManager の現在値をチェックボタンとスライダーへ反映する (シグナルを発火させない)
func _sync_from_audio_manager() -> void:
	var audio_manager: AudioManagerScript = (
		AudioManagerScript.resolve(get_tree()) as AudioManagerScript
	)
	if audio_manager == null:
		return
	_bgm_toggle.set_pressed_no_signal(audio_manager.is_bus_enabled(AudioCatalog.BUS_BGM))
	_sfx_toggle.set_pressed_no_signal(audio_manager.is_bus_enabled(AudioCatalog.BUS_SFX))
	_bgm_volume_slider.set_value_no_signal(audio_manager.get_bus_volume(AudioCatalog.BUS_BGM))
	_sfx_volume_slider.set_value_no_signal(audio_manager.get_bus_volume(AudioCatalog.BUS_SFX))


## BGM トグル切替時の処理
func _on_bgm_toggled(toggled_on: bool) -> void:
	var audio_manager: AudioManagerScript = (
		AudioManagerScript.resolve(get_tree()) as AudioManagerScript
	)
	if audio_manager == null:
		return
	var err: Error = audio_manager.set_bus_enabled(AudioCatalog.BUS_BGM, toggled_on)
	_update_save_status(err)
	AudioManagerScript.play_button_sfx(get_tree())


## 効果音トグル切替時の処理
func _on_sfx_toggled(toggled_on: bool) -> void:
	var audio_manager: AudioManagerScript = (
		AudioManagerScript.resolve(get_tree()) as AudioManagerScript
	)
	if audio_manager == null:
		return
	var err: Error = audio_manager.set_bus_enabled(AudioCatalog.BUS_SFX, toggled_on)
	_update_save_status(err)
	AudioManagerScript.play_button_sfx(get_tree())


## 大きさのスライダーを動かした時の処理 (bus_name は AudioCatalog の BGM・SFX のバス名)。
## ドラッグ中に何度も呼ばれるため、トグルと違いボタンの効果音は鳴らさない
func _on_volume_changed(value: float, bus_name: String) -> void:
	var audio_manager: AudioManagerScript = (
		AudioManagerScript.resolve(get_tree()) as AudioManagerScript
	)
	if audio_manager == null:
		return
	_update_save_status(audio_manager.set_bus_volume(bus_name, value))


## 保存結果に応じてエラーメッセージを表示または非表示にする
func _update_save_status(err: Error) -> void:
	if _save_error_label == null:
		return
	if err == OK:
		_clear_save_error()
		return
	_save_error_label.text = SAVE_ERROR_MESSAGE
	_save_error_label.visible = true


## 保存失敗メッセージの表示を消す
func _clear_save_error() -> void:
	if _save_error_label == null:
		return
	_save_error_label.text = ""
	_save_error_label.visible = false


## 閉じるボタン押下時の処理
func _on_close_pressed() -> void:
	AudioManagerScript.play_button_sfx(get_tree())
	close()
