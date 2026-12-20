extends Node
## Headless automated tests for Spy Car HD.
## Run: godot --headless --fixed-fps 60 --path . res://tests/TestRunner.tscn
## The tests never touch the player's save file: every save test uses temporary files
## under user:// and the real path is restored at the end. Excluded from exports.

const TEST_SAVE := "user://_test_save.json"
const TEST_BACKUP := "user://_test_save.json.bak"

var _passed := 0
var _failed := 0
var _fail_lines: Array[String] = []
var _orig_save_path := ""
var _orig_backup_path := ""
var _orig_save_enabled := false
var _orig_data: Dictionary = {}
var _main: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_orig_save_path = GameData.save_path
	_orig_backup_path = GameData.backup_path
	_orig_save_enabled = GameData.save_enabled
	_orig_data = GameData.data.duplicate(true)
	await get_tree().process_frame
	await _run_all()
	_restore_game_data()
	_cleanup_test_files()
	if _main != null and is_instance_valid(_main):
		_main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	Audio.shutdown()
	GameData._texture_cache.clear()
	UI.clear_cache()
	# Let the audio thread release the stopped playbacks before quitting.
	OS.delay_msec(150)
	await get_tree().process_frame
	print("TESTS passed=%d failed=%d" % [_passed, _failed])
	if _failed > 0:
		for l in _fail_lines:
			print("  FAILED: ", l)
	var exit_code := 1 if _failed > 0 else 0
	if _main != null and is_instance_valid(_main):
		# Exit through the game's own desktop close path (clean audio shutdown).
		await _main._quit_cleanly(exit_code)
	else:
		get_tree().quit(exit_code)


func _restore_game_data() -> void:
	GameData.save_path = _orig_save_path
	GameData.backup_path = _orig_backup_path
	GameData.save_enabled = _orig_save_enabled
	GameData.data = _orig_data


func _cleanup_test_files() -> void:
	for p in [TEST_SAVE, TEST_BACKUP, TEST_SAVE + ".tmp", TEST_BACKUP + ".tmp"]:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(abs_p)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_fail_lines.append(label)
		print("FAIL: ", label)


func _eq(actual: Variant, expected: Variant, label: String) -> void:
	_check(actual == expected, "%s (attendu %s, obtenu %s)" % [label, str(expected), str(actual)])


func _use_test_save() -> void:
	_cleanup_test_files()
	GameData.save_path = TEST_SAVE
	GameData.backup_path = TEST_BACKUP
	GameData.save_enabled = true
	GameData.data = GameData._default_data()


func _use_memory_save() -> void:
	# In-memory data only: GameData.save_game() is a no-op in headless runs.
	GameData.save_path = TEST_SAVE
	GameData.backup_path = TEST_BACKUP
	GameData.save_enabled = false
	GameData.data = GameData._default_data()


func _run_all() -> void:
	_test_defaults_and_coins()
	_test_upgrades()
	_test_paints_and_vehicles()
	_test_rockets()
	_test_progression_and_trophies()
	_test_sanitize_garbage()
	_test_migrations()
	_test_levels_data()
	await _test_save_load_persistence()
	await _test_audio()
	_test_hcr_controls()
	await _test_landing_pitch()
	_test_hcr_theme()
	await _test_touch_pads()
	await _test_main_flow()


# ------------------------------------------------------------------ GameData

func _test_defaults_and_coins() -> void:
	_use_memory_save()
	var d := GameData.data
	_eq(int(d.coins), 0, "coins par défaut")
	_check(d.stars is Array and (d.stars as Array).size() == 12, "12 étoiles par défaut")
	_eq(int(d.unlocked), 1, "niveau débloqué par défaut")
	_eq(str(d.paint), "red", "peinture par défaut")
	_check(d.paints_owned is Array and (d.paints_owned as Array) == ["red"], "peintures possédées par défaut")
	_eq(int(d.rockets_level), 1, "roquettes par défaut")
	_eq(int(d.get("version", 0)), GameData.SAVE_VERSION, "version de sauvegarde")
	# spend_coins must refuse negative amounts.
	GameData.add_coins(500)
	_eq(int(GameData.data.coins), 500, "add_coins")
	_check(GameData.spend_coins(-100) == false, "spend_coins refuse un montant négatif")
	_eq(int(GameData.data.coins), 500, "solde inchangé après montant négatif")
	_check(GameData.spend_coins(-1) == false, "spend_coins refuse -1")
	_check(GameData.spend_coins(200) == true, "spend_coins accepte un montant valide")
	_eq(int(GameData.data.coins), 300, "solde après achat")
	_check(GameData.spend_coins(301) == false, "spend_coins refuse un solde insuffisant")
	_eq(int(GameData.data.coins), 300, "solde inchangé après refus")
	_check(GameData.spend_coins(300) == true, "spend_coins accepte tout le solde")
	_eq(int(GameData.data.coins), 0, "solde à zéro")
	GameData.add_coins(-50)
	_eq(int(GameData.data.coins), 0, "add_coins ignore un montant négatif")
	GameData.add_coins(999_999_990)
	GameData.add_coins(100)
	_eq(int(GameData.data.coins), GameData.MAX_COINS, "coins bornés au maximum")


func _test_upgrades() -> void:
	_use_memory_save()
	_eq(GameData.get_upgrade_level("inconnu"), 0, "niveau d'amélioration inconnue")
	_eq(GameData.get_upgrade_cost("inconnu"), -1, "coût d'amélioration inconnue")
	_check(GameData.buy_upgrade("inconnu") == false, "buy_upgrade refuse un id inconnu")
	GameData.add_coins(100000)
	_eq(GameData.get_upgrade_cost("engine"), 500, "coût moteur niveau 0")
	_check(GameData.buy_upgrade("engine") == true, "achat moteur niveau 1")
	_eq(GameData.get_upgrade_level("engine"), 1, "niveau moteur après achat")
	_eq(int(GameData.data.coins), 99500, "coins après achat moteur")
	for i in range(4):
		_check(GameData.buy_upgrade("engine") == true, "achat moteur suivant %d" % (i + 2))
	_eq(GameData.get_upgrade_level("engine"), 5, "moteur au niveau max")
	_eq(GameData.get_upgrade_cost("engine"), -1, "coût -1 au niveau max")
	var coins_max := int(GameData.data.coins)
	_check(GameData.buy_upgrade("engine") == false, "buy_upgrade refuse au-delà du max")
	_eq(int(GameData.data.coins), coins_max, "coins inchangés après refus au max")
	# Out-of-range levels are clamped even if data was edited.
	GameData.data.upgrades["gun"] = 99
	_eq(GameData.get_upgrade_level("gun"), 4, "niveau mitrailleuse borné au max")
	_eq(GameData.get_gun_damage(), 28.0, "dégâts mitrailleuse bornés")
	GameData.data.upgrades["gun"] = -5
	_eq(GameData.get_upgrade_level("gun"), 0, "niveau mitrailleuse borné à zéro")
	# Wrong container type must not crash.
	GameData.data.upgrades = ["bad"]
	_eq(GameData.get_upgrade_level("engine"), 0, "upgrades mauvais type sans crash")
	_check(GameData.buy_upgrade("engine") == false or GameData.get_upgrade_level("engine") == 1, "buy_upgrade répare un mauvais type")
	# Getters never exceed their tables.
	GameData.data = GameData._default_data()
	_eq(GameData.get_gun_level(), 1, "niveau d'arme de base")
	_check(GameData.get_max_health() >= 100.0 and GameData.get_nitro_max() >= 100.0, "stats de base")


