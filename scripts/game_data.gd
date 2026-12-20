extends Node
## GameData autoload: save file, upgrades, shop, trophies, level helpers.

const SAVE_PATH := "user://save.json"
## Save format version. Version 1 = original files without a "version" key.
const SAVE_VERSION := 2
const MAX_COINS := 999_999_999
const LEVEL_COUNT := 12
const LOCATION_NAMES := ["Néons City", "Canyon Ardant", "Port Industriel", "Base Arctique"]
const LOCATION_PREVIEWS := [
	"res://assets/hd/preview_city.webp", "res://assets/hd/preview_desert.webp",
	"res://assets/hd/preview_harbor.webp", "res://assets/hd/preview_arctic.webp",
]
const LOCATION_BACKGROUNDS := [
	"res://assets/hd/loc1_bg.webp", "res://assets/hd/loc2_bg.webp",
	"res://assets/hd/loc3_bg.webp", "res://assets/hd/loc4_bg.webp",
]
const PICKUP_VALUES := {
	"st_Coin": 5, "st_Money_1": 50, "st_Money_2_left": 50, "st_Money_2_right": 50,
	"st_Money_2_old_left": 50, "st_Money_2_old_right": 50, "st_Money_3": 1000,
}
const UPGRADE_ORDER := ["engine", "grip", "armor", "gun", "nitro", "cash"]
const UPGRADES := {
	"engine": {"name": "Moteur", "desc": "+12% de puissance et de vitesse", "max": 5, "costs": [500, 1000, 1800, 3000, 4700], "icon": "res://assets/ui/up_engine.png"},
	"grip": {"name": "Pneus", "desc": "+10% d'adhérence", "max": 5, "costs": [400, 800, 1500, 2500, 3700], "icon": "res://assets/ui/up_grip.png"},
	"armor": {"name": "Blindage", "desc": "+20 points de vie max", "max": 5, "costs": [500, 1000, 1800, 3000, 4700], "icon": "res://assets/ui/up_armor.png"},
	"gun": {"name": "Mitrailleuse", "desc": "+ dégâts et cadence de tir", "max": 4, "costs": [800, 2000, 3700, 6000], "icon": "res://assets/ui/up_gun.png"},
	"nitro": {"name": "Nitro", "desc": "+25 de réserve, +10% de poussée", "max": 4, "costs": [500, 1000, 1800, 3000], "icon": "res://assets/ui/up_nitro.png"},
	"cash": {"name": "Bonus cash", "desc": "+5% sur l'argent ramassé", "max": 5, "costs": [600, 1100, 1900, 3000, 4400], "icon": "res://assets/ui/up_cash.png"},
}
const PAINT_ORDER := ["red", "blue", "black", "pink", "super"]
const PAINTS := {
	"red": {"name": "Rouge agent", "cost": 0, "tex": "res://assets/sprites/vehicles/spycar_red.png"},
	"blue": {"name": "Bleu océan", "cost": 1000, "tex": "res://assets/sprites/vehicles/spycar_blue.png"},
	"black": {"name": "Noir furtif", "cost": 1700, "tex": "res://assets/sprites/vehicles/spycar_black.png"},
	"pink": {"name": "Rose néon", "cost": 2300, "tex": "res://assets/sprites/vehicles/spycar_pink.png"},
	"super": {"name": "Supercar dorée", "cost": 5000, "tex": "res://assets/sprites/vehicles/spycar_super.png"},
}
# Racer cars of the original "HOT RACING - CHOOSE YOUR CAR" screen, used in the race missions
# (10-12, the only levels where the original uses them): same physics and upgrades as the Spy
# Car, only the body, wheels and gun change. Unlocked with the total stars (original
# thresholds), never bought. Motos have no gun sprite, like the enemy bikes.
const VEHICLE_ORDER := ["moto1", "moto2", "police", "mustang2", "lambo", "mustang1", "humvy"]
const VEHICLES := {
	"moto1": {"name": "Moto 1", "stars": 9, "body": "bike1", "gun": "", "wheel": "bike_wheel"},
	"moto2": {"name": "Moto 2", "stars": 9, "body": "bike2", "gun": "", "wheel": "bike_wheel"},
	"police": {"name": "Police", "stars": 14, "body": "police", "gun": "police_gun", "wheel": "police_wheel"},
	"mustang2": {"name": "Mustang MK2", "stars": 16, "body": "mustang2", "gun": "mustang_gun", "wheel": "mustang_wheel"},
	"lambo": {"name": "Lamborghini", "stars": 22, "body": "lambo", "gun": "lambo_gun", "wheel": "lambo_wheel"},
	"mustang1": {"name": "Mustang MK1", "stars": 27, "body": "mustang1a", "gun": "mustang_gun", "wheel": "mustang_wheel"},
	"humvy": {"name": "Humvy", "stars": 29, "body": "humvy2", "gun": "humvy_gun2", "wheel": "humvy_wheel"},
}
const ROCKET_COSTS := [0, 1300, 3000]  # index = level - 1 (1..3 roquettes par mission)
# Race missions (10-12) have no pickups: a coin prize is paid at the finish line by
# placement (index = place - 1; the last value also covers lower places).
const RACE_PRIZES := [2500, 1500, 800, 400, 200, 100]
# User arguments (after `--`) of the automated capture/benchmark/autopilot tools; a run with
# one of them must never write the player's save file.
const TEST_ARGS := ["no-save", "screen", "level", "autopilot", "nocull", "bench", "trace", "shot", "frames", "skip", "fakesafe", "touchui", "die", "pause", "nearfinish"]
# Development-only arguments: ignored by release builds, so the benchmark, capture and
# autopilot tools are never active in a production build. "--no-save" stays allowed.
const DEV_ARGS := ["screen", "level", "autopilot", "nocull", "bench", "trace", "shot", "frames", "skip", "fakesafe", "touchui", "die", "pause", "nearfinish"]
const TROPHIES := [
	{"id": "kills10", "name": "Premier sang", "desc": "Détruire 10 ennemis"},
	{"id": "kills50", "name": "Nettoyeur", "desc": "Détruire 50 ennemis"},
	{"id": "kills500", "name": "Légende", "desc": "Détruire 500 ennemis"},
	{"id": "stars18", "name": "Étoilé", "desc": "Obtenir 18 étoiles"},
	{"id": "stars36", "name": "Champion", "desc": "Obtenir 36 étoiles"},
	{"id": "painter", "name": "Artiste", "desc": "Acheter une autre peinture"},
	{"id": "rockets25", "name": "Artilleur", "desc": "Tirer 25 roquettes"},
	{"id": "gunmax", "name": "Armurier", "desc": "Mitrailleuse au niveau max"},
	{"id": "nitro50", "name": "Turbo", "desc": "Utiliser 50 secondes de nitro"},
	{"id": "maxed", "name": "Mécano", "desc": "Toutes les améliorations au max"},
	{"id": "winner", "name": "Vainqueur", "desc": "Terminer les 4 locations"},
	{"id": "elite", "name": "Pilote d'élite", "desc": "3 étoiles sur les 12 missions"},
]

