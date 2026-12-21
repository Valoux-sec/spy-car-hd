class_name Game
extends Node2D
## Gameplay scene: builds the level from converted data and runs the action.

# max_speed values are the previous tuning scaled by 443.5 / 478 with the player's HCR Jeep top
# speed (stock 443.5 px/s); accel is the player's traction-limited launch (HCR_TRACTION_FWD).
const ENEMY_DEFS := {
	"Car_Bike1": {"sprite": "bike1", "wheel": "bike_wheel", "gun": "bike_gun1", "hp": 30.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": 844.0, "reward": 25, "shooter": false, "ram": 8.0, "hit_radius": 50.0},
	"Car_Bike2": {"sprite": "bike2", "wheel": "bike_wheel", "gun": "bike_gun2", "hp": 35.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": 844.0, "reward": 30, "shooter": false, "ram": 8.0, "hit_radius": 50.0},
	"Car_Lamborgini": {"sprite": "lambo", "wheel": "lambo_wheel", "gun": "lambo_gun", "hp": 60.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": 920.0, "reward": 45, "shooter": true, "ram": 12.0, "hit_radius": 75.0, "shoot_interval": 2.0, "bullet_damage": 8.0},
	"Car_MustangMK1": {"sprite": "mustang1", "wheel": "mustang_wheel", "gun": "mustang_gun", "hp": 70.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": 912.0, "reward": 50, "shooter": true, "ram": 12.0, "hit_radius": 80.0, "shoot_interval": 1.9, "bullet_damage": 9.0},
	"Car_MustangMK1a": {"sprite": "mustang1a", "wheel": "mustang_wheel", "gun": "mustang_gun", "hp": 70.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": 912.0, "reward": 50, "shooter": true, "ram": 12.0, "hit_radius": 80.0, "shoot_interval": 1.9, "bullet_damage": 9.0},
	"Car_MustangMK2": {"sprite": "mustang2", "wheel": "mustang_wheel", "gun": "mustang_gun", "hp": 85.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": 912.0, "reward": 60, "shooter": true, "ram": 14.0, "hit_radius": 80.0, "shoot_interval": 1.7, "bullet_damage": 10.0},
	"Car_Humvy": {"sprite": "humvy1", "wheel": "humvy_wheel", "gun": "humvy_gun1", "hp": 120.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": 1136.0, "reward": 80, "shooter": true, "ram": 16.0, "hit_radius": 88.0, "shoot_interval": 1.6, "bullet_damage": 12.0},
	"Car_Humvy2": {"sprite": "humvy2", "wheel": "humvy_wheel", "gun": "humvy_gun2", "hp": 140.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": 1136.0, "reward": 90, "shooter": true, "ram": 16.0, "hit_radius": 88.0, "shoot_interval": 1.5, "bullet_damage": 12.0},
	"Car_Police": {"sprite": "police", "wheel": "police_wheel", "gun": "police_gun", "hp": 80.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": 750.0, "reward": 55, "shooter": true, "ram": 12.0, "hit_radius": 75.0, "shoot_interval": 1.8, "bullet_damage": 9.0},
}
const PICKUP_TEX := {
	"st_Coin": "coin", "st_Money_1": "money1", "st_Money_2_left": "money2_left", "st_Money_2_right": "money2_right",
	"st_Money_2_old_left": "money1", "st_Money_2_old_right": "money1", "st_Money_3": "money3", "st_Repair": "repair",
}
const DECOR_TEX := {
	"finish_sign": "finish_sign", "decor1_01": "decor1", "decor_02": "decor2", "decor_03": "decor3",
	"sign_smokoko": "sign_smokoko", "sign_supercar": "sign_supercar",
	"bridge_01": "bridge1", "bridge_02": "bridge2", "bridge_03": "bridge3",
	"bar1": "bar1", "bar2": "bar2", "bar3": "bar3", "road1_1": "road1", "road1_2": "road2",
	"barel_01_01": "barel1a", "barel_01_02": "barel1b", "barel_02_01": "barel2a", "barel_02_02": "barel2b",
}
const RACER_PAINTS := ["spycar_red", "spycar_blue", "spycar_black", "spycar_pink", "spycar_super"]
# Original scrap parts (sc_* children of the car templates) that fly out when a car breaks.
const SCRAP_DEFS := {
	"Car_Bike1": [
		{"tex": "bike_part_01", "x": 6.7, "y": -0.3},
		{"tex": "bike_wheel", "x": 23.05, "y": 11.35},
		{"tex": "bike_head_01", "x": 5.45, "y": -18.55},
		{"tex": "bike_wheel", "x": -24.55, "y": 11.95, "s": 1.11},
		{"tex": "bike_part_05", "x": -23.75, "y": 4.9},
		{"tex": "bike_part_02", "x": -8.6, "y": -0.25},
	],
	"Car_Bike2": [
		{"tex": "mustang1_part_01", "x": 6.7, "y": -0.3},
		{"tex": "bike_wheel", "x": 23.05, "y": 11.35},
		{"tex": "bike_head_02", "x": 5.45, "y": -18.55},
		{"tex": "bike_wheel", "x": -24.55, "y": 11.95, "s": 1.11},
		{"tex": "bike_part_05", "x": -23.75, "y": 4.9},
		{"tex": "mustang1_part_02", "x": -8.6, "y": -0.25},
	],
	"Car_Lamborgini": [
		{"tex": "bike_part_02", "x": 6.0, "y": -0.85},
		{"tex": "bike_part_01", "x": -9.65, "y": -3.55},
		{"tex": "bike_part_01", "x": -22.4, "y": -6.25},
		{"tex": "lambo_weapon", "x": 11.4, "y": -20.7},
		{"tex": "lambo_wheel", "x": 32.65, "y": 11.55},
		{"tex": "lambo_wheel", "x": -37.85, "y": 11.0},
	],
	"Car_MustangMK1": [
		{"tex": "mustang1_part_01", "x": -31.7, "y": -7.05},
		{"tex": "mustang1_part_02", "x": -10.85, "y": -3.7},
		{"tex": "mustang1_part_01", "x": 20.75, "y": -7.25},
		{"tex": "mustang1_part_01", "x": 8.3, "y": 2.05},
		{"tex": "mustang1_part_03", "x": -51.1, "y": -21.65},
		{"tex": "mustang1_wheel", "x": 33.35, "y": 9.35},
		{"tex": "mustang1_wheel", "x": -34.0, "y": 9.1},
	],
	"Car_MustangMK1a": [
		{"tex": "mustang1_part_01", "x": -31.45, "y": -7.05},
		{"tex": "mustang1_part_02", "x": -10.6, "y": -3.7},
		{"tex": "mustang1_part_01", "x": 21.0, "y": -7.25},
		{"tex": "mustang1_part_01", "x": 8.55, "y": 2.05},
		{"tex": "mustang1_part_03", "x": -50.85, "y": -21.65},
		{"tex": "mustang1_wheel", "x": 33.6, "y": 9.35},
		{"tex": "mustang1_wheel", "x": -33.75, "y": 9.1},
	],
	"Car_MustangMK2": [
		{"tex": "mustang2_part_01", "x": 53.4, "y": 9.25},
		{"tex": "mustang2_part_02", "x": -1.65, "y": -2.65},
		{"tex": "mustang2_part_03", "x": -36.9, "y": -7.65},
		{"tex": "mustang2_wheel", "x": 32.2, "y": 9.85},
		{"tex": "mustang2_wheel", "x": -33.8, "y": 9.85},
	],
	"Car_Humvy2": [
		{"tex": "humvy_part_001", "x": -53.7, "y": -11.85},
		{"tex": "humvy_part_002", "x": -17.85, "y": -28.05},
		{"tex": "humvy_part_003", "x": 39.8, "y": -10.45},
		{"tex": "humvy_part_004", "x": 4.25, "y": 3.6},
		{"tex": "humvy_wheel", "x": 43.2, "y": 11.9},
	],
	"Car_Police": [
		{"tex": "police_part_03", "x": 1.9, "y": -18.1},
		{"tex": "police_wheel", "x": 34.6, "y": 12.1},
		{"tex": "police_wheel", "x": -28.1, "y": 12.1},
		{"tex": "police_part_01", "x": 23.2, "y": 1.1},
		{"tex": "police_part_02", "x": -20.7, "y": 2.0},
	],
}
# HD ground tiles are 2x the pixel size of the original tiles, so they are drawn at half
# the original scale to keep the level layout identical.
const GROUND_SCALE := 2.0
const GROUND_LOAD_RANGE := 3600.0
const GROUND_KEEP_RANGE := 4600.0
const GROUND_FORCE_RANGE := 2300.0
# HD decor, object and pickup textures are larger than the original art (see
# tools/prepare_assets.py), so they are drawn at reduced scale to keep the same size on screen.
const DECOR_TEX_SCALE := 2.0
const PROP_TEX_SCALE := 4.0
const PICKUP_TEX_SCALE := 6.0
# HD decor textures can be very large once decoded (a bridge is up to ~40 MB), so they
# load in the background near the camera and are freed once no sprite uses them any more.
# The display distance is the same as before: 2000 px around the camera. They are requested
# 3400 px ahead and kept until 2800 px behind, so the background decode is normally done
# well before the sprite is needed.
const DECOR_DRAW_RANGE := 2000.0
const DECOR_LOAD_RANGE := 3400.0
const DECOR_KEEP_RANGE := 2800.0
const DECOR_FORCE_RANGE := 2100.0
# Levels with a helicopter chase (see _update_heli).
const HELI_LEVELS := [3, 6, 9, 12]
# Dynamic crates, barrels and bonus boxes use the original gravity (11 m/s² = 264 px/s²) and
# wake up 600 px before the car reaches them (original livenUp2), so stacks stay intact
# until the player approaches, then fall and collide when their support is destroyed.
const PROP_GRAVITY := 264.0
const PROP_TERMINAL_SPEED := 900.0
const PROP_ACTIVATE_AHEAD := 600.0
const PROP_FUSE_AHEAD := 1000.0
const PROP_SIM_RANGE := 1900.0
const PROP_GROUND_FRICTION := 900.0
# Player / enemy physical contact: one damaging hit per contact, then the cars separate.
const CONTACT_COOLDOWN := 0.35
# Enemy car / enemy car contact: a pair stays in the same contact episode while the boxes
# touch or are within this gap (px); leaving it allows a new hit on the next touch.
const CAR_CONTACT_SLOP := 6.0
# Original gun targeting (Weapon._update): game.targets holds the destructible or explosive
# props, and the nearest one within 300 px ahead of the gun mount is aimed before enemy cars.
const AIM_PROP_RANGE := 300.0
# Streaming/culling refresh intervals and spatial bucket size for nearby pickups/props.
const STREAM_INTERVAL := 0.1
const CULL_INTERVAL := 0.08
const CULL_MOVE_STEP := 48.0
const BUCKET_SIZE := 256.0
# Original obstacle behaviour (Box2D, 24 px per metre).
# Static ramps: original Body_st triangles (local px, before scaleX/scaleY/rotation).
const RAMP_VERTS := {
	"it_Tramp1_static": [Vector2(-67.4, 35.4), Vector2(70.9, -33.9), Vector2(70.9, 34.4)],
	"it_Tramp2_static": [Vector2(-67.9, 35.1), Vector2(70.7, -35.4), Vector2(70.8, 36.3)],
	"it_Tramp3_static": [Vector2(-66.9, 35.4), Vector2(69.3, -32.8), Vector2(69.8, 34.9)],
	"it_tramp_7_static": [Vector2(-46.6, 23.9), Vector2(46.4, -21.2), Vector2(45.9, 22.1)],
	"it_tramp_2_static": [Vector2(-45.4, 23.9), Vector2(47.4, -20.6), Vector2(46.1, 22.9)],
}
# Original rings: two static 5 px circles at the top and bottom of the frame (no bonus).
const RING_POSTS := [Vector2(0.0, -71.0), Vector2(0.0, 69.5)]
const RING_POST_RADIUS := 5.0
# Original Impulse(x, y, radius, power): radius in px, 24 px = 1 m, damage = (|Ix| + |Iy|) × power.
const IMPULSE_RATIO := 24.0
const IMPULSE_PUSH_MAX := 900.0

var level_id := 1
var level_data: Dictionary = {}
var finish_x := 18000.0
var location_id := 1
var is_race := false
var state := "playing"
var autopilot := false
var nocull := false
var benchmark := false

var player: PlayerCar = null
var camera: Camera2D = null
var hud: GameHUD = null
var effects: EffectsLayer = null
var scenery: SceneryFX = null
var bg_layer: CanvasLayer = null
var bg_rect: TextureRect = null
var world: Node2D = null
var tiles: Array[Sprite2D] = []
var tile_infos: Array[Dictionary] = []
var _ground_widths: Array = []
var _ground_ext: Dictionary = {}
var _spawn_ground_pending := false
var decor_sprites: Array[Node2D] = []
var _decor_infos: Array[Dictionary] = []
var _decor_textures: Dictionary = {}
var _warm_requests: Dictionary = {}
var _warm_textures: Dictionary = {}
var pickups: Array[Dictionary] = []
var props: Array[Dictionary] = []
var enemies: Array = []
var _car_contacts: Dictionary = {}
var _fire_nodes: Array[Dictionary] = []
var _visible_pickups: Array[Dictionary] = []
var _pickup_buckets: Dictionary = {}
var _stream_timer := 0.0
var _cull_timer := 0.0
var _last_cull_x := -1.0e9
var _bg_size := Vector2.ZERO

var start_x := 0.0
var max_y := 1200.0
var elapsed := 0.0
var kills := 0
var cash_this_run := 0
var racers_finished := 0
var player_finished := false
# Original enemy spawn timers (seconds): a Car_Bike1 every 2 × randi(100..300) / 31 s
# (6.5–19.4 s) and a Car_Police first after 800 / 31 s (25.8 s), then every
# 2 × (400 + randi(0..299)) / 31 s (25.8–45.2 s).
var enemy_spawn_timer := 0.0
var police_spawn_timer := 0.0
var heli_spawned := false
var _t := 0.0
var _cam_shake := 0.0
var _bg_scroll := 0.0
var _rng := RandomNumberGenerator.new()
var _spawn_rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.seed = 12345 + level_id
	_spawn_rng.seed = 12345 + level_id
	enemy_spawn_timer = _next_enemy_spawn_delay()
	police_spawn_timer = 800.0 / 31.0
	level_data = GameData.get_level_data(level_id)
	if level_data.is_empty():
		# Missing or unusable level file: never crash, go back to the mission list.
		push_warning("Niveau %d introuvable ou invalide" % level_id)
		call_deferred("_abort_missing_level")
		return
	finish_x = float(level_data.get("finish_x", 18000.0))
	location_id = clampi(int(level_data.get("location", 1)), 1, 4)
	is_race = level_id >= 10
	_build_background()
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	_build_terrain()
	_build_tiles()
	_build_decor()
	_build_objects()
	_build_camera()
	_update_ground_textures(camera.position.x)
	_update_decor_textures(camera.position.x)
	_update_culling()
	_update_fires()
	_last_cull_x = camera.position.x
	_warm_runtime_assets()
	effects = EffectsLayer.new()
	effects.game = self
	add_child(effects)
	scenery = SceneryFX.new()
	scenery.location_id = location_id
	add_child(scenery)
	hud = GameHUD.new()
	add_child(hud)
	hud.setup(level_id, GameData.get_location_name(level_id), player.max_hp, player.max_nitro, player.rockets, is_race)
	hud.pause_pressed.connect(toggle_pause)
	hud.resume_pressed.connect(_resume)
	hud.restart_pressed.connect(_restart)
	hud.menu_pressed.connect(_to_menu)
	hud.next_pressed.connect(_next_level)
	hud.garage_pressed.connect(_to_garage)
	player.touch = hud.touch
	player.health_changed.connect(_on_player_health)
	player.nitro_changed.connect(_on_player_nitro)
	player.rockets_changed.connect(_on_player_rockets)
	player.cash_collected.connect(_on_player_cash)
	player.figure_score_changed.connect(_on_figure_score_changed)
	player.died.connect(_on_player_died)
	player.shot_fired.connect(_on_player_shot)
	player.rocket_fired.connect(_on_player_rocket)
	player.hit_taken.connect(_on_player_hit)
	Audio.start_engine()
	Audio.play_sfx("car_start", -4.0)
	if OS.is_debug_build():
		if OS.get_cmdline_user_args().has("--die"):
			call_deferred("_debug_die")
		if OS.get_cmdline_user_args().has("--pause"):
			call_deferred("toggle_pause")


func _abort_missing_level() -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("show_screen"):
		main.show_screen("levels")
	elif is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _warm_runtime_assets() -> void:
	# Textures and sounds that used to be decoded on the main thread at first use (first wreck,
	# first police car, helicopter, first shots and explosions). Asking the background loader
	# for them at level start moves that decode out of the gameplay frames.
	var paths := {}
	for type_name in ENEMY_DEFS:
		for part in SCRAP_DEFS.get(type_name, []):
			paths["res://assets/sprites/scraps/%s.png" % str(part.tex)] = true
	for type_name in ["Car_Bike1", "Car_Police"]:
		var def: Dictionary = ENEMY_DEFS[type_name]
		for key in ["sprite", "gun", "wheel"]:
			paths["res://assets/sprites/vehicles/%s.png" % str(def[key])] = true
		for stage_path in GameData.damage_stage_paths(str(def.sprite)):
			paths[stage_path] = true
	if level_id in HELI_LEVELS:
		paths["res://assets/sprites/vehicles/heli.png"] = true
		paths["res://assets/sprites/vehicles/heli_rotor.png"] = true
	for path in paths:
		_request_warm_texture(str(path))
	Audio.warm(["gun", "gun_heavy", "explosion", "big_explosion", "car_hit", "jump", "turbo", "rocket", "siren", "moto", "heli", "bonus", "finish", "failed", "medal", "trophy", "car_start"])


func _request_warm_texture(path: String) -> void:
	if _warm_requests.has(path) or _warm_textures.has(path) or ResourceLoader.has_cached(path):
		return
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		if ResourceLoader.load_threaded_request(path) == OK:
			_warm_requests[path] = true


func _poll_warm_textures() -> void:
	if _warm_requests.is_empty():
		return
	for key in _warm_requests.keys():
		var path := str(key)
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_warm_requests.erase(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_FAILED:
			var res: Resource = ResourceLoader.load_threaded_get(path)
			if res is Texture2D:
				_warm_textures[path] = res


func _claim_pending_load(path: String) -> void:
	var st := ResourceLoader.load_threaded_get_status(path)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_FAILED:
		ResourceLoader.load_threaded_get(path)


func _exit_tree() -> void:
	# Unclaimed ResourceLoader requests leak their LoadToken on exit in Godot 4.7.
	for info in tile_infos:
		if int(info.state) == 1:
			_claim_pending_load(str(info.path))
			info.state = 0
	for path in _decor_textures.keys():
		var ts: Dictionary = _decor_textures[path]
		if int(ts.state) == 1:
			_claim_pending_load(str(path))
			ts.state = 0
	for path in _warm_requests.keys():
		_claim_pending_load(str(path))
	_warm_requests.clear()
	_warm_textures.clear()


func _debug_die() -> void:
	if player != null:
		player.take_damage(99999.0)


func _num(d: Dictionary, key: String, def: float) -> float:
	var v: Variant = d.get(key, null)
	if v == null:
		return def
	return float(v)


# ------------------------------------------------------------------ build

func _build_background() -> void:
	bg_layer = CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	bg_rect = TextureRect.new()
	bg_rect.texture = UI.tex(GameData.LOCATION_BACKGROUNDS[location_id - 1])
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_layer.add_child(bg_rect)
	var vs := get_viewport_rect().size
	bg_rect.size = Vector2(vs.x * 1.18 + 190.0, vs.y * 1.18)
	bg_rect.position = Vector2(-vs.x * 0.09, -vs.y * 0.09)


func _build_terrain() -> void:
	var chunks := {}
	for g in level_data.get("ground", []):
		var t: String = str(g.get("type", ""))
		var x := _num(g, "x", 0.0)
		var y := _num(g, "y", 0.0)
		max_y = maxf(max_y, y)
		var key := int(floor(x / 4000.0))
		if not chunks.has(key):
			var nb := StaticBody2D.new()
			nb.collision_layer = 1
			nb.collision_mask = 0
			world.add_child(nb)
			chunks[key] = nb
		var body: StaticBody2D = chunks[key]
		var cs := CollisionShape2D.new()
		if t == "box":
			var shape := RectangleShape2D.new()
			shape.size = Vector2(_num(g, "width", 10.0) * 2.0, 10.0)
			cs.shape = shape
			cs.position = Vector2(x, y)
			cs.rotation = _num(g, "rotation", 0.0)
		elif t == "circle":
			var shape2 := CircleShape2D.new()
			shape2.radius = _num(g, "radius", 10.0)
			cs.shape = shape2
			cs.position = Vector2(x, y)
		else:
			continue
		body.add_child(cs)


func _build_tiles() -> void:
	var tiles_info: Dictionary = level_data.get("tiles", {})
	var count := int(tiles_info.get("count", 0))
	var sx := float(tiles_info.get("start_x", 0.0))
	var sy := float(tiles_info.get("start_y", 0.0))
	var sc := float(tiles_info.get("scale", 0.8))
	_load_ground_widths()
	# The map starts with a backward extension of the road (mirrored slice of the first tile)
	# so the ground never stops at the start of the level.
	var w1 := 1980.0
	if not _ground_widths.is_empty():
		w1 = float(_ground_widths[0])
	var ext_start_w := float(_ground_ext.get("start", 0.0))
	if ext_start_w > 0.0:
		var ew := ext_start_w * sc
		_add_ground_sprite("res://assets/ground/lvl_%d/0.webp" % level_id, sx - w1 * sc * 0.5 + 1.0 - ew * 0.5, sy, sc)
	var x := sx
	var last_x := sx
	var last_w := w1
	for i in range(1, count + 1):
		var orig_w := 1980.0
		if i <= _ground_widths.size():
			orig_w = float(_ground_widths[i - 1])
		var tile_x := x
		x += orig_w * sc - 1.0
		last_x = tile_x
		last_w = orig_w
		_add_ground_sprite("res://assets/ground/lvl_%d/%d.webp" % [level_id, i], tile_x, sy, sc)
	# Some finishes are close to the last tile edge: extend the road forward as well.
	var ext_end_w := float(_ground_ext.get("end", 0.0))
	if ext_end_w > 0.0:
		var ew2 := ext_end_w * sc
		_add_ground_sprite("res://assets/ground/lvl_%d/end.webp" % level_id, last_x + last_w * sc * 0.5 - 1.0 + ew2 * 0.5, sy, sc)


func _add_ground_sprite(path: String, px: float, py: float, sc: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var s := Sprite2D.new()
	s.centered = true
	s.scale = Vector2(sc / GROUND_SCALE, sc / GROUND_SCALE)
	s.position = Vector2(px, py)
	s.z_index = -5
	world.add_child(s)
	tiles.append(s)
	tile_infos.append({"sprite": s, "path": path, "state": 0})


func _load_ground_widths() -> void:
	_ground_widths = []
	_ground_ext = {}
	var path := "res://assets/ground/sizes.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		var pd := parsed as Dictionary
		var rows: Variant = pd.get(str(level_id), [])
		if rows is Array:
			_ground_widths = rows
		var exts: Variant = pd.get("ext", {})
		if exts is Dictionary:
			var e: Variant = (exts as Dictionary).get(str(level_id), {})
			if e is Dictionary:
				_ground_ext = e


func _update_ground_textures(cam_x: float) -> void:
	# Ground tiles are big HD textures, so they load in the background near the camera and
	# are released once far behind to keep memory low on phones.
	if tile_infos.is_empty():
		return
	for info in tile_infos:
		var spr: Sprite2D = info.sprite
		var state := int(info.state)
		var d := absf(spr.position.x - cam_x)
		if (state == 2 or state == 3) and d > GROUND_KEEP_RANGE:
			# Far away: release the texture, or forget a failed load so it can retry later.
			spr.texture = null
			info.state = 0
		if int(info.state) == 0 and d < GROUND_LOAD_RANGE:
			if ResourceLoader.load_threaded_request(info.path, "", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
				info.state = 1
	for info in tile_infos:
		if int(info.state) != 1:
			continue
		var path: String = info.path
		var spr2: Sprite2D = info.sprite
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var tex: Texture2D = ResourceLoader.load_threaded_get(path)
			if tex != null:
				spr2.texture = tex
				info.state = 2
			else:
				info.state = 3
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if st == ResourceLoader.THREAD_LOAD_FAILED:
				ResourceLoader.load_threaded_get(path)
			info.state = 3
		elif absf(spr2.position.x - cam_x) < GROUND_FORCE_RANGE:
			# About to be visible: wait for the decode rather than leave a hole in the ground.
			var tex2: Texture2D = ResourceLoader.load_threaded_get(path)
			if tex2 != null:
				spr2.texture = tex2
				info.state = 2
			else:
				info.state = 3


func _update_decor_textures(cam_x: float) -> void:
	# Decor sprites that share a texture (bridge1, bridge3...) also share one loaded copy.
	# That copy is freed only when the last sprite using it is more than DECOR_KEEP_RANGE
	# behind the camera or more than DECOR_LOAD_RANGE ahead, so no visible sprite ever loses
	# its texture, the preload ahead is not thrown away, and memory stays low on phones.
	if _decor_infos.is_empty():
		return
	for info in _decor_infos:
		if not bool(info.attached):
			continue
		var spr: Sprite2D = info.sprite
		var ahead := spr.position.x - cam_x
		if ahead <= DECOR_LOAD_RANGE and ahead >= -DECOR_KEEP_RANGE:
			continue
		var ts: Dictionary = _decor_textures[info.path]
		spr.texture = null
		info.attached = false
		ts.refs = int(ts.refs) - 1
		if int(ts.refs) <= 0:
			ts.refs = 0
			ts.tex = null
			ts.state = 0
	# Paths needed near the camera, with the distance of the closest waiting sprite.
	var needed := {}
	for info in _decor_infos:
		if bool(info.attached):
			continue
		var ahead: float = float(info.sprite.position.x) - cam_x
		if ahead > DECOR_LOAD_RANGE or ahead < -DECOR_KEEP_RANGE:
			continue
		var d := absf(ahead)
		var path_a: String = info.path
		var ts2: Dictionary = _decor_textures[path_a]
		if int(ts2.state) == 0:
			if ResourceLoader.load_threaded_request(path_a, "", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
				ts2.state = 1
			else:
				ts2.state = 3
		elif int(ts2.state) == 2:
			# Another sprite already holds this texture: reuse the loaded copy.
			info.sprite.texture = ts2.tex
			info.attached = true
			ts2.refs = int(ts2.refs) + 1
			continue
		if int(ts2.state) == 1 or int(ts2.state) == 3:
			needed[path_a] = minf(float(needed.get(path_a, INF)), d)
	for path_b in _decor_textures:
		var ts3: Dictionary = _decor_textures[path_b]
		if int(ts3.state) == 3 and not needed.has(path_b):
			# Failed texture with no sprite around: allow another try later.
			ts3.state = 0
	# Poll every pending load, including the ones the camera has already passed: their
	# decoded image is dropped as soon as it arrives instead of staying in memory.
	for path_c in _decor_textures:
		var ts4: Dictionary = _decor_textures[path_c]
		if int(ts4.state) != 1:
			continue
		var wanted: bool = needed.has(path_c)
		var near_visible := wanted and float(needed[path_c]) < DECOR_FORCE_RANGE
		var st := ResourceLoader.load_threaded_get_status(path_c)
		var tex: Texture2D = null
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			tex = ResourceLoader.load_threaded_get(path_c)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if st == ResourceLoader.THREAD_LOAD_FAILED:
				ResourceLoader.load_threaded_get(path_c)
			ts4.state = 3
			continue
		elif near_visible:
			# About to be visible: wait for the decode rather than leave a hole in the decor.
			tex = ResourceLoader.load_threaded_get(path_c)
		if tex == null:
			if st == ResourceLoader.THREAD_LOAD_LOADED or near_visible:
				ts4.state = 3
			continue
		if not wanted:
			# Camera moved away before the load ended: release the image right away.
			ts4.tex = null
			ts4.refs = 0
			ts4.state = 0
			continue
		ts4.tex = tex
		ts4.state = 2
		for info in _decor_infos:
			if info.path == path_c and not bool(info.attached):
				var ahead: float = float(info.sprite.position.x) - cam_x
				if ahead <= DECOR_LOAD_RANGE and ahead >= -DECOR_KEEP_RANGE:
					info.sprite.texture = tex
					info.attached = true
					ts4.refs = int(ts4.refs) + 1


func _build_decor() -> void:
	# Original draw order (Phaser zIndex, small = behind): decor, low decor2 (decor_02,
	# decor_03, road1_2) behind the cars (z 210+); bridges, bars, foreground barrels,
	# water, bridge parts and the raised road1_1 in front of them (z 100300/100450).
	for arr_key in ["decor", "decor2"]:
		for d in level_data.get(arr_key, []):
			var t: String = str(d.get("type", ""))
			var x := _num(d, "x", 0.0)
			var y := _num(d, "y", 0.0)
			var rot := _num(d, "rotation", 0.0)
			if t == "water":
				_add_water(x, y, _num(d, "width", 400.0), _num(d, "height", 54.0))
				continue
			var tex_name := ""
			if DECOR_TEX.has(t):
				tex_name = DECOR_TEX[t]
			elif t.begins_with("maps/ground/lvl_5/bridge_part_"):
				tex_name = t.get_file()
			if tex_name == "":
				continue
			var sx := _num(d, "scaleX", 1.0)
			var sy := _num(d, "scaleY", 1.0)
			var z := -3
			if arr_key == "decor":
				z = -2 if t == "finish_sign" else -3
			elif t == "road1_1":
				z = 5
			elif not (t in ["decor_02", "decor_03", "road1_2"]):
				z = 4
			_add_decor_sprite(tex_name, x, y, rot, sx, sy, z)


func _add_decor_sprite(tex_name: String, x: float, y: float, rot: float, sx: float, sy: float, z: int) -> void:
	var path := "res://assets/sprites/decor/%s.webp" % tex_name
	if not ResourceLoader.exists(path):
		return
	var s := Sprite2D.new()
	s.position = Vector2(x, y)
	s.rotation = rot
	s.scale = Vector2(sx, sy) / DECOR_TEX_SCALE
	s.z_index = z
	world.add_child(s)
	decor_sprites.append(s)
	if not _decor_textures.has(path):
		_decor_textures[path] = {"state": 0, "tex": null, "refs": 0}
	_decor_infos.append({"sprite": s, "path": path, "attached": false})


func _add_water(x: float, y: float, w: float, h: float) -> void:
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(-w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5), Vector2(w * 0.5, h * 0.5), Vector2(-w * 0.5, h * 0.5)])
	poly.position = Vector2(x, y)
	poly.color = Color(0.1, 0.42, 0.85, 0.5)
	poly.z_index = 4
	world.add_child(poly)
	decor_sprites.append(poly)
	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([Vector2(-w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5 + 5.0), Vector2(-w * 0.5, -h * 0.5 + 5.0)])
	top.position = Vector2(x, y)
	top.color = Color(0.55, 0.85, 1.0, 0.65)
	top.z_index = 4
	world.add_child(top)
	decor_sprites.append(top)


func _build_objects() -> void:
	var objects: Array = level_data.get("objects", [])
	var start_pos := Vector2(90, 292)
	var start_found := false
	var racer_objs: Array = []
	for o in objects:
		var t: String = str(o.get("type", ""))
		if t == "Car_SpyCar" or t == "Car_SpyCar1":
			if not start_found:
				start_found = true
				start_pos = Vector2(_num(o, "x", 90.0), _num(o, "y", 292.0))
			elif is_race:
				racer_objs.append({"x": _num(o, "x", 0.0), "y": _num(o, "y", 0.0), "w": _num(o, "width", 0.0)})
	# Player first so enemies can reference it
	player = PlayerCar.new()
	player.autopilot = autopilot
	player.race_vehicle = is_race
	world.add_child(player)
	player.place_on_ground(start_pos)
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--nearfinish"):
		player.place_on_ground(Vector2(finish_x - 150.0, 300.0))
	# Collision shapes are not in the physics space yet during _ready, so the ground
	# raycast can miss: snap the player onto the road on the first physics tick instead.
	_spawn_ground_pending = not player.grounded
	player.z_index = 3
	start_x = player.position.x
	if benchmark:
		player.max_hp = 99999.0
		player.hp = 99999.0
	# World objects
	for o in objects:
		var t: String = str(o.get("type", ""))
		if t == "Car_SpyCar" or t == "Car_SpyCar1":
			continue
		var x := _num(o, "x", 0.0)
		var y := _num(o, "y", 0.0)
		var rot := _num(o, "rotation", 0.0)
		var w := _num(o, "width", 0.0)
		var h := _num(o, "height", 0.0)
		if PICKUP_TEX.has(t):
			if x < -300.0 or x > finish_x + 250.0:
				continue
			_add_pickup(t, Vector2(x, y), w, h)
		elif t == "ac_Fire" or t == "ac_Burning" or t == "ac_BurningGreen" or t == "Spray_mc":
			_add_fire(t, Vector2(x, y), w, h)
		elif ENEMY_DEFS.has(t):
			_spawn_enemy(t, Vector2(x, y), w)
		else:
			var def := _prop_def(t)
			if not def.is_empty():
				if x < -300.0 or x > finish_x + 400.0:
					continue
				_add_prop(t, def, Vector2(x, y), rot, w, h, _num(o, "scaleX", 1.0), _num(o, "scaleY", 1.0))
	# Racers for race levels
	if is_race:
		racer_objs.sort_custom(func(a, b): return float(a.x) < float(b.x))
		var count := 0
		for r in racer_objs:
			if float(r.x) < start_x + 250.0:
				continue
			_spawn_racer(Vector2(float(r.x), float(r.y)), float(r.w), count)
			count += 1


func _build_camera() -> void:
	camera = Camera2D.new()
	add_child(camera)
	camera.position = player.position + Vector2(0, -60)
	camera.zoom = Vector2(1.5, 1.5)
	camera.position_smoothing_enabled = true
	# Original camera catches up in about 6 frames (~0.1 s).
	camera.position_smoothing_speed = 10.0
	camera.limit_left = -400
	camera.limit_right = int(finish_x + 900.0)
	camera.limit_top = -1500
	camera.limit_bottom = int(max_y + 700.0)
	camera.make_current()


# ------------------------------------------------------------------ objects

func _prop_def(t: String) -> Dictionary:
	match t:
		# Original barrels and other props with no Health_* child are indestructible.
		"it_Barrel", "it_Barrel3":
			return {"kind": "barrel", "tex": "barrel1", "radius": 30.0, "dynamic": true}
		"it_Barrel2":
			return {"kind": "barrel", "tex": "barrel2", "radius": 30.0, "dynamic": true}
		# Original crate health: sum of the Health_* children of each object.
		"it_BOX":
			return {"kind": "crate", "tex": "box1", "radius": 30.0, "hp": 25.0, "reward": 10, "dynamic": true}
		"it_box_05":
			return {"kind": "crate", "tex": "box1", "radius": 30.0, "hp": 10.0, "reward": 10, "dynamic": true}
		"it_box_07":
			return {"kind": "crate", "tex": "box2", "radius": 30.0, "hp": 50.0, "reward": 12, "dynamic": true}
		"it_BOX2":
			return {"kind": "crate", "tex": "box2", "radius": 30.0, "dynamic": true}
		"it_Brick":
			return {"kind": "crate", "tex": "brick", "radius": 28.0, "hp": 15.0, "reward": 8, "dynamic": true}
		"it_Brick_02":
			return {"kind": "crate", "tex": "brick", "radius": 28.0, "hp": 20.0, "reward": 8, "dynamic": true}
		"it_Suitcase_01":
			return {"kind": "crate", "tex": "suitcase", "radius": 28.0, "hp": 17.0, "reward": 10, "dynamic": true}
		"it_Suitcase_03", "it_case_07":
			return {"kind": "crate", "tex": "suitcase", "radius": 28.0, "hp": 20.0, "reward": 10, "dynamic": true}
		"it_desk01", "it_desk05":
			return {"kind": "crate", "tex": "desk", "radius": 32.0, "dynamic": true}
		"it_BonusBoxEngine":
			return {"kind": "bonus", "tex": "bonusbox", "radius": 34.0, "hp": 25.0, "dynamic": true}
		"it_BonusBoxCrystal", "it_BonusCogwheelBox":
			return {"kind": "bonus", "tex": "bonusbox", "radius": 34.0, "hp": 1000.0, "dynamic": true}
		"it_1lok_wheal", "it_1lok_wheal2", "it_lok1_wheal2", "it_lok1_wheel", "wheel03", "Wheel04":
			return {"kind": "wheel", "tex": "bigwheel", "radius": 30.0, "dynamic": true}
		"it_spickeball01":
			return {"kind": "spike", "tex": "spikeball1", "radius": 11.0, "dynamic": true}
		"it_spickeball02":
			return {"kind": "spike", "tex": "spikeball2", "radius": 15.2, "dynamic": true}
		# Original it_aviaBomb: BlackSmoke_mk, explodes on its first contact (Impulse 100, 5).
		"it_aviaBomb":
			return {"kind": "bomb", "tex": "aviabomb", "radius": 18.0, "blast": 100.0, "power": 5.0, "dynamic": true}
		# Original grenades: Timer_mk width 11 or 13 -> 1 s or 3 s after waking (Impulse 100, 20).
		"it_granade01":
			return {"kind": "grenade", "tex": "grenade1", "radius": 13.0, "blast": 100.0, "power": 20.0, "fuse": 1.0, "dynamic": true}
		"it_granade02":
			return {"kind": "grenade", "tex": "grenade2", "radius": 13.0, "blast": 100.0, "power": 20.0, "fuse": 3.0, "dynamic": true}
		# Original rings: static frames with no bonus and no damage.
		"it_Ring_Fire":
			return {"kind": "ring", "tex": "ring", "tint": Color(1.0, 0.45, 0.2)}
		"it_Ring_blue":
			return {"kind": "ring", "tex": "ring", "tint": Color(0.35, 0.85, 1.0)}
		"it_Ring_red":
			return {"kind": "ring", "tex": "ring", "tint": Color(1.0, 0.35, 0.6)}
		"it_Ice":
			return {"kind": "ice", "tex": "ice", "radius": 0.0}
		"it_BALKABIG":
			return {"kind": "static", "tex": "beam", "radius": 0.0}
		"it_Static_Beam_05":
			return {"kind": "static", "tex": "beam5", "path": "res://assets/sprites/decor/beam5.webp", "radius": 0.0}
		"it_bridge_part":
			return {"kind": "static", "tex": "bridge_part_1", "path": "res://assets/sprites/decor/bridge_part_1.webp", "radius": 0.0}
		# Original trampolines are static Body_st triangles: ramps with no bounce.
		"it_Tramp1_static", "it_tramp_2_static":
			return {"kind": "ramp", "tex": "tramp1", "radius": 0.0}
		"it_Tramp2_static", "it_Tramp3_static", "it_tramp_7_static":
			return {"kind": "ramp", "tex": "tramp2", "radius": 0.0}
		# Original it_trampBox_* are plain indestructible boxes (box_02 costume).
		"it_trampBox_03", "it_trampBox_07", "it_trampBoxBig_07":
			return {"kind": "crate", "tex": "box2", "radius": 30.0, "dynamic": true}
		"it_trampBoxBig_07_static":
			return {"kind": "static", "tex": "box2", "radius": 0.0}
		"ac_Fire":
			# Original fire: kindle() costs 0.5 per frame and refreshes a 0.3 s burn of 0.05 per ms
			# (about 80 dps in contact, 15 more after leaving); applied here every 0.55 s.
			return {"kind": "fire", "radius": 42.0, "damage": 40.0}
		"ac_Burning", "ac_BurningGreen", "Spray_mc":
			return {"kind": "smoke", "radius": 0.0}
	return {}


func _add_pickup(type_name: String, pos: Vector2, w: float, h: float) -> void:
	var tex_name: String = PICKUP_TEX[type_name]
	var tex: Texture2D = UI.tex("res://assets/sprites/pickups/%s.webp" % tex_name)
	if tex == null:
		return
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	if w > 0.0 and h > 0.0:
		s.scale = Vector2(w / float(tex.get_width()), h / float(tex.get_height()))
	else:
		s.scale = Vector2.ONE / PICKUP_TEX_SCALE
	s.z_index = 1
	world.add_child(s)
	var p := {"type": type_name, "pos": pos, "sprite": s, "collected": false, "phase": _rng.randf() * TAU, "base_y": pos.y}
	pickups.append(p)
	var b := int(floor(pos.x / BUCKET_SIZE))
	if not _pickup_buckets.has(b):
		_pickup_buckets[b] = []
	_pickup_buckets[b].append(p)


func _add_prop(type_name: String, def: Dictionary, pos: Vector2, rot: float, w: float, h: float, sx: float = 1.0, sy: float = 1.0) -> void:
	var kind: String = def.kind
	# Original level loader: every it_aviaBomb is forced to 40 x 75 px, whatever its exported
	# bounding box (the art is stretched to that size; the Box2D fixtures stay a 25 px circle
	# plus a 10 x 44 px tail).
	if type_name == "it_aviaBomb":
		w = 40.0
		h = 75.0
	var s: Sprite2D = null
	if def.has("tex"):
		var tex_path: String = str(def.get("path", "res://assets/sprites/props/%s.webp" % def.tex))
		var tex: Texture2D = UI.tex(tex_path)
		if tex != null:
			s = Sprite2D.new()
			s.texture = tex
			s.position = pos
			s.rotation = rot
			if w > 0.0 and h > 0.0:
				s.scale = Vector2(w / float(tex.get_width()), h / float(tex.get_height()))
			else:
				var tex_scale := DECOR_TEX_SCALE if tex_path.begins_with("res://assets/sprites/decor/") else PROP_TEX_SCALE
				s.scale = Vector2.ONE / tex_scale
			if def.has("tint"):
				s.modulate = def.tint
			s.z_index = 0
			world.add_child(s)
	var radius_val := float(def.get("radius", 30.0))
	if kind == "ice":
		radius_val = maxf(60.0, maxf(w, h) * 0.5)
	# Original PhysicsDecor bodies: barrels, crates, bonus boxes, loose wheels, spike balls,
	# aviation bombs and grenades are dynamic (Box2D Rect_bd/Circle_bd), the other props
	# (ramps, rings, beams, ice...) are static.
	var dynamic := bool(def.get("dynamic", false))
	# Exported width/height are already the world AABB of the sprite: use them directly
	# instead of rotating them a second time.
	var half := Vector2(radius_val, radius_val) * 0.85
	if w > 0.0 and h > 0.0:
		half = Vector2(clampf(w * 0.5, 6.0, 120.0), clampf(h * 0.5, 6.0, 120.0))
	var mass := 0.05
	if kind == "spike":
		# Original Circle_bd: radius 11 / 15.2 px x |scaleX|, density 1.
		var spike_r := radius_val * absf(sx)
		half = Vector2(spike_r, spike_r)
		mass = maxf(PI * spike_r * spike_r / (IMPULSE_RATIO * IMPULSE_RATIO), 0.05)
	elif kind == "bomb":
		# Original fixtures: Circle_bd r=12.5 at (0.35, -0.5) + Rect_bd 10 x 44 at (-0.4, -27.4).
		half = Vector2(13.0, 31.0)
		mass = maxf((half.x * 2.0 / IMPULSE_RATIO) * (half.y * 2.0 / IMPULSE_RATIO), 0.05)
	elif kind == "wheel":
		mass = maxf(PI * half.x * half.x / (IMPULSE_RATIO * IMPULSE_RATIO), 0.05)
	else:
		mass = maxf((half.x * 2.0 / IMPULSE_RATIO) * (half.y * 2.0 / IMPULSE_RATIO), 0.05)
	var p := {
		"type": type_name, "kind": kind, "pos": pos, "sprite": s, "alive": true,
		"hp": float(def.get("hp", 0.0)), "radius": radius_val,
		"reward": int(def.get("reward", 0)), "damage": float(def.get("damage", 0.0)),
		"blast": float(def.get("blast", 0.0)), "boost": float(def.get("boost", 0.0)),
		"power": float(def.get("power", 0.0)), "fuse": float(def.get("fuse", 0.0)), "fuse_left": -1.0,
		"mass": mass, "contact_dmg": 0.55 / IMPULSE_RATIO * mass / (1.0 + mass), "width": w,
		"cooldown": 0.0, "hit_cd": 0.0, "enemy_cd": 0.0, "dynamic": dynamic, "active": false, "player_touch": false,
		"half": half, "vel": Vector2.ZERO,
	}
	if kind == "ramp":
		_add_ramp_collision(p, type_name, pos, rot, sx, sy)
	elif kind == "ring":
		var posts: Array = []
		for rp in RING_POSTS:
			posts.append(pos + (rp as Vector2).rotated(rot))
		p["posts"] = posts
	elif type_name == "it_trampBoxBig_07_static":
		_add_tramp_box_static(p, pos, rot)
	props.append(p)


func _add_ramp_collision(p: Dictionary, type_name: String, pos: Vector2, rot: float, sx: float, sy: float) -> void:
	# Original static Body_st triangle: the car drives up the slope and leaves the top, with
	# no bounce. scaleX < 0 mirrors the ramp (original: vertices x flipped, body angle + PI).
	var local: Array = RAMP_VERTS.get(type_name, [])
	if local.size() < 3:
		return
	var pts := PackedVector2Array()
	for v in local:
		var lv: Vector2 = v
		if sx < 0.0:
			lv = Vector2(lv.x * absf(sx), -lv.y * sy)
		else:
			lv = Vector2(lv.x * sx, lv.y * sy)
		pts.append(pos + lv.rotated(rot))
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := ConvexPolygonShape2D.new()
	shape.set_point_cloud(pts)
	cs.shape = shape
	body.add_child(cs)
	world.add_child(body)
	p["ramp_body"] = body
	p["ramp_pts"] = pts


func _add_tramp_box_static(p: Dictionary, pos: Vector2, rot: float) -> void:
	# Original it_trampBoxBig_07_static: Rect_st 65.8 x 43 px (half 32.9 x 21.5) at (-0.9, 0.1).
	# The dynamic trampBox stacks rest on this base and the cars collide with it.
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(65.8, 43.0)
	cs.shape = shape
	body.add_child(cs)
	body.position = pos + Vector2(-0.9, 0.1).rotated(rot)
	body.rotation = rot
	world.add_child(body)
	p["static_body"] = body


func _add_fire(type_name: String, pos: Vector2, w: float, h: float) -> void:
	var kind := "fire" if type_name == "ac_Fire" else "smoke"
	_fire_nodes.append({"type": type_name, "kind": kind, "pos": pos, "w": w, "h": h, "node": null, "green": type_name == "ac_BurningGreen"})


func _spawn_enemy(type_name: String, pos: Vector2, _obj_w: float) -> EnemyCar:
	var def: Dictionary = ENEMY_DEFS[type_name]
	var sprite_name := str(def.sprite)
	var body_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/%s.png" % sprite_name)
	var gun_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/%s.png" % def.gun)
	var wheel_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/%s.png" % def.wheel)
	# Original: every car body is drawn at the same scale (scale 0.79 of the source art), so
	# enemies have the same size as the player car. The level 'width' field is not a visual
	# size: using it made enemies 15-50% bigger than the player.
	var scale_factor := 1.0
	var damage_texs := GameData.damage_stage_textures(sprite_name)
	var e := EnemyCar.new()
	e.game_ref = self
	e.player_ref = player
	world.add_child(e)
	e.setup(type_name, def, body_tex, gun_tex, wheel_tex, scale_factor, damage_texs)
	e.place_on_ground(pos)
	e.destroyed.connect(_on_enemy_destroyed)
	e.shot_fired.connect(_on_enemy_shot)
	e.z_index = 2
	enemies.append(e)
	if type_name.begins_with("Car_Bike"):
		Audio.play_sfx("moto", -18.0, randf_range(0.92, 1.08))
	return e


func _spawn_racer(pos: Vector2, _obj_w: float, index: int) -> void:
	# Original race wheel speeds (levels 10-12), converted to px/s for the Spy Car wheels and
	# scaled by 443.5 / 230 with the HCR Jeep top speed (stock 443.5 px/s): 316.4 / 455 /
	# 262.6, with the player's launch (traction limit 135.4 px/s²). Measured in headless runs:
	# racers finish level 10 in 112-120 s, level 11 in 76.3-81.8 s, level 12 in 133 s or more;
	# a clean stock player (443.5 px/s, 0-to-top in 3.3 s) needs 82 / 78 / 81 s on the flat,
	# so levels 10 and 12 are easy wins while race 11 is lost stock (77.8 s flat vs 76.3 s)
	# and won with engine level 1 (top 496.7 px/s, 69.9 s flat).
	var racer_speed := 316.4 if level_id <= 10 else (455.0 if level_id == 11 else 262.6)
	var def := {"hp": 100.0, "accel": CarBase.HCR_TRACTION_FWD, "max_speed": racer_speed, "reward": 0, "shooter": false, "ram": 0.0, "hit_radius": 75.0}
	var paint_name: String = RACER_PAINTS[index % RACER_PAINTS.size()]
	var body_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/%s.png" % paint_name)
	var gun_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/spycar_gun1.png")
	var wheel_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/spycar_wheel.png")
	var scale_factor := 1.0
	var e := EnemyCar.new()
	e.game_ref = self
	e.player_ref = player
	e.is_racer = true
	world.add_child(e)
	e.setup("Racer", def, body_tex, gun_tex, wheel_tex, scale_factor)
	e.place_on_ground(pos)
	e.destroyed.connect(_on_enemy_destroyed)
	e.z_index = 2
	enemies.append(e)


# ------------------------------------------------------------------ loop

func _physics_process(delta: float) -> void:
	if state != "playing" or player == null:
		return
	if _spawn_ground_pending:
		_spawn_ground_pending = false
		# Short ray: only the road just below the spawn point (skip high platforms above it).
		player.place_on_ground(player.position)
		if camera != null:
			camera.position = player.global_position + Vector2(0, -60)
			camera.reset_smoothing()
	elapsed += delta
	_update_pickups()
	_update_props(delta)
	_update_enemies()
	_update_spawning(delta)
	_update_heli()
	if player.dead:
		return
	if player.global_position.x >= finish_x and not player_finished:
		player_finished = true
		_win()


func _process(delta: float) -> void:
	if player == null:
		return
	_poll_warm_textures()
	_t += delta
	_update_camera(delta)
	# Texture streaming and culling do not need to run every frame: throttle them and
	# refresh immediately when the camera has moved far enough.
	_stream_timer += delta
	if _stream_timer >= STREAM_INTERVAL:
		_stream_timer = 0.0
		_update_ground_textures(camera.position.x)
		_update_decor_textures(camera.position.x)
	_cull_timer += delta
	if _cull_timer >= CULL_INTERVAL or absf(camera.position.x - _last_cull_x) >= CULL_MOVE_STEP:
		_cull_timer = 0.0
		_last_cull_x = camera.position.x
		_update_culling()
		_update_fires()
	_update_pickup_visuals()
	if hud != null and state == "playing":
		var ratio := (player.global_position.x - start_x) / maxf(finish_x - start_x, 1.0)
		hud.set_progress(ratio)


func _update_camera(delta: float) -> void:
	if camera == null or player == null:
		return
	# Original camera looks ahead by 10 × vx (m/s) = 0.417 s of travel.
	var look := clampf(player.speed * 0.4167, -120.0, 220.0)
	camera.position = player.global_position + Vector2(look, -60.0)
	if _cam_shake > 0.0:
		_cam_shake = move_toward(_cam_shake, 0.0, 34.0 * delta)
		camera.offset = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * _cam_shake
	elif camera.offset != Vector2.ZERO:
		camera.offset = Vector2.ZERO
	var vs := get_viewport_rect().size
	var scroll := clampf((camera.position.x - start_x) * 0.02, 0.0, 160.0)
	if is_equal_approx(scroll, _bg_scroll) and vs.is_equal_approx(_bg_size):
		return
	_bg_scroll = scroll
	_bg_size = vs
	# The background shifts left with the camera, so it must also grow by _bg_scroll
	# to keep its right edge past the right side of the screen at any aspect ratio.
	bg_rect.size = Vector2(vs.x * 1.18 + _bg_scroll, vs.y * 1.18)
	bg_rect.position = Vector2(-vs.x * 0.09 - _bg_scroll, -vs.y * 0.09)


func _update_culling() -> void:
	_visible_pickups.clear()
	if nocull:
		for p in pickups:
			if not bool(p.collected):
				_visible_pickups.append(p)
		return
	var cam_x := camera.position.x
	for t in tiles:
		# Matches GROUND_FORCE_RANGE: any visible tile has its texture loaded in the same frame.
		var tv := absf(t.position.x - cam_x) < GROUND_FORCE_RANGE
		if t.visible != tv:
			t.visible = tv
	for d in decor_sprites:
		var dv := absf(d.position.x - cam_x) < DECOR_DRAW_RANGE
		if d.visible != dv:
			d.visible = dv
	for p in pickups:
		if bool(p.collected):
			continue
		var s: Sprite2D = p.sprite
		var pv := absf(float(p.pos.x) - cam_x) < 1300.0
		if s.visible != pv:
			s.visible = pv
		if pv:
			_visible_pickups.append(p)
	for p in props:
		if bool(p.alive) and p.sprite != null:
			var s2: Sprite2D = p.sprite
			var prv := absf(float(p.pos.x) - cam_x) < 1400.0
			if s2.visible != prv:
				s2.visible = prv


func _update_pickup_visuals() -> void:
	var cam_x := camera.position.x
	var half_w := get_viewport_rect().size.x * 0.5 / camera.zoom.x + 240.0
	for p in _visible_pickups:
		if bool(p.collected):
			continue
		if absf(float(p.pos.x) - cam_x) > half_w:
			continue
		var s: Sprite2D = p.sprite
		s.position.y = float(p.base_y) + sin(_t * 3.2 + float(p.phase)) * 5.0
		s.rotation = sin(_t * 2.0 + float(p.phase)) * 0.08


func _update_fires() -> void:
	# Called from the throttled cull pass, not every frame: only touch a particle node when
	# its state really changes.
	var cam_x := camera.position.x
	for f in _fire_nodes:
		var near := absf(float(f.pos.x) - cam_x) < 1100.0
		if near and f.node == null:
			f.node = _make_fire_node(f)
		if f.node != null:
			var n: CPUParticles2D = f.node
			var on := near or nocull
			if n.visible != on:
				n.visible = on
				n.emitting = on


func _make_fire_node(f: Dictionary) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	var pos: Vector2 = f.pos
	p.position = pos + Vector2(0, -12)
	p.local_coords = false
	p.texture = UI.soft_circle_texture()
	var grad := Gradient.new()
	if str(f.kind) == "fire":
		p.amount = 12
		p.lifetime = 0.55
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 16.0
		p.direction = Vector2.UP
		p.spread = 16.0
		p.initial_velocity_min = 50.0
		p.initial_velocity_max = 110.0
		p.gravity = Vector2(0, -110)
		p.scale_amount_min = 0.35
		p.scale_amount_max = 0.9
		grad.set_color(0, Color(1.0, 0.95, 0.55, 0.95))
		grad.set_color(1, Color(1.0, 0.15, 0.05, 0.0))
		grad.add_point(0.45, Color(1.0, 0.5, 0.1, 0.85))
		p.z_index = 1
	else:
		p.amount = 5
		p.lifetime = 1.3
		p.direction = Vector2.UP
		p.spread = 25.0
		p.initial_velocity_min = 18.0
		p.initial_velocity_max = 40.0
		p.gravity = Vector2(0, -25)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.1
		if bool(f.green):
			grad.set_color(0, Color(0.55, 0.95, 0.55, 0.35))
			grad.set_color(1, Color(0.3, 0.7, 0.35, 0.0))
		else:
			grad.set_color(0, Color(0.75, 0.8, 0.9, 0.32))
			grad.set_color(1, Color(0.6, 0.65, 0.75, 0.0))
		p.z_index = 0
	p.color_ramp = grad
	world.add_child(p)
	return p


# ------------------------------------------------------------------ pickups & props

func _nearby_pickups(ppos: Vector2) -> Array:
	var out: Array = []
	var b := int(floor(ppos.x / BUCKET_SIZE))
	for bi in range(b - 1, b + 2):
		if _pickup_buckets.has(bi):
			out.append_array(_pickup_buckets[bi])
	return out


func _update_pickups() -> void:
	if player == null or player.dead:
		return
	var ppos := player.global_position
	for p in _nearby_pickups(ppos):
		if bool(p.collected):
			continue
		var pos: Vector2 = p.pos
		if absf(pos.x - ppos.x) > 90.0 or absf(pos.y - ppos.y) > 90.0:
			continue
		if pos.distance_to(ppos) < 62.0:
			_collect_pickup(p)


func _collect_pickup(p: Dictionary) -> void:
	p.collected = true
	var s: Sprite2D = p.sprite
	s.visible = false
	var t: String = p.type
	var pos: Vector2 = p.pos
	if t == "st_Repair":
		player.heal(20.0)
		Audio.play_sfx("bonus", -5.0, 1.25)
		effects.float_text(pos + Vector2(0, -30), "+20 PV", UI.COL_GREEN)
	else:
		var base := float(GameData.PICKUP_VALUES.get(t, 5))
		var got := player.add_cash(base)
		var pitch := 1.0 if base <= 5.0 else (1.15 if base <= 50.0 else 1.35)
		Audio.play_sfx("bonus", -7.0, pitch)
		effects.float_text(pos + Vector2(0, -30), "+%d" % got, UI.COL_GOLD if base < 500.0 else UI.COL_PINK)


func _car_velocity(c: CarBase) -> Vector2:
	if c.grounded:
		return c.ground_tangent * (c.speed + c.pitch_slide)
	return c.air_velocity


func _player_touches_prop(p: Dictionary, pc: Vector2) -> bool:
	var ph := _car_half_extents(player)
	var half: Vector2 = p.get("half", Vector2(float(p.radius), float(p.radius)))
	var d: Vector2 = (p.pos as Vector2) - pc
	return absf(d.x) < ph.x + half.x and absf(d.y) < ph.y + half.y


func _wake_prop(p: Dictionary, impulse: Vector2 = Vector2.ZERO) -> void:
	if not bool(p.dynamic) or not bool(p.alive):
		return
	p.active = true
	if impulse != Vector2.ZERO:
		p.vel = (p.vel as Vector2) + impulse


func _prop_ground_y(x: float, half_w: float, from_y: float, to_y: float) -> float:
	# Highest terrain surface under the box footprint (left, centre and right samples).
	var space := get_world_2d().direct_space_state
	var best := INF
	for off in [-0.8, 0.0, 0.8]:
		var sx := x + half_w * float(off)
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(Vector2(sx, from_y), Vector2(sx, to_y), 1))
		if not hit.is_empty():
			best = minf(best, (hit.position as Vector2).y)
	return best


func _update_prop_physics(delta: float) -> void:
	var px := player.global_position.x
	# Original livenUp(): grenades become lively 1000 px before the car reaches them and
	# their Timer_mk counts down from that moment (31 units = 1 s, 93 units = 3 s).
	for p in props:
		if not bool(p.alive) or float(p.fuse) <= 0.0:
			continue
		if float(p.fuse_left) < 0.0:
			if px <= float(p.pos.x) - PROP_FUSE_AHEAD:
				continue
			p.fuse_left = float(p.fuse)
		p.fuse_left = float(p.fuse_left) - delta
		if float(p.fuse_left) <= 0.0:
			_explode_mine(p)
	var active: Array = []
	for p in props:
		if not bool(p.alive) or not bool(p.dynamic):
			continue
		if not bool(p.active):
			# Original livenUp2(): dynamic props wake up 600 px before the car reaches
			# them, so stacks stay intact until the player approaches.
			if px <= float(p.pos.x) - PROP_ACTIVATE_AHEAD:
				continue
			p.active = true
		if absf(float(p.pos.x) - px) <= PROP_SIM_RANGE:
			active.append(p)
	if active.is_empty():
		return
	for p in active:
		if not bool(p.alive):
			continue
		p.hit_cd = maxf(0.0, float(p.hit_cd) - delta)
		p.enemy_cd = maxf(0.0, float(p.enemy_cd) - delta)
		var vel: Vector2 = p.vel
		vel.y = minf(vel.y + PROP_GRAVITY * delta, PROP_TERMINAL_SPEED)
		p.vel = vel
		p.pos = (p.pos as Vector2) + vel * delta
		if _resolve_prop_ground(p, delta):
			# Ground friction once per frame for boxes resting on the floor.
			vel.x = move_toward(vel.x, 0.0, PROP_GROUND_FRICTION * delta)
			p.vel = vel
	for _iter in 2:
		for i in range(active.size()):
			var a: Dictionary = active[i]
			if not bool(a.alive):
				continue
			for j in range(i + 1, active.size()):
				var b: Dictionary = active[j]
				if not bool(b.alive):
					continue
				# Cheap bounding-box reject before the full contact resolve.
				if absf(float(a.pos.x) - float(b.pos.x)) > float(a.half.x) + float(b.half.x):
					continue
				if absf(float(a.pos.y) - float(b.pos.y)) > float(a.half.y) + float(b.half.y):
					continue
				_resolve_prop_pair(a, b)
		for p in active:
			if bool(p.alive):
				_resolve_prop_ground(p, delta)
	for p in active:
		if not bool(p.alive):
			continue
		_resolve_prop_player(p)
		if p.sprite != null:
			(p.sprite as Sprite2D).position = p.pos


func _resolve_prop_ground(p: Dictionary, delta: float) -> bool:
	# Returns true when the box rests on the ground (friction applies).
	var pos: Vector2 = p.pos
	var half: Vector2 = p.half
	var bottom := pos.y + half.y
	var vel: Vector2 = p.vel
	# Start above the box (compensating a fast fall) so it cannot tunnel through a slab.
	var ground_y := _prop_ground_y(pos.x, half.x, bottom - 8.0 - maxf(vel.y, 0.0) * delta, bottom + 28.0)
	if ground_y == INF:
		# No floor under the box: it may overlap a platform (spawned inside or pushed into
		# it). Lift it onto the surface it cuts instead of letting it fall through.
		ground_y = _prop_ground_y(pos.x, half.x, pos.y - half.y + 2.0, bottom)
		if ground_y == INF:
			return false
	if ground_y > bottom + 0.5:
		return false
	if ground_y < bottom:
		p.pos = Vector2(pos.x, ground_y - half.y)
	if vel.y > 0.0:
		vel.y = 0.0
	p.vel = vel
	if str(p.kind) == "bomb":
		# Original it_aviaBomb explodes on its first contact (ground, car or prop).
		_explode_mine(p)
		return false
	return true


func _resolve_prop_pair(a: Dictionary, b: Dictionary) -> void:
	var pa: Vector2 = a.pos
	var pb: Vector2 = b.pos
	var ha: Vector2 = a.half
	var hb: Vector2 = b.half
	var dx := pa.x - pb.x
	var dy := pa.y - pb.y
	var ox := ha.x + hb.x - absf(dx)
	var oy := ha.y + hb.y - absf(dy)
	if ox <= 0.0 or oy <= 0.0:
		return
	if str(a.kind) == "bomb" or str(b.kind) == "bomb":
		if str(a.kind) == "bomb":
			_explode_mine(a)
		if str(b.kind) == "bomb":
			_explode_mine(b)
		return
	var va: Vector2 = a.vel
	var vb: Vector2 = b.vel
	if oy <= ox:
		# Vertical contact: push the upper box back up onto the lower one.
		var top: Dictionary = a if dy < 0.0 else b
		var tp: Vector2 = top.pos
		tp.y -= oy
		top.pos = tp
		top.vel = Vector2((va.x + vb.x) * 0.5, minf(va.y, vb.y))
	else:
		# Side contact: push apart and exchange part of the horizontal momentum.
		var dirx := 1.0 if dx >= 0.0 else -1.0
		pa.x += dirx * ox * 0.5
		pb.x -= dirx * ox * 0.5
		a.pos = pa
		b.pos = pb
		if (va.x - vb.x) * dirx < 0.0:
			a.vel = Vector2(vb.x * 0.35, va.y)
			b.vel = Vector2(va.x * 0.35, vb.y)


func _resolve_prop_player(p: Dictionary) -> void:
	# Dynamic props (falling crates, barrels, bonus boxes) collide with the player car: a crate
	# falling from above rests on the roof or bounces off, and debris thrown at the car is
	# pushed back and damaged. Crates hit by the moving car are handled in _update_props
	# (damage, push, slow down) instead; only barrels hurt the player, when they explode.
	if player == null or player.dead:
		return
	var pc := player.get_visual_center()
	var ph := _car_half_extents(player)
	var pos: Vector2 = p.pos
	var half: Vector2 = p.half
	var d := pos - pc
	var ox := ph.x + half.x - absf(d.x)
	var oy := ph.y + half.y - absf(d.y)
	if ox <= 0.0 or oy <= 0.0:
		return
	if str(p.kind) == "bomb" and is_race:
		# Race levels (id > 9): the contact crashes the prop, so a bomb explodes. In levels
		# 1-9 the original only calls hit(0.5 * impulse) on the player.
		_explode_mine(p)
		return
	var vel: Vector2 = p.vel
	var impact := 0.0
	if oy <= ox:
		# Vertical contact: the prop is above the car, or moves up into its underside.
		var sy := signf(d.y) if d.y != 0.0 else 1.0
		impact = maxf(0.0, -vel.y * sy)
		if sy > 0.0 and impact <= 60.0:
			# Resting in front of / under the car: the touch handling deals with it.
			return
		p.pos = Vector2(pos.x, pc.y + sy * (ph.y + half.y))
		if sy < 0.0:
			# Above the car (roof): bounce up on a hard hit, otherwise rest on top.
			vel.y = -maxf(impact * 0.25, 100.0) if impact > 60.0 else 0.0
			if impact > 60.0:
				vel.x = lerpf(vel.x, _car_velocity(player).x, 0.35) + (1.0 if d.x >= 0.0 else -1.0) * 45.0
		else:
			vel.y = maxf(impact * 0.25, 40.0)
	else:
		# Side contact: only when the prop itself is moving into the car.
		var sx := signf(d.x) if d.x != 0.0 else 1.0
		impact = maxf(0.0, -vel.x * sx)
		if impact <= 60.0:
			return
		p.pos = Vector2(pc.x + sx * (ph.x + half.x), pos.y)
		vel.x = sx * maxf(impact * 0.3, 35.0)
		vel.y = minf(vel.y, -30.0)
	p.vel = vel
	if impact > 110.0 and float(p.hit_cd) <= 0.0:
		p.hit_cd = 0.4
		if is_race:
			# Race levels: the prop takes crash(impulse), no car damage.
			if str(p.kind) == "bomb":
				_explode_mine(p)
			else:
				var m_race := maxf(float(p.mass), 0.01)
				_damage_prop(p, impact / IMPULSE_RATIO * (m_race / (1.0 + m_race)))
		else:
			# Original DisposableContact: the player car takes hit(0.5 * impulse).
			player.take_damage(impact * float(p.contact_dmg), pos, false)


func _update_props(delta: float) -> void:
	if player == null or player.dead:
		return
	_update_prop_physics(delta)
	var ppos := player.global_position
	var pc := player.get_visual_center()
	var pvel := _car_velocity(player)
	for p in props:
		if not bool(p.alive):
			continue
		var kind: String = p.kind
		var pos: Vector2 = p.pos
		var dx := pos.x - ppos.x
		if absf(dx) > 240.0:
			p.player_touch = false
			continue
		var dy := pos.y - ppos.y
		var cd := float(p.cooldown)
		if cd > 0.0:
			p.cooldown = maxf(0.0, cd - delta)
		match kind:
			"ice":
				if absf(dx) < float(p.radius) and absf(dy) < 70.0:
					player.ice_timer = 0.2
			"bonus":
				# Original bonus box: breaks as soon as the player car is within 150 px.
				if absf(dx) < 150.0:
					_destroy_prop(p)
					continue
				_prop_player_touch(p, pos, pc, pvel)
				pvel = _car_velocity(player)
			"bomb":
				# Original DisposableContact: in race levels (id > 9) the contact crashes the
				# bomb (explosion, no car damage); in levels 1-9 the car only takes
				# hit(0.5 * impulse) and the bomb is pushed aside.
				if is_race:
					if _player_touches_prop(p, pc):
						_explode_mine(p)
				else:
					_prop_player_touch(p, pos, pc, pvel)
					pvel = _car_velocity(player)
			"barrel", "crate", "spike", "grenade":
				_prop_player_touch(p, pos, pc, pvel)
				pvel = _car_velocity(player)
			"wheel":
				# Loose tyres: the car pushes them, with no damage and no slowdown.
				if float(p.cooldown) <= 0.0 and _player_touches_prop(p, pc):
					var hit_spd_w := pvel.length()
					if hit_spd_w > 45.0:
						p.cooldown = 0.25
						var dirx_w := signf(pvel.x) if absf(pvel.x) > 1.0 else float(player.facing)
						_wake_prop(p, Vector2(dirx_w * hit_spd_w * 0.45, -40.0))
			"ring", "ramp":
				# Original rings and ramps are static: no bonus, no damage and no bounce.
				pass
	_update_enemy_props()


func _prop_player_touch(p: Dictionary, pos: Vector2, pc: Vector2, pvel: Vector2) -> void:
	var touching := _player_touches_prop(p, pc)
	var hit_spd := pvel.length()
	if touching and not bool(p.player_touch) and hit_spd > 45.0 and not is_race:
		# Original DisposableContact (levels 1-9): the player car takes hit(0.5 * impulse).
		# Car body 1 kg, restitution 0.1, 24 px per metre: 0.55/24 × m/(1+m) per px/s.
		# The prop's own health is untouched, it is only pushed by the physical contact.
		player.take_damage(hit_spd * float(p.contact_dmg), pos, false)
	p.player_touch = touching
	if float(p.cooldown) <= 0.0 and touching:
		if hit_spd > 45.0:
			p.cooldown = 0.25
			var dirx := signf(pvel.x) if absf(pvel.x) > 1.0 else float(player.facing)
			if is_race and str(p.kind) == "bomb":
				_explode_mine(p)
			else:
				_wake_prop(p, Vector2(dirx * hit_spd * 0.45, -55.0))
				if is_race:
					# Race levels (id > 9): the prop takes crash(impulse), no car damage.
					var m_prop := maxf(float(p.mass), 0.01)
					_damage_prop(p, hit_spd / IMPULSE_RATIO * (m_prop / (1.0 + m_prop)))
			if player.grounded:
				player.speed *= 0.72
			else:
				player.air_velocity *= 0.85


func _update_enemy_props() -> void:
	# Original PostSolve: an enemy car hitting a prop takes crash(impulse) (×100 on a spike
	# ball), the prop crashes by impulse (explosive props blow up on contact), and the car
	# pushes it. Race levels (id > 9): props still crash, cars take no contact damage.
	if enemies.is_empty():
		return
	for e in enemies.duplicate():
		if not (e is EnemyCar):
			continue
		if e.dead or not e.active:
			continue
		var ec: Vector2 = e.get_visual_center()
		var eh := _car_half_extents(e)
		var ev := _car_velocity(e)
		for p in props:
			if not bool(p.alive) or not bool(p.dynamic):
				continue
			if float(p.enemy_cd) > 0.0:
				continue
			var pos: Vector2 = p.pos
			if absf(pos.x - ec.x) > 320.0:
				continue
			var ph: Vector2 = p.half
			var dxp := pos.x - ec.x
			var dyp := pos.y - ec.y
			if absf(dxp) >= eh.x + ph.x or absf(dyp) >= eh.y + ph.y:
				continue
			var kind: String = p.kind
			var n := Vector2(signf(dxp) if dxp != 0.0 else float(e.facing), 0.0)
			var closing := (ev - (p.vel as Vector2)).dot(n)
			if closing <= 40.0:
				continue
			p.enemy_cd = 0.25
			p.player_touch = false
			# Car body 1 kg, 24 px per metre: impulse = closing/24 × m/(1+m); the prop is
			# pushed by impulse/m, i.e. closing/(1+m) px/s.
			var m_prop := maxf(float(p.mass), 0.01)
			var impulse := closing / IMPULSE_RATIO * (m_prop / (1.0 + m_prop))
			var push_v := closing / (1.0 + m_prop)
			# Original PostSolve: every enemy car crashing a prop takes crash(impulse)
			# (×100 on a dangerous spike ball), and the prop crashes by impulse (a bomb
			# explodes at once). Race levels (id > 9): no car damage, only the prop crashes.
			if not e.is_racer and not is_race:
				e.take_damage(impulse * (100.0 if kind == "spike" else 1.0), pos)
			if kind == "bomb":
				_explode_mine(p, false)
				if e.dead or not is_instance_valid(e):
					break
				continue
			if kind == "spike":
				_wake_prop(p, Vector2(n.x * push_v, -push_v * 0.3))
			elif kind == "grenade" or kind == "wheel":
				_wake_prop(p, Vector2(n.x * push_v, -push_v * 0.15))
			else:
				_wake_prop(p, Vector2(n.x * push_v, -push_v * 0.2))
			_damage_prop(p, impulse, false)
			if e.dead or not is_instance_valid(e):
				break


func _explode_mine(p: Dictionary, give_reward: bool = true) -> void:
	# Original PhysicsDecor._destroy() for explosive props: Impulse(x, y, 100, power, self)
	# and an explosion effect. Aviation bombs use power 5; grenades use power 20.
	# give_reward = false when an enemy car set the explosion off (no cash for the player,
	# including props destroyed by the blast).
	if not bool(p.alive):
		return
	p.alive = false
	if p.sprite != null:
		var s: Sprite2D = p.sprite
		s.visible = false
	var pos: Vector2 = p.pos
	var power := float(p.get("power", 5.0))
	var radius := float(p.get("blast", 100.0))
	effects.explode(pos, radius, true)
	_cam_shake = maxf(_cam_shake, 12.0)
	_apply_prop_impulse(pos, radius, power, p, give_reward)


func _surface_distance(delta: Vector2, half: Vector2) -> float:
	# Distance from a point to an axis-aligned box (0 when the point is inside).
	var dx := maxf(absf(delta.x) - half.x, 0.0)
	var dy := maxf(absf(delta.y) - half.y, 0.0)
	return sqrt(dx * dx + dy * dy)


func _impulse_damage(dir: Vector2, surf_dist: float, power: float) -> float:
	# Original Impulse(): I = dir × power / dist(m), damage = (|Ix| + |Iy|) × power.
	var d_m := maxf(surf_dist, 4.0) / IMPULSE_RATIO
	return (absf(dir.x) + absf(dir.y)) * (power / d_m) * power


func _apply_prop_impulse(pos: Vector2, radius: float, power: float, skip: Variant = null, give_reward: bool = true) -> void:
	# Original Impulse(): pushes every dynamic body in the circle (never the player car) and
	# damages bodies with health by (|Ix| + |Iy|) × power (this includes every car in the
	# radius, racers too, as the original Impulse has no owner filter). Static props and
	# rings ignore it. give_reward is false when the blast or the broken prop comes from an
	# enemy car, so chained props give no cash to the player.
	if power <= 0.0:
		return
	if player != null and not player.dead:
		var pc := player.get_visual_center()
		var dp := pc - pos
		var surf_p := _surface_distance(dp, _car_half_extents(player))
		if surf_p <= radius:
			var dir_p := dp.normalized() if dp.length_squared() > 0.0001 else Vector2(0.0, -1.0)
			player.take_damage(_impulse_damage(dir_p, surf_p, power), pos, false)
	for e in enemies.duplicate():
		if e is EnemyCar:
			if e.dead or not e.active:
				continue
			var ec: Vector2 = e.get_visual_center()
			var de := ec - pos
			var surf_e := _surface_distance(de, _car_half_extents(e))
			if surf_e <= radius:
				var dir_e := de.normalized() if de.length_squared() > 0.0001 else Vector2(0.0, -1.0)
				e.take_damage(_impulse_damage(dir_e, surf_e, power), pos)
		elif e is Helicopter:
			if e.dead or not e.active:
				continue
			var dh: Vector2 = e.global_position - pos
			var surf_h := _surface_distance(dh, Vector2(e.hit_radius, e.hit_radius) * 0.6)
			if surf_h <= radius:
				var dir_h := dh.normalized() if dh.length_squared() > 0.0001 else Vector2(0.0, -1.0)
				e.take_damage(_impulse_damage(dir_h, surf_h, power), pos)
	for other in props:
		if other == skip or not bool(other.alive) or not bool(other.dynamic):
			continue
		var po: Vector2 = other.pos
		var delta_o := po - pos
		var surf_o := _surface_distance(delta_o, other.half)
		if surf_o > radius:
			continue
		var dir_o := delta_o.normalized() if delta_o.length_squared() > 0.0001 else Vector2(0.0, -1.0)
		var mass := maxf(float(other.mass), 0.05)
		var push := clampf(power * IMPULSE_RATIO * IMPULSE_RATIO / (maxf(surf_o, 4.0) * mass), 0.0, IMPULSE_PUSH_MAX)
		_wake_prop(other, dir_o * push)
		if float(other.hp) > 0.0:
			_damage_prop(other, _impulse_damage(dir_o, surf_o, power), give_reward)


func _damage_prop(p: Dictionary, dmg: float, give_reward: bool = true) -> void:
	# give_reward = false when an enemy car broke the prop (directly or by chain): no cash.
	if not bool(p.alive) or float(p.hp) <= 0.0:
		return
	_wake_prop(p)
	p.hp = float(p.hp) - dmg
	if p.sprite != null:
		var s: Sprite2D = p.sprite
		s.modulate = Color(2.2, 2.2, 2.2)
		var tw := create_tween()
		tw.tween_property(s, "modulate", Color.WHITE, 0.12)
	if float(p.hp) <= 0.0:
		_destroy_prop(p, give_reward)


func _destroy_prop(p: Dictionary, give_reward: bool = true) -> void:
	if not bool(p.alive):
		return
	p.alive = false
	if p.sprite != null:
		var s: Sprite2D = p.sprite
		s.visible = false
	var pos: Vector2 = p.pos
	var reward := int(p.reward)
	# Original: scraps + crush1 effect + Impulse(x, y, width / 2, mass / 10, self).
	var imp_radius := float(p.get("width", 0.0)) * 0.5
	if imp_radius <= 0.0:
		imp_radius = float(p.half.x) * 1.6
	_apply_prop_impulse(pos, imp_radius, maxf(float(p.mass), 0.2) / 10.0, p, give_reward)
	effects.explode(pos, 40.0, false)
	if give_reward and reward > 0 and player != null and not player.dead:
		var got := player.add_cash(float(reward))
		effects.float_text(pos + Vector2(0, -30), "+%d" % got, UI.COL_GOLD)


func damage_props_at(pos: Vector2, radius: float, dmg: float) -> bool:
	# Player bullets (original): destructible props lose power; every other solid prop
	# (barrels, BOX2, spike balls, mines, wheels, ramps...) stops the bullet with no effect.
	for p in props:
		if not bool(p.alive):
			continue
		var kind: String = p.kind
		if kind == "ice" or kind == "fire" or kind == "smoke":
			continue
		if kind == "ramp":
			var ramp_pts: PackedVector2Array = p.get("ramp_pts", PackedVector2Array())
			if _point_in_poly(pos, ramp_pts):
				return true
			continue
		if not _prop_hit_by_point(p, pos, radius):
			continue
		if float(p.hp) > 0.0:
			_damage_prop(p, dmg)
		return true
	return false


func _prop_hit_by_point(p: Dictionary, pos: Vector2, radius: float) -> bool:
	var kind: String = p.kind
	var d: Vector2 = pos - (p.pos as Vector2)
	var half: Vector2 = p.half
	if kind == "spike" or kind == "wheel":
		return d.length() <= minf(half.x, half.y) + radius
	if kind == "ring":
		for q in p.get("posts", []):
			if pos.distance_to(q as Vector2) <= RING_POST_RADIUS + radius:
				return true
		return false
	return absf(d.x) <= half.x + radius and absf(d.y) <= half.y + radius


func _point_in_poly(pt: Vector2, poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return false
	var inside := false
	var j := poly.size() - 1
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[j]
		if ((a.y > pt.y) != (b.y > pt.y)) and pt.x < (b.x - a.x) * (pt.y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
		j = i
	return inside


func damage_props_in_radius(pos: Vector2, radius: float, dmg: float, skip: Variant = null) -> void:
	# Rockets and other blasts: the original Impulse pushes the dynamic props and damages
	# destructible ones. Explosive props are only pushed (they blow up on the next contact),
	# and indestructible props (hp 0) ignore the damage.
	for p in props:
		if p == skip or not bool(p.alive):
			continue
		if not bool(p.dynamic):
			continue
		var dist: float = pos.distance_to(p.pos)
		if dist < radius + float(p.radius):
			var dirv: Vector2 = (p.pos as Vector2) - pos
			if dirv.length() < 1.0:
				dirv = Vector2(0.0, -1.0)
			var falloff := clampf(1.0 - dist / (radius + float(p.radius) + 1.0), 0.25, 1.0)
			var push_dir := Vector2(dirv.normalized().x, -0.45).normalized()
			_wake_prop(p, push_dir * 320.0 * falloff)
			_damage_prop(p, dmg)


# ------------------------------------------------------------------ enemies

func _car_half_extents(c: CarBase) -> Vector2:
	if c.body_sprite != null and c.body_sprite.texture != null:
		var tw := float(c.body_sprite.texture.get_width()) / CarBase.VEHICLE_HD_PX * c.body_scale
		var th := float(c.body_sprite.texture.get_height()) / CarBase.VEHICLE_HD_PX * c.body_scale
		return Vector2(maxf(tw * 0.46, 20.0), maxf(th * 0.42, 14.0))
	return Vector2(70.0, 20.0) * c.body_scale


func _resolve_player_enemy_contact(e: EnemyCar) -> void:
	# Original Box2D PostSolve contact (DisposableContact):
	# - normal levels: only the player car takes damage, crash(0.7 * impulse), multiplied by
	#   3 / 4 against a Mustang MK1 / MK1a; the enemy car takes no damage from the contact;
	# - race levels (id > 9): car contacts are physical only, no car takes damage.
	# The remake keeps kinematic cars, so the contact is resolved here from their boxes and
	# closing speed.
	var p := player
	if p == null or p.dead or e.dead or not e.active:
		return
	var pc := p.get_visual_center()
	var ec := e.get_visual_center()
	var ph := _car_half_extents(p)
	var eh := _car_half_extents(e)
	var delta := ec - pc
	var px := ph.x + eh.x - absf(delta.x)
	var py := ph.y + eh.y - absf(delta.y)
	if px <= 0.0 or py <= 0.0:
		return
	var n := Vector2.ZERO
	var pen := 0.0
	if px <= py:
		n = Vector2(1.0 if delta.x >= 0.0 else -1.0, 0.0)
		pen = px
	else:
		n = Vector2(0.0, 1.0 if delta.y >= 0.0 else -1.0)
		pen = py
	# Physical separation: the enemy is pushed out of the player so the cars never pass
	# through each other (racers and enemies alike).
	e.position += n * pen
	var vp := _car_velocity(p)
	var ve := _car_velocity(e)
	var closing := (vp - ve).dot(n)
	if closing <= 20.0 or e.ram_cooldown > 0.0:
		return
	if is_race or e.is_racer:
		# Race contacts are physical only, like the original (no crash damage between racers
		# or from the player to any car; racers are unarmed and must not be wrecked).
		if e.grounded:
			e.speed += n.x * closing * 0.45
		if p.grounded:
			p.speed *= 0.88
		return
	e.ram_cooldown = CONTACT_COOLDOWN
	var ram_scale := clampf(e.ram_damage / 10.0, 0.6, 2.0)
	var heavy_mult := 1.0
	if e.enemy_type == "Car_MustangMK1":
		heavy_mult = 3.0
	elif e.enemy_type == "Car_MustangMK1a":
		heavy_mult = 4.0
	# No effective cap: the original's crash(0.7 * impulse * 3 or 4) for Mustang MK1/MK1a reaches
	# about 0.048-0.064 * closing speed, so 48-96 damage at 1000-1500 px/s.
	# Only the player takes damage: the enemy's own hull is untouched by the contact.
	var dmg_player := clampf(closing * 0.016 * ram_scale * heavy_mult, 2.0, 100.0)
	if e.grounded:
		e.speed = clampf(e.speed + n.x * closing * 0.65, -e.max_speed * 1.4, e.max_speed * 1.4)
	else:
		e.air_velocity += n * closing * 0.55
	if p.grounded:
		p.speed *= clampf(1.0 - closing / 1400.0, 0.55, 0.9)
	else:
		p.air_velocity *= 0.8
	p.take_damage(dmg_player, e.global_position)


func _resolve_enemy_car_contacts() -> void:
	# Original DisposableContact (Box2D PostSolve) in normal levels: two non-player cars that
	# touch take hit(0.5 * impulse), once per contact (only the first PostSolve after a
	# BeginContact deals damage, not the next ones while the contact persists).
	# Car bodies: 1 kg, restitution 0.1, 24 px per metre (same convention as the props):
	# normal impulse = 1.1 x (1 x 1 / (1 + 1)) x closing / 24 = 0.55 x closing / 24, so each
	# of the two touching cars takes hit(0.5 * impulse) = closing / 87.27. The original gives
	# hit(0.5 * impulse) to one chassis and crash(0.7 * impulse) to the other car through its
	# wheels; the remake has no wheel fixtures, so both touching cars take the same hit.
	# Race levels (id > 9) deal no car damage in the original: racers are left out of this
	# resolver, so the race flow stays unchanged. The cars are kinematic boxes: the boxes are
	# separated on contact (which would end the contact), so a pair stays in the same contact
	# episode while the boxes touch or are within CAR_CONTACT_SLOP of each other.
	if is_race:
		return
	var cars: Array[EnemyCar] = []
	for e in enemies:
		if e is EnemyCar and e.active and not e.dead and not e.is_racer:
			cars.append(e)
	var next_contacts: Dictionary = {}
	for i in range(cars.size()):
		var a: EnemyCar = cars[i]
		if a.dead or not is_instance_valid(a):
			continue
		var ah := _car_half_extents(a)
		for j in range(i + 1, cars.size()):
			var b: EnemyCar = cars[j]
			if b.dead or not is_instance_valid(b):
				continue
			var ac := a.get_visual_center()
			var bc := b.get_visual_center()
			var bh := _car_half_extents(b)
			var delta := bc - ac
			var px := ah.x + bh.x - absf(delta.x)
			var py := ah.y + bh.y - absf(delta.y)
			var in_episode: bool = _car_contacts.has(a) and (_car_contacts[a] as Dictionary).has(b)
			if px <= 0.0 or py <= 0.0:
				if in_episode and Vector2(maxf(-px, 0.0), maxf(-py, 0.0)).length() <= CAR_CONTACT_SLOP:
					_mark_car_contact(next_contacts, a, b)
				continue
			var n := Vector2.ZERO
			var pen := 0.0
			if px <= py:
				n = Vector2(1.0 if delta.x >= 0.0 else -1.0, 0.0)
				pen = px
				# Horizontal contact: push both cars apart by half the overlap each.
				a.position -= n * (pen * 0.5)
				b.position += n * (pen * 0.5)
			else:
				n = Vector2(0.0, 1.0 if delta.y >= 0.0 else -1.0)
				pen = py
				# Vertical contact: lift the upper car only, so the lower one is not driven
				# into the ground.
				if n.y < 0.0:
					b.position.y -= pen
				else:
					a.position.y -= pen
			# Equal-mass push along the contact normal: both cars meet at the mean speed,
			# so the rear car shoves the front one instead of crossing it.
			var closing := (_car_velocity(a) - _car_velocity(b)).dot(n)
			if closing > 20.0:
				if a.grounded:
					a.speed -= n.x * closing * 0.5
				else:
					a.air_velocity -= n * closing * 0.5
				if b.grounded:
					b.speed += n.x * closing * 0.5
				else:
					b.air_velocity += n * closing * 0.5
			if in_episode:
				_mark_car_contact(next_contacts, a, b)
				continue
			if closing <= 20.0:
				continue
			var impulse := closing / IMPULSE_RATIO * 0.55
			var dmg := 0.5 * impulse
			a.take_damage(dmg, bc)
			b.take_damage(dmg, ac)
			if a.dead or not is_instance_valid(a):
				break
			if not b.dead:
				_mark_car_contact(next_contacts, a, b)
	_car_contacts = next_contacts


func _mark_car_contact(contacts: Dictionary, a: EnemyCar, b: EnemyCar) -> void:
	if not contacts.has(a):
		contacts[a] = {}
	(contacts[a] as Dictionary)[b] = true


func _is_gun_target_prop(p: Dictionary) -> bool:
	# Original PhysicsDecor adds a prop to game.targets when it is destructible (positive
	# Health_* sum) or explosive (BlackSmoke_mk: aviation bombs and grenades).
	if not bool(p.alive):
		return false
	var kind: String = str(p.kind)
	return float(p.hp) > 0.0 or kind == "bomb" or kind == "grenade"


func _aim_prop_in_front() -> Variant:
	# Original gun targeting: the nearest live targetable prop within 300 px of the gun mount
	# and ahead of it (prop.x > gun.x) wins before any enemy car. Returns its centre or null.
	if player == null or player.dead:
		return null
	var origin: Vector2 = player.get_visual_center()
	if player.gun_sprite != null:
		origin = player.gun_sprite.global_position
	var best: Variant = null
	var best_dist := AIM_PROP_RANGE
	for p in props:
		if not _is_gun_target_prop(p):
			continue
		var prop_pos: Vector2 = p.pos
		if prop_pos.x <= origin.x:
			continue
		var d := prop_pos.distance_to(origin)
		if d < best_dist:
			best_dist = d
			best = prop_pos
	return best


func _update_enemies() -> void:
	if player == null:
		return
	_resolve_enemy_car_contacts()
	var ppos := player.global_position
	var nearest_dist := 720.0
	var nearest_pos: Variant = null
	for i in range(enemies.size() - 1, -1, -1):
		var e = enemies[i]
		if e is EnemyCar:
			if e.dead:
				continue
			var adx := absf(e.global_position.x - ppos.x)
			if e.is_racer:
				e.active = not e.finished
			else:
				# Keep enemies placed ahead in the level until the player reaches them.
				if e.global_position.x < ppos.x - 3000.0:
					enemies.remove_at(i)
					e.queue_free()
					continue
				e.active = adx < 1750.0
			if not e.active:
				continue
			_resolve_player_enemy_contact(e)
			if e.dead:
				continue
			# Racers are unarmed in the original and immune to the player's weapons: never aim at them.
			var d: float = e.global_position.distance_to(ppos)
			if not e.is_racer and d < nearest_dist:
				nearest_dist = d
				nearest_pos = e.global_position + Vector2(0, -10)
		elif e is Helicopter:
			if e.dead:
				continue
			e.active = absf(e.global_position.x - ppos.x) < 2200.0
			if e.active:
				var d2: float = e.global_position.distance_to(ppos)
				if d2 < nearest_dist:
					nearest_dist = d2
					nearest_pos = e.global_position
	if not player.dead:
		# Original gun targeting: destructible or explosive props within 300 px ahead of the
		# gun mount come first; the nearest enemy car or helicopter is the fallback.
		# Rockets still aim at the nearest enemy only (shop tip).
		player.rocket_target = nearest_pos
		var prop_target: Variant = _aim_prop_in_front()
		player.aim_target = prop_target if prop_target != null else nearest_pos


func damage_enemies_at(pos: Vector2, radius: float, dmg: float, from_pos: Vector2) -> bool:
	for e in enemies:
		if e is EnemyCar:
			if e.dead or not e.active or e.is_racer:
				continue
			if pos.distance_to(e.global_position) < radius + e.hit_radius:
				e.take_damage(dmg, from_pos)
				return true
		elif e is Helicopter:
			if e.dead or not e.active:
				continue
			if pos.distance_to(e.global_position) < radius + e.hit_radius:
				e.take_damage(dmg, from_pos)
				return true
	return false


func is_enemy_near(pos: Vector2, radius: float) -> bool:
	for e in enemies:
		if e is EnemyCar:
			if e.dead or not e.active or e.is_racer:
				continue
			if pos.distance_to(e.global_position) < radius + e.hit_radius:
				return true
		elif e is Helicopter:
			if e.dead or not e.active:
				continue
			if pos.distance_to(e.global_position) < radius + e.hit_radius:
				return true
	return false


func damage_enemies_in_radius(pos: Vector2, radius: float, dmg: float) -> void:
	# Falloff is measured from the hull surface (not the centre) and the inner 60% of the
	# radius deals full damage, so a rocket fused on an armoured enemy still applies its
	# full hit (a rocket must destroy Humvy/Humvy2 as the shop says).
	for e in enemies.duplicate():
		if e is EnemyCar:
			if e.dead or not e.active or e.is_racer:
				continue
			if pos.distance_to(e.global_position) < radius + e.hit_radius:
				var d: float = maxf(0.0, pos.distance_to(e.global_position) - e.hit_radius)
				e.take_damage(dmg * clampf(1.0 - (d - radius * 0.6) / (radius * 1.6), 0.35, 1.0), pos)
		elif e is Helicopter:
			if e.dead or not e.active:
				continue
			if pos.distance_to(e.global_position) < radius + e.hit_radius:
				var d2: float = maxf(0.0, pos.distance_to(e.global_position) - e.hit_radius)
				e.take_damage(dmg * clampf(1.0 - (d2 - radius * 0.6) / (radius * 1.6), 0.35, 1.0), pos)


func rocket_explode(pos: Vector2, radius: float, dmg: float) -> void:
	effects.explode(pos, radius, true)
	_cam_shake = maxf(_cam_shake, 12.0)
	damage_enemies_in_radius(pos, radius, dmg)
	damage_props_in_radius(pos, radius, 60.0)


func _next_enemy_spawn_delay() -> float:
	# Original: createEnemy = 2 * randomInt(100, 300), decremented by 31/fps each frame.
	return 2.0 * float(_spawn_rng.randi_range(100, 300)) / 31.0


func _next_police_spawn_delay() -> float:
	# Original: createPolice = 2 * (400 + floor(300 * random)).
	return 2.0 * (400.0 + float(_spawn_rng.randi_range(0, 299))) / 31.0


func _update_spawning(delta: float) -> void:
	if is_race or player == null or player.dead:
		return
	enemy_spawn_timer -= delta
	if enemy_spawn_timer <= 0.0:
		enemy_spawn_timer = _next_enemy_spawn_delay()
		_spawn_chase_enemy("Car_Bike1")
	police_spawn_timer -= delta
	if police_spawn_timer <= 0.0:
		police_spawn_timer = _next_police_spawn_delay()
		_spawn_chase_enemy("Car_Police")
		Audio.play_sfx("siren", -14.0)


func _spawn_chase_enemy(type_name: String) -> void:
	# Original: x = -camera.x - 1000 + 10 × vx (m/s), i.e. behind the player:
	# player.x - 1000 + 20 × vx (m/s).
	var vx := player.speed if player.grounded else player.air_velocity.x
	var desired_x := player.global_position.x - 1000.0 + vx * (20.0 / 24.0)
	var space := get_world_2d().direct_space_state
	var base_y := player.last_safe_pos.y
	var hit := {}
	for candidate in [desired_x, player.global_position.x - 900.0, player.global_position.x - 600.0, player.global_position.x - 250.0]:
		var cx: float = candidate
		if cx < -580.0 or cx > finish_x - 250.0:
			continue
		var q := PhysicsRayQueryParameters2D.create(Vector2(cx, base_y - 420.0), Vector2(cx, base_y + 520.0), 1)
		hit = space.intersect_ray(q)
		if not hit.is_empty():
			break
	if hit.is_empty():
		return
	var e := _spawn_enemy(type_name, hit.position + Vector2(0, -40), 0.0)
	e.active = true


func _update_heli() -> void:
	if heli_spawned or not (level_id in HELI_LEVELS):
		return
	var progress := (player.global_position.x - start_x) / maxf(finish_x - start_x, 1.0)
	if progress < 0.35:
		return
	heli_spawned = true
	var h := Helicopter.new()
	h.player_ref = player
	h.game_ref = self
	h.hp = 180.0 + level_id * 10.0
	h.max_hp = h.hp
	world.add_child(h)
	h.position = player.global_position + Vector2(420, -320)
	h.active = true
	h.destroyed.connect(_on_enemy_destroyed)
	h.shot_fired.connect(_on_enemy_shot)
	enemies.append(h)
	Audio.play_sfx("heli", -6.0)
	effects.float_text(player.global_position + Vector2(0, -120), "HÉLICOPTÈRE !", Color(1.0, 0.4, 0.4))


func on_racer_finished(_e) -> void:
	racers_finished += 1


func _on_enemy_destroyed(e) -> void:
	if not enemies.has(e):
		return
	enemies.erase(e)
	if e is Helicopter:
		kills += 1
		effects.explode(e.global_position, 160.0, true, -1.0)
		_cam_shake = maxf(_cam_shake, 14.0)
		if player != null and not player.dead:
			var got := player.add_cash(float(e.reward))
			effects.float_text(e.global_position + Vector2(0, -40), "+%d" % got, UI.COL_GOLD)
		e.queue_free()
		return
	var car: EnemyCar = e
	kills += 1
	var big := car.enemy_type in ["Car_Humvy", "Car_Humvy2", "Car_MustangMK2"]
	var car_pos := car.get_visual_center()
	if effects != null:
		var base_vel := car.air_velocity if not car.grounded else car.ground_tangent * car.speed
		effects.spawn_scraps(car_pos, SCRAP_DEFS.get(car.enemy_type, []), car.facing, car.body_scale, car.rotation, base_vel)
		effects.explode(car_pos, 110.0 if big else 80.0, big)
	_cam_shake = maxf(_cam_shake, 8.0 if big else 5.0)
	if car.reward > 0 and player != null and not player.dead:
		var got2 := player.add_cash(float(car.reward))
		effects.float_text(car_pos + Vector2(0, -36), "+%d" % got2, UI.COL_GOLD)
	car.queue_free()


# ------------------------------------------------------------------ player events

func _on_player_health(hp: float, max_hp: float) -> void:
	if hud != null:
		hud.set_health(hp, max_hp)


func _on_player_nitro(n: float, max_n: float) -> void:
	if hud != null:
		hud.set_nitro(n, max_n)


func _on_player_rockets(n: int) -> void:
	if hud != null:
		hud.set_rockets(n)


func _on_player_cash(amount: int) -> void:
	cash_this_run += amount
	if hud != null:
		hud.set_cash(cash_this_run)


func _on_figure_score_changed(score: int) -> void:
	if hud != null:
		hud.set_figure_score(score)


func _on_player_hit(_amount: float) -> void:
	_cam_shake = maxf(_cam_shake, 9.0)
	if effects != null and player != null:
		effects.impact(player.global_position + Vector2(0, -10), Vector2.UP, Color(1.0, 0.35, 0.3))
	if hud != null:
		hud.flash_damage()
	Audio.play_sfx("car_hit", -2.0)


func _on_player_shot(pos: Vector2, dir: Vector2) -> void:
	if effects != null:
		effects.spawn_bullet(pos, dir, 920.0, player.gun_damage, true, Color(1.0, 0.85, 0.3))
		effects.muzzle_flash(pos, dir, Color(1.0, 0.85, 0.35), 1.0)
		effects.spawn_casing(pos, dir)


func _on_player_rocket(pos: Vector2, dir: Vector2) -> void:
	if effects != null:
		effects.spawn_rocket(pos, dir, 640.0, 150.0, 130.0)
		effects.muzzle_flash(pos, dir, Color(1.0, 0.6, 0.25), 1.6)
	_cam_shake = maxf(_cam_shake, 5.0)


func _on_enemy_shot(pos: Vector2, dir: Vector2, dmg: float, heavy: bool = false) -> void:
	if effects != null:
		if heavy:
			effects.spawn_bullet(pos, dir, 620.0, dmg, false, Color(1.0, 0.3, 0.2))
			effects.muzzle_flash(pos, dir, Color(1.0, 0.35, 0.2), 1.25)
			effects.spawn_casing(pos, dir, Color(1.0, 0.55, 0.3))
		else:
			effects.spawn_bullet(pos, dir, 560.0, dmg, false, Color(1.0, 0.35, 0.3))
			effects.muzzle_flash(pos, dir, Color(1.0, 0.45, 0.3), 0.85)
			effects.spawn_casing(pos, dir)


func _on_player_died() -> void:
	if state != "playing":
		return
	state = "lost"
	if effects != null:
		effects.explode(player.get_visual_center(), 150.0, true, 0.0)
	_cam_shake = 16.0
	Audio.stop_engine()
	var kept := GameData.fail_level(cash_this_run)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree() or state != "lost":
		return
	if hud != null:
		hud.show_lose({"kept": kept})


func _win() -> void:
	if state != "playing":
		return
	state = "won"
	player.start_finish_coast()
	player.aim_target = null
	player.rocket_target = null
	Audio.stop_engine()
	Audio.play_sfx("finish", -2.0)
	Audio.play_sfx("medal", -4.0)
	var thresholds := GameData.get_level_thresholds(level_id)
	var stars := 1
	var score := 0
	var breakdown := ""
	var title := "MISSION ACCOMPLIE"
	var figure_bonus := player.figure_score
	if is_race:
		var pos := racers_finished + 1
		stars = 3 if pos == 1 else (2 if pos == 2 else 1)
		# Race missions have no pickups: the finish prize by placement is the race income.
		var prize := GameData.get_race_prize(level_id, pos)
		cash_this_run += prize
		score = cash_this_run + 100 * player.rockets + int(player.hp) + int(player.nitro) + 25 * kills + figure_bonus
		title = "COURSE TERMINÉE  ·  %d%s" % [pos, "er" if pos == 1 else "e"]
		breakdown = "Prime : %s pièces   ·   Ennemis : %d   ·   PV : %d   ·   Nitro : %d   ·   Figures : %d" % [UI.format_number(prize), kills, int(player.hp), int(player.nitro), figure_bonus]
		if hud != null:
			hud.set_cash(cash_this_run)
		if effects != null and prize > 0:
			effects.float_text(player.global_position + Vector2(0, -130), "PRIME +%s PIÈCES" % UI.format_number(prize), UI.COL_GOLD)
	else:
		var hp_bonus := int(player.hp)
		var nitro_bonus := int(player.nitro)
		var rocket_bonus := 100 * player.rockets
		var kill_bonus := 25 * kills
		score = cash_this_run + rocket_bonus + hp_bonus + nitro_bonus + kill_bonus + figure_bonus
		stars = 1
		if score >= int(thresholds[0]):
			stars += 1
		if score >= int(thresholds[1]):
			stars += 1
		breakdown = "Argent : %s   ·   PV : %d   ·   Nitro : %d   ·   Roquettes : %d   ·   Ennemis : %d   ·   Figures : %d" % [UI.format_number(cash_this_run), hp_bonus, nitro_bonus, rocket_bonus, kill_bonus, figure_bonus]
	var star_hint := ""
	if is_race:
		if stars < 3:
			star_hint = "Étoiles selon la place : 1er = 3  ·  2e = 2  ·  3e = 1"
	elif stars == 1:
					star_hint = "2 étoiles dès %s pts  ·  3 étoiles dès %s pts" % [UI.format_number(int(thresholds[0])), UI.format_number(int(thresholds[1]))]
	elif stars == 2:
		star_hint = "3 étoiles dès %s pts" % UI.format_number(int(thresholds[1]))
	var vehicles_before: Array = []
	for vid in GameData.VEHICLE_ORDER:
		if GameData.is_vehicle_unlocked(vid):
			vehicles_before.append(vid)
	var trophies: Array = GameData.complete_level(level_id, stars, score, cash_this_run, kills, player.rockets_fired, player.nitro_used_total)
	var new_vehicles: Array = []
	for vid in GameData.VEHICLE_ORDER:
		if GameData.is_vehicle_unlocked(vid) and not vehicles_before.has(vid):
			new_vehicles.append(str(GameData.VEHICLES[vid].name))
	if trophies.size() > 0:
		Audio.play_sfx("trophy", -4.0)
	# The car coasts to a stop behind the line before the result panel appears: at least
	# 0.6 s so the finish sound starts, then until the coast ends. The longest coast is
	# sqrt(2 × distance / min decel) (2.25 s), plus 1 s of margin for a jump or a wheelie
	# at the line; a car left on its roof still gets the panel at that cap.
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree() or state != "won":
		return
	var max_wait := sqrt(2.0 * PlayerCar.FINISH_COAST_DIST / PlayerCar.FINISH_COAST_MIN_DECEL) + 1.0
	var waited := 0.6
	while state == "won" and is_inside_tree() and player != null and player.finish_coast and waited < max_wait:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	if not is_inside_tree() or state != "won":
		return
	if hud != null:
		hud.show_win({"title": title, "stars": stars, "score": score, "breakdown": breakdown, "star_hint": star_hint, "coins": cash_this_run, "trophies": trophies, "new_vehicles": new_vehicles, "level": level_id})


# ------------------------------------------------------------------ flow

func toggle_pause() -> void:
	if state == "playing":
		state = "paused"
		get_tree().paused = true
		if hud != null:
			hud.show_pause(true)
		Audio.stop_engine()
	elif state == "paused":
		_resume()


func _resume() -> void:
	if state != "paused":
		return
	state = "playing"
	get_tree().paused = false
	if hud != null:
		hud.show_pause(false)
	Audio.start_engine()


func _restart() -> void:
	get_tree().paused = false
	Audio.stop_engine()
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("game", {"level": level_id, "autopilot": autopilot, "nocull": nocull})


func _next_level() -> void:
	get_tree().paused = false
	Audio.stop_engine()
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		var next := mini(level_id + 1, 12)
		# Race missions (10-12) start with the car selection screen.
		if next >= 10:
			main.show_screen("choose_car", {"level": next})
		else:
			main.show_screen("game", {"level": next})


func _to_menu() -> void:
	get_tree().paused = false
	Audio.stop_engine()
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("menu")


func _to_garage() -> void:
	get_tree().paused = false
	Audio.stop_engine()
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("garage")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			toggle_pause()

