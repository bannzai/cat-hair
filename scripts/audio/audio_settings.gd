extends RefCounted
## BGM と効果音のオン・オフと大きさの設定の保持、ConfigFile での永続化、AudioServer バスへの適用を担う。

## バス名の定数を持つ音声カタログ
const AudioCatalog := preload("res://scripts/audio/audio_catalog.gd")

## 端末ローカルの既定の保存先
const DEFAULT_PATH: String = "user://audio_settings.cfg"
## ConfigFile のセクション名
const SECTION: String = "audio"
## ConfigFile の BGM オン・オフのキー
const KEY_BGM_ENABLED: String = "bgm_enabled"
## ConfigFile の効果音オン・オフのキー
const KEY_SFX_ENABLED: String = "sfx_enabled"
## BGM・効果音の初期オン・オフ値。最初の触れる版を無音で始めないためオンを既定とする (Issue #8・PROJECT.md)
const DEFAULT_ENABLED: bool = true
## ConfigFile の BGM の大きさのキー
const KEY_BGM_VOLUME: String = "bgm_volume"
## ConfigFile の効果音の大きさのキー
const KEY_SFX_VOLUME: String = "sfx_volume"
## 大きさの最小値。0 はその音を消音にする (issue #119)
const MIN_VOLUME: float = 0.0
## 大きさの最大値。バスの既定の音量 (default_bus_layout.tres の BGM -6 dB・SFX 0 dB) をそのまま鳴らす
const MAX_VOLUME: float = 1.0
## 大きさの既定値。設定を触っていない時はバスの既定の音量のままにし、BGM が効果音より 6 dB 小さい差を保つ (issue #119)
const DEFAULT_VOLUME: float = MAX_VOLUME

## BGM がオンか
var bgm_enabled: bool = DEFAULT_ENABLED
## 効果音がオンか
var sfx_enabled: bool = DEFAULT_ENABLED
## BGM の大きさ (MIN_VOLUME〜MAX_VOLUME。振幅の倍率で、バスの既定の音量に掛ける)
var bgm_volume: float = DEFAULT_VOLUME
## 効果音の大きさ (MIN_VOLUME〜MAX_VOLUME。振幅の倍率で、バスの既定の音量に掛ける)
var sfx_volume: float = DEFAULT_VOLUME


## 初期値を指定して設定を作る
func _init(
	initial_bgm_enabled: bool = DEFAULT_ENABLED, initial_sfx_enabled: bool = DEFAULT_ENABLED
) -> void:
	bgm_enabled = initial_bgm_enabled
	sfx_enabled = initial_sfx_enabled


## 現在の設定を path に ConfigFile 形式で保存する
func save_to_path(path: String = DEFAULT_PATH) -> Error:
	if path.is_empty():
		return ERR_INVALID_PARAMETER
	var config: ConfigFile = ConfigFile.new()
	config.set_value(SECTION, KEY_BGM_ENABLED, bgm_enabled)
	config.set_value(SECTION, KEY_SFX_ENABLED, sfx_enabled)
	config.set_value(SECTION, KEY_BGM_VOLUME, bgm_volume)
	config.set_value(SECTION, KEY_SFX_VOLUME, sfx_volume)
	return config.save(path)


## path から ConfigFile を読み込み、設定を更新する。失敗時は DEFAULT_ENABLED・DEFAULT_VOLUME に戻す。
## 大きさのキーが無い・数でない値は DEFAULT_VOLUME に、範囲外の値は範囲の端にする
## (大きさを足す前の、オン・オフだけの保存ファイルを読めるようにするため)
func load_from_path(path: String = DEFAULT_PATH) -> Error:
	bgm_enabled = DEFAULT_ENABLED
	sfx_enabled = DEFAULT_ENABLED
	bgm_volume = DEFAULT_VOLUME
	sfx_volume = DEFAULT_VOLUME
	if path.is_empty():
		return ERR_INVALID_PARAMETER
	var config: ConfigFile = ConfigFile.new()
	var err: Error = config.load(path)
	if err != OK:
		return err
	var raw_bgm: Variant = config.get_value(SECTION, KEY_BGM_ENABLED, DEFAULT_ENABLED)
	var raw_sfx: Variant = config.get_value(SECTION, KEY_SFX_ENABLED, DEFAULT_ENABLED)
	bgm_enabled = raw_bgm if raw_bgm is bool else DEFAULT_ENABLED
	sfx_enabled = raw_sfx if raw_sfx is bool else DEFAULT_ENABLED
	bgm_volume = parse_volume(config.get_value(SECTION, KEY_BGM_VOLUME, DEFAULT_VOLUME))
	sfx_volume = parse_volume(config.get_value(SECTION, KEY_SFX_VOLUME, DEFAULT_VOLUME))
	return OK


## 保存ファイルの値を大きさとして解釈する。数でない・NaN・無限大は DEFAULT_VOLUME、範囲外は範囲の端にする
static func parse_volume(raw: Variant) -> float:
	if not (raw is float or raw is int):
		return DEFAULT_VOLUME
	var value: float = float(raw)
	if is_nan(value) or is_inf(value):
		return DEFAULT_VOLUME
	return clampf(value, MIN_VOLUME, MAX_VOLUME)


## バス名 bus_name の既定の音量 (dB) を default_bus_layout の定義から返す。
## AudioServer の今の音量は大きさの設定を掛けた後の値なので使わない。定義に無いバスは 0 dB
static func base_volume_db(bus_name: String) -> float:
	var layout_path: String = ProjectSettings.get_setting("audio/buses/default_bus_layout", "")
	if layout_path.is_empty():
		return 0.0
	var layout: AudioBusLayout = load(layout_path) as AudioBusLayout
	if layout == null:
		return 0.0
	var index: int = 1
	while layout.get("bus/%d/name" % index) != null:
		if String(layout.get("bus/%d/name" % index)) == bus_name:
			return float(layout.get("bus/%d/volume_db" % index))
		index += 1
	return 0.0


## 大きさ volume を掛けた時のバス bus_name の音量 (dB)。volume が 0 以下の時はバスの既定の音量を返す (消音は呼び出し側で行う)
static func volume_db_for(bus_name: String, volume: float) -> float:
	var base_db: float = base_volume_db(bus_name)
	if volume <= MIN_VOLUME:
		return base_db
	return base_db + linear_to_db(clampf(volume, MIN_VOLUME, MAX_VOLUME))


## AudioServer の BGM・SFX バスの消音状態と音量を設定に合わせる。オフか大きさ 0 のバスは消音にする
static func apply_to_audio_server(
	is_bgm_on: bool,
	is_sfx_on: bool,
	bgm_level: float = DEFAULT_VOLUME,
	sfx_level: float = DEFAULT_VOLUME,
) -> void:
	_apply_bus(AudioCatalog.BUS_BGM, is_bgm_on, bgm_level)
	_apply_bus(AudioCatalog.BUS_SFX, is_sfx_on, sfx_level)


## バス bus_name 1 本の消音と音量を設定する。バスが無い時は何もしない
static func _apply_bus(bus_name: String, is_on: bool, volume: float) -> void:
	var bus_index: int = AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	AudioServer.set_bus_volume_db(bus_index, volume_db_for(bus_name, volume))
	AudioServer.set_bus_mute(bus_index, (not is_on) or volume <= MIN_VOLUME)
