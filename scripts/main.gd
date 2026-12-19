extends Node
## Root scene: switches between menu screens and the game, handles CLI capture/benchmark.

var current_screen: Node = null
var _fade: ColorRect
var _args: Dictionary = {}
var _shot_path := ""
var _shot_frames := 90
var _bench := false
var _bench_frames := 0
var _bench_skip := 45
var _bench_times: Array[float] = []
var _bench_done := false
var _bench_count := 0
var _trace := false
var _trace_count := 0
var _shot_count := 0
var _bench_start_ms := 0
var _bench_phys_start := 0
var _safe_poll := 0.0
var _quitting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	# Desktop: a window close goes through _quit_cleanly() so the audio stops and the
	# mixer releases its playbacks before the engine shuts down.
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		get_tree().auto_accept_quit = false
	get_viewport().size_changed.connect(_update_safe_area)
	_setup_display()
	_update_safe_area()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.06, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	var screen_name: String = str(_args.get("screen", "menu"))
	show_screen(screen_name, {
		"level": int(_args.get("level", "1")),
		"autopilot": _args.has("autopilot"),
		"nocull": _args.has("nocull"),
		"bench": _args.has("bench"),
	})
	if _args.has("trace"):
		_trace = true
	if _args.has("shot"):
		_shot_path = str(_args["shot"])
		_shot_frames = int(_args.get("frames", "90"))
	if _args.has("bench"):
		_bench = true
		_bench_frames = int(_args.get("frames", "600"))
		_bench_skip = int(_args.get("skip", "60"))
		_bench_times.clear()
		_bench_done = false
		_bench_count = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		_bench_start_ms = Time.get_ticks_msec()
		_bench_phys_start = Engine.get_physics_frames()


func _exit_tree() -> void:
	UI.clear_cache()
	if not OS.has_feature("mobile") and not OS.has_feature("web") and get_tree() != null:
		get_tree().auto_accept_quit = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_cleanly()


func _quit_cleanly(exit_code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	get_tree().paused = false
	Audio.shutdown()
	# Let the audio thread drop the stopped playbacks before the engine exits.
	await get_tree().create_timer(0.2, true, false, true).timeout
	get_tree().quit(exit_code)


## Fullscreen on phones (edge to edge, both landscape orientations) and desktop option.
func _setup_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		if DisplayServer.get_name() == "Android":
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	elif bool(GameData.data.get("fullscreen", false)) and not _args.has("shot") and not _args.has("bench"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


## Keeps UI controls out of notches, camera cutouts and rounded corners. Backgrounds stay full bleed.
func _update_safe_area() -> void:
	var insets := Vector4.ZERO
	if OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		var win := Vector2(DisplayServer.window_get_size())
		var safe := DisplayServer.get_display_safe_area()
		var vs := get_viewport().get_visible_rect().size
		if win.x > 1.0 and win.y > 1.0 and safe.size.x > 0 and safe.size.y > 0 and vs.x > 1.0 and vs.y > 1.0:
			var sx := win.x / vs.x
			var sy := win.y / vs.y
			insets = Vector4(
				maxf(0.0, float(safe.position.x) / sx),
				maxf(0.0, float(safe.position.y) / sy),
				maxf(0.0, float(win.x - float(safe.position.x + safe.size.x)) / sx),
				maxf(0.0, float(win.y - float(safe.position.y + safe.size.y)) / sy))
	if OS.is_debug_build() and _args.has("fakesafe"):
		var parts := str(_args["fakesafe"]).split(",")
		if parts.size() == 4:
			insets = Vector4(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))
	UI.set_safe_insets(insets.x, insets.y, insets.z, insets.w)


func _parse_args() -> void:
	var dev_tools := OS.is_debug_build()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			var key: String = kv[0]
			# Capture, benchmark and autopilot tools only exist in debug builds.
			if not dev_tools and key in GameData.DEV_ARGS:
				continue
			if kv.size() == 2:
				_args[key] = kv[1]
			else:
				_args[key] = "1"


func show_screen(screen_name: String, params: Dictionary = {}) -> void:
	get_tree().paused = false
	Audio.stop_engine()
	UI.clear_safe_roots()
	if current_screen != null:
		current_screen.queue_free()
		current_screen = null
	var s: Node = null
	match screen_name:
		"menu":
			s = MainMenu.new()
		"levels":
			s = LevelSelect.new()
		"choose_car":
			# Loaded by path so the screen also works before the editor rescans the class cache.
			var cc = load("res://scripts/screens/choose_car.gd").new()
			var lv := int(params.get("level", 10))
			cc.level_id = 0 if lv <= 0 else clampi(lv, 10, 12)
			s = cc
		"garage":
			s = Garage.new()
		"shop":
			s = Shop.new()
		"trophies":
			s = Trophies.new()
		"settings":
			s = Settings.new()
		"game":
			var g := Game.new()
			g.level_id = clampi(int(params.get("level", 1)), 1, 12)
			g.autopilot = bool(params.get("autopilot", false))
			g.nocull = bool(params.get("nocull", false))
			g.benchmark = bool(params.get("bench", false))
			s = g
		_:
			s = MainMenu.new()
	add_child(s)
	current_screen = s
	if screen_name == "game":
		Audio.play_music("music_theme")
	else:
		Audio.play_music("music_menu")
	_fade.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.25)


