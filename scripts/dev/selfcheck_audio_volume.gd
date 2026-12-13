extends RefCounted
## BGM と効果音の大きさの設定 (保存と読み込み、古い保存ファイルの扱い、バスの音量と消音への反映) の検証スイート
## (scripts/dev/selfcheck.gd から呼ぶ。issue #119)。

## オン・オフと大きさの設定の保存・適用クラス
const AudioSettings := preload("res://scripts/audio/audio_settings.gd")
## バス名の定数を持つ音声カタログ
const AudioCatalog := preload("res://scripts/audio/audio_catalog.gd")
## バス名で設定を変える AudioManager
const AudioManagerScript := preload("res://scripts/audio/audio_manager.gd")
## 検証で書く一時の設定ファイル
const TEST_PATH: String = "res://tmp/selfcheck-audio-volume.cfg"
## dB の比較の許容差。期待値を小数 4 桁 (-12.0206 dB 等) で書くため、その丸めの差 (0.0001 未満) を吸収し、
## 大きさ 0.05 刻みのスライダーの隣り合う値の差 (最も小さい 0.95 と 1.0 の間でも約 0.45 dB) は見分けられる値
const DB_EPSILON: float = 0.001

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 大きさの設定の検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_audio_volume.gd").new()
	suite._checker = checker
	suite._check_persistence()
	suite._check_legacy_and_invalid_files()
	suite._check_bus_volume()
	suite._check_non_finite_volume()
	suite._check_unknown_bus_name()


## 検証結果を selfcheck に記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 変えた大きさが保存され、読み込み直すと同じ値に戻り、オン・オフも保たれるか
func _check_persistence() -> void:
	var path: String = ProjectSettings.globalize_path(TEST_PATH)
	var writer: RefCounted = AudioSettings.new(false, true)
	writer.bgm_volume = 0.35
	writer.sfx_volume = 0.8
	_check(writer.save_to_path(path) == OK, "大きさを変えた設定を保存できる")
	var reader: RefCounted = AudioSettings.new()
	_check(reader.load_from_path(path) == OK, "大きさを変えた設定を読み込める")
	_check(
		is_equal_approx(reader.bgm_volume, 0.35) and is_equal_approx(reader.sfx_volume, 0.8),
		"保存した大きさ (BGM 0.35・効果音 0.8) が読み込み直すと同じ値に戻る (実際: %s・%s)"
		% [reader.bgm_volume, reader.sfx_volume],
	)
	_check(
		(not reader.bgm_enabled) and reader.sfx_enabled,
		"大きさと一緒に保存したオン・オフ (BGM オフ・効果音オン) も保たれる",
	)
	var fresh: RefCounted = AudioSettings.new()
	_check(
		fresh.bgm_volume == 1.0 and fresh.sfx_volume == 1.0,
		"設定を触っていない時の大きさは BGM・効果音とも 1.0",
	)
	DirAccess.remove_absolute(path)


## 大きさのキーが無い古い保存ファイル・数でない値・範囲外の値を読んでも失敗せず、既定の値か範囲の端になるか
func _check_legacy_and_invalid_files() -> void:
	var path: String = ProjectSettings.globalize_path(TEST_PATH)
	_write(path, "[audio]\nbgm_enabled=false\nsfx_enabled=false\n")
	var legacy: RefCounted = AudioSettings.new(true, true)
	legacy.bgm_volume = 0.2
	legacy.sfx_volume = 0.2
	_check(legacy.load_from_path(path) == OK, "オン・オフだけの古い保存ファイルを読める")
	_check(
		legacy.bgm_volume == 1.0 and legacy.sfx_volume == 1.0,
		"オン・オフだけの古い保存ファイルの大きさは既定の 1.0 になる (実際: %s・%s)"
		% [legacy.bgm_volume, legacy.sfx_volume],
	)
	_check(
		(not legacy.bgm_enabled) and (not legacy.sfx_enabled),
		"オン・オフだけの古い保存ファイルのオン・オフ (両方オフ) は保たれる",
	)

	_write(path, "[audio]\nbgm_volume=\"loud\"\nsfx_volume=0.5\n")
	var bad_type: RefCounted = AudioSettings.new()
	_check(bad_type.load_from_path(path) == OK, "大きさが文字列の保存ファイルを読める")
	_check(
		bad_type.bgm_volume == 1.0 and is_equal_approx(bad_type.sfx_volume, 0.5),
		"文字列の BGM の大きさは既定の 1.0、正しい効果音の大きさ 0.5 は保たれる (実際: %s・%s)"
		% [bad_type.bgm_volume, bad_type.sfx_volume],
	)

	_write(path, "[audio]\nbgm_volume=2.5\nsfx_volume=-1\n")
	var out_of_range: RefCounted = AudioSettings.new()
	_check(out_of_range.load_from_path(path) == OK, "範囲外の大きさの保存ファイルを読める")
	_check(
		out_of_range.bgm_volume == 1.0 and out_of_range.sfx_volume == 0.0,
		"範囲外の大きさは範囲の端 (2.5 は 1.0・-1 は 0.0) になる (実際: %s・%s)"
		% [out_of_range.bgm_volume, out_of_range.sfx_volume],
	)
	DirAccess.remove_absolute(path)


