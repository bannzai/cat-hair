extends Node
## BGM と効果音の再生と設定管理を一元化する autoload ノード。
## どの場面・出来事でどの音を鳴らすかは AudioCatalog を正とし、
## オン・オフと大きさの永続化とバスへの適用は AudioSettings に委譲する。

## 設定が変更された時に通知する
signal settings_changed(bgm_enabled: bool, sfx_enabled: bool)

## 場面名・出来事名のカタログ
const AudioCatalog := preload("res://scripts/audio/audio_catalog.gd")
## オン・オフと大きさの設定の保存・適用クラス
const AudioSettings := preload("res://scripts/audio/audio_settings.gd")
## project.godot の [autoload] に登録するノード名 (実行時取得の単一の正)
const NODE_NAME: String = "AudioManager"
## BGM 再生用子ノード名 (本体とテストで共有する単一の正)
const BGM_PLAYER_NAME: String = "BGMPlayer"
## 効果音再生用子ノード名の書式 (本体とテストで共有する単一の正)
const SFX_PLAYER_NAME_FORMAT: String = "SFXPlayer%d"
## 効果音を同時に重ねて鳴らせるプレイヤーの本数。手で毛を連続して抜く序盤に 1 秒あたり 2〜3 回鳴らしつつ
## UI 操作やお金取得の効果音が重なっても先行の音が途切れにくい余裕として 4 本にした (実機調整で変更可)
const SFX_POOL_SIZE: int = 4
## 音を止めてから終了するまで AudioServer の解放を待つ時間 (秒。プロジェクト全体の単一の正)。
## 止めた BGM・効果音の再生は AudioServer がミキシングを数回進めてから解放するため、待たずに終了すると
## ObjectDB 4 件・Resource 2 件のリーク警告が出る (bannzai/kageboshi と本リポジトリの Godot 4.7.2-stable
## CI run 45764505977 / 45767272708 で実測し 0.25 秒で解消を確認)
const AUDIO_RELEASE_TIME_SEC: float = 0.25

## 設定ファイルの保存先 (既定は端末ローカル。テストで _ready() 前に差し替えられる)
var settings_path: String = AudioSettings.DEFAULT_PATH

## 現在のオン・オフと大きさの設定
var _settings: RefCounted = AudioSettings.new()
## BGM 再生用プレイヤー
var _bgm_player: AudioStreamPlayer = null
## 効果音再生用プレイヤープール
var _sfx_players: Array[AudioStreamPlayer] = []
## プールが全て再生中の時に上書きする次のインデックス
var _next_sfx_index: int = 0
## 現在再生中 (または一時停止中) の BGM 場面名
var _current_bgm_name: String = ""
## ウィンドウが裏に回ったことで一時停止中か
var _paused_by_focus: bool = false
## 読み込み済み AudioStream のキャッシュ (パス -> AudioStream)
var _stream_cache: Dictionary = {}
## 再生開始後に外部から stop_all() されていないか (_exit_tree() での解放待ち判定に使う)
var _needs_exit_release_wait: bool = false
## BGM プレイヤーで play() を実際に呼んだ回数 (同一曲の継続検証用)
var _bgm_play_count: int = 0
## 効果音プレイヤーで play() を実際に呼んだ回数
var _sfx_play_count: int = 0
## 直近に鳴らした効果音の出来事名
var _last_sfx_event_name: String = ""
## 直近に効果音を鳴らしたプール内のインデックス (-1 は未再生)
var _last_sfx_player_index: int = -1


## SceneTree の root から登録済みの AudioManager ノードを実行時に解決する
static func resolve(tree: SceneTree) -> Node:
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(NODE_NAME)


## SceneTree から AudioManager を解決し、ボタン効果音を鳴らす (UI 側の重複呼び出しを 1 か所に集約)
static func play_button_sfx(tree: SceneTree) -> bool:
	var manager: Node = resolve(tree)
	if manager == null:
		return false
	return bool(manager.call("play_sfx", AudioCatalog.SFX_BUTTON))


## プレイヤーを準備し、保存済みの設定を読み込んでバスへ適用する
func _ready() -> void:
	_setup_players()
	reload_settings(settings_path)


## ツリーから外れる時にすべての再生を止め、AudioServer の解放を待つ
func _exit_tree() -> void:
	# Godot の Node._exit_tree() は子から親の順に呼ばれるため (公式ドキュメント:
	# https://docs.godotengine.org/en/stable/classes/class_node.html
	# #class-node-private-method-exit-tree、2026-11-26 確認)、この時点では子 AudioStreamPlayer の
	# playing は既に false になる。そのため再生中に終了したかは _needs_exit_release_wait で判定する
	var should_wait: bool = _needs_exit_release_wait
	stop_all()
	_clear_streams()
	if should_wait:
		OS.delay_msec(int(round(AUDIO_RELEASE_TIME_SEC * 1000.0)))