func _process(delta: float) -> void:
	# On phones the cutout can move from one side to the other (180° rotation) or the
	# system bars can appear/disappear without resizing the window, so poll the safe area.
	if OS.has_feature("mobile"):
		_safe_poll += delta
		if _safe_poll >= 0.4:
			_safe_poll = 0.0
			_update_safe_area()
	if _bench and not _bench_done:
		_bench_count += 1
		if _bench_count > _bench_skip:
			_bench_times.append(delta)
		if _bench_count >= _bench_skip + _bench_frames:
			_bench_done = true
			_report_benchmark()
			_quit_cleanly()


func _physics_process(delta: float) -> void:
	if _shot_path != "" and not _bench:
		_shot_count += 1
		if _shot_count >= _shot_frames:
			_capture_and_quit()
	if _trace and current_screen is Game:
		_trace_count += 1
		if _trace_count % 60 == 0:
			var g: Game = current_screen
			var vis_tiles: Array = []
			for tl in g.tiles:
				if tl.visible:
					vis_tiles.append(tl)
			var cam_x: float = g.camera.position.x
			var cam_y: float = g.camera.position.y
			var tdesc := ""
			for tl in vis_tiles:
				var tw: float = tl.texture.get_width() * tl.scale.x if tl.texture != null else 0.0
				tdesc += "[x=%.0f y=%.0f w=%.0f]" % [tl.position.x, tl.position.y, tw]
			print("TRACE t=%.1f x=%.1f y=%.1f spd=%.1f grounded=%s state=%s hp=%.0f kills=%d enemies=%d cash=%d cam=(%.0f,%.0f) tiles=%d %s" % [g.elapsed, g.player.global_position.x, g.player.global_position.y, g.player.speed, str(g.player.grounded), g.state, g.player.hp, g.kills, g.enemies.size(), g.cash_this_run, cam_x, cam_y, vis_tiles.size(), tdesc])


func _capture_and_quit() -> void:
	var path := _shot_path
	_shot_path = ""
	if _trace and current_screen is Game:
		var g: Game = current_screen
		var td := ""
		for tl in g.tiles:
			if tl.visible:
				var th: float = tl.texture.get_height() * tl.scale.y * 0.5 if tl.texture != null else 0.0
				td += "[x=%.0f y=%.0f top=%.0f]" % [tl.position.x, tl.position.y, tl.position.y - th]
		print("SHOTINFO player=(%.1f,%.1f) cam=(%.1f,%.1f) tiles=%s" % [g.player.global_position.x, g.player.global_position.y, g.camera.position.x, g.camera.position.y, td])
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(path)
		print("SHOT_SAVED ", path, " err=", err, " size=", img.get_size())
	else:
		print("SHOT_FAILED no image")
	_quit_cleanly()


func _report_benchmark() -> void:
	var n := _bench_times.size()
	if n == 0:
		print("BENCHMARK no frames")
		return
	var total := 0.0
	var worst := 0.0
	for t in _bench_times:
		total += t
		worst = maxf(worst, t)
	var avg_ms := total / float(n) * 1000.0
	var report := {
		"frames": n,
		"avg_ms": snappedf(avg_ms, 0.001),
		"avg_fps": snappedf(1000.0 / maxf(avg_ms, 0.001), 0.1),
		"worst_ms": snappedf(worst * 1000.0, 0.001),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects_drawn": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"physics_pairs": int(Performance.get_monitor(Performance.PHYSICS_2D_COLLISION_PAIRS)),
		"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"nocull": _args.has("nocull"),
		"level": int(_args.get("level", "1")),
		"physics_frames": Engine.get_physics_frames() - _bench_phys_start,
		"wall_ms": Time.get_ticks_msec() - _bench_start_ms,
		"engine_fps": snappedf(Engine.get_frames_per_second(), 0.1),
	}
	if current_screen is Game:
		var g: Game = current_screen
		report["player_x"] = snappedf(g.player.global_position.x, 0.1)
		report["player_y"] = snappedf(g.player.global_position.y, 0.1)
		report["player_speed"] = snappedf(g.player.speed, 0.1)
		report["grounded"] = g.player.grounded
		report["hp"] = snappedf(g.player.hp, 0.1)
		report["kills"] = g.kills
		report["cash"] = g.cash_this_run
		report["enemies"] = g.enemies.size()
		report["state"] = g.state
		report["finish_x"] = g.finish_x
		if g.is_race:
			report["racers_finished"] = g.racers_finished
	print("BENCHMARK ", JSON.stringify(report))