var data: Dictionary = {}
# False until _ready() has checked the run mode: saving before that stays a safe no-op.
var save_enabled := false
# Save file and rolling backup. Kept as variables so the automated tests can point them at
# temporary files instead of the player's save.
var save_path := SAVE_PATH
var backup_path := SAVE_PATH + ".bak"
# True when the last load_game() had to restore the backup file.
var last_load_used_backup := false
var _level_cache: Dictionary = {}
var _threshold_cache: Dictionary = {}
var _texture_cache: Dictionary = {}


func _ready() -> void:
	save_enabled = not _is_test_run()
	load_game()


func _is_test_run() -> bool:
	# Automated runs (headless probes, `--script` tools, capture/benchmark/autopilot arguments
	# after `--`, or an explicit `--no-save`) must never write the player's save file.
	if DisplayServer.get_name() == "headless":
		return true
	for arg in OS.get_cmdline_args():
		if arg == "--script":
			return true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.substr(2).split("=", true, 1)[0] in TEST_ARGS:
			return true
	return false


func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"coins": 0,
		"stars": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
		"best_scores": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
		"unlocked": 1,
		"upgrades": {"engine": 0, "grip": 0, "armor": 0, "gun": 0, "nitro": 0, "cash": 0},
		"paint": "red",
		"paints_owned": ["red"],
		"vehicle": "",
		"rockets_level": 1,
		"kills": 0,
		"rockets_fired": 0,
		"nitro_used": 0,
		"levels_done": 0,
		"runs": 0,
		"music": 0.7,
		"sfx": 0.8,
		"fullscreen": false,
		"trophies": [false, false, false, false, false, false, false, false, false, false, false, false],
	}