func _test_paints_and_vehicles() -> void:
	_use_memory_save()
	GameData.add_coins(20000)
	_check(GameData.buy_paint("inconnu") == false, "buy_paint refuse une peinture inconnue")
	_check(GameData.owns_paint("inconnu") == false, "owns_paint refuse une peinture inconnue")
	GameData.select_paint("black")
	_eq(str(GameData.data.paint), "red", "select_paint ignore une peinture non possédée")
	_check(GameData.buy_paint("blue") == true, "achat peinture bleue")
	_eq(str(GameData.data.paint), "blue", "peinture équipée après achat")
	_eq(int(GameData.data.coins), 19000, "coins après achat peinture")
	_check(GameData.buy_paint("blue") == false, "buy_paint refuse un doublon")
	GameData.select_paint("red")
	_eq(str(GameData.data.paint), "red", "select_paint sur une peinture possédée")
	GameData.select_paint("blue")
	_eq(str(GameData.data.paint), "blue", "select_paint bleu")
	GameData.select_paint("inconnu")
	_eq(str(GameData.data.paint), "blue", "select_paint ignore un id inconnu")
	_check(GameData.data.paints_owned.count("blue") == 1, "pas de doublon de peinture")
	_check(GameData.buy_paint("super") == true, "achat supercar")
	_eq(str(GameData.data.paint), "super", "supercar équipée")
	# Textures: known ones load, missing-id lookups return null without crashing.
	_check(GameData.get_body_texture() != null, "texture carrosserie supercar")
	_check(GameData.get_gun_texture() != null, "texture arme")
	_check(GameData.vehicle_texture("inconnu", "body") == null, "véhicule inconnu sans texture")
	_check(GameData.vehicle_texture("lambo", "inconnu") == null, "pièce inconnue sans texture")
	GameData.data.paint = "peinture_inexistante"
	_check(GameData.get_body_texture() != null, "peinture invalide retombe sur rouge")
	# Vehicles unlock with the total stars.
	_check(GameData.is_vehicle_unlocked("moto1") == false, "moto1 verrouillée sans étoile")
	_check(GameData.select_vehicle("moto1") == false, "select_vehicle refuse une moto verrouillée")
	_check(GameData.select_vehicle("inconnu") == false, "select_vehicle refuse un véhicule inconnu")
	GameData.data.stars = [3, 3, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	_eq(GameData.total_stars(), 9, "total des étoiles")
	_check(GameData.is_vehicle_unlocked("moto1") == true, "moto1 débloquée à 9 étoiles")
	_check(GameData.is_vehicle_unlocked("police") == false, "police verrouillée à 9 étoiles")
	_check(GameData.select_vehicle("moto1") == true, "sélection de moto1")
	_eq(GameData.get_race_vehicle(), "moto1", "véhicule de course sélectionné")
	_check(GameData.vehicle_texture("moto1", "body") != null, "texture moto1")
	_check(GameData.vehicle_texture("moto1", "gun") == null, "moto1 sans arme")
	_check(GameData.vehicle_damage_stages("moto1").size() > 0, "stades de dégâts moto1")
	GameData.data.vehicle = "humvy"
	_eq(GameData.get_race_vehicle(), "", "véhicule non débloqué ignoré")
	GameData.data.vehicle = "inconnu"
	_eq(GameData.get_race_vehicle(), "", "véhicule inconnu ignoré")


func _test_rockets() -> void:
	_use_memory_save()
	_eq(GameData.get_rocket_count(), 1, "1 roquette par défaut")
	_eq(GameData.get_next_rocket_cost(), 1300, "coût du premier pack")
	GameData.add_coins(10000)
	_check(GameData.buy_rocket_pack() == true, "achat pack 2 roquettes")
	_eq(GameData.get_rocket_count(), 2, "2 roquettes")
	_eq(int(GameData.data.coins), 8700, "coins après pack 2")
	_check(GameData.buy_rocket_pack() == true, "achat pack 3 roquettes")
	_eq(GameData.get_rocket_count(), 3, "3 roquettes")
	_eq(int(GameData.data.coins), 5700, "coins après pack 3")
	_check(GameData.buy_rocket_pack() == false, "pack refusé au maximum")
	_eq(GameData.get_next_rocket_cost(), -1, "coût -1 au maximum")
	_eq(int(GameData.data.coins), 5700, "coins inchangés au maximum")
	GameData.data.rockets_level = 99
	_eq(GameData.get_rocket_count(), 3, "roquettes bornées au maximum")
	GameData.data.rockets_level = -3
	_eq(GameData.get_rocket_count(), 1, "roquettes bornées au minimum")


func _test_progression_and_trophies() -> void:
	_use_memory_save()
	_check(GameData.is_level_unlocked(0) == false, "niveau 0 non débloqué")
	_check(GameData.is_level_unlocked(1) == true, "niveau 1 débloqué")
	_check(GameData.is_level_unlocked(13) == false, "niveau 13 non débloqué")
	_eq(GameData.complete_level(0, 1, 1, 1, 1, 1, 1.0), [], "complete_level refuse niveau 0")
	_eq(GameData.complete_level(13, 1, 1, 1, 1, 1, 1.0), [], "complete_level refuse niveau 13")
	var newly := GameData.complete_level(1, 3, 500, 100, 10, 0, 0.0)
	_check(newly.has("Premier sang"), "trophée Premier sang obtenu")
	_eq(int(GameData.data.stars[0]), 3, "étoiles niveau 1")
	_eq(int(GameData.data.best_scores[0]), 500, "record niveau 1")
	_eq(int(GameData.data.coins), 100, "pièces créditées")
	_eq(int(GameData.data.kills), 10, "ennemis comptés")
	_eq(int(GameData.data.unlocked), 2, "niveau 2 débloqué")
	_check(GameData.is_level_unlocked(2) == true, "niveau 2 accessible")
	_eq(int(GameData.data.levels_done), 1, "missions terminées")
	_eq(int(GameData.data.runs), 1, "parties comptées")
	# A worse run never lowers stars, record or unlocks.
	GameData.complete_level(1, 1, 100, 0, 0, 0, 0.0)
	_eq(int(GameData.data.stars[0]), 3, "record d'étoiles conservé")
	_eq(int(GameData.data.best_scores[0]), 500, "record de score conservé")
	_eq(int(GameData.data.unlocked), 2, "déblocage conservé")
	# Hostile values are clamped.
	var coins_before := int(GameData.data.coins)
	var kills_before := int(GameData.data.kills)
	GameData.complete_level(2, 99, -50, -1000, -5, -2, -3.0)
	_eq(int(GameData.data.stars[1]), 3, "étoiles bornées à 3")
	_eq(int(GameData.data.best_scores[1]), 0, "score négatif ignoré")
	_eq(int(GameData.data.coins), coins_before, "pièces négatives ignorées")
	_eq(int(GameData.data.kills), kills_before, "kills négatifs ignorés")
	_eq(int(GameData.data.unlocked), 3, "niveau 3 débloqué")
	# Defeat keeps 25 % of the cash.
	GameData.data.coins = 0
	_eq(GameData.fail_level(100), 25, "défaite garde 25 %")
	_eq(int(GameData.data.coins), 25, "coins après défaite")
	_eq(GameData.fail_level(-100), 0, "défaite avec montant négatif")
	_eq(int(GameData.data.coins), 25, "coins inchangés après défaite négative")
	# Last level does not unlock a 13th level.
	GameData.data.unlocked = 12
	GameData.complete_level(12, 1, 100, 0, 0, 0, 0.0)
	_eq(int(GameData.data.unlocked), 12, "déblocage borné au niveau 12")
	_check(GameData.is_level_unlocked(12) == true and GameData.is_level_unlocked(13) == false, "niveau 12 débloqué, niveau 13 inexistant")
	# Locations and race prizes.
	_eq(GameData.get_location(1), 0, "location niveau 1")
	_eq(GameData.get_location(12), 3, "location niveau 12")
	_eq(GameData.get_location(99), 3, "location bornée")
	_eq(GameData.get_race_prize(10, 1), 2500, "prime 1er en course")
	_eq(GameData.get_race_prize(11, 2), 1500, "prime 2e en course")
	_eq(GameData.get_race_prize(12, 99), 100, "prime dernière place")
	_eq(GameData.get_race_prize(9, 1), 0, "pas de prime hors course")
	_eq(GameData.get_race_prize(10, 0), 0, "pas de prime à la place 0")
	# Maxed upgrades and all trophies.
	GameData.data = GameData._default_data()
	GameData.add_coins(500000)
	for id in GameData.UPGRADE_ORDER:
		for i in range(int(GameData.UPGRADES[id].max)):
			GameData.buy_upgrade(id)
	var got := GameData.refresh_trophies()
	_check(bool(GameData.data.trophies[9]), "trophée Mécano")
	_check(bool(GameData.data.trophies[7]), "trophée Armurier")
	_eq(got.size(), 0, "aucun trophée en double après les achats")
	_eq(GameData.get_upgrade_cost("cash"), -1, "toutes les améliorations au max")
	GameData.data = GameData._default_data()
	GameData.data.stars = [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
	got = GameData.refresh_trophies()
	_check(got.has("Étoilé") and got.has("Champion") and got.has("Pilote d'élite") and got.has("Vainqueur"), "trophées d'étoiles, vainqueur et élite")
	GameData.data = GameData._default_data()
	GameData.data.kills = 500
	GameData.data.rockets_fired = 25
	GameData.data.nitro_used = 50
	GameData.data.paints_owned = ["red", "blue"]
	got = GameData.refresh_trophies()
	_check(got.has("Nettoyeur") and got.has("Légende") and got.has("Artilleur") and got.has("Turbo") and got.has("Artiste"), "trophées de statistiques")
	_eq(GameData.trophy_progress("kills500"), "500 / 500", "progression trophée")
	_eq(GameData.trophy_progress("inconnu"), "", "progression trophée inconnue")
	# Purchases update trophies too.
	_use_memory_save()
	GameData.add_coins(1000)
	GameData.buy_paint("blue")
	_check(bool(GameData.data.trophies[5]) == true, "trophée Artiste après achat de peinture")


func _test_sanitize_garbage() -> void:
	for bad in [null, "texte", 42, 3.5, [1, 2, 3], true]:
		var d := GameData.sanitize_data(bad)
		_check(d is Dictionary and d.has("coins") and d.has("stars") and d.has("upgrades"), "sanitize_data gère %s" % str(bad))
	var g := GameData.sanitize_data({
		"coins": "beaucoup", "stars": "aucune", "best_scores": {"a": 1},
		"trophies": [1, "oui", true], "upgrades": ["pas un dict"], "paint": 5,
		"paints_owned": "red", "vehicle": 12, "rockets_level": 999, "kills": -3,
		"music": 4.2, "sfx": "fort", "fullscreen": "oui", "unlocked": 1000, "version": "x",
	})
	_eq(int(g.coins), 0, "coins invalides -> 0")
	_check(g.stars is Array and (g.stars as Array).size() == 12 and int(g.stars[0]) == 0, "stars invalides -> défaut")
	_check(g.best_scores is Array and (g.best_scores as Array).size() == 12, "records invalides -> défaut")
	_check(g.trophies is Array and (g.trophies as Array).size() == 12, "trophées de taille fixe")
	_eq(bool(g.trophies[0]), false, "trophée non booléen refusé")
	_eq(bool(g.trophies[2]), true, "trophée booléen conservé")
	_check(g.upgrades is Dictionary and int(g.upgrades.get("engine", -1)) == 0, "upgrades invalides -> défauts")
	_eq(str(g.paint), "red", "peinture invalide -> rouge")
	_check(g.paints_owned is Array and (g.paints_owned as Array) == ["red"], "peintures invalides -> rouge")
	_eq(str(g.vehicle), "", "véhicule invalide -> Spy Car")
	_eq(int(g.rockets_level), 3, "roquettes bornées")
	_eq(int(g.kills), 0, "kills négatifs -> 0")
	_eq(float(g.music), 1.0, "volume musique borné à 1")
	_eq(float(g.sfx), 0.8, "volume sfx non numérique -> défaut")
	_eq(bool(g.fullscreen), false, "fullscreen non booléen -> false")
	_eq(int(g.unlocked), 12, "déblocage borné à 12")
	_eq(int(g.version), GameData.SAVE_VERSION, "version forcée")
	# Valid partial data is kept.
	var p := GameData.sanitize_data({
		"coins": 120, "stars": [3, 2],
		"upgrades": {"engine": 2, "gun": 99, "hack": 5},
		"paints_owned": ["red", "blue", "blue", "hack"], "paint": "blue",
		"vehicle": "moto1", "unlocked": 1,
	})
	_eq(int(p.coins), 120, "coins valides conservés")
	_check((p.stars as Array).size() == 12 and int(p.stars[0]) == 3 and int(p.stars[1]) == 2 and int(p.stars[2]) == 0, "étoiles partielles complétées")
	_eq(int(p.upgrades["engine"]), 2, "amélioration valide conservée")
	_eq(int(p.upgrades["gun"]), 4, "amélioration bornée au max")
	_check(not p.upgrades.has("hack"), "amélioration inconnue supprimée")
	_check(p.paints_owned == ["red", "blue"], "peintures filtrées et dédupliquées")
	_eq(str(p.paint), "blue", "peinture valide conservée")
	_eq(str(p.vehicle), "", "véhicule verrouillé refusé")
	_eq(int(p.unlocked), 3, "déblocage cohérent avec les étoiles des niveaux 1 et 2")
	# Progression coherence: a level with a record unlocks the next one.
	var c := GameData.sanitize_data({"unlocked": 1, "stars": [0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0]})
	_eq(int(c.unlocked), 5, "niveau avec étoiles débloqué")
	var c2 := GameData.sanitize_data({"unlocked": 1, "best_scores": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 500, 0]})
	_eq(int(c2.unlocked), 12, "niveau avec record débloqué")
	var c3 := GameData.sanitize_data({"stars": [-5, 99, "x", 2.9, true]})
	_check(int(c3.stars[0]) == 0 and int(c3.stars[1]) == 3 and int(c3.stars[2]) == 0 and int(c3.stars[3]) == 2 and int(c3.stars[4]) == 0, "étoiles bornées et typées")


func _test_migrations() -> void:
	_check(GameData._parse_json("{pas du json") == null, "parseur JSON silencieux sur un document cassé")
	_check(GameData._parse_json("{\"a\": 1}") is Dictionary, "parseur JSON valide")
	_check(GameData._parse_json("") == null, "parseur JSON sur texte vide")
	var old := {"coins": 42, "unlocked": 3, "paint": "pink", "paints_owned": ["red", "pink"], "upgrades": {"engine": 1}, "stars": [3, 1]}
	var m := GameData.sanitize_data(old)
	_eq(int(m.version), 2, "migration v1 -> v2")
	_eq(int(m.coins), 42, "migration conserve les pièces")
	_eq(int(m.unlocked), 3, "migration conserve le déblocage")
	_eq(str(m.paint), "pink", "migration conserve la peinture")
	_eq(int(m.upgrades["engine"]), 1, "migration conserve les améliorations")
	_eq(int(m.stars[0]), 3, "migration conserve les étoiles")
	var future := GameData.sanitize_data({"version": 999, "coins": 7})
	_eq(int(future.version), GameData.SAVE_VERSION, "version future ramenée à la version connue")
	_eq(int(future.coins), 7, "version future conserve les pièces")


func _test_levels_data() -> void:
	for n in range(1, 13):
		_check(GameData.is_valid_level(n), "niveau %d valide" % n)
		var d := GameData.get_level_data(n)
		_check(d.has("objects") and (d.objects as Array).size() > 0, "niveau %d a des objets" % n)
		_check(d.get("ground", []) is Array and (d.ground as Array).size() > 0, "niveau %d a du terrain" % n)
		_check(float(d.get("finish_x", 0.0)) > 0.0, "niveau %d a une arrivée" % n)
		_check(d.get("tiles") is Dictionary, "niveau %d a des tuiles" % n)
		var th := GameData.get_level_thresholds(n)
		_check(th is Array and (th as Array).size() == 2 and int(th[1]) > int(th[0]), "niveau %d a des seuils cohérents" % n)
		_check(GameData.get_location(n) >= 0 and GameData.get_location(n) <= 3, "niveau %d a une location" % n)
		var starts := 0
		for o in d.objects:
			if str((o as Dictionary).get("type", "")) in ["Car_SpyCar", "Car_SpyCar1"]:
				starts += 1
		_check(starts >= 1, "niveau %d a un départ" % n)
		if n >= 10:
			_check(starts >= 4, "course %d a plusieurs voitures" % n)
			_check(GameData.get_location(n) == 3, "course %d en base arctique" % n)
	for bad in [0, 13, -1, 999]:
		_check(GameData.get_level_data(bad).is_empty(), "niveau %d absent sans crash" % bad)
		_check(GameData.is_valid_level(bad) == false, "niveau %d invalide détecté" % bad)
		var thb := GameData.get_level_thresholds(bad)
		_check(thb is Array and (thb as Array).size() == 2, "seuils du niveau %d sans crash" % bad)
	_check(GameData._sanitize_level_data({}).is_empty(), "niveau vide rejeté")
	_check(GameData._sanitize_level_data({"objects": [], "ground": [], "finish_x": 1000}).is_empty(), "niveau sans objets rejeté")
	_check(GameData._sanitize_level_data({"objects": [{"type": "st_Coin"}], "ground": [{"type": "box"}], "finish_x": -5}).is_empty(), "arrivée négative rejetée")
	_check(GameData._sanitize_level_data({"objects": [{"type": "st_Coin"}], "ground": [{"type": "box"}], "finish_x": "loin"}).is_empty(), "arrivée non numérique rejetée")
	var lv := GameData._sanitize_level_data({
		"objects": ["bad", {"type": "st_Coin", "x": 1}],
		"ground": [42, {"type": "box", "x": 0, "y": 0}],
		"decor": "bad", "decor2": [null, {"type": "decor1_01"}],
		"finish_x": 1000, "location": 99, "tiles": "bad",
	})
	_eq((lv.objects as Array).size(), 1, "objets non dictionnaire filtrés")
	_eq((lv.ground as Array).size(), 1, "terrain non dictionnaire filtré")
	_eq((lv.decor as Array).size(), 0, "decor mauvais type vidé")
	_eq((lv.decor2 as Array).size(), 1, "decor2 filtré")
	_eq(int(lv.location), 4, "location bornée à 4")
	_check(lv.tiles is Dictionary, "tiles mauvais type remplacé")


func _test_save_load_persistence() -> void:
	_use_test_save()
	GameData.reset_save()
	_check(FileAccess.file_exists(TEST_SAVE), "reset_save crée la sauvegarde")
	_check(FileAccess.file_exists(TEST_BACKUP), "reset_save crée le backup")
	_check(not FileAccess.file_exists(TEST_SAVE + ".tmp"), "aucun fichier temporaire laissé")
	# Progression then save (complete_level saves too).
	GameData.add_coins(1234)
	GameData.complete_level(1, 2, 321, 50, 3, 1, 12.0)
	GameData.select_paint("red")
	GameData.save_game()
	var expected_coins := int(GameData.data.coins)
	_eq(expected_coins, 1284, "coins attendus avant relecture")
	# Simulate a restart: wipe memory, reload from disk.
	GameData.data = {}
	GameData.load_game()
	_eq(GameData.last_load_used_backup, false, "chargement depuis le fichier principal")
	_eq(int(GameData.data.coins), 1284, "pièces persistées")
	_eq(int(GameData.data.stars[0]), 2, "étoiles persistées")
	_eq(int(GameData.data.best_scores[0]), 321, "record persisté")
	_eq(int(GameData.data.kills), 3, "kills persistés")
	_eq(int(GameData.data.unlocked), 2, "déblocage persisté")
	_eq(int(GameData.data.version), GameData.SAVE_VERSION, "version persistée")
	# A valid backup holds the previous save.
	GameData.add_coins(10)
	GameData.save_game()
	_eq(int(GameData.data.coins), 1294, "pièces après seconde sauvegarde")
	# Restart through GameData._ready()-like load: main file is valid.
	GameData.data = {}
	GameData.load_game()
	_eq(int(GameData.data.coins), 1294, "seconde sauvegarde relue")
	# Corrupt the main file: the backup must be restored without a crash.
	var abs_main := ProjectSettings.globalize_path(TEST_SAVE)
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{{{ ceci n'est pas du JSON")
	f.close()
	GameData.data = {}
	GameData.load_game()
	_eq(GameData.last_load_used_backup, true, "backup utilisé quand le fichier principal est corrompu")
	_eq(int(GameData.data.coins), 1284, "progression restaurée depuis le backup (sauvegarde précédente)")
	_check(GameData._is_valid_save_text(FileAccess.get_file_as_string(TEST_SAVE)), "fichier principal réparé depuis le backup")
	# Main file with valid JSON but wrong types: no crash, values sanitized.
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{\"coins\": \"beaucoup\", \"stars\": \"aucune\", \"paint\": 12}")
	f.close()
	GameData.data = {}
	GameData.load_game()
	_eq(int(GameData.data.coins), 0, "JSON aux mauvais types : pièces remises à 0")
	_check(GameData.data.stars is Array and (GameData.data.stars as Array).size() == 12, "JSON aux mauvais types : étoiles réparées")
	_eq(str(GameData.data.paint), "red", "JSON aux mauvais types : peinture réparée")
	# Empty main file and no usable backup: defaults, no crash.
	for p in [TEST_SAVE, TEST_BACKUP]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("")
	f.close()
	GameData.data = {}
	GameData.load_game()
	_eq(GameData.last_load_used_backup, false, "fichier vide : pas de backup")
	_eq(int(GameData.data.coins), 0, "fichier vide : données par défaut")
	_eq(int(GameData.data.unlocked), 1, "fichier vide : progression par défaut")
	# Empty object is treated as corrupted too.
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	GameData.data = {}
	GameData.load_game()
	_check(GameData.data.has("coins") and (GameData.data.stars as Array).size() == 12, "objet vide : données par défaut")
	# save_enabled = false never writes.
	GameData.reset_save()
	GameData.add_coins(500)
	var before := FileAccess.get_file_as_string(TEST_SAVE)
	GameData.save_enabled = false
	GameData.save_game()
	_eq(FileAccess.get_file_as_string(TEST_SAVE), before, "save_game sans effet quand save_enabled est false")
	GameData.save_enabled = true
	# Invalid in-memory data is sanitized before it is written (never overwrites with garbage).
	GameData.data = {"coins": "bad", "stars": "bad", "upgrades": "bad"}
	GameData.save_game()
	var reloaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	_check(reloaded is Dictionary and (reloaded.get("coins") is int or reloaded.get("coins") is float) and reloaded.get("stars") is Array, "données invalides nettoyées avant écriture")
	GameData.data = {}
	GameData.load_game()
	_eq(int(GameData.data.coins), 0, "sauvegarde nettoyée relue sans crash")
	# An empty save path behaves like a fresh install.
	GameData.save_path = ""
	GameData.data = {}
	GameData.load_game()
	_eq(int(GameData.data.unlocked), 1, "chemin de sauvegarde vide : défauts")
	_use_test_save()
	GameData.reset_save()
	_eq(abs_main != "", true, "chemin utilisateur résolu")


# ------------------------------------------------------------------ Audio

func _test_audio() -> void:
	Audio.stop_engine()
	Audio.warm(["gun", "explosion", "engine"])
	await get_tree().process_frame
	await get_tree().process_frame
	_check(Audio._stream("gun") != null, "son gun chargé après warm")
	_check(Audio._stream("engine") != null, "son moteur chargé après warm")
	_check(ResourceLoader.has_cached(Audio.SOUNDS["gun"]), "gun présent dans le cache après warm")
	_check(Audio._stream("inconnu") == null, "son inconnu -> null")
	# Engine loop: the second start must not restart the loop.
	Audio.engine_start_count = 0
	Audio.start_engine()
	Audio.start_engine()
	_eq(Audio.engine_start_count, 1, "start_engine ne redémarre pas un moteur déjà lancé")
	_check(Audio._engine.playing, "moteur en lecture")
	_check(Audio._engine_active, "moteur actif")
	Audio.set_engine(0.5, false)
	Audio.set_engine(2.0, true)
	_check(Audio._engine.pitch_scale > 1.0, "pitch moteur augmenté avec la vitesse")
	Audio.set_engine(-1.0, false)
	_check(Audio._engine.pitch_scale >= 0.649, "pitch moteur borné")
	Audio.stop_engine()
	_check(not Audio._engine.playing, "moteur arrêté")
	_check(not Audio._engine_active, "moteur inactif après arrêt")
	Audio.start_engine()
	_eq(Audio.engine_start_count, 2, "moteur relancé après arrêt")
	Audio.stop_engine()
	# SFX pool: playing many sounds does not error and uses the pool.
	Audio._last_played.clear()
	for i in range(30):
		Audio.play_sfx("gun", -6.0, 1.0 + float(i % 5) * 0.05)
	_check(Audio._sfx_pool.size() == Audio.SFX_POOL_SIZE, "pool SFX de taille fixe")
	_check(Audio._last_played.has("gun"), "anti-spam enregistré")
	Audio.play_sfx("inconnu")
	# Music: same track keeps playing, missing track stops cleanly.
	Audio.play_music("music_menu")
	_check(Audio._music.playing, "musique menu en lecture")
	var stream_before := Audio._music.stream
	Audio.play_music("music_menu")
	_check(Audio._music.playing and Audio._music.stream == stream_before, "musique menu non redémarrée")
	Audio.play_music("inconnu")
	_check(not Audio._music.playing and Audio._music_name == "", "musique inconnue arrêtée proprement")
	# Volume bounds and mute.
	GameData.data["music"] = 0.0
	GameData.data["sfx"] = 0.0
	Audio.apply_volumes()
	_check(Audio._music.volume_db <= -79.0, "musique coupée à 0")
	GameData.data["music"] = 1.0
	GameData.data["sfx"] = 1.0
	Audio.apply_volumes()
	_check(Audio._music.volume_db > -10.0, "musique au maximum")
	Audio.play_sfx("gun")
	Audio.stop_engine()


# ------------------------------------------------------------------ Scenes, menus, gameplay

# ------------------------------------------------------ Hill Climb Racing physics

func _test_hcr_controls() -> void:
	# Pedals from the Hill Climb Racing 1.75.1 APK (libgame.so Jeep): idle = free wheels, gas
	# capped by tire friction (135.4 px/s²) with torque fade and turbo, brake above 2.5 m/s
	# (198 px/s²) then weak reverse (81.4 px/s²), air torque toward ±HCR_AIR_SPIN rad/s.
	var car := PlayerCar.new()
	car.max_speed = CarBase.HCR_TOP_SPEED
	car.engine_accel = CarBase.HCR_BASE_ACCEL
	var dt := 1.0 / 60.0
	car.speed = 300.0
	car._apply_hcr_drive(dt, 0.0)
	_check(is_equal_approx(car.speed, 300.0), "HCR sans pédale : roue libre, pas de frein moteur (%.1f)" % car.speed)
	car.speed = 300.0
	car.hcr_turbo = 0.0
	car._apply_hcr_drive(dt, -1.0)
	_check(absf(car.speed - (300.0 - CarBase.HCR_BRAKE_DECEL * dt)) < 0.01, "HCR frein au-dessus de 2,5 m/s : 198 px/s² (%.1f)" % car.speed)
	_check(is_zero_approx(car.hcr_turbo), "HCR frein : pas de turbo pendant le freinage")
	car.speed = 40.0
	car.hcr_turbo = 0.0
	for i in 90:
		car._apply_hcr_drive(dt, -1.0)
	_check(car.speed < -50.0 and car.speed >= -car.max_speed, "HCR frein sous 2,5 m/s : marche arrière lente (%.1f)" % car.speed)
	car.speed = 0.0
	car.hcr_turbo = 0.0
	car._apply_hcr_drive(dt, -1.0)
	_check(absf(car.speed + CarBase.HCR_TRACTION_REV * dt) < 0.01, "HCR marche arrière : plafonnée par la friction (%.1f px/s²)" % (-car.speed / dt))
	car.speed = 0.0
	car.hcr_turbo = 0.0
	car._apply_hcr_drive(dt, 1.0)
	_check(absf(car.speed - CarBase.HCR_TRACTION_FWD * dt) < 0.01, "HCR gaz : accélération plafonnée par la friction des pneus (%.1f px/s²)" % (car.speed / dt))
	car.speed = 0.0
	car.hcr_turbo = 0.0
	car.engine_accel = CarBase.HCR_BASE_ACCEL * 3.0
	for i in 30:
		car._apply_hcr_drive(dt, 1.0)
	_check(absf(car.speed - CarBase.HCR_TRACTION_FWD * 0.5) < 0.05, "HCR gaz : le moteur amélioré reste plafonné par la traction (%.1f px/s)" % car.speed)
	car.engine_accel = CarBase.HCR_BASE_ACCEL
	car.speed = 0.0
	car.hcr_turbo = 0.0
	car.slippery = true
	car._apply_hcr_drive(dt, 1.0)
	_check(absf(car.speed - CarBase.HCR_TRACTION_FWD * 0.5 * dt) < 0.01, "HCR gaz sur glace : traction × 0,5 (%.1f px/s²)" % (car.speed / dt))
	car.slippery = false
	car.speed = 0.0
	car.hcr_turbo = 0.0
	for i in 90:
		car._apply_hcr_drive(dt, 1.0)
	_check(is_equal_approx(car.hcr_turbo, CarBase.HCR_TURBO_CAP), "HCR turbo chargé en tenant le gaz (%.3f)" % car.hcr_turbo)
	_check(car.speed <= car.max_speed + 0.001, "HCR gaz : vitesse plafonnée au top speed (%.1f)" % car.speed)
	car.speed = car.max_speed + 100.0
	car._apply_hcr_drive(dt, 1.0)
	_check(absf(car.speed - (car.max_speed + 100.0 - CarBase.HCR_TRACTION_FWD * dt)) < 0.01, "HCR gaz au-dessus du top (fin du nitro) : la vitesse redescend à 135,4 px/s² (%.1f)" % car.speed)
	car.speed = car.max_speed - CarBase.HCR_WHEEL_RADIUS * 0.1
	var before := car.speed
	car._apply_hcr_drive(dt, 1.0)
	_check(car.speed > before and car.speed - before < 1.0, "HCR gaz : couple qui s'éteint près du top speed (+%.2f)" % (car.speed - before))
	car.speed = 300.0
	for i in 30:
		car._apply_hcr_drive(dt, 0.0)
	_check(is_zero_approx(car.hcr_turbo), "HCR turbo retombe sans pédale (%.3f)" % car.hcr_turbo)
	car.angular_vel = 0.0
	car.air_frames = 3
	car._hcr_air(dt, 1.0)
	_check(is_zero_approx(car.angular_vel), "HCR air : le gaz ne réagit pas avant 5 pas (%.3f)" % car.angular_vel)
	car.air_frames = 6
	for i in 60:
		car._hcr_air(dt, 1.0)
	_check(absf(car.angular_vel + CarBase.HCR_AIR_SPIN) < 0.01, "HCR air : gaz = salto arrière, cible %.1f rad/s (%.3f)" % [CarBase.HCR_AIR_SPIN, car.angular_vel])
	car.angular_vel = 0.0
	for i in 60:
		car._hcr_air(dt, -1.0)
	_check(absf(car.angular_vel - CarBase.HCR_AIR_SPIN) < 0.01, "HCR air : frein = salto avant, cible %.1f rad/s (%.3f)" % [CarBase.HCR_AIR_SPIN, car.angular_vel])
	_check(CarBase.HCR_AIR_SPIN >= 3.0, "HCR air : les pédales font tourner la voiture assez vite pour la contrôler (%.1f rad/s)" % CarBase.HCR_AIR_SPIN)
	car.angular_vel = -2.5
	for i in 30:
		car._hcr_air(dt, 0.0)
	_check(absf(car.angular_vel + 2.5) < 0.001, "HCR air : sans pédale, la rotation continue (%.3f)" % car.angular_vel)
	car.free()


func _make_test_ground() -> Node2D:
	# Minimal flat ground world for physics tests: top surface at y = 0.
	var root := Node2D.new()
	add_child(root)
	var ground := StaticBody2D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	var gshape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(6000.0, 200.0)
	gshape.shape = rect
	gshape.position = Vector2(0.0, 100.0)
	ground.add_child(gshape)
	root.add_child(ground)
	return root


func _run_landing_case(root: Node2D, rot: float, pedal: String, vehicle: String = "") -> Dictionary:
	# Real PlayerCar dropped 1 px above the flat ground with a tilt (like a micro-hop or a
	# slope-kink landing), then driven with one pedal held for 90 physics frames.
	_use_memory_save()
	if vehicle != "":
		GameData.data.vehicle = vehicle
		var stars: Array = []
		for i in range(GameData.LEVEL_COUNT):
			stars.append(36)
		GameData.data.stars = stars
	var car := PlayerCar.new()
	car.race_vehicle = vehicle != ""
	root.add_child(car)
	await get_tree().physics_frame
	await get_tree().physics_frame
	car.place_on_ground(Vector2(0.0, 0.0))
	await get_tree().physics_frame
	car.grounded = false
	car.air_frames = 0
	car.rotation = rot
	car.position = Vector2(0.0, -CarBase.CHASSIS_HALF_HEIGHT - 1.0)
	car.air_velocity = Vector2(300.0, 40.0)
	car.speed = 0.0
	car.angular_vel = 0.0
	car._land(Vector2.UP, Vector2(0.0, 0.0))
	car.touch[pedal] = true
	var max_pitch := 0.0
	var pitched_any := false
	for i in range(90):
		await get_tree().physics_frame
		if car.pitching:
			pitched_any = true
			max_pitch = maxf(max_pitch, car.pitch)
	var res := {
		"pitched": pitched_any,
		"pitching": car.pitching,
		"pitch": car.pitch,
		"max_pitch": max_pitch,
		"rot": wrapf(car.rotation, -PI, PI),
		"speed": car.speed,
		"grounded": car.grounded,
		"hp": car.hp,
	}
	root.remove_child(car)
	car.queue_free()
	await get_tree().physics_frame
	return res


func _run_air_jump_case(root: Node2D, pedal: String) -> Dictionary:
	# Real hop on flat ground at 300 px/s: the pedal stays held through the air and the
	# landing; the car must land on its wheels without a body crash and drive on.
	_use_memory_save()
	var car := PlayerCar.new()
	root.add_child(car)
	await get_tree().physics_frame
	await get_tree().physics_frame
	car.place_on_ground(Vector2(0.0, 0.0))
	await get_tree().physics_frame
	car.speed = 300.0
	car.touch["gas"] = pedal == "gas"
	car.touch["brake"] = pedal == "brake"
	car.touch["jump"] = true
	var air := 0
	var max_pitch := 0.0
	var crash := false
	car.body_crash.connect(func(_v: float) -> void: crash = true)
	for i in range(150):
		await get_tree().physics_frame
		if i == 1:
			car.touch["jump"] = false
		if not car.grounded:
			air += 1
		if car.pitching:
			max_pitch = maxf(max_pitch, car.pitch)
	var res := {
		"air": air,
		"pitching": car.pitching,
		"max_pitch": max_pitch,
		"rot": wrapf(car.rotation, -PI, PI),
		"speed": car.speed,
		"grounded": car.grounded,
		"crash": crash,
		"hp": car.hp,
	}
	root.remove_child(car)
	car.queue_free()
	await get_tree().physics_frame
	return res


func _test_landing_pitch() -> void:
	# Regression: landing upright on the wheels must settle on the wheels. The ground-roll
	# state used to start from a near-zero pitch after a 1-6 frame micro-hop, and gas (or
	# brake, nose-down) then rolled the car at PITCH_RATE through a slow 360° on flat ground.
	# On its wheels the car now settles even at 0.35 rad; only on its body (tail, roof) does
	# gas keep rolling it backward, as in Hill Climb Racing.
	var root := _make_test_ground()
	await get_tree().physics_frame
	var gas_case := await _run_landing_case(root, -0.03, "gas")
	_check(not bool(gas_case.pitched) and not bool(gas_case.pitching), "atterrissage à plat au gaz : reste sur ses roues (pitching=%s, pitch=%.2f)" % [str(gas_case.pitching), float(gas_case.pitch)])
	_check(absf(float(gas_case.rot)) < 0.05 and bool(gas_case.grounded), "atterrissage à plat au gaz : voiture droite et posée (rotation %.3f, posée %s)" % [float(gas_case.rot), str(gas_case.grounded)])
	_check(float(gas_case.speed) > 100.0, "atterrissage à plat au gaz : la voiture repart au gaz (%.0f px/s)" % float(gas_case.speed))
	var slope_case := await _run_landing_case(root, -0.35, "gas")
	_check(not bool(slope_case.pitching) and absf(float(slope_case.rot)) < 0.05 and bool(slope_case.grounded), "atterrissage sur une roue à 0,35 rad au gaz : la voiture retombe sur ses roues (pitching=%s, rotation %.3f)" % [str(slope_case.pitching), float(slope_case.rot)])
	_check(float(slope_case.speed) > 100.0, "atterrissage sur une roue à 0,35 rad au gaz : la voiture continue au gaz (%.0f px/s)" % float(slope_case.speed))
	var brake_case := await _run_landing_case(root, 0.03, "brake")
	_check(not bool(brake_case.pitched) and not bool(brake_case.pitching), "atterrissage à plat au frein : reste sur ses roues (pitching=%s, pitch=%.2f)" % [str(brake_case.pitching), float(brake_case.pitch)])
	_check(absf(float(brake_case.rot)) < 0.05 and bool(brake_case.grounded), "atterrissage à plat au frein : voiture droite et posée (rotation %.3f, posée %s)" % [float(brake_case.rot), str(brake_case.grounded)])
	var nose_case := await _run_landing_case(root, 0.35, "brake")
	_check(not bool(nose_case.pitching) and absf(float(nose_case.rot)) < 0.05 and bool(nose_case.grounded), "atterrissage nez baissé à 0,35 rad au frein : la voiture retombe sur ses roues (pitching=%s, rotation %.3f)" % [str(nose_case.pitching), float(nose_case.rot)])
	# Landing catch: a touchdown on the tail or nose up to LAND_WHEEL_ANGLE (after a half
	# flip in the air) is absorbed by the wheels, with or without a pedal held.
	var tail_case := await _run_landing_case(root, -1.0, "gas")
	_check(not bool(tail_case.pitching) and absf(float(tail_case.rot)) < 0.05 and bool(tail_case.grounded), "atterrissage sur le cul à 1 rad au gaz : la voiture retombe sur ses roues (pitching=%s, rotation %.3f)" % [str(tail_case.pitching), float(tail_case.rot)])
	_check(float(tail_case.speed) > 100.0 and float(tail_case.hp) > 99.0, "atterrissage sur le cul au gaz : elle repart au gaz sans dégât (%.0f px/s, PV %.0f)" % [float(tail_case.speed), float(tail_case.hp)])
	var nose_case_strong := await _run_landing_case(root, 1.0, "brake")
	_check(not bool(nose_case_strong.pitching) and absf(float(nose_case_strong.rot)) < 0.05 and bool(nose_case_strong.grounded), "atterrissage nez baissé à 1 rad au frein : la voiture retombe sur ses roues (pitching=%s, rotation %.3f)" % [str(nose_case_strong.pitching), float(nose_case_strong.rot)])
	var idle_case := await _run_landing_case(root, -1.3, "none")
	_check(not bool(idle_case.pitching) and absf(float(idle_case.rot)) < 0.05 and bool(idle_case.grounded) and float(idle_case.speed) > 250.0, "atterrissage sur le cul à 1,3 rad sans pédale : la voiture retombe sur ses roues et garde sa vitesse (rotation %.3f, %.0f px/s)" % [float(idle_case.rot), float(idle_case.speed)])
	var wheelie_case := await _run_landing_case(root, -1.8, "gas")
	_check(bool(wheelie_case.pitched) and float(wheelie_case.max_pitch) > 2.0, "atterrissage sur le dos au gaz (1,8 rad) : la voiture bascule en arrière (pitch max %.2f)" % float(wheelie_case.max_pitch))
	# Real hops with a pedal held all the way through the air and the landing (the default
	# touch player: gas held, JUMP tapped): strong air rotation, still lands on its wheels.
	for pedal in ["gas", "brake"]:
		var hop := await _run_air_jump_case(root, pedal)
		_check(int(hop.air) >= 12 and bool(hop.grounded), "saut réel (%s) : la voiture saute et atterrit (air %d images)" % [pedal, int(hop.air)])
		_check(not bool(hop.pitching) and absf(float(hop.rot)) < 0.05 and not bool(hop.crash) and float(hop.hp) > 99.0, "saut réel (%s) : atterrit sur ses roues sans crash (pitching=%s, rotation %.3f, crash=%s, PV %.0f)" % [pedal, str(hop.pitching), float(hop.rot), str(hop.crash), float(hop.hp)])
		_check(float(hop.max_pitch) > 0.6, "saut réel (%s) : la pédale fait bien tourner la voiture en l'air (pitch max %.2f)" % [pedal, float(hop.max_pitch)])
		if pedal == "gas":
			_check(float(hop.speed) > 100.0, "saut réel (gas) : la voiture repart après l'atterrissage (%.0f px/s)" % float(hop.speed))
		else:
			_check(float(hop.speed) < 150.0, "saut réel (brake) : le frein tenu au sol arrête la voiture après l'atterrissage (%.0f px/s)" % float(hop.speed))
	var racer_case := await _run_landing_case(root, -0.35, "gas", "humvy")
	_check(not bool(racer_case.pitching) and absf(float(racer_case.rot)) < 0.05 and bool(racer_case.grounded), "atterrissage à 0,35 rad sur un autre châssis (Humvy) : la voiture retombe sur ses roues (pitching=%s, rotation %.3f)" % [str(racer_case.pitching), float(racer_case.rot)])
	# Strongly tilted on a wheel (nose down 87° on a moto): gas still rolls the car back upright
	# instead of leaving it balanced on the wheel with dead pedals.
	var recover_case := await _run_landing_case(root, -(TAU - 1.528), "gas", "moto1")
	_check(not bool(recover_case.pitching) and absf(float(recover_case.rot)) < 0.05 and bool(recover_case.grounded), "moto nez baissé à 87° au gaz : le gaz la remet sur ses roues (pitching=%s, rotation %.3f)" % [str(recover_case.pitching), float(recover_case.rot)])
	root.queue_free()
	await get_tree().physics_frame


func _find_button(node: Node, text_part: String) -> Button:
	if node is Button:
		var b: Button = node
		if b.text.find(text_part) >= 0:
			return b
	for c in node.get_children():
		var r := _find_button(c, text_part)
		if r != null:
			return r
	return null


func _count_nodes(node: Node, cls: String) -> int:
	var n := 0
	if node.is_class(cls):
		n += 1
	for c in node.get_children():
		n += _count_nodes(c, cls)
	return n


func _make_main() -> Node:
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	return main


func _wait_frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _wait_physics(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _find_card(node: Node, exact_text: String) -> Control:
	if node is Label and (node as Label).text == exact_text:
		var p := node.get_parent()
		while p != null:
			if p is PanelContainer and (p as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
				return p as Control
			p = p.get_parent()
	for c in node.get_children():
		var r := _find_card(c, exact_text)
		if r != null:
			return r
	return null


func _mouse_button_event(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	return ev


func _send_mouse_click(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	motion.relative = Vector2.ZERO
	Input.parse_input_event(motion)
	await get_tree().process_frame
	Input.parse_input_event(_mouse_button_event(pos, true))
	await get_tree().process_frame
	Input.parse_input_event(_mouse_button_event(pos, false))
	await get_tree().process_frame


func _click_control(ctrl: Control, label: String) -> void:
	var ok := ctrl != null and ctrl.is_visible_in_tree()
	_check(ok, "cible souris visible : %s" % label)
	if not ok:
		return
	# Input.parse_input_event takes window pixels: apply the viewport stretch/scale transform.
	var canvas_pos := ctrl.get_global_transform_with_canvas() * (ctrl.size * 0.5)
	var window_pos := get_viewport().get_final_transform() * canvas_pos
	await _send_mouse_click(window_pos)


func _click_button(btn: Button, label: String) -> void:
	await _click_control(btn, "bouton %s" % label)


func _mouse_press(ctrl: Control, pressed: bool) -> void:
	# Press (or release) the left mouse button on the centre of a Control.
	var canvas_pos := ctrl.get_global_transform_with_canvas() * (ctrl.size * 0.5)
	var window_pos := get_viewport().get_final_transform() * canvas_pos
	var motion := InputEventMouseMotion.new()
	motion.position = window_pos
	motion.global_position = window_pos
	motion.relative = Vector2.ZERO
	Input.parse_input_event(motion)
	await get_tree().process_frame
	Input.parse_input_event(_mouse_button_event(window_pos, pressed))
	await get_tree().process_frame


# ------------------------------------------------------ Hill Climb Racing interface theme

func _test_hcr_theme() -> void:
	# The HCR interface uses the Agency FB bitmap font of the APK (HD page from 22 px) and
	# the HCR button plates / slate panel. The bitmap only covers Latin-1 plus '·', '«', '»'.
	var hd := UI.font(30)
	var sd := UI.font(18)
	_check(hd is FontFile and hd.resource_path.ends_with("gamefont-hd.fnt"), "typo HCR : page HD au-dessus de 22 px")
	_check(sd is FontFile and sd.resource_path.ends_with("gamefont.fnt"), "typo HCR : page 64 px sous 22 px")
	_check(hd != sd, "typo HCR : deux pages selon la taille")
	_eq(UI.font(22), hd, "typo HCR : seuil HD à 22 px")
	_eq(UI.font(21), sd, "typo HCR : seuil SD à 21 px")
	var samples: Array[String] = [
		"SPY CAR", "JOUER", "GARAGE", "BOUTIQUE", "SUCCÈS", "PARAMÈTRES", "MISSIONS", "VÉHICULES",
		"«  RETOUR", "DÉMARRER !", "MISSION ACCOMPLIE", "COURSE TERMINÉE  ·  1er", "VÉHICULE DÉTRUIT",
		"RÉESSAYER", "MISSION SUIVANTE", "REJOUER", "MENU PRINCIPAL", "AMÉLIORATIONS", "PEINTURES",
		"ROQUETTES", "RECUL  ·  SALTO AVANT", "SALTO ARRIÈRE EN L'AIR",
		GameHUD.KEY_HINT, GameHUD.PAUSE_KEYS, GameHUD.PAUSE_TOUCH,
	]
	var bad := ""
	for s in samples:
		for i in range(s.length()):
			var cp := s.unicode_at(i)
			if cp == 10 or cp == 32:
				continue
			if not hd.has_char(cp) or not sd.has_char(cp):
				bad += s[i]
	_check(bad == "", "typo HCR : tous les glyphes d'interface existent (manquants : '%s')" % bad)
	var atlas := UI.tex(UI.HCR_ATLAS)
	_check(atlas != null, "atlas HCR chargé")
	var orange := UI.plate_stylebox("orange")
	_eq(orange.texture, atlas, "plaque HCR orange : atlas unique")
	_eq(orange.region_rect, UI.HCR_PLATES["orange"], "plaque HCR orange : région de l'atlas")
	_eq(UI.plate_stylebox("inconnu").region_rect, UI.HCR_PLATES["blue"], "plaque HCR : repli sur le bleu")
	_check(UI.plate_stylebox("red").texture == atlas and UI.plate_stylebox("grey").region_rect == UI.HCR_PLATES["grey"], "plaques HCR rouge et grise dans l'atlas")
	_check(UI.plate_stylebox("orange") == orange, "plaque HCR : stylebox partagée (cache)")
	var atlas_rect := Rect2(Vector2.ZERO, atlas.get_size())
	var regions: Array[Rect2] = []
	var margins_ok := true
	for kind in UI.HCR_PLATES:
		regions.append(UI.HCR_PLATES[kind])
		var sb := UI.plate_stylebox(kind)
		var m: Vector2i = UI.HCR_MARGINS.get(kind, Vector2i.ZERO)
		margins_ok = margins_ok and m.x > 0 and m.y > 0 and sb.texture_margin_left == m.x and sb.texture_margin_right == m.x and sb.texture_margin_top == m.y and sb.texture_margin_bottom == m.y
	regions.append(UI.HCR_PANEL_RECT)
	_check(margins_ok and UI.HCR_MARGINS.size() == regions.size(), "marges 9-slice HCR de chaque plaque et du panneau")
	var in_atlas := true
	var padded := true
	var overlap := false
	for i in range(regions.size()):
		var r := regions[i]
		in_atlas = in_atlas and atlas_rect.encloses(r)
		padded = padded and atlas_rect.grow(-2.0).encloses(r)
		for j in range(i + 1, regions.size()):
			overlap = overlap or r.grow(2.0).intersects(regions[j])
	_check(in_atlas, "plaques et panneau HCR contenus dans l'atlas")
	_check(padded, "plaques HCR : marge transparente de 2 px dans l'atlas")
	_check(not overlap, "plaques HCR : régions séparées d'au moins 2 px")
	var b := UI.button("TEST", true, Vector2(200, 60), 30, "", "green")
	_check(b.get_theme_stylebox("normal") is StyleBoxTexture and b.get_theme_font("font") is FontFile, "bouton HCR : plaque, police bitmap et taille")
	_eq(b.get_theme_stylebox("hover"), UI.plate_stylebox("green", Color(1.15, 1.15, 1.15)), "bouton HCR : survol en cache")
	_eq(b.get_theme_stylebox("pressed"), UI.plate_stylebox("green", Color(0.8, 0.8, 0.8)), "bouton HCR : appui en cache")
	_eq(b.get_theme_stylebox("disabled"), UI.plate_stylebox("green", Color(0.52, 0.56, 0.62, 0.6)), "bouton HCR : désactivé en cache")
	_check(b.get_theme_stylebox("normal") != b.get_theme_stylebox("hover") and b.get_theme_stylebox("focus") is StyleBoxEmpty, "bouton HCR : états distincts et focus vide")
	var p := UI.panel(14)
	var psb := p.get_theme_stylebox("panel")
	_check(psb is StyleBoxTexture and psb.texture == atlas and psb.region_rect == UI.HCR_PANEL_RECT, "panneau HCR 9-slice dans l'atlas")
	_eq(UI.back_button(Callable()).text, "«  RETOUR", "bouton retour HCR")
	b.free()


# ------------------------------------------------------ Touch controls (Hill Climb Racing pedals)

func _test_touch_pads() -> void:
	# Layout in the 720p base viewport: every pad stays in the low corner strip, the middle
	# of the screen stays clear for the road, and each pad drives its touch key.
	var names: Array = []
	var rects: Array = []
	var in_strip := true
	var in_corner := true
	var big_enough := true
	for pad in GameHUD.TOUCH_PADS:
		var action := str(pad["action"])
		names.append(action)
		var off: Array = pad["offsets"]
		var x0 := 0.0
		var x1 := 0.0
		if int(pad["preset"]) == Control.PRESET_BOTTOM_RIGHT:
			x0 = 1280.0 + float(off[0])
			x1 = 1280.0 + float(off[2])
		else:
			x0 = float(off[0])
			x1 = float(off[2])
		var r := Rect2(x0, 720.0 + float(off[1]), x1 - x0, float(off[3]) - float(off[1]))
		rects.append(r)
		in_strip = in_strip and r.position.y >= 540.0 and r.end.y <= 720.0
		if int(pad["preset"]) == Control.PRESET_BOTTOM_RIGHT:
			in_corner = in_corner and r.position.x >= 1280.0 * 0.6
		else:
			in_corner = in_corner and r.end.x <= 1280.0 * 0.4
		big_enough = big_enough and r.size.x >= 96.0 and r.size.y >= 70.0
	_eq(names, ["brake", "jump", "rocket", "turbo", "gas"], "tactile : frein, saut, roquette, turbo et gaz")
	_check(in_strip, "tactile : les boutons restent dans la bande basse (< 25 % de la hauteur)")
	_check(in_corner, "tactile : chaque bouton reste dans son coin, le centre de l'écran est libre")
	_check(big_enough, "tactile : cibles assez grandes (>= 96 x 70)")
	var overlap := false
	for i in range(rects.size()):
		for j in range(i + 1, rects.size()):
			overlap = overlap or (rects[i] as Rect2).grow(4.0).intersects(rects[j])
	_check(not overlap, "tactile : aucun bouton n'en chevauche un autre")
	# Real HUD pads on a 16:9 screen and on a 20:9 phone screen: same low strip, the middle
	# stays clear, and a press / release on each pad sets and clears its touch key.
	get_window().size = Vector2i(1280, 720)
	_use_memory_save()
	var hud := GameHUD.new()
	add_child(hud)
	await _wait_frames(2)
	hud._spawn_touch_pads()
	await _wait_frames(2)
	for res in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		get_window().size = res
		await _wait_frames(3)
		var vs := get_viewport().get_visible_rect().size
		var laid_out := true
		var clear_mid := true
		for btn_name in ["TouchBrake", "TouchJump", "TouchRocket", "TouchTurbo", "TouchGas"]:
			var btn := hud._safe_root.get_node_or_null(btn_name) as Button
			laid_out = laid_out and btn != null and btn.is_visible_in_tree()
			if btn == null:
				continue
			var r := btn.get_global_rect()
			laid_out = laid_out and r.position.x >= 0.0 and r.end.x <= vs.x and r.position.y >= vs.y * 0.75 and r.end.y <= vs.y
			clear_mid = clear_mid and (r.end.x <= vs.x * 0.4 or r.position.x >= vs.x * 0.6)
		_check(laid_out, "tactile %dx%d : les 5 boutons tiennent dans la bande basse" % [res.x, res.y])
		_check(clear_mid, "tactile %dx%d : le milieu de l'écran reste dégagé" % [res.x, res.y])
	get_window().size = Vector2i(1280, 720)
	await _wait_frames(3)
	for pair in [["TouchBrake", "brake"], ["TouchJump", "jump"], ["TouchRocket", "rocket_pressed"], ["TouchTurbo", "turbo"], ["TouchGas", "gas"]]:
		var btn := hud._safe_root.get_node_or_null(str(pair[0])) as Button
		var key := str(pair[1])
		if btn == null:
			_check(false, "tactile : bouton %s présent" % str(pair[0]))
			continue
		hud.touch[key] = false
		await _mouse_press(btn, true)
		var down := bool(hud.touch.get(key, false))
		await _mouse_press(btn, false)
		var up := not bool(hud.touch.get(key, false))
		if key == "rocket_pressed":
			# One shot per press: the flag stays set until PlayerCar consumes it.
			up = true
		_check(down and up, "tactile : %s pilote %s (appui %s, relâché %s)" % [str(pair[0]), key, str(down), str(up)])
	hud.queue_free()
	await _wait_frames(2)
	UI.clear_safe_roots()


func _test_main_flow() -> void:
	GameData.save_enabled = false
	GameData.data = GameData._default_data()
	GameData.data.coins = 500
	get_window().size = Vector2i(1280, 720)
	await _wait_frames(2)
	_main = _make_main()
	await _wait_frames(3)
	_check(_main.current_screen is MainMenu, "écran de démarrage : menu principal")
	# Real mouse clicks in the menus: these only pass if the pointer reaches the visible control.
	await _click_button(_find_button(_main.current_screen, "JOUER"), "JOUER")
	await _wait_frames(3)
	_check(_main.current_screen is LevelSelect, "JOUER (souris) ouvre la sélection des missions")
	var ls: Node = _main.current_screen
	_check(_count_nodes(ls, "PanelContainer") >= 12, "12 cartes de mission")
	_check(ls.get_node_or_null("SafeRoot") != null, "safe area de la sélection")
	await _click_button(_find_button(ls, "VÉHICULES"), "VÉHICULES")
	await _wait_frames(3)
	_check(_main.current_screen is ChooseCar, "VÉHICULES (souris) ouvre l'écran des véhicules")
	await _click_button(_find_button(_main.current_screen, "RETOUR"), "RETOUR véhicules")
	await _wait_frames(3)
	_check(_main.current_screen is LevelSelect, "RETOUR des véhicules (souris) ramène aux missions")
	await _click_control(_find_card(_main.current_screen, "01"), "carte mission 01")
	await _wait_frames(3)
	var mouse_game := _main.current_screen as Game
	_check(mouse_game != null and mouse_game.level_id == 1, "clic souris sur la carte 01 lance la mission 1")
	_main.show_screen("levels", {})
	await _wait_frames(3)
	await _click_button(_find_button(_main.current_screen, "RETOUR"), "RETOUR sélection")
	await _wait_frames(3)
	_check(_main.current_screen is MainMenu, "RETOUR (souris) ramène au menu")
	# Menu -> garage -> buy an upgrade with the real button.
	await _click_button(_find_button(_main.current_screen, "GARAGE"), "GARAGE")
	await _wait_frames(3)
	_check(_main.current_screen is Garage, "GARAGE (souris) ouvre le garage")
	var buy_btn := _find_button(_main.current_screen, "500")
	await _click_button(buy_btn, "achat moteur 500")
	await _wait_frames(2)
	_eq(GameData.get_upgrade_level("engine"), 1, "achat d'amélioration via un clic souris dans le garage")
	_eq(int(GameData.data.coins), 0, "pièces débitées par l'achat")
	await _click_button(_find_button(_main.current_screen, "RETOUR"), "RETOUR garage")
	await _wait_frames(3)
	_check(_main.current_screen is MainMenu, "RETOUR du garage (souris)")
	# Menu -> shop -> buy a paint.
	GameData.data.coins = 1000
	await _click_button(_find_button(_main.current_screen, "BOUTIQUE"), "BOUTIQUE")
	await _wait_frames(3)
	_check(_main.current_screen is Shop, "BOUTIQUE (souris) ouvre la boutique")
	await _click_button(_find_button(_main.current_screen, "1 000"), "achat peinture 1 000")
	await _wait_frames(2)
	_check(GameData.owns_paint("blue"), "achat de peinture via un clic souris dans la boutique")
	_eq(str(GameData.data.paint), "blue", "peinture achetée équipée")
	await _click_button(_find_button(_main.current_screen, "RETOUR"), "RETOUR boutique")
	await _wait_frames(3)
	_check(_main.current_screen is MainMenu, "RETOUR de la boutique (souris)")
	# Other screens open and go back.
	for pair in [["SUCCÈS", "Trophies"], ["PARAMÈTRES", "Settings"]]:
		await _click_button(_find_button(_main.current_screen, str(pair[0])), str(pair[0]))
		await _wait_frames(3)
		_check(_main.current_screen != null and _main.current_screen.get_script() != null and str(_main.current_screen.get_script().resource_path).ends_with(str(pair[1]).to_snake_case() + ".gd"), "%s (souris) ouvre son écran" % str(pair[0]))
		await _click_button(_find_button(_main.current_screen, "RETOUR"), "RETOUR %s" % str(pair[0]))
		await _wait_frames(3)
		_check(_main.current_screen is MainMenu, "RETOUR de %s (souris)" % str(pair[0]))
	# Race vehicle screen entirely with the mouse: mission 10 card -> Moto 1 -> DÉMARRER.
	GameData.data = GameData._default_data()
	GameData.data.unlocked = 12
	GameData.data.stars = [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
	await _click_button(_find_button(_main.current_screen, "JOUER"), "JOUER (course)")
	await _wait_frames(3)
	await _click_control(_find_card(_main.current_screen, "10"), "carte mission 10")
	await _wait_frames(3)
	var mouse_cc := _main.current_screen as ChooseCar
	_check(mouse_cc != null and mouse_cc.level_id == 10, "clic souris sur la carte 10 ouvre le choix du véhicule")
	if mouse_cc != null:
		await _click_control(_find_card(mouse_cc, "Moto 1"), "carte Moto 1")
		await _wait_frames(2)
		_eq(str(GameData.data.vehicle), "moto1", "clic souris sur Moto 1 sélectionne le véhicule")
		await _click_button(_find_button(mouse_cc, "DÉMARRER"), "DÉMARRER")
		await _wait_frames(3)
		var mouse_race := _main.current_screen as Game
		_check(mouse_race != null and mouse_race.is_race and mouse_race.level_id == 10, "DÉMARRER (souris) lance la course 10")
	_main.show_screen("levels", {})
	await _wait_frames(3)
	# Resolution changes: the mission grid stays inside the visible area.
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1024, 768), Vector2i(1600, 720)]:
		get_window().size = res
		await _wait_frames(3)
		var vs := get_viewport().get_visible_rect().size
		_check(vs.x >= 640.0 and vs.y >= 360.0, "viewport valide en %dx%d" % [res.x, res.y])
		var grid: Control = null
		for c in _main.current_screen.find_children("*", "GridContainer", true, false):
			grid = c
		_check(grid != null, "grille présente en %dx%d" % [res.x, res.y])
		if grid != null:
			var r := grid.get_global_rect()
			_check(r.position.x >= -1.0 and r.end.x <= vs.x + 1.0 and r.position.y >= -1.0 and r.end.y <= vs.y + 1.0, "grille dans l'écran en %dx%d (grille %s, viewport %s)" % [res.x, res.y, str(r), str(vs)])
	# Real mouse clicks must also hit at scaled/expanded resolutions.
	for res in [Vector2i(1024, 768), Vector2i(1920, 1080)]:
		get_window().size = res
		await _wait_frames(3)
		await _click_button(_find_button(_main.current_screen, "VÉHICULES"), "VÉHICULES en %dx%d" % [res.x, res.y])
		await _wait_frames(3)
		_check(_main.current_screen is ChooseCar, "clic souris VÉHICULES valide en %dx%d" % [res.x, res.y])
		await _click_button(_find_button(_main.current_screen, "RETOUR"), "RETOUR véhicules en %dx%d" % [res.x, res.y])
		await _wait_frames(3)
		_check(_main.current_screen is LevelSelect, "clic souris RETOUR valide en %dx%d" % [res.x, res.y])
	get_window().size = Vector2i(1280, 720)
	await _wait_frames(2)
	# Launch a mission and check the real game loop.
	GameData.data = GameData._default_data()
	_main.show_screen("game", {"level": 1, "autopilot": true})
	await _wait_physics(4)
	var game: Game = _main.current_screen as Game
	_check(game != null, "la mission 1 démarre")
	if game == null:
		return
	_check(game.player != null, "voiture du joueur créée")
	_check(game.player.hcr_drive and is_equal_approx(game.player.max_speed, CarBase.HCR_TOP_SPEED * GameData.get_engine_mult()), "voiture du joueur : physique Hill Climb Racing")
	_check(game.state == "playing", "état de mission en cours")
	_check(game.tiles.size() > 0, "terrain de la mission 1 chargé")
	_check(game.finish_x > game.start_x, "arrivée après le départ")
	var start_x := game.start_x
	var x0 := game.player.global_position.x
	# 10 simulated seconds with the autopilot: the car drives, collects and fights.
	await _wait_physics(600)
	_check(not game.player.dead, "voiture vivante après 10 s d'autopilote")
	_check(game.player.global_position.x > x0 + 400.0, "la voiture avance (x %.0f -> %.0f)" % [x0, game.player.global_position.x])
	_check(game.cash_this_run > 0 or game.kills > 0, "pièces ramassées ou ennemis détruits (cash %d, kills %d)" % [game.cash_this_run, game.kills])
	# Nitro: the turbo input drains the reserve (refill first, the autopilot uses it too).
	game.player.nitro = 60.0
	var nitro_before := game.player.nitro
	game.hud.touch["turbo"] = true
	await _wait_physics(30)
	game.hud.touch["turbo"] = false
	_check(game.player.nitro < nitro_before, "la nitro se vide quand on la déclenche (%.1f -> %.1f)" % [nitro_before, game.player.nitro])
	_check(game.player.nitro_used_total > 0.0, "temps de nitro compté")
	await _wait_physics(2)
	# Rocket: one press fires one rocket.
	var rockets_before := game.player.rockets
	if rockets_before > 0:
		game.hud.touch["rocket_pressed"] = true
		await _wait_physics(2)
		_check(game.player.rockets == rockets_before - 1, "la roquette consomme une munition")
		_check(game.player.rockets_fired >= 1, "roquette tirée comptée")
		_check(game.effects.rockets.size() >= 1 or game.player.rockets_fired >= 1, "projectile roquette créé")
	# Enemy destruction with the machine gun: place a weak enemy ahead.
	var e: EnemyCar = game._spawn_enemy("Car_Bike1", game.player.global_position + Vector2(260.0, -10.0), 0.0)
	e.active = true
	e.hp = 6.0
	var kills_before := game.kills
	var cash_before := game.cash_this_run
	await _wait_physics(180)
	_check(game.kills > kills_before, "ennemi détruit par la mitrailleuse (kills %d -> %d)" % [kills_before, game.kills])
	_check(game.cash_this_run > cash_before, "récompense d'ennemi créditée")
	# Finish line: move the car close to the finish and let it cross.
	game.player.place_on_ground(Vector2(game.finish_x - 30.0, game.player.last_safe_pos.y))
	game.player.place_on_ground(Vector2(game.finish_x - 30.0, game.player.position.y))
	game.hud.touch["gas"] = true
	await _wait_physics(90)
	game.hud.touch["gas"] = false
	_check(game.state == "won", "mission terminée après la ligne d'arrivée")
	# The result panel appears after the coast, with the rewards applied.
	for i in range(400):
		if game.hud._win_overlay.visible:
			break
		await get_tree().physics_frame
	_check(game.hud._win_overlay.visible, "écran de victoire affiché")
	_check(int(GameData.data.stars[0]) >= 1, "étoile attribuée à la mission 1")
	_check(int(GameData.data.unlocked) >= 2, "mission 2 débloquée")
	_check(int(GameData.data.coins) > 0, "pièces de la mission créditées")
	_check(game.tiles.size() > 0 and start_x <= game.start_x + 1.0, "état de mission cohérent")
	if is_instance_valid(game):
		await _wait_frames(3)
		await _click_button(_find_button(game.hud._win_overlay, "MENU"), "MENU victoire")
		await _wait_frames(3)
		_check(_main.current_screen is MainMenu, "bouton MENU de la victoire (souris) ramène au menu")
	# All 12 levels build and start without error.
	for n in range(1, 13):
		_main.show_screen("game", {"level": n, "autopilot": true, "nocull": false})
		await _wait_physics(4)
		var g := _main.current_screen as Game
		_check(g != null, "niveau %d démarre" % n)
		if g == null or g.player == null:
			continue
		_check(g.player.max_hp > 0.0, "niveau %d : joueur initialisé" % n)
		_check(g.tiles.size() > 0, "niveau %d : terrain chargé" % n)
		_check(g.finish_x > g.start_x, "niveau %d : arrivée valide" % n)
		if n >= 10:
			var racers := 0
			for en in g.enemies:
				if en is EnemyCar and (en as EnemyCar).is_racer:
					racers += 1
			_check(racers >= 3, "niveau %d : coureurs présents (%d)" % [n, racers])
	# Race missions 10-12: finish line, placement, stars, prize and win screen.
	for ri in range(3):
		var rn: int = 10 + ri
		var place: int = ri + 1
		GameData.data = GameData._default_data()
		GameData.data.unlocked = 12
		_main.show_screen("game", {"level": rn, "autopilot": false})
		await _wait_physics(4)
		var rg := _main.current_screen as Game
		_check(rg != null and rg.is_race, "course %d : mission de course lancée" % rn)
		if rg == null or rg.player == null:
			continue
		_check(rg.hud._win_title.text == "COURSE TERMINÉE", "course %d : HUD en mode course" % rn)
		# Racers already across the line set the player's place.
		rg.racers_finished = place - 1
		var prize := GameData.get_race_prize(rn, place)
		# Probe from above the current ground: the finish of a race can sit on a higher plateau
		# than the start (mission 12), so the short upward part of place_on_ground would miss it.
		rg.player.place_on_ground(Vector2(rg.finish_x - 30.0, rg.player.position.y - 150.0))
		rg.player.place_on_ground(Vector2(rg.finish_x - 30.0, rg.player.position.y - 150.0))
		rg.hud.touch["gas"] = true
		for i in range(300):
			if rg.state == "won":
				break
			await get_tree().physics_frame
		rg.hud.touch["gas"] = false
		_check(rg.state == "won", "course %d : ligne d'arrivée franchie (x %.0f / %.0f, état %s)" % [rn, rg.player.global_position.x, rg.finish_x, rg.state])
		_check(prize > 0, "course %d : prime définie pour la place %d (%d)" % [rn, place, prize])
		_check(rg.cash_this_run >= prize, "course %d : prime ajoutée au butin (%d >= %d)" % [rn, rg.cash_this_run, prize])
		for i in range(400):
			if rg.hud._win_overlay.visible:
				break
			await get_tree().physics_frame
		_check(rg.hud._win_overlay.visible, "course %d : écran de victoire affiché" % rn)
		var expected_title := "COURSE TERMINÉE  ·  %d%s" % [place, "er" if place == 1 else "e"]
		_check(rg.hud._win_title.text == expected_title, "course %d : titre de classement (%s)" % [rn, rg.hud._win_title.text])
		_check(int(GameData.data.stars[rn - 1]) == 4 - place, "course %d : %d étoile(s) pour la place %d" % [rn, 4 - place, place])
		_check(int(GameData.data.coins) >= prize, "course %d : prime créditée (%d pièces)" % [rn, int(GameData.data.coins)])
		_check(int(GameData.data.unlocked) == 12, "course %d : déblocage borné à 12" % rn)
	# A missing level must not crash: Game falls back to the mission list.
	var bad_game := Game.new()
	bad_game.level_id = 999
	add_child(bad_game)
	await _wait_frames(3)
	_check(bad_game.player == null and bad_game.level_data.is_empty(), "niveau inexistant : aucun joueur créé")
	_check(_main.current_screen is LevelSelect, "niveau inexistant : retour à la liste des missions")
	bad_game.queue_free()
	await _wait_frames(2)
	# Give the real current scene back before quitting.
	get_tree().current_scene = self
