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
var _music: AudioStreamPlayer
var _music_name := ""
var _engine: AudioStreamPlayer
var _engine_active := false
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _last_played: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.bus = "Master"
	add_child(_music)
	_engine = AudioStreamPlayer.new()
	add_child(_engine)
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)
	apply_volumes()


func _stream(name: String) -> AudioStream:
	if _streams.has(name):
		return _streams[name]
	var path: String = SOUNDS.get(name, "")
	var s: AudioStream = null
	if path != "" and ResourceLoader.exists(path):
		s = load(path)
	_streams[name] = s
	return s


## Starts decoding the given sounds in the background so the first play does not hitch the game.
func warm(names: Array) -> void:
	for n in names:
		var sname := str(n)
		if _streams.has(sname):
			continue
		var path: String = SOUNDS.get(sname, "")
		if path != "" and not ResourceLoader.has_cached(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(path)


func play_music(name: String) -> void:
	if _music_name == name and _music.playing:
		return
	_music_name = name
	var s := _stream(name)
	if s == null:
		_music.stop()
		return
	if s is AudioStreamMP3:
		s.loop = true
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


func play_sfx(name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _stream(name)
	if s == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(name, -1000)) < 35:
		return
	_last_played[name] = now
	var p := _sfx_pool[_sfx_next]
	_sfx_next = (_sfx_next + 1) % SFX_POOL_SIZE
	p.stream = s
	p.volume_db = _sfx_db() + volume_db
	p.pitch_scale = clampf(pitch, 0.3, 3.0)
	p.play()


func start_engine() -> void:
	var s := _stream("engine")
	if s == null:
		return
	if s is AudioStreamMP3:
		s.loop = true
	_engine.stream = s
	_engine.volume_db = _sfx_db() - 14.0
	_engine.pitch_scale = 0.8
	_engine.play()
	_engine_active = true


func stop_engine() -> void:
	_engine_active = false
	_engine.stop()


func set_engine(speed_ratio: float, nitro: bool) -> void:
	if not _engine_active:
		return
	var r := clampf(speed_ratio, 0.0, 1.5)
	_engine.pitch_scale = 0.65 + r * 0.85 + (0.25 if nitro else 0.0)
	_engine.volume_db = _sfx_db() - 16.0 + r * 8.0 + (3.0 if nitro else 0.0)
