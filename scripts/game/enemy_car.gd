class_name EnemyCar
extends CarBase
## Enemy vehicle (AI driver, optional shooter, optional racer).

signal destroyed(enemy)
signal shot_fired(pos: Vector2, dir: Vector2, dmg: float, heavy: bool)

var enemy_type := "Car_Bike1"
var hp := 40.0
var max_hp := 40.0
var reward := 25
var shooter := false
var shoot_interval := 1.8
var shoot_timer := 1.2
var bullet_damage := 8.0
var ram_damage := 10.0
var ram_cooldown := 0.0
var is_racer := false
var finished := false
var dead := false
var target_x := 0.0
var player_ref: PlayerCar = null
var game_ref: Node = null
var hit_flash := 0.0
var hit_radius := 60.0
var _stuck := 0.0
var _jump_cd := 0.0
var _throttle := 0.0


func setup(type_name: String, def: Dictionary, body_tex: Texture2D, gun_tex: Texture2D, wheel_tex: Texture2D, scale_factor: float = 1.0, light_dmg_tex: Texture2D = null, heavy_dmg_tex: Texture2D = null) -> void:
	enemy_type = type_name
	collision_layer = 4
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	air_control = false
	# Enemies mostly chase forward; in the original they reverse much slower than the player.
	reverse_mult = 0.55
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(140.0 * scale_factor, 36.0)
	cs.shape = rect
	cs.position = Vector2(0, -2)
	add_child(cs)
	setup_visuals(body_tex, gun_tex, wheel_tex, scale_factor)
	setup_damage_visuals(light_dmg_tex, heavy_dmg_tex)
	hp = float(def.get("hp", 50.0))
	max_hp = hp
	reward = int(def.get("reward", 25))
	shooter = bool(def.get("shooter", false))
	ram_damage = float(def.get("ram", 10.0))
	engine_accel = float(def.get("accel", BASE_ACCEL))
	max_speed = float(def.get("max_speed", BASE_MAX_SPEED))
	hit_radius = float(def.get("hit_radius", 60.0))
	shoot_interval = float(def.get("shoot_interval", 1.8))
	bullet_damage = float(def.get("bullet_damage", 8.0))
	if not shooter and gun_sprite:
		gun_sprite.visible = false
	body_crash.connect(_on_body_crash)
	active = false


func _on_body_crash(impact_speed: float) -> void:
	# Original: any car body hitting the ground costs hit(0.5 * impulse), like the player's.
	take_damage(impact_speed * BODY_CRASH_DAMAGE, global_position)


func get_throttle(delta: float) -> float:
	if dead or not active:
		return 0.0
	if is_racer:
		if finished:
			return 0.0
		target_x = (float(game_ref.finish_x) + 400.0) if game_ref != null else position.x + 1000.0
	else:
		if player_ref == null or player_ref.dead:
			return 0.0
		target_x = player_ref.position.x
	var dx := target_x - position.x
	var dir := 1.0 if dx >= 0.0 else -1.0
	facing = int(dir)
	if not is_racer and absf(dx) < 55.0:
		_throttle = 0.0
	else:
		_throttle = dir
	_jump_cd -= delta
	if grounded and absf(speed) < 25.0 and _throttle != 0.0:
		_stuck += delta
		if _stuck > 0.9 and _jump_cd <= 0.0:
			_do_jump()
			_jump_cd = 1.4
			_stuck = 0.0
	else:
		_stuck = 0.0
	return _throttle


func _physics_process(delta: float) -> void:
	if dead:
		return
	super._physics_process(delta)
	if hit_flash > 0.0:
		hit_flash -= delta
		body_sprite.modulate = Color(2.4, 2.4, 2.4)
	elif body_sprite.modulate != Color.WHITE:
		body_sprite.modulate = Color.WHITE
	ram_cooldown = maxf(0.0, ram_cooldown - delta)
	if not active or dead:
		return
	if is_racer and not finished and game_ref != null and position.x >= float(game_ref.finish_x):
		finished = true
		game_ref.on_racer_finished(self)
	if shooter and player_ref != null and not player_ref.dead and not is_racer:
		if gun_sprite:
			aim_gun_at(player_ref.global_position)
		shoot_timer -= delta
		if shoot_timer <= 0.0:
			var dx := player_ref.position.x - position.x
			var dy := player_ref.position.y - position.y
			if absf(dx) < 780.0 and absf(dy) < 360.0:
				var from_pos := get_muzzle_position()
				var space := get_world_2d().direct_space_state
				var q := PhysicsRayQueryParameters2D.create(from_pos, player_ref.global_position, 1)
				q.exclude = [get_rid()]
				var hit := space.intersect_ray(q)
				if hit.is_empty():
					shoot_timer = shoot_interval * randf_range(0.85, 1.2)
					var dir := (player_ref.global_position - from_pos).normalized().rotated(randf_range(-0.05, 0.05))
					kick_gun(2.5)
					shot_fired.emit(from_pos, dir, bullet_damage, false)
					Audio.play_sfx("gun", -16.0, randf_range(0.8, 0.95))
			else:
				shoot_timer = 0.4


func take_damage(amount: float, _from_pos: Vector2 = Vector2.ZERO) -> void:
	if dead:
		return
	hp -= amount
	set_damage_fraction(hp / maxf(max_hp, 1.0))
	hit_flash = 0.1
	if hp <= 0.0:
		dead = true
		destroyed.emit(self)
