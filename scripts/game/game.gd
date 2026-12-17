class_name Game
extends Node2D
## Gameplay scene: builds the level from converted data and runs the action.

const ENEMY_DEFS := {
	"Car_Bike1": {"sprite": "bike1", "wheel": "bike_wheel", "gun": "bike_gun1", "hp": 30.0, "accel": 590.0, "max_speed": 438.0, "reward": 25, "shooter": false, "ram": 8.0, "hit_radius": 50.0},
	"Car_Bike2": {"sprite": "bike2", "wheel": "bike_wheel", "gun": "bike_gun2", "hp": 35.0, "accel": 590.0, "max_speed": 438.0, "reward": 30, "shooter": false, "ram": 8.0, "hit_radius": 50.0},
	"Car_Lamborgini": {"sprite": "lambo", "wheel": "lambo_wheel", "gun": "lambo_gun", "hp": 60.0, "accel": 590.0, "max_speed": 477.0, "reward": 45, "shooter": true, "ram": 12.0, "hit_radius": 75.0, "shoot_interval": 2.0, "bullet_damage": 8.0},
	"Car_MustangMK1": {"sprite": "mustang1", "wheel": "mustang_wheel", "gun": "mustang_gun", "hp": 70.0, "accel": 590.0, "max_speed": 473.0, "reward": 50, "shooter": true, "ram": 12.0, "hit_radius": 80.0, "shoot_interval": 1.9, "bullet_damage": 9.0},
	"Car_MustangMK1a": {"sprite": "mustang1a", "wheel": "mustang_wheel", "gun": "mustang_gun", "hp": 70.0, "accel": 590.0, "max_speed": 473.0, "reward": 50, "shooter": true, "ram": 12.0, "hit_radius": 80.0, "shoot_interval": 1.9, "bullet_damage": 9.0},
	"Car_MustangMK2": {"sprite": "mustang2", "wheel": "mustang_wheel", "gun": "mustang_gun", "hp": 85.0, "accel": 590.0, "max_speed": 473.0, "reward": 60, "shooter": true, "ram": 14.0, "hit_radius": 80.0, "shoot_interval": 1.7, "bullet_damage": 10.0},
	"Car_Humvy": {"sprite": "humvy1", "wheel": "humvy_wheel", "gun": "humvy_gun1", "hp": 120.0, "accel": 590.0, "max_speed": 589.0, "reward": 80, "shooter": true, "ram": 16.0, "hit_radius": 88.0, "shoot_interval": 1.6, "bullet_damage": 12.0},
	"Car_Humvy2": {"sprite": "humvy2", "wheel": "humvy_wheel", "gun": "humvy_gun2", "hp": 140.0, "accel": 590.0, "max_speed": 589.0, "reward": 90, "shooter": true, "ram": 16.0, "hit_radius": 88.0, "shoot_interval": 1.5, "bullet_damage": 12.0},
	"Car_Police": {"sprite": "police", "wheel": "police_wheel", "gun": "police_gun", "hp": 80.0, "accel": 590.0, "max_speed": 389.0, "reward": 55, "shooter": true, "ram": 12.0, "hit_radius": 75.0, "shoot_interval": 1.8, "bullet_damage": 9.0},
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
# The display distance is the same as before: 2000 px around the camera.
const DECOR_DRAW_RANGE := 2000.0
const DECOR_LOAD_RANGE := 2600.0
const DECOR_KEEP_RANGE := 2800.0
const DECOR_FORCE_RANGE := 2100.0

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
var pickups: Array[Dictionary] = []
var props: Array[Dictionary] = []
var enemies: Array = []
var _fire_nodes: Array[Dictionary] = []

var start_x := 0.0
var max_y := 1200.0
var elapsed := 0.0
var kills := 0
var cash_this_run := 0
var racers_finished := 0
var player_finished := false
var spawn_timer := 4.0
var heli_spawned := false
var _t := 0.0
var _cam_shake := 0.0
var _bg_scroll := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.seed = 12345 + level_id
	level_data = GameData.get_level_data(level_id)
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
	effects = EffectsLayer.new()
	effects.game = self
	add_child(effects)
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


func _debug_die() -> void:
	if player != null:
		player.invuln_timer = 0.0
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
	# That copy is freed only when the last sprite using it leaves DECOR_KEEP_RANGE, so no
	# visible sprite ever loses its texture and memory stays low on phones.
	if _decor_infos.is_empty():
		return
	for info in _decor_infos:
		if not bool(info.attached):
			continue
		var spr: Sprite2D = info.sprite
		if absf(spr.position.x - cam_x) <= DECOR_KEEP_RANGE:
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
		var d := absf(info.sprite.position.x - cam_x)
		if d > DECOR_LOAD_RANGE:
			continue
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
				if absf(info.sprite.position.x - cam_x) <= DECOR_LOAD_RANGE:
					info.sprite.texture = tex
					info.attached = true
					ts4.refs = int(ts4.refs) + 1


func _build_decor() -> void:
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
			_add_decor_sprite(tex_name, x, y, rot, sx, sy, -2 if t == "finish_sign" else -3)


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
	poly.z_index = -4
	world.add_child(poly)
	decor_sprites.append(poly)
	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([Vector2(-w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5 + 5.0), Vector2(-w * 0.5, -h * 0.5 + 5.0)])
	top.position = Vector2(x, y)
	top.color = Color(0.55, 0.85, 1.0, 0.65)
	top.z_index = -4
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
				_add_prop(t, def, Vector2(x, y), rot, w, h)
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
	camera.position_smoothing_speed = 5.5
	camera.limit_left = -400
	camera.limit_right = int(finish_x + 900.0)
	camera.limit_top = -1500
	camera.limit_bottom = int(max_y + 700.0)
	camera.make_current()


# ------------------------------------------------------------------ objects

func _prop_def(t: String) -> Dictionary:
	match t:
		"it_Barrel", "it_Barrel3":
			return {"kind": "barrel", "tex": "barrel1", "radius": 30.0, "hp": 20.0, "reward": 15}
		"it_Barrel2":
			return {"kind": "barrel", "tex": "barrel2", "radius": 30.0, "hp": 20.0, "reward": 15}
		"it_BOX", "it_box_05":
			return {"kind": "crate", "tex": "box1", "radius": 30.0, "hp": 25.0, "reward": 10}
		"it_BOX2", "it_box_07":
			return {"kind": "crate", "tex": "box2", "radius": 30.0, "hp": 30.0, "reward": 12}
		"it_Brick", "it_Brick_02":
			return {"kind": "crate", "tex": "brick", "radius": 28.0, "hp": 20.0, "reward": 8}
		"it_Suitcase_01", "it_Suitcase_03", "it_case_07":
			return {"kind": "crate", "tex": "suitcase", "radius": 28.0, "hp": 20.0, "reward": 10}
		"it_desk01", "it_desk05":
			return {"kind": "crate", "tex": "desk", "radius": 32.0, "hp": 30.0, "reward": 12}
		"it_BonusBoxCrystal", "it_BonusBoxEngine", "it_BonusCogwheelBox":
			return {"kind": "bonus", "tex": "bonusbox", "radius": 34.0, "hp": 40.0, "reward": 100}
		"it_spickeball01":
			return {"kind": "spike", "tex": "spikeball1", "radius": 26.0, "damage": 12.0}
		"it_spickeball02":
			return {"kind": "spike", "tex": "spikeball2", "radius": 26.0, "damage": 12.0}
		"it_aviaBomb":
			return {"kind": "mine", "tex": "aviabomb", "radius": 30.0, "damage": 30.0, "blast": 110.0}
		"it_granade01":
			return {"kind": "mine", "tex": "grenade1", "radius": 22.0, "damage": 20.0, "blast": 90.0}
		"it_granade02":
			return {"kind": "mine", "tex": "grenade2", "radius": 22.0, "damage": 20.0, "blast": 90.0}
		"it_Ring_Fire":
			return {"kind": "ring_fire", "tex": "ring", "radius": 48.0, "damage": 15.0, "tint": Color(1.0, 0.45, 0.2)}
		"it_Ring_blue":
			return {"kind": "ring_blue", "tex": "ring", "radius": 52.0, "tint": Color(0.35, 0.85, 1.0)}
		"it_Ring_red":
			return {"kind": "ring_red", "tex": "ring", "radius": 52.0, "tint": Color(1.0, 0.35, 0.6)}
		"it_Ice":
			return {"kind": "ice", "tex": "ice", "radius": 0.0}
		"it_BALKABIG":
			return {"kind": "static", "tex": "beam", "radius": 0.0}
		"it_Static_Beam_05":
			return {"kind": "static", "tex": "beam5", "path": "res://assets/sprites/decor/beam5.webp", "radius": 0.0}
		"it_bridge_part":
			return {"kind": "static", "tex": "bridge_part_1", "path": "res://assets/sprites/decor/bridge_part_1.webp", "radius": 0.0}
		"it_Tramp1_static", "it_tramp_2_static", "it_trampBox_03":
			return {"kind": "tramp", "tex": "tramp1", "radius": 62.0, "boost": 288.0}
		"it_Tramp2_static", "it_Tramp3_static", "it_tramp_7_static", "it_trampBox_07":
			return {"kind": "tramp", "tex": "tramp2", "radius": 62.0, "boost": 308.0}
		"it_trampBoxBig_07", "it_trampBoxBig_07_static":
			return {"kind": "tramp", "tex": "tramp2", "radius": 76.0, "boost": 365.0}
		"ac_Fire":
			return {"kind": "fire", "radius": 42.0, "damage": 8.0}
		"ac_Burning", "ac_BurningGreen", "Spray_mc":
			return {"kind": "smoke", "radius": 0.0}
	return {}


func _add_pickup(type_name: String, pos: Vector2, w: float, h: float) -> void:
	var tex_name: String = PICKUP_TEX[type_name]
	var tex: Texture2D = UI.tex("res://assets/sprites/pickups/%s.webp" % tex_name)
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	if w > 0.0 and h > 0.0:
		s.scale = Vector2(w / float(tex.get_width()), h / float(tex.get_height()))
	else:
		s.scale = Vector2.ONE / PICKUP_TEX_SCALE
	s.z_index = 1
	world.add_child(s)
	pickups.append({"type": type_name, "pos": pos, "sprite": s, "collected": false, "phase": _rng.randf() * TAU, "base_y": pos.y})


func _add_prop(type_name: String, def: Dictionary, pos: Vector2, rot: float, w: float, h: float) -> void:
	var kind: String = def.kind
	var s: Sprite2D = null
	if def.has("tex"):
		var tex_path: String = str(def.get("path", "res://assets/sprites/props/%s.webp" % def.tex))
		var tex: Texture2D = UI.tex(tex_path)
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
	props.append({
		"type": type_name, "kind": kind, "pos": pos, "sprite": s, "alive": true,
		"hp": float(def.get("hp", 0.0)), "radius": radius_val,
		"reward": int(def.get("reward", 0)), "damage": float(def.get("damage", 0.0)),
		"blast": float(def.get("blast", 0.0)), "boost": float(def.get("boost", 0.0)),
		"cooldown": 0.0,
	})


func _add_fire(type_name: String, pos: Vector2, w: float, h: float) -> void:
	var kind := "fire" if type_name == "ac_Fire" else "smoke"
	_fire_nodes.append({"type": type_name, "kind": kind, "pos": pos, "w": w, "h": h, "node": null, "green": type_name == "ac_BurningGreen"})


func _spawn_enemy(type_name: String, pos: Vector2, obj_w: float) -> EnemyCar:
	var def: Dictionary = ENEMY_DEFS[type_name]
	var body_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/%s.png" % def.sprite)
	var gun_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/%s.png" % def.gun)
	var wheel_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/%s.png" % def.wheel)
	var scale_factor := 1.0
	if obj_w > 0.0:
		scale_factor = clampf(obj_w / (body_tex.get_width() / (3.0 * CarBase.VEHICLE_TEX_SCALE)), 0.85, 1.5)
	var e := EnemyCar.new()
	e.game_ref = self
	e.player_ref = player
	world.add_child(e)
	e.setup(type_name, def, body_tex, gun_tex, wheel_tex, scale_factor)
	e.place_on_ground(pos)
	e.destroyed.connect(_on_enemy_destroyed)
	e.shot_fired.connect(_on_enemy_shot)
	e.z_index = 2
	enemies.append(e)
	if type_name.begins_with("Car_Bike"):
		Audio.play_sfx("moto", -18.0, randf_range(0.92, 1.08))
	return e


func _spawn_racer(pos: Vector2, obj_w: float, index: int) -> void:
	# Original race wheel speeds (levels 10-12), converted to px/s for the Spy Car wheels.
	var racer_speed := 164.0 if level_id <= 10 else (250.0 if level_id == 11 else 136.0)
	var def := {"hp": 100.0, "accel": 590.0, "max_speed": racer_speed, "reward": 0, "shooter": false, "ram": 0.0, "hit_radius": 75.0}
	var body_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/%s.png" % RACER_PAINTS[index % RACER_PAINTS.size()])
	var gun_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/spycar_gun1.png")
	var wheel_tex: Texture2D = UI.tex("res://assets/sprites/vehicles/spycar_wheel.png")
	var scale_factor := 1.0
	if obj_w > 0.0:
		scale_factor = clampf(obj_w / (body_tex.get_width() / (3.0 * CarBase.VEHICLE_TEX_SCALE)), 0.85, 1.5)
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
		player.place_on_ground(player.position, 10.0, 460.0)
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
	_t += delta
	_update_camera(delta)
	_update_ground_textures(camera.position.x)
	_update_decor_textures(camera.position.x)
	_update_culling()
	_update_pickup_visuals()
	_update_fires()
	if hud != null and state == "playing":
		var ratio := (player.global_position.x - start_x) / maxf(finish_x - start_x, 1.0)
		hud.set_progress(ratio)


func _update_camera(delta: float) -> void:
	if camera == null or player == null:
		return
	var look := clampf(player.speed * 0.63, -120.0, 170.0)
	camera.position = player.global_position + Vector2(look, -60.0)
	if _cam_shake > 0.0:
		_cam_shake = move_toward(_cam_shake, 0.0, 34.0 * delta)
		camera.offset = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * _cam_shake
	elif camera.offset != Vector2.ZERO:
		camera.offset = Vector2.ZERO
	var vs := get_viewport_rect().size
	_bg_scroll = clampf((camera.position.x - start_x) * 0.02, 0.0, 160.0)
	# The background shifts left with the camera, so it must also grow by _bg_scroll
	# to keep its right edge past the right side of the screen at any aspect ratio.
	bg_rect.size = Vector2(vs.x * 1.18 + _bg_scroll, vs.y * 1.18)
	bg_rect.position = Vector2(-vs.x * 0.09 - _bg_scroll, -vs.y * 0.09)


func _update_culling() -> void:
	if nocull:
		return
	var cam_x := camera.position.x
	for t in tiles:
		# Matches GROUND_FORCE_RANGE: any visible tile has its texture loaded in the same frame.
		t.visible = absf(t.position.x - cam_x) < GROUND_FORCE_RANGE
	for d in decor_sprites:
		d.visible = absf(d.position.x - cam_x) < DECOR_DRAW_RANGE
	for p in pickups:
		if not bool(p.collected):
			var s: Sprite2D = p.sprite
			s.visible = absf(float(p.pos.x) - cam_x) < 1300.0
	for p in props:
		if bool(p.alive) and p.sprite != null:
			var s2: Sprite2D = p.sprite
			s2.visible = absf(float(p.pos.x) - cam_x) < 1400.0


func _update_pickup_visuals() -> void:
	for p in pickups:
		if bool(p.collected):
			continue
		var s: Sprite2D = p.sprite
		if not s.visible:
			continue
		s.position.y = float(p.base_y) + sin(_t * 3.2 + float(p.phase)) * 5.0
		s.rotation = sin(_t * 2.0 + float(p.phase)) * 0.08


func _update_fires() -> void:
	var cam_x := camera.position.x
	for f in _fire_nodes:
		var near := absf(float(f.pos.x) - cam_x) < 1100.0
		if near and f.node == null:
			f.node = _make_fire_node(f)
		if f.node != null:
			var n: CPUParticles2D = f.node
			var on := near or nocull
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

func _update_pickups() -> void:
	if player == null or player.dead:
		return
	var ppos := player.global_position
	for p in pickups:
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
		player.heal(25.0)
		Audio.play_sfx("bonus", -5.0, 1.25)
		effects.float_text(pos + Vector2(0, -30), "+25 PV", UI.COL_GREEN)
	else:
		var base := float(GameData.PICKUP_VALUES.get(t, 5))
		var got := player.add_cash(base)
		var pitch := 1.0 if base <= 5.0 else (1.15 if base <= 50.0 else 1.35)
		Audio.play_sfx("bonus", -7.0, pitch)
		effects.float_text(pos + Vector2(0, -30), "+%d" % got, UI.COL_GOLD if base < 500.0 else UI.COL_PINK)


func _update_props(delta: float) -> void:
	if player == null or player.dead:
		return
	var ppos := player.global_position
	for p in props:
		if not bool(p.alive):
			continue
		var kind: String = p.kind
		var pos: Vector2 = p.pos
		var dx := pos.x - ppos.x
		if absf(dx) > 240.0:
			continue
		var dy := pos.y - ppos.y
		var cd := float(p.cooldown)
		if cd > 0.0:
			p.cooldown = maxf(0.0, cd - delta)
		var dist := Vector2(dx, dy).length()
		match kind:
			"ice":
				if absf(dx) < float(p.radius) and absf(dy) < 70.0:
					player.ice_timer = 0.2
			"spike":
				if dist < float(p.radius) + 34.0 and player.invuln_timer <= 0.0:
					player.take_damage(float(p.damage), pos)
			"mine":
				if dist < float(p.radius) + 44.0:
					_explode_mine(p)
			"tramp":
				if dist < float(p.radius) + 30.0 and player.grounded and float(p.cooldown) <= 0.0:
					player.bounce(float(p.boost))
					p.cooldown = 0.5
					Audio.play_sfx("jump", -2.0, 1.3)
					effects.float_text(pos + Vector2(0, -40), "BOING !", UI.COL_CYAN)
					_animate_tramp(p)
			"fire":
				if dist < float(p.radius) + 26.0 and float(p.cooldown) <= 0.0:
					player.take_damage(float(p.damage), pos)
					p.cooldown = 0.55
			"ring_fire":
				if dist < float(p.radius) + 30.0 and float(p.cooldown) <= 0.0:
					player.take_damage(float(p.damage), pos)
					p.cooldown = 1.2
			"ring_blue":
				if dist < float(p.radius) + 30.0 and float(p.cooldown) <= 0.0:
					p.cooldown = 1.0
					player.add_nitro(45.0)
					player.boost_forward(75.0)
					Audio.play_sfx("bonus", -4.0, 1.25)
					effects.float_text(pos + Vector2(0, -50), "NITRO +", UI.COL_CYAN)
			"ring_red":
				if dist < float(p.radius) + 30.0 and float(p.cooldown) <= 0.0:
					p.cooldown = 1.0
					var got := player.add_cash(100.0)
					Audio.play_sfx("bonus", -4.0, 1.1)
					effects.float_text(pos + Vector2(0, -50), "+%d" % got, UI.COL_PINK)
			"barrel", "crate", "bonus":
				if dist < float(p.radius) + 40.0 and absf(player.speed) > 65.0 and float(p.cooldown) <= 0.0:
					p.cooldown = 0.35
					_damage_prop(p, 22.0)
					player.speed *= 0.72


func _animate_tramp(p: Dictionary) -> void:
	var s: Sprite2D = p.sprite
	if s == null:
		return
	var base: Vector2 = s.get_meta("base_scale", s.scale)
	s.set_meta("base_scale", base)
	var tw := create_tween()
	tw.tween_property(s, "scale", Vector2(base.x * 1.08, base.y * 0.62), 0.06)
	tw.tween_property(s, "scale", base, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _explode_mine(p: Dictionary) -> void:
	if not bool(p.alive):
		return
	p.alive = false
	if p.sprite != null:
		var s: Sprite2D = p.sprite
		s.visible = false
	var pos: Vector2 = p.pos
	var blast := float(p.blast)
	effects.explode(pos, blast, true)
	_cam_shake = maxf(_cam_shake, 10.0)
	if player != null and not player.dead and player.global_position.distance_to(pos) < blast + 30.0:
		player.take_damage(float(p.damage), pos)
	damage_enemies_in_radius(pos, blast, 45.0)
	damage_props_in_radius(pos, blast, 35.0, p)


func _damage_prop(p: Dictionary, dmg: float) -> void:
	if not bool(p.alive) or float(p.hp) <= 0.0:
		return
	p.hp = float(p.hp) - dmg
	if p.sprite != null:
		var s: Sprite2D = p.sprite
		s.modulate = Color(2.2, 2.2, 2.2)
		var tw := create_tween()
		tw.tween_property(s, "modulate", Color.WHITE, 0.12)
	if float(p.hp) <= 0.0:
		_destroy_prop(p)


func _destroy_prop(p: Dictionary) -> void:
	if not bool(p.alive):
		return
	p.alive = false
	if p.sprite != null:
		var s: Sprite2D = p.sprite
		s.visible = false
	var pos: Vector2 = p.pos
	var kind: String = p.kind
	var reward := int(p.reward)
	if kind == "barrel":
		effects.explode(pos, 80.0, false)
		_cam_shake = maxf(_cam_shake, 5.0)
		if player != null and not player.dead and player.global_position.distance_to(pos) < 120.0:
			player.take_damage(18.0, pos)
		damage_enemies_in_radius(pos, 120.0, 35.0)
		damage_props_in_radius(pos, 100.0, 25.0, p)
	else:
		effects.explode(pos, 40.0, false)
	if reward > 0 and player != null and not player.dead:
		var got := player.add_cash(float(reward))
		effects.float_text(pos + Vector2(0, -30), "+%d" % got, UI.COL_GOLD)
	if kind == "bonus" and player != null and not player.dead:
		player.add_nitro(50.0)
		effects.float_text(pos + Vector2(0, -60), "NITRO +", UI.COL_CYAN)


func damage_props_at(pos: Vector2, radius: float, dmg: float) -> bool:
	var hit := false
	for p in props:
		if not bool(p.alive):
			continue
		var kind: String = p.kind
		if kind != "barrel" and kind != "crate" and kind != "bonus":
			continue
		if pos.distance_to(p.pos) < radius + float(p.radius):
			_damage_prop(p, dmg)
			hit = true
	return hit


func damage_props_in_radius(pos: Vector2, radius: float, dmg: float, skip: Variant = null) -> void:
	for p in props:
		if p == skip or not bool(p.alive):
			continue
		var kind: String = p.kind
		if kind != "barrel" and kind != "crate" and kind != "bonus" and kind != "mine":
			continue
		if pos.distance_to(p.pos) < radius + float(p.radius):
			if kind == "mine":
				_explode_mine(p)
			else:
				_damage_prop(p, dmg)


# ------------------------------------------------------------------ enemies

func _update_enemies() -> void:
	if player == null:
		return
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
				e.active = adx < 1750.0
				if adx > 3000.0:
					enemies.remove_at(i)
					e.queue_free()
					continue
			if not e.active:
				continue
			if not e.is_racer:
				var d: float = e.global_position.distance_to(ppos)
				if d < 96.0 and e.ram_cooldown <= 0.0:
					e.ram_cooldown = 0.9
					player.take_damage(e.ram_damage, e.global_position)
					e.take_damage(16.0, ppos)
					Audio.play_sfx("car_hit", -3.0)
				if d < nearest_dist:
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
	if player != null and not player.dead:
		player.aim_target = nearest_pos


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
	for e in enemies.duplicate():
		if e is EnemyCar:
			if e.dead or not e.active or e.is_racer:
				continue
			var d: float = pos.distance_to(e.global_position)
			if d < radius + e.hit_radius:
				e.take_damage(dmg * clampf(1.0 - d / (radius * 1.6), 0.35, 1.0), pos)
		elif e is Helicopter:
			if e.dead or not e.active:
				continue
			var d2: float = pos.distance_to(e.global_position)
			if d2 < radius + e.hit_radius:
				e.take_damage(dmg * clampf(1.0 - d2 / (radius * 1.6), 0.35, 1.0), pos)


func rocket_explode(pos: Vector2, radius: float, dmg: float) -> void:
	effects.explode(pos, radius, true)
	_cam_shake = maxf(_cam_shake, 12.0)
	damage_enemies_in_radius(pos, radius, dmg)
	damage_props_in_radius(pos, radius, 60.0)


func _update_spawning(delta: float) -> void:
	if is_race or player == null or player.dead:
		return
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	spawn_timer = _rng.randf_range(5.5, 8.5)
	var active_count := 0
	for e in enemies:
		if e is EnemyCar and not e.is_racer and e.active and not e.dead:
			active_count += 1
	if active_count >= 4:
		return
	var side := -1.0 if _rng.randf() < 0.65 else 1.0
	var sx := player.global_position.x + side * _rng.randf_range(760.0, 900.0)
	if sx < -150.0 or sx > finish_x - 250.0:
		sx = player.global_position.x - side * _rng.randf_range(760.0, 900.0)
	if sx < -150.0 or sx > finish_x - 250.0:
		return
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(Vector2(sx, player.global_position.y - 420.0), Vector2(sx, player.global_position.y + 520.0), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var r := _rng.randf()
	var type_name := "Car_Bike1"
	if r < 0.35:
		type_name = "Car_Bike1"
	elif r < 0.6:
		type_name = "Car_Bike2"
	elif r < 0.85:
		type_name = "Car_Police"
	else:
		type_name = "Car_Lamborgini"
	var e := _spawn_enemy(type_name, hit.position + Vector2(0, -40), 0.0)
	e.active = true
	if type_name == "Car_Police":
		Audio.play_sfx("siren", -14.0)


func _update_heli() -> void:
	if heli_spawned or not (level_id in [3, 6, 9, 12]):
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
		effects.explode(e.global_position, 160.0, true)
		_cam_shake = maxf(_cam_shake, 14.0)
		Audio.play_sfx("big_explosion", -1.0)
		if player != null and not player.dead:
			var got := player.add_cash(float(e.reward))
			effects.float_text(e.global_position + Vector2(0, -40), "+%d" % got, UI.COL_GOLD)
		e.queue_free()
		return
	var car: EnemyCar = e
	kills += 1
	var big := car.enemy_type in ["Car_Humvy", "Car_Humvy2", "Car_MustangMK2"]
	effects.explode(car.global_position, 110.0 if big else 80.0, big)
	_cam_shake = maxf(_cam_shake, 8.0 if big else 5.0)
	if car.reward > 0 and player != null and not player.dead:
		var got2 := player.add_cash(float(car.reward))
		effects.float_text(car.global_position + Vector2(0, -36), "+%d" % got2, UI.COL_GOLD)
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


func _on_player_hit(_amount: float) -> void:
	_cam_shake = maxf(_cam_shake, 9.0)
	if hud != null:
		hud.flash_damage()
	Audio.play_sfx("car_hit", -2.0)


func _on_player_shot(pos: Vector2, dir: Vector2) -> void:
	if effects != null:
		effects.spawn_bullet(pos, dir, 920.0, player.gun_damage, true, Color(1.0, 0.85, 0.3))


func _on_player_rocket(pos: Vector2, dir: Vector2) -> void:
	if effects != null:
		effects.spawn_rocket(pos, dir, 640.0, 90.0, 130.0)
	_cam_shake = maxf(_cam_shake, 4.0)


func _on_enemy_shot(pos: Vector2, dir: Vector2, dmg: float) -> void:
	if effects != null:
		effects.spawn_bullet(pos, dir, 560.0, dmg, false, Color(1.0, 0.35, 0.3))


func _on_player_died() -> void:
	if state != "playing":
		return
	state = "lost"
	if effects != null:
		effects.explode(player.global_position, 150.0, true)
	_cam_shake = 16.0
	Audio.play_sfx("big_explosion", 0.0)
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
	player.set_physics_process(false)
	player.aim_target = null
	Audio.stop_engine()
	Audio.play_sfx("finish", -2.0)
	Audio.play_sfx("medal", -4.0)
	var thresholds := GameData.get_level_thresholds(level_id)
	var stars := 1
	var score := 0
	var breakdown := ""
	var title := "MISSION ACCOMPLIE"
	if is_race:
		var pos := racers_finished + 1
		stars = 3 if pos == 1 else (2 if pos == 2 else 1)
		score = cash_this_run + 100 * player.rockets + int(player.hp) + int(player.nitro) + 25 * kills
		title = "COURSE TERMINÉE — %d%s" % [pos, "er" if pos == 1 else "e"]
		breakdown = "Place : %d%s   •   Ennemis : %d   •   PV : %d   •   Nitro : %d" % [pos, "er" if pos == 1 else "e", kills, int(player.hp), int(player.nitro)]
	else:
		var hp_bonus := int(player.hp)
		var nitro_bonus := int(player.nitro)
		var rocket_bonus := 100 * player.rockets
		var kill_bonus := 25 * kills
		score = cash_this_run + rocket_bonus + hp_bonus + nitro_bonus + kill_bonus
		stars = 1
		if score >= int(thresholds[0]):
			stars += 1
		if score >= int(thresholds[1]):
			stars += 1
		breakdown = "Argent : %s   •   PV : %d   •   Nitro : %d   •   Roquettes : %d   •   Ennemis : %d" % [UI.format_number(cash_this_run), hp_bonus, nitro_bonus, rocket_bonus, kill_bonus]
	var trophies: Array = GameData.complete_level(level_id, stars, score, cash_this_run, kills, player.rockets_fired, player.nitro_used_total)
	if trophies.size() > 0:
		Audio.play_sfx("trophy", -4.0)
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree() or state != "won":
		return
	if hud != null:
		hud.show_win({"title": title, "stars": stars, "score": score, "breakdown": breakdown, "coins": cash_this_run, "trophies": trophies, "level": level_id})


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
		main.show_screen("game", {"level": mini(level_id + 1, 12)})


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