# ---------------------------------------------------------------- validation helpers

func _is_number(v: Variant) -> bool:
	return v is int or v is float


func _to_int(v: Variant, def: int, lo: int, hi: int) -> int:
	if v is bool:
		return def
	if v is int:
		return clampi(v, lo, hi)
	if v is float:
		if is_nan(v) or is_inf(v):
			return def
		return clampi(int(v), lo, hi)
	return def


func _to_float(v: Variant, def: float, lo: float, hi: float) -> float:
	if not _is_number(v):
		return def
	var f := float(v)
	if is_nan(f) or is_inf(f):
		return def
	return clampf(f, lo, hi)


func _sanitize_fixed(v: Variant, size: int, lo: int, hi: int, def: int) -> Array:
	# Fixed-size integer list: wrong type, wrong length or bad entries fall back to defaults.
	var out: Array = []
	out.resize(size)
	out.fill(def)
	if v is Array:
		var src: Array = v
		for i in range(mini(src.size(), size)):
			out[i] = _to_int(src[i], def, lo, hi)
	return out


func _sanitize_flags(v: Variant, size: int) -> Array:
	var out: Array = []
	out.resize(size)
	out.fill(false)
	if v is Array:
		var src: Array = v
		for i in range(mini(src.size(), size)):
			out[i] = src[i] if src[i] is bool else false
	return out


## Migrations between save versions. Each step keeps the existing progress; a save without
## a "version" key is the original version 1 layout (same keys as version 2).
func _migrate_data(src: Dictionary, from_version: int) -> Dictionary:
	var d := src.duplicate(true)
	if from_version < 1:
		# Version 0 (no version key): original layout, nothing to rename.
		from_version = 1
	if from_version < 2:
		# Version 1 -> 2: the "version" key was added; every value is validated afterwards
		# by sanitize_data(). Nothing is removed from the old save.
		d["version"] = 2
	return d


