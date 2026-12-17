class_name PlayerCar
extends CarBase
## Player vehicle: input, nitro, auto-aim gun, rockets, health.

signal health_changed(hp: float, max_hp: float)
signal nitro_changed(nitro: float, max_nitro: float)
signal rockets_changed(count: int)
signal cash_collected(amount: int)
signal died
signal shot_fired(pos: Vector2, dir: Vector2)
signal rocket_fired(pos: Vector2, dir: Vector2)
signal hit_taken(amount: float)

const BASE_ACCEL := 590.0
const BASE_MAX_SPEED := 230.0
const REVERSE_MULT := 2.03
const JUMP_COOLDOWN := 0.85
const NITRO_DRAIN := 30.0

var hp := 100.0
var max_hp := 100.0
var nitro := 100.0
var max_nitro := 100.0
var rockets := 1
var gun_damage := 9.0
var fire_interval := 0.2
var gun_timer := 0.0
var rocket_cooldown := 0.0
var invuln_timer := 0.0
var jump_cooldown := 0.0
var nitro_active := false
var nitro_used_total := 0.0
var rockets_fired := 0
var ice_timer := 0.0
var dead := false
var _was_nitro := false
var aim_target: Variant = null
var touch: Dictionary = {}
var autopilot := false

var _gas := false
var _throttle := 0.0
var _jump_pressed := false
var _rocket_pressed := false
var _nitro_key := false
var _rotate_key := false
var _rotate := 0.0
var _prev_jump := false
var _prev_rocket := false
var _auto_jump := false
var _autopilot_stuck := 0.0
var _autopilot_jump_cd := 0.0
var _auto_check := 0.0
var _auto_last_x := 0.0
var _auto_stuck_count := 0
var _last_nitro_int := -1
var _flame: CPUParticles2D
var _engine_mult := 1.0
var _nitro_mult := 1.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	air_control = true
	reverse_mult = REVERSE_MULT
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(146, 38)
	cs.shape = rect
	cs.position = Vector2(0, -2)
	add_child(cs)
	setup_visuals(GameData.get_body_texture(), GameData.get_gun_texture(), UI.tex("res://assets/sprites/vehicles/spycar_wheel.png"))
	if str(GameData.data.paint) == "super":
		pitch_hull = PITCH_HULL_SUPER
	max_hp = GameData.get_max_health()
	hp = max_hp
	max_nitro = GameData.get_nitro_max()
	nitro = max_nitro
	rockets = GameData.get_rocket_count()
	gun_damage = GameData.get_gun_damage()
	fire_interval = GameData.get_gun_interval()
	_engine_mult = GameData.get_engine_mult()
	_nitro_mult = GameData.get_nitro_mult()
	engine_accel = BASE_ACCEL * _engine_mult
	max_speed = BASE_MAX_SPEED * _engine_mult
	_build_flame()
	fell_in_pit.connect(_on_fell_in_pit)


func _build_flame() -> void:
	_flame = CPUParticles2D.new()
	_flame.position = Vector2(-84, 8)
	_flame.amount = 22
	_flame.lifetime = 0.32
	_flame.local_coords = false
	_flame.direction = Vector2(-1, 0.1)
	_flame.spread = 14.0
	_flame.initial_velocity_min = 180.0
	_flame.initial_velocity_max = 320.0
	_flame.gravity = Vector2(0, -40)
	_flame.scale_amount_min = 0.35
	_flame.scale_amount_max = 0.8
	_flame.texture = UI.soft_circle_texture()
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.95, 0.6, 0.95))
	grad.set_color(1, Color(1.0, 0.2, 0.05, 0.0))
	grad.add_point(0.4, Color(1.0, 0.55, 0.12, 0.85))
	_flame.color_ramp = grad
	_flame.emitting = false
	add_child(_flame)


func _read_inputs(delta: float) -> void:
	var gas := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var brake := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var jump_key := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var nitro_key := Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_X)
	var rocket_key := Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_F)
	var rotate_key := Input.is_key_pressed(KEY_R)
	if not touch.is_empty():
		gas = gas or bool(touch.get("gas", false))
		brake = brake or bool(touch.get("brake", false))
		jump_key = jump_key or bool(touch.get("jump", false))
		nitro_key = nitro_key or bool(touch.get("nitro", false))
		rotate_key = rotate_key or bool(touch.get("rotate", false))
		if bool(touch.get("rocket_pressed", false)):
			rocket_key = true
			touch["rocket_pressed"] = false
	if autopilot:
		gas = true
		brake = false
		rotate_key = false
		nitro_key = nitro > 25.0
		_autopilot_jump_cd -= delta
		_auto_check -= delta
		if _auto_check <= 0.0:
			_auto_check = 0.35
			if absf(global_position.x - _auto_last_x) < 14.0:
				_auto_stuck_count += 1
				if _auto_stuck_count >= 2 and _autopilot_jump_cd <= 0.0:
					_auto_jump = true
					_autopilot_jump_cd = 0.9
					_auto_stuck_count = 0
			else:
				_auto_stuck_count = 0
			_auto_last_x = global_position.x
		if _auto_jump:
			jump_key = true
			_auto_jump = false
	_gas = gas
	_throttle = (1.0 if gas else 0.0) - (1.0 if brake else 0.0)
	# Air rotation: gas tilts the nose down, brake or the rotation key tilts it up.
	_rotate = (1.0 if gas else 0.0) - (1.0 if (brake or rotate_key) else 0.0)
	_rotate_key = rotate_key
	_jump_pressed = jump_key and not _prev_jump
	_prev_jump = jump_key
	_rocket_pressed = rocket_key and not _prev_rocket
	_prev_rocket = rocket_key
	_nitro_key = nitro_key


