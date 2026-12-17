extends Control
## Startup video splash. Plays the loading video full screen, then opens the main scene.
## The Godot boot splash stays disabled in project.godot; this scene replaces it.

const MAIN_SCENE := "res://scenes/Main.tscn"
const VIDEO_PATH := "res://assets/video/loading.ogv"
const VIDEO_ASPECT := 16.0 / 9.0
## Command-line flags used by the capture/benchmark tools; they skip the splash.
const TOOLING_ARGS := ["screen", "level", "autopilot", "nocull", "bench", "trace", "shot", "frames", "skip", "fakesafe", "die", "pause", "nearfinish"]

var _player: VideoStreamPlayer
var _done := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	# Automated captures, benchmarks and headless runs go straight to the main scene.
	if DisplayServer.get_name() == "headless" or _has_tooling_args():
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
	if _player.stream == null:
		call_deferred("_go_main")
		return
	_player.finished.connect(_go_main)
	_player.play()
	# Safety net: never stay stuck on the splash if the finished signal is missed.
	var length := _player.get_stream_length()
	if length > 0.0:
		var timer := get_tree().create_timer(length + 2.0)
		timer.timeout.connect(_go_main)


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


func _input(event: InputEvent) -> void:
	if _done:
		return
	var skip := false
	if event is InputEventScreenTouch and event.pressed:
		skip = true
	elif event is InputEventMouseButton and event.pressed:
		skip = true
	elif event is InputEventKey and event.pressed and not event.echo:
		skip = true
	elif event is InputEventJoypadButton and event.pressed:
		skip = true
	if skip:
		get_viewport().set_input_as_handled()
		_go_main()


func _go_main() -> void:
	if _done:
		return
	_done = true
	if _player != null:
		_player.stop()
	get_tree().change_scene_to_file(MAIN_SCENE)