## Returns a clean, fully validated copy of any parsed save value. Never throws: wrong
## types, missing keys, wrong array sizes and out-of-range values fall back to safe values.
func sanitize_data(parsed: Variant) -> Dictionary:
	if not (parsed is Dictionary):
		return _default_data()
	var src: Dictionary = parsed
	var from_version := 0
	if _is_number(src.get("version", null)):
		from_version = clampi(int(src.get("version")), 0, SAVE_VERSION)
	var d := _migrate_data(src, from_version)
	var defaults := _default_data()

	d["version"] = SAVE_VERSION
	d["coins"] = _to_int(d.get("coins"), 0, 0, MAX_COINS)
	d["unlocked"] = _to_int(d.get("unlocked"), 1, 1, LEVEL_COUNT)
	d["rockets_level"] = _to_int(d.get("rockets_level"), 1, 1, 3)
	for key in ["kills", "rockets_fired", "nitro_used", "levels_done", "runs"]:
		d[key] = _to_int(d.get(key), 0, 0, MAX_COINS)
	d["music"] = _to_float(d.get("music"), 0.7, 0.0, 1.0)
	d["sfx"] = _to_float(d.get("sfx"), 0.8, 0.0, 1.0)
	d["fullscreen"] = d.get("fullscreen") if d.get("fullscreen") is bool else false

	d["stars"] = _sanitize_fixed(d.get("stars"), LEVEL_COUNT, 0, 3, 0)
	d["best_scores"] = _sanitize_fixed(d.get("best_scores"), LEVEL_COUNT, 0, MAX_COINS, 0)
	d["trophies"] = _sanitize_flags(d.get("trophies"), TROPHIES.size())

	# Upgrades: only the known ids, each clamped to its maximum level.
	var upgrades: Dictionary = (defaults["upgrades"] as Dictionary).duplicate()
	var src_up: Variant = d.get("upgrades", null)
	if src_up is Dictionary:
		var up: Dictionary = src_up
		for id in UPGRADE_ORDER:
			upgrades[id] = _to_int(up.get(id, 0), 0, 0, int(UPGRADES[id].max))
	d["upgrades"] = upgrades

	# Paints: only existing paints, no duplicates, "red" always owned.
	var owned: Array = []
	var src_owned: Variant = d.get("paints_owned", null)
	if src_owned is Array:
		for v in src_owned:
			if v is String and PAINTS.has(v) and not owned.has(v):
				owned.append(v)
	if not owned.has("red"):
		owned.push_front("red")
	var paint: Variant = d.get("paint", "red")
	if not (paint is String) or not PAINTS.has(paint):
		paint = "red"
	if not owned.has(paint):
		owned.append(paint)
	d["paint"] = paint
	d["paints_owned"] = owned

	# Vehicles: only a known, unlocked racer; otherwise the Spy Car ("").
	var total := 0
	for v in d["stars"]:
		total += int(v)
	var vid: Variant = d.get("vehicle", "")
	if not (vid is String) or str(vid) == "" or not VEHICLES.has(str(vid)) or total < int(VEHICLES[str(vid)].stars):
		vid = ""
	d["vehicle"] = vid

	# Progression coherence: a level that has stars or a record is unlocked, and so is the
	# next one. unlocked never goes down and never exceeds LEVEL_COUNT.
	var unlocked := int(d["unlocked"])
	for i in range(LEVEL_COUNT):
		if int(d["stars"][i]) > 0 or int(d["best_scores"][i]) > 0:
			unlocked = maxi(unlocked, mini(i + 2, LEVEL_COUNT))
	d["unlocked"] = clampi(unlocked, 1, LEVEL_COUNT)
	return d


# ---------------------------------------------------------------- save file

func _parse_json(text: String) -> Variant:
	# JSON.parse_string() logs an engine error for a broken document. A corrupted save or
	# level file is an expected case handled here, so parse without logging.
	if text.strip_edges() == "":
		return null
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return null
	return parser.data


func _is_valid_save_text(text: String) -> bool:
	var parsed: Variant = _parse_json(text)
	return parsed is Dictionary and not (parsed as Dictionary).is_empty()


func _load_save_file(path: String) -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = _parse_json(text)
	# An empty or non-dictionary document is treated as corrupted.
	if not (parsed is Dictionary) or (parsed as Dictionary).is_empty():
		return false
	data = sanitize_data(parsed)
	return true


func _write_raw(path: String, text: String) -> bool:
	# Write text through a temporary file, check it, then move it into place.
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	var verify := FileAccess.open(tmp, FileAccess.READ)
	var ok := verify != null and _parse_json(verify.get_as_text()) is Dictionary
	if verify != null:
		verify.close()
	if not ok:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var abs_path := ProjectSettings.globalize_path(path)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_path)
	if rename_err != OK:
		# Some file systems refuse to rename over an existing file: remove it first.
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(abs_path)
		rename_err = DirAccess.rename_absolute(abs_tmp, abs_path)
	if rename_err != OK:
		DirAccess.remove_absolute(abs_tmp)
		return false
	return true


func _write_atomic(path: String, bak: String, text: String) -> bool:
	# Never write data that cannot be parsed back as a save dictionary.
	var check: Variant = _parse_json(text)
	if not (check is Dictionary) or (check as Dictionary).is_empty():
		return false
	# Keep the previous valid save as the rolling backup before replacing it.
	if bak != "" and bak != path and FileAccess.file_exists(path):
		var old_text := FileAccess.get_file_as_string(path)
		if _is_valid_save_text(old_text):
			_write_raw(bak, old_text)
	return _write_raw(path, text)