func get_throttle(_delta: float) -> float:
	return _throttle


func get_rotate() -> float:
	return _rotate


func get_pitch() -> float:
	return -1.0 if _rotate_key else 0.0


func consume_jump() -> bool:
	if _jump_pressed and jump_cooldown <= 0.0:
		jump_cooldown = JUMP_COOLDOWN
		Audio.play_sfx("jump", -5.0, randf_range(0.95, 1.1))
		return true
	return false


func _physics_process(delta: float) -> void:
	if dead:
		return
	_read_inputs(delta)
	_update_nitro(delta)
	ice_timer = maxf(0.0, ice_timer - delta)
	slippery = ice_timer > 0.0
	super._physics_process(delta)
	if not grounded and absf(air_spin) >= TAU:
		# Like the original: a full flip in the air restores some nitro.
		var flips := int(absf(air_spin) / TAU)
		air_spin -= signf(air_spin) * TAU * float(flips)
		add_nitro(25.0 * float(flips))
	_update_combat(delta)


func _update_nitro(delta: float) -> void:
	nitro_active = _nitro_key and nitro > 0.0 and not dead
	nitro_boost = nitro_active
	nitro_boost_mult = _nitro_mult
	if nitro_active:
		nitro = maxf(0.0, nitro - NITRO_DRAIN * delta)
		nitro_used_total += delta
	if _flame:
		_flame.emitting = nitro_active
	if nitro_active and not _was_nitro:
		Audio.play_sfx("turbo", -7.0, 1.0)
	_was_nitro = nitro_active
	var ni := int(nitro)
	if ni != _last_nitro_int:
		_last_nitro_int = ni
		nitro_changed.emit(nitro, max_nitro)
	Audio.set_engine(minf(absf(speed) / maxf(max_speed, 1.0), 1.0), nitro_active)


func _update_combat(delta: float) -> void:
	gun_timer = maxf(0.0, gun_timer - delta)
	rocket_cooldown = maxf(0.0, rocket_cooldown - delta)
	invuln_timer = maxf(0.0, invuln_timer - delta)
	jump_cooldown = maxf(0.0, jump_cooldown - delta)
	if invuln_timer > 0.0:
		body_sprite.modulate = Color(1, 1, 1, 0.55 + 0.45 * absf(sin(invuln_timer * 34.0)))
	elif body_sprite.modulate != Color.WHITE:
		body_sprite.modulate = Color.WHITE
	if aim_target != null and aim_target is Vector2:
		var tpos: Vector2 = aim_target
		aim_gun_at(tpos)
		var gpos := gun_sprite.global_position + Vector2(30, 0).rotated(gun_sprite.global_rotation)
		var dir := (tpos - gpos).normalized()
		if gun_timer <= 0.0 and gpos.distance_to(tpos) < 700.0:
			gun_timer = fire_interval
			dir = dir.rotated(randf_range(-0.035, 0.035))
			shot_fired.emit(gpos, dir)
			Audio.play_sfx("gun", -9.0, randf_range(0.94, 1.08))
	elif gun_sprite:
		gun_sprite.rotation = lerp_angle(gun_sprite.rotation, -0.12, 0.2)
		gun_sprite.flip_v = false
	if _rocket_pressed and rockets > 0 and rocket_cooldown <= 0.0:
		rockets -= 1
		rockets_fired += 1
		rocket_cooldown = 0.9
		var rdir := Vector2(1, -0.22).normalized()
		if aim_target != null and aim_target is Vector2:
			rdir = ((aim_target as Vector2) - global_position).normalized()
		var rpos := global_position + Vector2(74, -16)
		rocket_fired.emit(rpos, rdir)
		rockets_changed.emit(rockets)
		Audio.play_sfx("rocket", -3.0)


func take_damage(amount: float, from_pos: Vector2 = Vector2.ZERO) -> void:
	if dead or invuln_timer > 0.0:
		return
	hp = maxf(0.0, hp - amount)
	invuln_timer = 0.45
	health_changed.emit(hp, max_hp)
	hit_taken.emit(amount)
	var dir := signf(position.x - from_pos.x)
	if dir == 0.0:
		dir = -1.0
	if grounded:
		speed += dir * 57.0
	else:
		air_velocity += Vector2(dir * 48.0, -31.0)
	if hp <= 0.0:
		_die()


func _die() -> void:
	if dead:
		return
	dead = true
	nitro_active = false
	if _flame:
		_flame.emitting = false
	if visual_root:
		visual_root.visible = false
	Audio.stop_engine()
	died.emit()


func _on_fell_in_pit() -> void:
	if dead:
		return
	hp = maxf(0.0, hp - 15.0)
	invuln_timer = 0.6
	health_changed.emit(hp, max_hp)
	hit_taken.emit(15.0)
	if hp <= 0.0:
		_die()


func heal(amount: float) -> void:
	if dead:
		return
	hp = minf(max_hp, hp + amount)
	health_changed.emit(hp, max_hp)


func add_nitro(amount: float) -> void:
	nitro = minf(max_nitro, nitro + amount)
	nitro_changed.emit(nitro, max_nitro)


func boost_forward(amount: float) -> void:
	if grounded:
		speed = clampf(speed + amount, -max_speed * reverse_mult, max_speed * 1.25)
	else:
		air_velocity.x += amount


func add_cash(base_value: float) -> int:
	if dead:
		return 0
	var amount := int(round(base_value * GameData.get_cash_mult()))
	cash_collected.emit(amount)
	return amount
