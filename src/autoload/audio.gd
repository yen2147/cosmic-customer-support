extends Node
## AudioSystem: music + pooled SFX on separate buses, volume/mute settings,
## pauses with the app (phone call, app switch, hidden browser tab).

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_NAMES := ["click", "card", "hit", "hit_player", "block", "stamp", "glitch", "rewrite", "printer_jam",
	"phone", "victory", "defeat", "coin", "heal", "buff", "debuff", "death", "complaint", "draw", "error", "turn", "slash", "shatter", "crit", "whoosh", "topple"]

var _sfx: Dictionary = {}
var _players: Array = []
var _next := 0
var _music: AudioStreamPlayer
var _music_name := ""
var _last_play: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	for n in SFX_NAMES:
		for ext in [".wav", ".ogg"]:
			var p: String = SFX_DIR + n + ext
			if ResourceLoader.exists(p):
				_sfx[n] = load(p)
				break
	for i in 10:
		var pl := AudioStreamPlayer.new()
		pl.bus = "SFX"
		add_child(pl)
		_players.append(pl)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")

func apply_settings(s: Dictionary) -> void:
	_set_bus("Master", float(s.get("master", 0.8)), bool(s.get("mute", false)))
	_set_bus("Music", float(s.get("music", 0.6)), false)
	_set_bus("SFX", float(s.get("sfx", 0.8)), false)

func _set_bus(bus_name: String, v: float, mute: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(idx, mute or v <= 0.001)

func sfx(n: String, pitch_var: float = 0.06, vol_db: float = 0.0) -> void:
	if not _sfx.has(n):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(n, 0)) < 40:
		return  # avoid stacking the same sound in one frame burst
	_last_play[n] = now
	var pl: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	pl.stream = _sfx[n]
	pl.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	pl.volume_db = vol_db
	pl.play()

## Play with an exact pitch (e.g. rising with the combo count).
func sfx_pitch(n: String, pitch: float, vol_db: float = 0.0) -> void:
	if not _sfx.has(n):
		return
	var pl: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	pl.stream = _sfx[n]
	pl.pitch_scale = clampf(pitch, 0.5, 2.5)
	pl.volume_db = vol_db
	pl.play()

func music(n: String) -> void:
	if n == _music_name and _music.playing:
		return
	_music_name = n
	var stream: AudioStream = null
	for ext in [".ogg", ".wav"]:
		var p: String = MUSIC_DIR + n + ext
		if ResourceLoader.exists(p):
			stream = load(p)
			break
	if stream == null:
		_music.stop()
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_music.stream = stream
	_music.volume_db = 3.0  # source loops peak at -4 dB
	_music.play()

func stop_music() -> void:
	_music_name = ""
	_music.stop()

func _notification(what: int) -> void:
	if _music == null:
		return  # focus/pause notifications can arrive before _ready
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			# Native mobile app sent to background. (Not FOCUS_OUT: on the web that fires whenever
			# the canvas loses focus and could leave the music paused for good.)
			if OS.has_feature("mobile"):
				_music.stream_paused = true
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_music.stream_paused = false