func load_game() -> void:
	last_load_used_backup = false
	data = _default_data()
	if _load_save_file(save_path):
		return
	if backup_path != "" and _load_save_file(backup_path):
		last_load_used_backup = true
		# Repair the main file from the valid backup. Never in a test/automated run.
		if save_enabled and save_path != "":
			_write_atomic(save_path, "", JSON.stringify(data, "\t"))


func save_game() -> void:
	if not save_enabled:
		return
	# Sanitize a copy first so invalid data can never overwrite a valid save.
	data = sanitize_data(data)
	if not _write_atomic(save_path, backup_path, JSON.stringify(data, "\t")):
		push_warning("Sauvegarde non écrite : %s" % save_path)


func reset_save() -> void:
	data = _default_data()
	if save_enabled:
		var text := JSON.stringify(data, "\t")
		_write_atomic(save_path, backup_path, text)
		# Do not let an old progress come back from the backup after a reset.
		_write_raw(backup_path, text)


func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	data.coins = mini(MAX_COINS, maxi(0, _to_int(data.get("coins"), 0, 0, MAX_COINS) + amount))


func spend_coins(amount: int) -> bool:
	if amount < 0:
		return false
	var coins := _to_int(data.get("coins"), 0, 0, MAX_COINS)
	if coins < amount:
		return false
	data.coins = coins - amount
	return true


# ---------------------------------------------------------------- upgrades

func get_upgrade_level(id: String) -> int:
	if not UPGRADES.has(id):
		return 0
	var up: Variant = data.get("upgrades", null)
	if not (up is Dictionary):
		return 0
	return _to_int((up as Dictionary).get(id, 0), 0, 0, int(UPGRADES[id].max))


func get_upgrade_cost(id: String) -> int:
	if not UPGRADES.has(id):
		return -1
	var lvl := get_upgrade_level(id)
	var costs: Array = UPGRADES[id].costs
	if lvl >= costs.size():
		return -1
	return int(costs[lvl])


func buy_upgrade(id: String) -> bool:
	if not UPGRADES.has(id):
		return false
	var cost := get_upgrade_cost(id)
	if cost < 0 or not spend_coins(cost):
		return false
	if not (data.get("upgrades") is Dictionary):
		data["upgrades"] = (_default_data()["upgrades"] as Dictionary).duplicate()
	var max_lvl := int(UPGRADES[id].max)
	data.upgrades[id] = mini(get_upgrade_level(id) + 1, max_lvl)
	refresh_trophies()
	save_game()
	return true


func get_engine_mult() -> float:
	return 1.0 + 0.12 * get_upgrade_level("engine")


func get_grip_mult() -> float:
	return 1.0 + 0.10 * get_upgrade_level("grip")


func get_max_health() -> float:
	return 100.0 + 20.0 * get_upgrade_level("armor")


func get_gun_level() -> int:
	return 1 + get_upgrade_level("gun")


func get_gun_damage() -> float:
	return [9.0, 12.0, 16.0, 21.0, 28.0][get_upgrade_level("gun")]


func get_gun_interval() -> float:
	return [0.20, 0.17, 0.14, 0.115, 0.09][get_upgrade_level("gun")]


func get_nitro_max() -> float:
	return 100.0 + 25.0 * get_upgrade_level("nitro")


func get_nitro_mult() -> float:
	return 1.0 + 0.10 * get_upgrade_level("nitro")


func get_cash_mult() -> float:
	return 1.0 + 0.05 * get_upgrade_level("cash")


func get_rocket_count() -> int:
	return _to_int(data.get("rockets_level"), 1, 1, 3)


func get_next_rocket_cost() -> int:
	var lvl := get_rocket_count()
	if lvl >= ROCKET_COSTS.size():
		return -1
	return int(ROCKET_COSTS[lvl])


func buy_rocket_pack() -> bool:
	var cost := get_next_rocket_cost()
	if cost < 0 or not spend_coins(cost):
		return false
	data.rockets_level = mini(get_rocket_count() + 1, ROCKET_COSTS.size())
	save_game()
	return true


func owns_paint(id: String) -> bool:
	if not PAINTS.has(id):
		return false
	var owned: Variant = data.get("paints_owned", null)
	return owned is Array and (owned as Array).has(id)


