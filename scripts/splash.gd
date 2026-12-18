extends Control
## Startup loading splash. Plays the loading video full screen for at least 2 seconds from
## its first frame, then opens the main scene automatically (no user action needed).
## The Godot boot splash stays disabled in project.godot; this scene replaces it.

const MAIN_SCENE := "res://scenes/Main.tscn"
const VIDEO_PATH := "res://assets/video/loading.ogv"
const VIDEO_ASPECT := 16.0 / 9.0
## Minimum time the loading screen stays up, counted from its first frame.
const MIN_LOADING_TIME := 2.0
## Command-line flags used by the capture/benchmark tools; they skip the splash.
const TOOLING_ARGS := ["screen", "level", "autopilot", "nocull", "bench", "trace", "shot", "frames", "skip", "fakesafe", "touchui", "die", "pause", "nearfinish"]

var _player: VideoStreamPlayer
var _finished := false
var _elapsed := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	# Automated captures, benchmarks and gameplay tools go straight to the main scene.
	if _has_tooling_args():
		call_deferred("_go_main")
		return
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.03, 0.08, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_player = VideoStreamPlayer.new()
	_player.stream = load(VIDEO_PATH)
	_player.expand = true
	_player.loop = false
	var music_volume := float(GameData.data.get("music", 0.7))
	_player.volume_db = linear_to_db(music_volume) - 6.0 if music_volume > 0.001 else -80.0
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_player)
	_layout_video()
	get_viewport().size_changed.connect(_layout_video)
	if _player.stream != null:
		_player.play()


func _has_tooling_args() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var key := arg.substr(2).split("=", true, 1)[0]
			if key in TOOLING_ARGS:
				return true
	return false


## Cover the whole screen with the 16:9 video, keeping its aspect ratio (no distortion).
func _layout_video() -> void:
	if _player == null:
		return
	var vs := get_viewport_rect().size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	var scale_factor := maxf(vs.x / VIDEO_ASPECT, vs.y)
	var video_size := Vector2(VIDEO_ASPECT * scale_factor, scale_factor)
	_player.size = video_size
	_player.position = (vs - video_size) * 0.5


func _process(delta: float) -> void:
	if _finished:
		return
	_elapsed += delta
	# Minimum display time over: open the next screen by ourselves, with or without input.
	if _elapsed >= MIN_LOADING_TIME:
		_go_main()


func _go_main() -> void:
	if _finished:
		return
	_finished = true
	if _player != null:
		_player.stop()
	get_tree().change_scene_to_file(MAIN_SCENE)
