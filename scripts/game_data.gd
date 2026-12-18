extends Node
## GameData autoload: save file, upgrades, shop, trophies, level helpers.

const SAVE_PATH := "user://save.json"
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
var _level_cache: Dictionary = {}
var _threshold_cache: Dictionary = {}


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


func load_game() -> void:
	data = _default_data()
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				for k in parsed.keys():
					if data.has(k):
						data[k] = parsed[k]
	# Sanity checks / migrations
	for key in ["stars", "best_scores", "trophies"]:
		var arr: Array = data[key]
		while arr.size() < LEVEL_COUNT:
			arr.append(0 if key != "trophies" else false)
		if arr.size() > LEVEL_COUNT:
			arr.resize(LEVEL_COUNT)
	for id in UPGRADE_ORDER:
		if not data.upgrades.has(id):
			data.upgrades[id] = 0
		data.upgrades[id] = clampi(int(data.upgrades[id]), 0, int(UPGRADES[id].max))
	if not PAINTS.has(data.paint):
		data.paint = "red"
	if not data.paints_owned.has(data.paint):
		data.paints_owned.append(data.paint)
	var vid := str(data.vehicle)
	if not is_vehicle_unlocked(vid):
		vid = ""
	data.vehicle = vid
	data.unlocked = clampi(int(data.unlocked), 1, LEVEL_COUNT)
	data.rockets_level = clampi(int(data.rockets_level), 1, 3)
	data.coins = maxi(0, int(data.coins))


func save_game() -> void:
	if not save_enabled:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func reset_save() -> void:
	data = _default_data()
	save_game()


func add_coins(amount: int) -> void:
	data.coins = maxi(0, int(data.coins) + amount)


func spend_coins(amount: int) -> bool:
	if int(data.coins) < amount:
		return false
	data.coins = int(data.coins) - amount
	return true


# ---------------------------------------------------------------- upgrades

func get_upgrade_level(id: String) -> int:
	return int(data.upgrades.get(id, 0))


func get_upgrade_cost(id: String) -> int:
	var lvl := get_upgrade_level(id)
	var costs: Array = UPGRADES[id].costs
	if lvl >= costs.size():
		return -1
	return int(costs[lvl])


func buy_upgrade(id: String) -> bool:
	var cost := get_upgrade_cost(id)
	if cost < 0 or not spend_coins(cost):
		return false
	data.upgrades[id] = get_upgrade_level(id) + 1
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
	return int(data.rockets_level)


func get_next_rocket_cost() -> int:
	var lvl := int(data.rockets_level)
	if lvl >= 3:
		return -1
	return int(ROCKET_COSTS[lvl])


func buy_rocket_pack() -> bool:
	var cost := get_next_rocket_cost()
	if cost < 0 or not spend_coins(cost):
		return false
	data.rockets_level = int(data.rockets_level) + 1
	save_game()
	return true


func owns_paint(id: String) -> bool:
	return data.paints_owned.has(id)


func buy_paint(id: String) -> bool:
	if owns_paint(id) or not PAINTS.has(id):
		return false
	var cost := int(PAINTS[id].cost)
	if not spend_coins(cost):
		return false
	data.paints_owned.append(id)
	data.paint = id
	refresh_trophies()
	save_game()
	return true


func select_paint(id: String) -> void:
	if owns_paint(id):
		data.paint = id
		save_game()


func get_body_texture() -> Texture2D:
	return load(PAINTS[data.paint].tex)


func get_gun_texture() -> Texture2D:
	return load("res://assets/sprites/vehicles/spycar_gun%d.png" % get_gun_level())


func is_vehicle_unlocked(id: String) -> bool:
	return VEHICLES.has(id) and total_stars() >= int(VEHICLES[id].stars)


## Racer chosen for the race missions, or "" when none is unlocked (Spy Car fallback).
func get_race_vehicle() -> String:
	if data.is_empty():
		return ""
	var id := str(data.get("vehicle", ""))
	return id if is_vehicle_unlocked(id) else ""


func select_vehicle(id: String) -> bool:
	if not is_vehicle_unlocked(id):
		return false
	if str(data.get("vehicle", "")) != id:
		data.vehicle = id
		save_game()
	return true


func vehicle_texture(id: String, part: String) -> Texture2D:
	# part: "body", "gun" or "wheel" ("" = none)
	if not VEHICLES.has(id):
		return null
	var key := str(VEHICLES[id].get(part, ""))
	if key == "":
		return null
	return load("res://assets/sprites/vehicles/%s.png" % key)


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


## Progressive damage: 5 stages from light cracks to the wreck. Stage 4 is the original
## full-crack texture (_dmg2, or _dmg1 for bikes); the other stages come from
## tools/make_damage_stages.py.
func damage_stage_textures(base: String) -> Array:
	var stages: Array = []
	for path in damage_stage_paths(base):
		stages.append(load(path))
	return stages