func buy_paint(id: String) -> bool:
	if not PAINTS.has(id) or owns_paint(id):
		return false
	var cost := int(PAINTS[id].cost)
	if not spend_coins(cost):
		return false
	if not (data.get("paints_owned") is Array):
		data["paints_owned"] = ["red"]
	data.paints_owned.append(id)
	data.paint = id
	refresh_trophies()
	save_game()
	return true


func select_paint(id: String) -> void:
	if PAINTS.has(id) and owns_paint(id):
		data.paint = id
		save_game()


func _safe_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			tex = res
	if tex == null:
		push_warning("Texture manquante : %s" % path)
	_texture_cache[path] = tex
	return tex


func get_body_texture() -> Texture2D:
	var paint: Variant = data.get("paint", "red")
	var path := str(PAINTS["red"].tex)
	if paint is String and PAINTS.has(paint):
		path = str(PAINTS[paint].tex)
	return _safe_texture(path)


func get_gun_texture() -> Texture2D:
	return _safe_texture("res://assets/sprites/vehicles/spycar_gun%d.png" % clampi(get_gun_level(), 1, 5))


func is_vehicle_unlocked(id: String) -> bool:
	return VEHICLES.has(id) and total_stars() >= int(VEHICLES[id].stars)


## Racer chosen for the race missions, or "" when none is unlocked (Spy Car fallback).
func get_race_vehicle() -> String:
	if data.is_empty():
		return ""
	var raw: Variant = data.get("vehicle", "")
	var id := str(raw) if raw is String else ""
	return id if id != "" and is_vehicle_unlocked(id) else ""


func select_vehicle(id: String) -> bool:
	if not is_vehicle_unlocked(id):
		return false
	if str(data.get("vehicle", "")) != id:
		data.vehicle = id
		save_game()
	return true


func vehicle_texture(id: String, part: String) -> Texture2D:
	# part: "body", "gun" or "wheel" ("gun" may be "" = none)
	if not VEHICLES.has(id) or not (part in ["body", "gun", "wheel"]):
		return null
	var key := str(VEHICLES[id].get(part, ""))
	if key == "":
		return null
	return _safe_texture("res://assets/sprites/vehicles/%s.png" % key)


## Existing texture paths of the progressive damage stages for a vehicle base name.
func damage_stage_paths(base: String) -> Array:
	var full := "res://assets/sprites/vehicles/damage/%s_dmg2.png" % base
	if not ResourceLoader.exists(full):
		full = "res://assets/sprites/vehicles/damage/%s_dmg1.png" % base
	var paths: Array = []
	if not ResourceLoader.exists(full):
		return paths
	for i in range(1, 6):
		var path := full if i == 4 else "res://assets/sprites/vehicles/damage/stages/%s_s%d.webp" % [base, i]
		if ResourceLoader.exists(path):
			paths.append(path)
	return paths


## Progressive damage: 5 stages from light cracks to the wreck. Stage 4 is the full-crack
## texture (_dmg2, or _dmg1 for bikes); all stages are generated with the HD bodies by
## tools/redraw_vehicle_bodies.py (or tools/make_damage_stages.py).
func damage_stage_textures(base: String) -> Array:
	var stages: Array = []
	for path in damage_stage_paths(base):
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			stages.append(res if res is Texture2D else null)
		else:
			stages.append(null)
	return stages


func vehicle_damage_stages(vid: String) -> Array:
	if not VEHICLES.has(vid):
		return []
	return damage_stage_textures(str(VEHICLES[vid].body))


# ---------------------------------------------------------------- levels

## Validates a level document: keeps only well-formed entries and requires objects, ground
## and a positive finish line. Returns {} for a missing or unusable level.
func _sanitize_level_data(src: Dictionary) -> Dictionary:
	var d := src.duplicate(true)
	for key in ["objects", "ground", "decor", "decor2"]:
		var arr: Array = []
		var v: Variant = d.get(key, [])
		if v is Array:
			for item in v:
				if item is Dictionary:
					arr.append(item)
		d[key] = arr
	if not (d.get("tiles") is Dictionary):
		d["tiles"] = {}
	var fx: Variant = d.get("finish_x", null)
	if not _is_number(fx) or (fx is float and (is_nan(fx) or is_inf(fx))) or float(fx) <= 0.0:
		return {}
	var loc: Variant = d.get("location", 1)
	d["location"] = _to_int(loc, 1, 1, 4)
	var lid: Variant = d.get("id", 0)
	d["id"] = _to_int(lid, 0, 0, LEVEL_COUNT)
	if (d["objects"] as Array).is_empty() or (d["ground"] as Array).is_empty():
		return {}
	return d