## アプリが裏に回った時に BGM を一時停止し、戻った時に再開する。
## 公式ドキュメント (https://docs.godotengine.org/en/stable/classes/class_mainloop.html 2026-11-26 確認):
## FOCUS_OUT / FOCUS_IN は desktop と mobile で OS から届き、PAUSED / RESUMED は Android / iOS 固有
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_pause_bgm_for_focus()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_resume_bgm_from_focus()


## 指定パスの設定を読み直してバスへ適用する (初回起動時とテストで使用)
func reload_settings(path: String = AudioSettings.DEFAULT_PATH) -> Error:
	settings_path = path
	var err: Error = _settings.load_from_path(settings_path)
	_apply_settings()
	settings_changed.emit(_settings.bgm_enabled, _settings.sfx_enabled)
	return err


## 場面名に対応する BGM をループ再生する。同じ曲が再生中なら頭から流し直さず継続する
func play_bgm(scene_name: String) -> bool:
	return play_bgm_path(scene_name, AudioCatalog.resolve_bgm_path(scene_name))


## 指定リソースパスの BGM をループ再生する。未準備・空パス・読み込み失敗時はゲームを止めず false を返す
func play_bgm_path(scene_name: String, path: String) -> bool:
	if _bgm_player == null or path.is_empty():
		return false
	if _current_bgm_name == scene_name and (_bgm_player.playing or _paused_by_focus):
		return true
	var stream: AudioStream = load_stream(path)
	if stream == null:
		return false
	var keep_paused: bool = _paused_by_focus
	_enable_loop(stream)
	_bgm_player.stream = stream
	_bgm_player.stream_paused = false
	_bgm_player.play()
	if keep_paused:
		_bgm_player.stream_paused = true
		_paused_by_focus = true
	else:
		_paused_by_focus = false
	_bgm_play_count += 1
	_current_bgm_name = scene_name
	_needs_exit_release_wait = true
	return true


## 再生中の BGM を止める
func stop_bgm() -> void:
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream_paused = false
	_paused_by_focus = false
	_current_bgm_name = ""


## 出来事名に対応する効果音を鳴らす。未登録の出来事や読み込み失敗時はゲームを止めず false を返す
func play_sfx(event_name: String) -> bool:
	return play_sfx_path(event_name, AudioCatalog.resolve_sfx_path(event_name))


## 指定リソースパスの効果音を鳴らす。未準備・空パス・読み込み失敗時はゲームを止めず false を返す
func play_sfx_path(event_name: String, path: String) -> bool:
	if _sfx_players.is_empty() or path.is_empty():
		return false
	var stream: AudioStream = load_stream(path)
	if stream == null:
		return false
	var player_index: int = _pick_sfx_player_index()
	var player: AudioStreamPlayer = _sfx_players[player_index]
	player.stream = stream
	player.play()
	_sfx_play_count += 1
	_last_sfx_event_name = event_name
	_last_sfx_player_index = player_index
	_needs_exit_release_wait = true
	return true


## BGM とすべての効果音の再生を止める
func stop_all() -> void:
	stop_bgm()
	for player: AudioStreamPlayer in _sfx_players:
		if player != null:
			player.stop()
	_next_sfx_index = 0
	_needs_exit_release_wait = false


## 音声リソースをキャッシュ付きで読み込む。存在しない・AudioStream でないリソースは null を返す
func load_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path] as AudioStream
	if not ResourceLoader.exists(path):
		return null
	var loaded: Resource = ResourceLoader.load(path)
	if not (loaded is AudioStream):
		return null
	var stream: AudioStream = loaded as AudioStream
	_stream_cache[path] = stream
	return stream


## バス bus_name (AudioCatalog.BUS_BGM か BUS_SFX) の音がオンか。ほかのバス名は false
func is_bus_enabled(bus_name: String) -> bool:
	match bus_name:
		AudioCatalog.BUS_BGM:
			return _settings.bgm_enabled
		AudioCatalog.BUS_SFX:
			return _settings.sfx_enabled
	return false


## バス bus_name (AudioCatalog.BUS_BGM か BUS_SFX) の大きさ (AudioSettings.MIN_VOLUME〜MAX_VOLUME)。
## ほかのバス名は AudioSettings.DEFAULT_VOLUME
func get_bus_volume(bus_name: String) -> float:
	match bus_name:
		AudioCatalog.BUS_BGM:
			return _settings.bgm_volume
		AudioCatalog.BUS_SFX:
			return _settings.sfx_volume
	return AudioSettings.DEFAULT_VOLUME


