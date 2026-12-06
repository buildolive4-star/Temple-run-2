extends Node

var sound_enabled: bool = true
var music_enabled: bool = true

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0

var _stream_bgm: AudioStream
var _stream_coin: AudioStream
var _stream_jump: AudioStream
var _stream_slide: AudioStream
var _stream_swipe: AudioStream
var _stream_crash: AudioStream
var _stream_click: AudioStream

var _coin_streak: int = 0
var _last_coin_ms: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_streams()

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -8.5
	add_child(_bgm_player)
	if _stream_bgm != null:
		_bgm_player.stream = _stream_bgm
		if _stream_bgm is AudioStreamWAV:
			var wav: AudioStreamWAV = _stream_bgm as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
		_bgm_player.finished.connect(_on_bgm_finished)

	# Pre-allocate 5 SFX players -> ZERO runtime node allocation!
	for i: int in range(5):
		var sp := AudioStreamPlayer.new()
		add_child(sp)
		_sfx_players.append(sp)

	if music_enabled and _stream_bgm != null:
		_bgm_player.play()

func _load_wav(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is AudioStream:
			return res as AudioStream
	return null

func _load_streams() -> void:
	_stream_bgm = _load_wav("res://assets/audio/bgm_temple.wav")
	_stream_coin = _load_wav("res://assets/audio/sfx_coin.wav")
	_stream_jump = _load_wav("res://assets/audio/sfx_jump.wav")
	_stream_slide = _load_wav("res://assets/audio/sfx_slide.wav")
	_stream_swipe = _load_wav("res://assets/audio/sfx_swipe.wav")
	_stream_crash = _load_wav("res://assets/audio/sfx_crash.wav")
	_stream_click = _load_wav("res://assets/audio/sfx_click.wav")

func _on_bgm_finished() -> void:
	if music_enabled and is_instance_valid(_bgm_player) and _stream_bgm != null:
		_bgm_player.play()

var _app_suspended: bool = false

func set_app_suspended(suspended: bool) -> void:
	_app_suspended = suspended
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, suspended)
	if not is_instance_valid(_bgm_player):
		return
	if suspended:
		_bgm_player.stream_paused = true
		for sp: AudioStreamPlayer in _sfx_players:
			if is_instance_valid(sp):
				sp.stop()
	else:
		_bgm_player.stream_paused = false
		if music_enabled and not _bgm_player.playing and _stream_bgm != null:
			_bgm_player.play()

func shutdown_for_exit() -> void:
	_app_suspended = true
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, true)
	if is_instance_valid(_bgm_player):
		_bgm_player.stop()
	for sp: AudioStreamPlayer in _sfx_players:
		if is_instance_valid(sp):
			sp.stop()

func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	if not is_instance_valid(_bgm_player):
		return
	if music_enabled and not _app_suspended:
		_bgm_player.stream_paused = false
		if not _bgm_player.playing and _stream_bgm != null:
			_bgm_player.play()
	else:
		_bgm_player.stop()

func set_gameplay_intensity(in_game: bool) -> void:
	if not is_instance_valid(_bgm_player):
		return
	_bgm_player.volume_db = -6.0 if in_game else -11.0
	_bgm_player.pitch_scale = 1.04 if in_game else 0.96

func _play_sfx(stream: AudioStream, vol_db: float = -3.0, pitch: float = 1.0) -> void:
	if not sound_enabled or stream == null or _sfx_players.is_empty():
		return
	var sp: AudioStreamPlayer = _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	sp.stream = stream
	sp.volume_db = vol_db
	sp.pitch_scale = pitch
	sp.play()

func play_coin() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_coin_ms < 750:
		_coin_streak = mini(_coin_streak + 1, 8)
	else:
		_coin_streak = 0
	_last_coin_ms = now_ms
	var pitch: float = 1.0 + float(_coin_streak) * 0.055
	_play_sfx(_stream_coin, -4.0, pitch)

func play_jump() -> void:
	_play_sfx(_stream_jump, -3.5, randf_range(0.96, 1.05))

func play_slide() -> void:
	_play_sfx(_stream_slide, -3.5, randf_range(0.95, 1.04))

func play_swipe() -> void:
	_play_sfx(_stream_swipe, -6.0, randf_range(0.94, 1.08))

func play_crash() -> void:
	_play_sfx(_stream_crash, -1.5, 1.0)

func play_click() -> void:
	_play_sfx(_stream_click, -5.5, 1.0)

func play_powerup() -> void:
	_play_sfx(_stream_coin, -1.5, 1.38)
	_play_sfx(_stream_jump, -5.5, 1.28)

func play_shield_break() -> void:
	_play_sfx(_stream_crash, -5.0, 1.45)
	_play_sfx(_stream_swipe, -3.0, 0.82)

func play_level_up() -> void:
	_play_sfx(_stream_coin, -1.5, 1.25)
	_play_sfx(_stream_click, -3.5, 1.35)

func play_revive() -> void:
	_play_sfx(_stream_jump, -2.5, 1.32)
	_play_sfx(_stream_coin, -2.5, 1.48)

