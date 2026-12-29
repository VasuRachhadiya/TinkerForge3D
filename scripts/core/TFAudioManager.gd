extends Node
## TFAudioManager: Synthesized WAV SFX + BGM bus ducking + haptic feedback.

const SFX_FILES := {
	"ratchet": "res://assets/audio/ratchet.wav",
	"tray_clink": "res://assets/audio/tray_clink.wav",
	"brush_fizz": "res://assets/audio/brush_fizz.wav",
	"snap_chime": "res://assets/audio/snap_chime.wav",
	"clunk": "res://assets/audio/clunk.wav",
	"air_hiss": "res://assets/audio/air_hiss.wav",
	"ignite": "res://assets/audio/ignite.wav",
	"sputter": "res://assets/audio/sputter.wav",
	"victory": "res://assets/audio/victory.wav",
	"ui_tap": "res://assets/audio/ui_tap.wav",
	"coin": "res://assets/audio/coin.wav",
	"dial_detent": "res://assets/audio/dial_detent.wav"
}
const BGM_PATH: String = "res://assets/audio/workshop_bgm.wav"

var _sfx_players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}
var _duck_tween: Tween = null


func _ready() -> void:
	_ensure_buses()
	if DisplayServer.get_name() == "headless":
		return
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Music"
	add_child(_bgm_player)
	_preload_streams()
	apply_volumes()
	start_bgm()


func _ensure_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Music")
	if AudioServer.get_bus_index("SFX") == -1:
		var idx2: int = AudioServer.bus_count
		AudioServer.add_bus(idx2)
		AudioServer.set_bus_name(idx2, "SFX")


func _preload_streams() -> void:
	for k in SFX_FILES.keys():
		var p: String = SFX_FILES[k]
		if ResourceLoader.exists(p):
			var s = load(p)
			if s is AudioStream:
				_sfx_cache[k] = s


func start_bgm() -> void:
	if _bgm_player == null:
		return
	if ResourceLoader.exists(BGM_PATH):
		var stream = load(BGM_PATH)
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			_bgm_player.stream = stream
			_bgm_player.play()


func apply_volumes() -> void:
	var m_vol: float = 0.65
	var s_vol: float = 0.85
	if has_node("/root/TFGameState"):
		var gs = get_node("/root/TFGameState")
		m_vol = clampf(float(gs.get_setting("music_volume", 0.65)), 0.0, 1.0)
		s_vol = clampf(float(gs.get_setting("sfx_volume", 0.85)), 0.0, 1.0)
	var m_idx: int = AudioServer.get_bus_index("Music")
	var s_idx: int = AudioServer.get_bus_index("SFX")
	if m_idx >= 0:
		AudioServer.set_bus_volume_db(m_idx, linear_to_db(maxf(m_vol, 0.0001)))
		AudioServer.set_bus_mute(m_idx, m_vol <= 0.001)
	if s_idx >= 0:
		AudioServer.set_bus_volume_db(s_idx, linear_to_db(maxf(s_vol, 0.0001)))
		AudioServer.set_bus_mute(s_idx, s_vol <= 0.001)


func play_sfx(sfx_name: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or _sfx_players.is_empty():
		return
	var stream: AudioStream = _sfx_cache.get(sfx_name, null)
	if stream == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = clampf(pitch, 0.5, 2.2)
			p.volume_db = volume_db
			p.play()
			return
	# Reuse oldest player if saturated
	var first: AudioStreamPlayer = _sfx_players[0]
	first.stream = stream
	first.pitch_scale = clampf(pitch, 0.5, 2.2)
	first.volume_db = volume_db
	first.play()


func duck_music(duration_sec: float = 2.0, duck_db: float = -10.0) -> void:
	var m_idx: int = AudioServer.get_bus_index("Music")
	if m_idx < 0 or DisplayServer.get_name() == "headless":
		return
	if _duck_tween != null:
		_duck_tween.kill()
	var base_vol: float = 0.65
	if has_node("/root/TFGameState"):
		base_vol = maxf(float(get_node("/root/TFGameState").get_setting("music_volume", 0.65)), 0.0001)
	var base_db: float = linear_to_db(base_vol)
	AudioServer.set_bus_volume_db(m_idx, base_db + duck_db)
	_duck_tween = create_tween()
	_duck_tween.tween_interval(duration_sec)
	_duck_tween.tween_method(func(v: float): AudioServer.set_bus_volume_db(m_idx, v), base_db + duck_db, base_db, 0.6)


func haptic_tick(duration_ms: int = 18) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if has_node("/root/TFGameState") and not bool(get_node("/root/TFGameState").get_setting("haptics_enabled", true)):
		return
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		Input.vibrate_handheld(duration_ms)


func haptic_double_buzz() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.get_name() == "Android":
		haptic_tick(28)
		get_tree().create_timer(0.08).timeout.connect(func(): haptic_tick(45))


func pause_audio(paused: bool) -> void:
	if _bgm_player != null:
		_bgm_player.stream_paused = paused