## バス bus_name (AudioCatalog.BUS_BGM か BUS_SFX) のオン・オフを切り替え、バスへ適用して端末へ保存する。
## ほかのバス名は何も変えず ERR_INVALID_PARAMETER を返す
func set_bus_enabled(bus_name: String, enabled: bool) -> Error:
	match bus_name:
		AudioCatalog.BUS_BGM:
			_settings.bgm_enabled = enabled
		AudioCatalog.BUS_SFX:
			_settings.sfx_enabled = enabled
		_:
			return ERR_INVALID_PARAMETER
	return _apply_and_save()


## バス bus_name (AudioCatalog.BUS_BGM か BUS_SFX) の大きさを変え (範囲外は範囲の端にする)、
## バスへ適用して端末へ保存する。ほかのバス名は何も変えず ERR_INVALID_PARAMETER を返す
func set_bus_volume(bus_name: String, volume: float) -> Error:
	match bus_name:
		AudioCatalog.BUS_BGM:
			_settings.bgm_volume = AudioSettings.parse_volume(volume)
		AudioCatalog.BUS_SFX:
			_settings.sfx_volume = AudioSettings.parse_volume(volume)
		_:
			return ERR_INVALID_PARAMETER
	return _apply_and_save()


## 今の設定をバスへ適用し、端末へ保存して変更を通知する。保存に失敗してもバスへの適用は済ませる
func _apply_and_save() -> Error:
	_apply_settings()
	var err: Error = _settings.save_to_path(settings_path)
	settings_changed.emit(_settings.bgm_enabled, _settings.sfx_enabled)
	return err


## 今のオン・オフと大きさを AudioServer のバスへ適用する
func _apply_settings() -> void:
	AudioSettings.apply_to_audio_server(
		_settings.bgm_enabled, _settings.sfx_enabled, _settings.bgm_volume, _settings.sfx_volume
	)


## 現在選択中の BGM 場面名を返す (停止中は空文字)
func get_current_bgm_name() -> String:
	return _current_bgm_name


## BGM がフォーカス喪失で一時停止中か
func is_bgm_paused_by_focus() -> bool:
	return _paused_by_focus


## BGM プレイヤーで play() を実際に呼んだ累計回数を返す
func get_bgm_play_count() -> int:
	return _bgm_play_count


## 効果音プレイヤーで play() を実際に呼んだ累計回数を返す
func get_sfx_play_count() -> int:
	return _sfx_play_count


## 直近に鳴らした効果音の出来事名を返す
func get_last_sfx_event_name() -> String:
	return _last_sfx_event_name


## 直近に効果音を鳴らしたプール内のインデックスを返す (未再生は -1)
func get_last_sfx_player_index() -> int:
	return _last_sfx_player_index


## BGM 用と効果音用の AudioStreamPlayer を子ノードとして生成する
func _setup_players() -> void:
	if _bgm_player == null:
		_bgm_player = AudioStreamPlayer.new()
		_bgm_player.name = BGM_PLAYER_NAME
		_bgm_player.bus = AudioCatalog.BUS_BGM
		add_child(_bgm_player)
	if _sfx_players.is_empty():
		for index: int in range(SFX_POOL_SIZE):
			var player: AudioStreamPlayer = AudioStreamPlayer.new()
			player.name = SFX_PLAYER_NAME_FORMAT % index
			player.bus = AudioCatalog.BUS_SFX
			add_child(player)
			_sfx_players.append(player)


## 空いている効果音プレイヤーのインデックスを返す。全部再生中ならラウンドロビンで再利用する
func _pick_sfx_player_index() -> int:
	for index: int in range(_sfx_players.size()):
		if not _sfx_players[index].playing:
			return index
	var chosen_index: int = _next_sfx_index
	_next_sfx_index = (_next_sfx_index + 1) % _sfx_players.size()
	return chosen_index


## プレイヤーとキャッシュが保持する AudioStream 参照を解放する
func _clear_streams() -> void:
	if _bgm_player != null:
		_bgm_player.stream = null
	for player: AudioStreamPlayer in _sfx_players:
		if player != null:
			player.stream = null
	_stream_cache.clear()


## Ogg Vorbis ストリームのループ再生を有効にする (assets/audio の BGM はすべて OGG)
func _enable_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true


## アプリが裏に回った時の BGM 一時停止
func _pause_bgm_for_focus() -> void:
	if _bgm_player != null and _bgm_player.playing and not _bgm_player.stream_paused:
		_bgm_player.stream_paused = true
		_paused_by_focus = true


## アプリが表に戻った時の BGM 再開 (明示停止中や未再生時は再開しない)
func _resume_bgm_from_focus() -> void:
	if _bgm_player != null and _paused_by_focus:
		_bgm_player.stream_paused = false
		_paused_by_focus = false