func get_level_data(n: int) -> Dictionary:
	if n < 1 or n > LEVEL_COUNT:
		return {}
	if _level_cache.has(n):
		return _level_cache[n]
	var path := "res://assets/data/levels/level%d.json" % n
	var d: Dictionary = {}
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var text := f.get_as_text()
			f.close()
			var parsed: Variant = _parse_json(text)
			if parsed is Dictionary:
				d = _sanitize_level_data(parsed)
			else:
				push_warning("Niveau %d illisible : %s" % [n, path])
	_level_cache[n] = d
	return d


## True when level n exists and its data is usable.
func is_valid_level(n: int) -> bool:
	return not get_level_data(n).is_empty()


func get_level_thresholds(n: int) -> Array:
	if _threshold_cache.has(n):
		return _threshold_cache[n]
	var d := get_level_data(n)
	var max_cash := 0.0
	var objects: Variant = d.get("objects", [])
	if objects is Array:
		for o in objects:
			if not (o is Dictionary):
				continue
			var t: String = str((o as Dictionary).get("type", ""))
			if PICKUP_VALUES.has(t):
				max_cash += float(PICKUP_VALUES[t])
	var t2 := int(max_cash * 0.45) + 150
	var t3 := int(max_cash * 0.70) + 300
	_threshold_cache[n] = [t2, t3]
	return _threshold_cache[n]


## Cash prize for finishing a race mission (10-12) at the given place (1 = winner).
func get_race_prize(n: int, place: int) -> int:
	if n < 10 or n > 12 or place < 1:
		return 0
	return int(RACE_PRIZES[mini(place - 1, RACE_PRIZES.size() - 1)])


func is_level_unlocked(n: int) -> bool:
	if n < 1 or n > LEVEL_COUNT:
		return false
	return n <= _to_int(data.get("unlocked"), 1, 1, LEVEL_COUNT)


func total_stars() -> int:
	var s := 0
	var arr: Variant = data.get("stars", null)
	if arr is Array:
		var src: Array = arr
		for i in range(mini(src.size(), LEVEL_COUNT)):
			s += _to_int(src[i], 0, 0, 3)
	return s


func get_location(n: int) -> int:
	return clampi((clampi(n, 1, LEVEL_COUNT) - 1) / 3, 0, 3)


func get_location_name(n: int) -> String:
	return LOCATION_NAMES[get_location(n)]


func _stat_int(key: String) -> int:
	return _to_int(data.get(key), 0, 0, MAX_COINS)


func complete_level(n: int, stars: int, score: int, coins_earned: int, kills: int, rockets_fired: int, nitro_used: float) -> Array:
	if n < 1 or n > LEVEL_COUNT:
		return []
	var idx := n - 1
	# Repair the fixed arrays if data was modified outside load_game().
	if not (data.get("stars") is Array) or (data.stars as Array).size() != LEVEL_COUNT:
		data["stars"] = _sanitize_fixed(data.get("stars"), LEVEL_COUNT, 0, 3, 0)
	if not (data.get("best_scores") is Array) or (data.best_scores as Array).size() != LEVEL_COUNT:
		data["best_scores"] = _sanitize_fixed(data.get("best_scores"), LEVEL_COUNT, 0, MAX_COINS, 0)
	data.stars[idx] = clampi(maxi(int(data.stars[idx]), stars), 0, 3)
	data.best_scores[idx] = clampi(maxi(int(data.best_scores[idx]), score), 0, MAX_COINS)
	add_coins(maxi(0, coins_earned))
	data.kills = mini(MAX_COINS, _stat_int("kills") + maxi(0, kills))
	data.rockets_fired = mini(MAX_COINS, _stat_int("rockets_fired") + maxi(0, rockets_fired))
	data.nitro_used = mini(MAX_COINS, _stat_int("nitro_used") + maxi(0, int(round(nitro_used))))
	data.levels_done = mini(MAX_COINS, _stat_int("levels_done") + 1)
	data.runs = mini(MAX_COINS, _stat_int("runs") + 1)
	if n < LEVEL_COUNT:
		data.unlocked = clampi(maxi(_to_int(data.get("unlocked"), 1, 1, LEVEL_COUNT), n + 1), 1, LEVEL_COUNT)
	var newly := refresh_trophies()
	save_game()
	return newly