## 大きさがバスの音量に反映され、触っていない時は BGM -6 dB・効果音 0 dB のままで、0 は消音になるか
func _check_bus_volume() -> void:
	var bgm_index: int = AudioServer.get_bus_index(AudioCatalog.BUS_BGM)
	var sfx_index: int = AudioServer.get_bus_index(AudioCatalog.BUS_SFX)
	_check(bgm_index >= 0 and sfx_index >= 0, "大きさの検証に使う BGM・SFX バスがある")
	if bgm_index < 0 or sfx_index < 0:
		return
	_check(
		absf(AudioSettings.base_volume_db(AudioCatalog.BUS_BGM) - (-6.0)) < DB_EPSILON
		and absf(AudioSettings.base_volume_db(AudioCatalog.BUS_SFX)) < DB_EPSILON,
		"バスの既定の音量は default_bus_layout の BGM -6 dB・SFX 0 dB",
	)

	AudioSettings.apply_to_audio_server(true, true)
	_check(
		db_is(bgm_index, -6.0) and db_is(sfx_index, 0.0),
		"大きさを触っていない時は BGM -6 dB・SFX 0 dB で、BGM が効果音より 6 dB 小さい (実際: %s・%s)"
		% [AudioServer.get_bus_volume_db(bgm_index), AudioServer.get_bus_volume_db(sfx_index)],
	)

	AudioSettings.apply_to_audio_server(true, true, 0.5, 0.25)
	_check(
		db_is(bgm_index, -12.0206) and db_is(sfx_index, -12.0412),
		"大きさ BGM 0.5・効果音 0.25 で BGM -12.02 dB・SFX -12.04 dB になる (実際: %s・%s)"
		% [AudioServer.get_bus_volume_db(bgm_index), AudioServer.get_bus_volume_db(sfx_index)],
	)
	_check(
		(not AudioServer.is_bus_mute(bgm_index)) and (not AudioServer.is_bus_mute(sfx_index)),
		"大きさが 0 より大きい間はバスを消音にしない",
	)

	AudioSettings.apply_to_audio_server(true, true, 0.0, 1.0)
	_check(
		AudioServer.is_bus_mute(bgm_index) and not AudioServer.is_bus_mute(sfx_index),
		"BGM の大きさを 0 にすると BGM バスだけ消音になる",
	)
	AudioSettings.apply_to_audio_server(true, true, 1.0, 0.0)
	_check(
		(not AudioServer.is_bus_mute(bgm_index)) and AudioServer.is_bus_mute(sfx_index),
		"効果音の大きさを 0 にすると SFX バスだけ消音になる",
	)

	AudioSettings.apply_to_audio_server(false, true, 0.5, 1.0)
	_check(
		AudioServer.is_bus_mute(bgm_index) and db_is(bgm_index, -12.0206),
		"BGM オフの間も大きさの設定はバスの音量に残り、消音になる",
	)

	AudioSettings.apply_to_audio_server(true, true)
	_check(
		db_is(bgm_index, -6.0) and db_is(sfx_index, 0.0)
		and (not AudioServer.is_bus_mute(bgm_index)) and (not AudioServer.is_bus_mute(sfx_index)),
		"大きさを既定に戻すとバスは BGM -6 dB・SFX 0 dB の消音なしに戻る",
	)


## バス bus_index の音量が expected_db (dB) か (integration_audio_volume.gd も使う)
static func db_is(bus_index: int, expected_db: float) -> bool:
	return absf(AudioServer.get_bus_volume_db(bus_index) - expected_db) < DB_EPSILON


## path に content をそのまま書く (古い形・壊れた形の保存ファイルを作る)
func _write(path: String, content: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(content)
		file.close()


## 保存ファイルの大きさが NaN・正負の無限大でも、既定の 1.0 として読むか (clampf に渡すと NaN が残るため)
func _check_non_finite_volume() -> void:
	for raw: float in [NAN, INF, -INF]:
		_check(
			AudioSettings.parse_volume(raw) == AudioSettings.DEFAULT_VOLUME,
			"大きさの値 %s は既定の 1.0 として読む (実際: %s)" % [raw, AudioSettings.parse_volume(raw)],
		)


## BGM・SFX 以外のバス名を渡すと、設定を変えずに ERR_INVALID_PARAMETER を返し、読む側は false と既定の大きさを返すか
func _check_unknown_bus_name() -> void:
	var manager: AudioManagerScript = AudioManagerScript.new()
	manager.settings_path = ProjectSettings.globalize_path(TEST_PATH)
	_check(
		manager.set_bus_volume(&"Master", 0.2) == ERR_INVALID_PARAMETER
		and manager.set_bus_enabled(&"Master", false) == ERR_INVALID_PARAMETER,
		"BGM・SFX 以外のバス名の大きさ・オン・オフを変えようとすると ERR_INVALID_PARAMETER を返す",
	)
	_check(
		manager.get_bus_volume(AudioCatalog.BUS_BGM) == AudioSettings.DEFAULT_VOLUME
		and manager.get_bus_volume(AudioCatalog.BUS_SFX) == AudioSettings.DEFAULT_VOLUME
		and manager.is_bus_enabled(AudioCatalog.BUS_BGM) and manager.is_bus_enabled(AudioCatalog.BUS_SFX),
		"BGM・SFX 以外のバス名を渡しても BGM・効果音の大きさとオン・オフは変わらない",
	)
	_check(
		not FileAccess.file_exists(manager.settings_path),
		"BGM・SFX 以外のバス名を渡しても設定ファイルを書かない",
	)
	_check(
		not manager.is_bus_enabled(&"Master")
		and manager.get_bus_volume(&"Master") == AudioSettings.DEFAULT_VOLUME,
		"BGM・SFX 以外のバス名のオン・オフは false、大きさは既定の 1.0 を返す",
	)
	manager.free()
