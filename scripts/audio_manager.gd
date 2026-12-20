extends Node
## Audio autoload: music, pooled SFX, engine loop.

const SOUNDS := {
	"music_menu": "res://assets/sounds/music_menu.mp3",
	"music_theme": "res://assets/sounds/music_theme.mp3",
	"engine": "res://assets/sounds/engine.mp3",
	"button": "res://assets/sounds/button.mp3",
	"buy": "res://assets/sounds/buy.mp3",
	"close": "res://assets/sounds/close.mp3",
	"failed": "res://assets/sounds/failed.mp3",
	"bonus": "res://assets/sounds/bonus.mp3",
	"explosion": "res://assets/sounds/explosion.mp3",
	"big_explosion": "res://assets/sounds/big_explosion.mp3",
	"car_hit": "res://assets/sounds/car_hit.mp3",
	"jump": "res://assets/sounds/jump.mp3",
	"turbo": "res://assets/sounds/turbo.mp3",
	"rocket": "res://assets/sounds/rocket.mp3",
	"gun": "res://assets/sounds/gun.mp3",
	"gun_heavy": "res://assets/sounds/gun_heavy.mp3",
	"finish": "res://assets/sounds/finish.mp3",
	"medal": "res://assets/sounds/medal.mp3",
	"trophy": "res://assets/sounds/trophy.mp3",
	"car_start": "res://assets/sounds/car_start.mp3",
	"siren": "res://assets/sounds/siren.mp3",
	"heli": "res://assets/sounds/heli.mp3",
	"moto": "res://assets/sounds/moto.mp3",
}

const SFX_POOL_SIZE := 10

var _streams: Dictionary = {}
var _warming: Dictionary = {}
var _music: AudioStreamPlayer
var _music_name := ""
var _engine: AudioStreamPlayer
var _engine_active := false
# Number of times the engine loop actually started (diagnostics and tests).
var engine_start_count := 0
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _last_played: Dictionary = {}


func _exit_tree() -> void:
	shutdown()


## Stops every player and drops the stream references. Called on a clean quit so no
## playback or stream is still alive when the engine shuts down.
func shutdown() -> void:
	_engine_active = false
	if _engine != null:
		_engine.stop()
		_engine.stream = null
	if _music != null:
		_music.stop()
		_music.stream = null
		_music_name = ""
	for p in _sfx_pool:
		p.stop()
		p.stream = null
	# Unclaimed ResourceLoader requests leak their LoadToken on exit in Godot 4.7.
	for sname in _warming.keys():
		_claim_pending(str(_warming[sname]))
	_warming.clear()
	_streams.clear()
	_last_played.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.bus = "Master"
	add_child(_music)
	_engine = AudioStreamPlayer.new()
	_engine.bus = "Master"
	add_child(_engine)
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_pool.append(p)
	apply_volumes()


## Stream for a sound name, or null when the file is missing. A stream warmed with warm()
## is taken from the background loader: when its decode already finished, the first play
## reuses it without any decode on the main thread.
func _stream(sname: String) -> AudioStream:
	if _streams.has(sname):
		return _streams[sname]
	var path: String = SOUNDS.get(sname, "")
	var s: AudioStream = null
	if path != "" and ResourceLoader.exists(path):
		if _warming.has(sname):
			# Warmed by warm(): take the background loader result (waits only if the
			# decode is still running).
			var wpath := str(_warming[sname])
			_warming.erase(sname)
			var res: Resource = ResourceLoader.load_threaded_get(wpath)
			if res is AudioStream:
				s = res
		if s == null:
			var res2: Resource = load(path)
			if res2 is AudioStream:
				s = res2
	_streams[sname] = s
	return s


## Starts decoding the given sounds in the background so the first play does not hitch the game.
func warm(names: Array) -> void:
	for n in names:
		var sname := str(n)
		if _streams.has(sname):
			continue
		var path: String = SOUNDS.get(sname, "")
		if _warming.has(sname) or path == "" or not ResourceLoader.exists(path) or ResourceLoader.has_cached(path):
			continue
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE or status == ResourceLoader.THREAD_LOAD_FAILED:
			if ResourceLoader.load_threaded_request(path) == OK:
				_warming[sname] = path


func _claim_pending(path: String) -> void:
	var st := ResourceLoader.load_threaded_get_status(path)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_FAILED:
		ResourceLoader.load_threaded_get(path)


func play_music(sname: String) -> void:
	if _music_name == sname and _music.playing:
		_music.volume_db = _music_db()
		return
	_music_name = sname
	var s := _stream(sname)
	if s == null:
		_music.stop()
		_music_name = ""
		return
	if s is AudioStreamMP3:
		s.loop = true
	if _music.stream != s:
		_music.stream = s
	_music.volume_db = _music_db()
	_music.play()


func _music_db() -> float:
	var v: float = float(GameData.data.get("music", 0.7))
	if v <= 0.001:
		return -80.0
	return linear_to_db(v) - 6.0


func _sfx_db() -> float:
	var v: float = float(GameData.data.get("sfx", 0.8))
	if v <= 0.001:
		return -80.0
	return linear_to_db(v) - 3.0


func apply_volumes() -> void:
	_music.volume_db = _music_db()
	if _engine_active:
		_engine.volume_db = _sfx_db() - 10.0


func play_sfx(sname: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _stream(sname)
	if s == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sname, -1000)) < 35:
		return
	_last_played[sname] = now
	# Prefer a free player; when all of them are busy, reuse the next one in the pool.
	var p: AudioStreamPlayer = null
	for i in range(SFX_POOL_SIZE):
		var idx := (_sfx_next + i) % SFX_POOL_SIZE
		if not _sfx_pool[idx].playing:
			p = _sfx_pool[idx]
			_sfx_next = (idx + 1) % SFX_POOL_SIZE
			break
	if p == null:
		p = _sfx_pool[_sfx_next]
		_sfx_next = (_sfx_next + 1) % SFX_POOL_SIZE
	if p.stream != s:
		p.stream = s
	p.volume_db = _sfx_db() + volume_db
	p.pitch_scale = clampf(pitch, 0.3, 3.0)
	p.play()


func start_engine() -> void:
	if _engine.playing and _engine.stream != null:
		# The loop is already running: only refresh the volume, never restart it.
		_engine_active = true
		_engine.volume_db = _sfx_db() - 14.0
		return
	var s := _stream("engine")
	if s == null:
		_engine_active = false
		return
	if s is AudioStreamMP3:
		s.loop = true
	if _engine.stream != s:
		_engine.stream = s
	_engine.volume_db = _sfx_db() - 14.0
	_engine.pitch_scale = 0.8
	_engine.play()
	engine_start_count += 1
	_engine_active = true


func stop_engine() -> void:
	_engine_active = false
	if _engine.playing:
		_engine.stop()


func set_engine(speed_ratio: float, nitro: bool) -> void:
	if not _engine_active:
		return
	var r := clampf(speed_ratio, 0.0, 1.5)
	_engine.pitch_scale = 0.65 + r * 0.85 + (0.25 if nitro else 0.0)
	_engine.volume_db = _sfx_db() - 16.0 + r * 8.0 + (3.0 if nitro else 0.0)