func fail_level(coins_earned: int) -> int:
	var kept := int(maxi(0, coins_earned) * 0.25)
	add_coins(kept)
	data.runs = mini(MAX_COINS, _stat_int("runs") + 1)
	save_game()
	return kept


func _owned_paint_count() -> int:
	var owned: Variant = data.get("paints_owned", null)
	return (owned as Array).size() if owned is Array else 0


func _star_at(i: int) -> int:
	var arr: Variant = data.get("stars", null)
	if arr is Array and i >= 0 and i < (arr as Array).size():
		return _to_int((arr as Array)[i], 0, 0, 3)
	return 0


func _trophy_earned(id: String) -> bool:
	match id:
		"kills10": return _stat_int("kills") >= 10
		"kills50": return _stat_int("kills") >= 50
		"kills500": return _stat_int("kills") >= 500
		"stars18": return total_stars() >= 18
		"stars36": return total_stars() >= 36
		"painter": return _owned_paint_count() >= 2
		"rockets25": return _stat_int("rockets_fired") >= 25
		"gunmax": return get_upgrade_level("gun") >= 4
		"nitro50": return _stat_int("nitro_used") >= 50
		"maxed":
			for u in UPGRADE_ORDER:
				if get_upgrade_level(u) < int(UPGRADES[u].max):
					return false
			return true
		"winner":
			for i in [2, 5, 8, 11]:
				if _star_at(i) <= 0:
					return false
			return true
		"elite":
			for i in range(LEVEL_COUNT):
				if _star_at(i) < 3:
					return false
			return true
	return false


func refresh_trophies() -> Array:
	var newly: Array = []
	var arr: Variant = data.get("trophies", null)
	if not (arr is Array) or (arr as Array).size() < TROPHIES.size():
		data["trophies"] = _sanitize_flags(arr, TROPHIES.size())
	for i in range(TROPHIES.size()):
		if not (data.trophies[i] is bool):
			data.trophies[i] = false
		var earned := _trophy_earned(str(TROPHIES[i].id))
		if earned and not bool(data.trophies[i]):
			data.trophies[i] = true
			newly.append(TROPHIES[i].name)
	return newly


func trophy_progress(id: String) -> String:
	match id:
		"kills10": return "%d / 10" % mini(_stat_int("kills"), 10)
		"kills50": return "%d / 50" % mini(_stat_int("kills"), 50)
		"kills500": return "%d / 500" % mini(_stat_int("kills"), 500)
		"stars18": return "%d / 18" % mini(total_stars(), 18)
		"stars36": return "%d / 36" % mini(total_stars(), 36)
		"painter": return "%d / 2" % mini(_owned_paint_count(), 2)
		"rockets25": return "%d / 25" % mini(_stat_int("rockets_fired"), 25)
		"gunmax": return "%d / 4" % get_upgrade_level("gun")
		"nitro50": return "%d / 50" % mini(_stat_int("nitro_used"), 50)
		"maxed":
			var c := 0
			for u in UPGRADE_ORDER:
				c += get_upgrade_level(u)
			return "%d / 28" % c
		"winner":
			var c2 := 0
			for i in [2, 5, 8, 11]:
				if _star_at(i) > 0:
					c2 += 1
			return "%d / 4" % c2
		"elite":
			var c3 := 0
			for i in range(LEVEL_COUNT):
				if _star_at(i) >= 3:
					c3 += 1
			return "%d / 12" % c3
	return ""