func vehicle_damage_stages(vid: String) -> Array:
	if not VEHICLES.has(vid):
		return []
	return damage_stage_textures(str(VEHICLES[vid].body))


# ---------------------------------------------------------------- levels

func get_level_data(n: int) -> Dictionary:
	if _level_cache.has(n):
		return _level_cache[n]
	var path := "res://assets/data/levels/level%d.json" % n
	var f := FileAccess.open(path, FileAccess.READ)
	var d: Dictionary = {}
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			d = parsed
	_level_cache[n] = d
	return d


func get_level_thresholds(n: int) -> Array:
	if _threshold_cache.has(n):
		return _threshold_cache[n]
	var d := get_level_data(n)
	var max_cash := 0.0
	for o in d.get("objects", []):
		var t: String = str(o.get("type", ""))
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
	return n <= int(data.unlocked)


func total_stars() -> int:
	var s := 0
	for v in data.stars:
		s += int(v)
	return s


func get_location(n: int) -> int:
	return clampi((n - 1) / 3, 0, 3)


func get_location_name(n: int) -> String:
	return LOCATION_NAMES[get_location(n)]


func complete_level(n: int, stars: int, score: int, coins_earned: int, kills: int, rockets_fired: int, nitro_used: float) -> Array:
	var idx := n - 1
	data.stars[idx] = maxi(int(data.stars[idx]), stars)
	data.best_scores[idx] = maxi(int(data.best_scores[idx]), score)
	add_coins(coins_earned)
	data.kills = int(data.kills) + kills
	data.rockets_fired = int(data.rockets_fired) + rockets_fired
	data.nitro_used = int(data.nitro_used) + int(nitro_used)
	data.levels_done = int(data.levels_done) + 1
	data.runs = int(data.runs) + 1
	if n < LEVEL_COUNT:
		data.unlocked = maxi(int(data.unlocked), n + 1)
	var newly := refresh_trophies()
	save_game()
	return newly


func fail_level(coins_earned: int) -> int:
	var kept := int(coins_earned * 0.25)
	add_coins(kept)
	data.runs = int(data.runs) + 1
	save_game()
	return kept


func _trophy_earned(id: String) -> bool:
	match id:
		"kills10": return int(data.kills) >= 10
		"kills50": return int(data.kills) >= 50
		"kills500": return int(data.kills) >= 500
		"stars18": return total_stars() >= 18
		"stars36": return total_stars() >= 36
		"painter": return data.paints_owned.size() >= 2
		"rockets25": return int(data.rockets_fired) >= 25
		"gunmax": return get_upgrade_level("gun") >= 4
		"nitro50": return int(data.nitro_used) >= 50
		"maxed":
			for u in UPGRADE_ORDER:
				if get_upgrade_level(u) < int(UPGRADES[u].max):
					return false
			return true
		"winner":
			for i in [2, 5, 8, 11]:
				if int(data.stars[i]) <= 0:
					return false
			return true
		"elite":
			for v in data.stars:
				if int(v) < 3:
					return false
			return true
	return false


func refresh_trophies() -> Array:
	var newly: Array = []
	for i in range(TROPHIES.size()):
		var earned := _trophy_earned(TROPHIES[i].id)
		if earned and not bool(data.trophies[i]):
			data.trophies[i] = true
			newly.append(TROPHIES[i].name)
	return newly


func trophy_progress(id: String) -> String:
	match id:
		"kills10": return "%d / 10" % mini(int(data.kills), 10)
		"kills50": return "%d / 50" % mini(int(data.kills), 50)
		"kills500": return "%d / 500" % mini(int(data.kills), 500)
		"stars18": return "%d / 18" % mini(total_stars(), 18)
		"stars36": return "%d / 36" % mini(total_stars(), 36)
		"painter": return "%d / 2" % mini(data.paints_owned.size(), 2)
		"rockets25": return "%d / 25" % mini(int(data.rockets_fired), 25)
		"gunmax": return "%d / 4" % get_upgrade_level("gun")
		"nitro50": return "%d / 50" % mini(int(data.nitro_used), 50)
		"maxed":
			var c := 0
			for u in UPGRADE_ORDER:
				c += get_upgrade_level(u)
			return "%d / 28" % c
		"winner":
			var c2 := 0
			for i in [2, 5, 8, 11]:
				if int(data.stars[i]) > 0:
					c2 += 1
			return "%d / 4" % c2
		"elite":
			var c3 := 0
			for v in data.stars:
				if int(v) >= 3:
					c3 += 1
			return "%d / 12" % c3
	return ""
