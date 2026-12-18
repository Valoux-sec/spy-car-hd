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

const REVERSE_MULT := 0.45
# Braking stops the car hard first, then a short hold starts a slow reverse.
const BRAKE_DECEL := 850.0
const REVERSE_HOLD_DELAY := 0.2
const JUMP_COOLDOWN := 0.85
const NITRO_DRAIN := 30.0
# The rotation key gives a full backflip in a normal jump (gas/brake keep the gentle balance tilt).
const FLIP_AIR_ROT_SPEED := 7.5
# Finish line: the car coasts to a stop behind the line instead of freezing on the spot.
# The deceleration comes from the speed at the line and the distance left to the stop point,
# so the stop stays short (before the end of the road) and progressive.
const FINISH_COAST_DIST := 430.0
const FINISH_COAST_MIN_DECEL := 170.0
const FINISH_COAST_MAX_DECEL := 700.0

var hp := 100.0
var max_hp := 100.0
var nitro := 100.0
var max_nitro := 100.0
var rockets := 1
var gun_damage := 9.0
var fire_interval := 0.2
var gun_timer := 0.0
var rocket_cooldown := 0.0
var blink_timer := 0.0
var jump_cooldown := 0.0
var nitro_active := false
var nitro_used_total := 0.0
var rockets_fired := 0
var ice_timer := 0.0
var dead := false
var _was_nitro := false
var aim_target: Variant = null
var rocket_target: Variant = null
var touch: Dictionary = {}
var autopilot := false
# Race missions (10-12): drive the racer chosen in the vehicle screen.
var race_vehicle := false
# Set at the finish line: the car keeps rolling and slows down behind the line.
var finish_coast := false
var _finish_left := 0.0

var _gas := false
var _brake_held := false
var _throttle := 0.0
var _jump_pressed := false
var _rocket_pressed := false
var _nitro_key := false
var _rotate_key := false
var _was_rotate_key := false
var _rotate := 0.0
var _prev_jump := false
var _prev_rocket := false
var _prev_touch_both := false
var _autopilot_jump_cd := 0.0
var _autopilot_pitch_last := 0.0
var _autopilot_pitch_stall := 0.0
var _autopilot_stall_jumps := 0
var _autopilot_reverse_roll := 0.0
var _autopilot_reverse := 0.0
var _autopilot_stuck_cycles := 0
var _auto_check := 0.0
var _auto_last_x := 0.0
var _auto_stuck_count := 0
var _last_nitro_int := -1
var _reverse_hold := 0.0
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
	# Race missions: the chosen racer only changes the look (body, wheels, gun, outline),
	# the physics, health and upgrades stay those of the Spy Car.
	var vid := GameData.get_race_vehicle() if race_vehicle else ""
	if vid != "":
		var body_key := str(GameData.VEHICLES[vid].body)
		pitch_hull = CarBase.hull_for(body_key)
		var hull_half_w := 0.0
		for p in pitch_hull:
			hull_half_w = maxf(hull_half_w, absf((p as Vector2).x))
		rect.size.x = maxf(hull_half_w * 2.0, 90.0)
		setup_visuals(GameData.vehicle_texture(vid, "body"), GameData.vehicle_texture(vid, "gun"), GameData.vehicle_texture(vid, "wheel"))
		setup_damage_stages(GameData.vehicle_damage_stages(vid))
	else:
		if str(GameData.data.paint) == "super":
			pitch_hull = PITCH_HULL_SUPER
		setup_visuals(GameData.get_body_texture(), GameData.get_gun_texture(), UI.tex("res://assets/sprites/vehicles/spycar_wheel.png"))
		setup_damage_stages(GameData.damage_stage_textures("spycar_" + str(GameData.data.paint)))
	max_hp = GameData.get_max_health()
	hp = max_hp
	max_nitro = GameData.get_nitro_max()
	nitro = max_nitro
	rockets = GameData.get_rocket_count()
	gun_damage = GameData.get_gun_damage()
	fire_interval = GameData.get_gun_interval()
	_engine_mult = GameData.get_engine_mult()
	_nitro_mult = GameData.get_nitro_mult()
	grip_mult = GameData.get_grip_mult()
	engine_accel = BASE_ACCEL * _engine_mult
	max_speed = BASE_MAX_SPEED * _engine_mult
	_build_flame()
	fell_in_pit.connect(_on_fell_in_pit)
	body_crash.connect(_on_body_crash)


func _build_flame() -> void:
	_flame = CPUParticles2D.new()
	var exhaust_x := -84.0
	for p in pitch_hull:
		exhaust_x = minf(exhaust_x, (p as Vector2).x - 2.0)
	_flame.position = Vector2(exhaust_x, 8.0 + visual_root.position.y)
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
	if finish_coast:
		# After the finish line the driver has no control any more: no gas, brake, jump,
		# rotation, nitro, rocket or autopilot, only the coast to a stop.
		_gas = false
		_brake_held = false
		_throttle = 0.0
		_rotate = 0.0
		_rotate_key = false
		_jump_pressed = false
		_rocket_pressed = false
		_nitro_key = false
		_prev_touch_both = false
		return
	var gas := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var brake := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var jump_key := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var nitro_key := Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_X)
	var rocket_key := Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_F)
	var rotate_key := Input.is_key_pressed(KEY_R)
	if not touch.is_empty():
		var t_gas := bool(touch.get("gas", false))
		var t_brake := bool(touch.get("brake", false))
		if t_gas and t_brake:
			# Hill Climb Racing style: both pedals together fire the turbo (gas + nitro) and
			# a jump on the press; the brake does not apply while both are held.
			gas = true
			brake = false
			nitro_key = true
			if grounded and not _prev_touch_both:
				jump_key = true
			_prev_touch_both = true
		else:
			_prev_touch_both = false
			gas = gas or t_gas
			brake = brake or t_brake
			# In the air the brake pedal flips the car backward (salto).
			if t_brake and not grounded:
				rotate_key = true
		if bool(touch.get("rocket_pressed", false)):
			# ROQUETTE button: one shot per press, like the E key.
			rocket_key = true
			touch["rocket_pressed"] = false
	# Turbo = gas + nitro: X/Shift (or GAZ + FREIN together on touch) drives forward in turbo.
	# Without gas and without brake the car stays put and brakes (wheels locked, as in the original).
	if nitro_key and not brake:
		gas = true
	# Holding jump in the air launches the backflip (Space/W/↑, R or touch FREIN in the air).
	if jump_key and not grounded:
		rotate_key = true
	if autopilot:
		# Autopilot drives on the ground only. In the air it levels the car with the gentle
		# rotation keys; on its roof or tilted it rolls itself back onto its wheels with the
		# rotation/brake keys (the game never rights the player car automatically).
		rotate_key = false
		nitro_key = nitro > 25.0
		gas = false
		brake = false
		_autopilot_reverse_roll = maxf(0.0, _autopilot_reverse_roll - delta)
		_autopilot_reverse = maxf(0.0, _autopilot_reverse - delta)
		if not grounded:
			# Level the car in the air: gas tilts the nose down, brake tilts it up, toward upright.
			if rotation > 0.06:
				brake = true
			elif rotation < -0.06:
				gas = true
		elif pitching:
			if pitch > 1.5:
				# On the roof: the rotation key rolls backward; after repeated stalls the
				# timer makes brake roll the car forward back onto its wheels.
				if _autopilot_reverse_roll > 0.0:
					brake = true
				else:
					rotate_key = true
		elif _autopilot_reverse > 0.0:
			# Wedged against a ledge or under a low wall: back up before trying again.
			brake = true
		else:
			gas = true
		if pitching:
			# A roll that stalls against a step gets a small jump; if it stalls again, the
			# next pass rolls forward (brake) back onto the wheels.
			if _autopilot_reverse_roll > 0.0:
				_autopilot_pitch_stall = 0.0
				_autopilot_stall_jumps = 0
			elif absf(pitch - _autopilot_pitch_last) < 0.004:
				_autopilot_pitch_stall += delta
			else:
				_autopilot_pitch_stall = 0.0
			_autopilot_pitch_last = pitch
			if _autopilot_pitch_stall > 0.45:
				_autopilot_pitch_stall = 0.0
				if _autopilot_stall_jumps >= 1:
					_autopilot_reverse_roll = 1.6
					_autopilot_stall_jumps = 0
				else:
					_autopilot_stall_jumps += 1
					jump_key = true
		else:
			_autopilot_pitch_stall = 0.0
			_autopilot_pitch_last = 0.0
			_autopilot_stall_jumps = 0
		_autopilot_jump_cd -= delta
		_auto_check -= delta
		if _auto_check <= 0.0:
			_auto_check = 0.35
			if absf(global_position.x - _auto_last_x) < 14.0:
				_auto_stuck_count += 1
				if _auto_stuck_count >= 2 and _autopilot_jump_cd <= 0.0:
					_autopilot_stuck_cycles += 1
					if _autopilot_stuck_cycles >= 3:
						_autopilot_reverse = 1.1
						_autopilot_stuck_cycles = 0
					elif not pitching:
						jump_key = true
					_autopilot_jump_cd = 0.9
					_auto_stuck_count = 0
			else:
				_auto_stuck_count = 0
				_autopilot_stuck_cycles = 0
			_auto_last_x = global_position.x
	_gas = gas
	_brake_held = brake
	_throttle = (1.0 if gas else 0.0) - (1.0 if brake else 0.0)
	# Air rotation: the rotation key always tilts the nose up so the car can flip backward
	# even while accelerating (full salto). Otherwise gas tilts the nose down and brake tilts
	# it up, but only to level the car back to horizontal: the tilt stops at upright, so
	# holding gas through a jump no longer dives the nose into the ground and holding brake
	# no longer loops the car backward.
	if rotate_key:
		_rotate = -1.0
	else:
		_rotate = (1.0 if gas else 0.0) - (1.0 if brake else 0.0)
		if not grounded and absf(_rotate) > 0.05:
			var tilt := wrapf(rotation, -PI, PI)
			var step := AIR_ROT_SPEED * delta
			if (_rotate > 0.0 and tilt >= -step) or (_rotate < 0.0 and tilt <= step):
				_rotate = 0.0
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


func get_air_rotation_speed() -> float:
	return FLIP_AIR_ROT_SPEED if _rotate_key else super.get_air_rotation_speed()


func get_pitch() -> float:
	if _rotate_key:
		return -1.0
	if pitching and _brake_held and not _gas:
		if pitch > PI and pitch_vel > 0.0:
			# Landing from a salto past the roof: keep the landing spin so the car finishes
			# rolling forward onto its wheels instead of rolling back over its roof.
			return 0.0
		# While tilted or upside down, the brake key rotates the car forward (nose down)
		# so the player can roll it back onto its wheels; nothing rights it automatically.
		return 1.0
	return 0.0


func consume_jump() -> bool:
	if _jump_pressed and jump_cooldown <= 0.0:
		jump_cooldown = JUMP_COOLDOWN
		_reverse_hold = 0.0
		Audio.play_sfx("jump", -5.0, randf_range(0.95, 1.1))
		return true
	return false


func _finish_decel(v: float) -> float:
	# Constant deceleration for the current speed and the distance left to the stop point
	# (v² / 2d): the car slows down smoothly and stops at the planned point.
	return clampf(v * v / (2.0 * maxf(_finish_left, 30.0)), FINISH_COAST_MIN_DECEL, FINISH_COAST_MAX_DECEL)


func _apply_drive(delta: float, throttle: float) -> void:
	if finish_coast:
		speed = move_toward(speed, 0.0, _finish_decel(absf(speed)) * delta)
		return
	var grip := brake_grip()
	if throttle > 0.0:
		_reverse_hold = 0.0
		super._apply_drive(delta, throttle)
		return
	if throttle == 0.0:
		# No gas and no brake: the wheels lock and brake the car to a stop (original behavior).
		_reverse_hold = 0.0
		speed = move_toward(speed, 0.0, BRAKE_DECEL * grip * delta)
		return
	if speed > 0.0:
		# Brake hard down to a full stop; reverse never engages in the same phase.
		speed = move_toward(speed, 0.0, BRAKE_DECEL * grip * delta)
		_reverse_hold = 0.0
		return
	if _reverse_hold < REVERSE_HOLD_DELAY and speed > -1.0:
		# Short hold at standstill before reverse engages.
		_reverse_hold += delta
		speed = 0.0
		return
	super._apply_drive(delta, throttle)


func _land(n: Vector2, hit_pos: Vector2) -> void:
	_reverse_hold = 0.0
	super._land(n, hit_pos)


func _update_air(delta: float, throttle: float, want_jump: bool = false) -> void:
	if finish_coast:
		# In the air the coast also slows the horizontal speed (same v² / 2d deceleration), so
		# a jump or a nitro jump over the line lands and stops within the coast distance.
		air_velocity.x = move_toward(air_velocity.x, 0.0, _finish_decel(absf(air_velocity.x)) * delta)
	super._update_air(delta, throttle, want_jump)


func start_finish_coast() -> void:
	# Called when the car crosses the finish line: the car keeps its speed and coasts to a
	# stop behind the line (see _apply_drive and _update_air), then freezes under the panel.
	finish_coast = true
	_finish_left = FINISH_COAST_DIST


func _physics_process(delta: float) -> void:
	if dead:
		return
	_read_inputs(delta)
	_update_nitro(delta)
	ice_timer = maxf(0.0, ice_timer - delta)
	slippery = ice_timer > 0.0
	var coast_x := global_position.x
	super._physics_process(delta)
	if finish_coast:
		_finish_left = maxf(0.0, _finish_left - absf(global_position.x - coast_x))
		if grounded and not pitching and absf(speed) < 2.0:
			speed = 0.0
			finish_coast = false
			set_physics_process(false)
	if not grounded and _was_rotate_key and not _rotate_key and absf(_rotate) <= 0.05:
		# Releasing the rotation key stops the fast backflip instead of spinning on to landing.
		angular_vel = 0.0
	_was_rotate_key = _rotate_key
	if not grounded and absf(air_spin) >= TAU:
		# Like the original: a full flip in the air restores some nitro.
		var flips := int(absf(air_spin) / TAU)
		air_spin -= signf(air_spin) * TAU * float(flips)
		add_nitro(25.0 * float(flips))
	_update_combat(delta)


func _update_nitro(delta: float) -> void:
	# Nitro only burns while driving forward (gas/turbo) or in the air: braking or coasting on
	# the ground never drains it. In the air without brake it pushes the car along its nose.
	nitro_active = _nitro_key and nitro > 0.0 and not dead and (_throttle > 0.0 or (not grounded and not _brake_held))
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
	blink_timer = maxf(0.0, blink_timer - delta)
	jump_cooldown = maxf(0.0, jump_cooldown - delta)
	if blink_timer > 0.0:
		body_sprite.modulate = Color(1, 1, 1, 0.55 + 0.45 * absf(sin(blink_timer * 34.0)))
	elif body_sprite.modulate != Color.WHITE:
		body_sprite.modulate = Color.WHITE
	if aim_target != null and aim_target is Vector2:
		var tpos: Vector2 = aim_target
		aim_gun_at(tpos)
		var gpos := get_muzzle_position()
		# Fire along the gun axis (gun mount -> target): same direction as before for every
		# target farther than the 30 px muzzle offset, and no reversed shot on a very close
		# prop resting against the car.
		var dir := get_gun_direction()
		if gun_timer <= 0.0 and gpos.distance_to(tpos) < 700.0:
			gun_timer = fire_interval
			dir = dir.rotated(randf_range(-0.035, 0.035))
			kick_gun(3.5)
			shot_fired.emit(gpos, dir)
			Audio.play_sfx("gun", -9.0, randf_range(0.94, 1.08))
	elif gun_sprite:
		gun_sprite.rotation = lerp_angle(gun_sprite.rotation, -0.12, 0.2)
		gun_sprite.flip_v = false
	if _rocket_pressed and rockets > 0 and rocket_cooldown <= 0.0:
		rockets -= 1
		rockets_fired += 1
		rocket_cooldown = 0.9
		var rpos := visual_root.to_global(Vector2(74, -16))
		var rdir := Vector2(facing, -0.22).normalized().rotated(rotation)
		if rocket_target != null and rocket_target is Vector2:
			rdir = ((rocket_target as Vector2) - rpos).normalized()
		kick_gun(9.0)
		rocket_fired.emit(rpos, rdir)
		rockets_changed.emit(rockets)
		Audio.play_sfx("rocket", -3.0)


func take_damage(amount: float, from_pos: Vector2 = Vector2.ZERO, knockback: bool = true) -> void:
	# The original has no invulnerability after a hit: every hit counts. blink_timer only
	# drives the short hit flash.
	if dead:
		return
	hp = maxf(0.0, hp - amount)
	_update_damage_visuals()
	blink_timer = 0.25
	health_changed.emit(hp, max_hp)
	hit_taken.emit(amount)
	if knockback:
		var dir := signf(position.x - from_pos.x)
		if dir == 0.0:
			dir = -1.0
		if grounded:
			speed += dir * 57.0
		else:
			air_velocity += Vector2(dir * 48.0, -31.0)
	if hp <= 0.0:
		_die()


func _on_body_crash(impact_speed: float) -> void:
	take_damage(impact_speed * BODY_CRASH_DAMAGE, global_position, false)


func _update_damage_visuals() -> void:
	set_damage_fraction(hp / maxf(max_hp, 1.0))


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
	_reverse_hold = 0.0
	hp = maxf(0.0, hp - 15.0)
	_update_damage_visuals()
	blink_timer = 0.4
	health_changed.emit(hp, max_hp)
	hit_taken.emit(15.0)
	if hp <= 0.0:
		_die()


func heal(amount: float) -> void:
	if dead:
		return
	hp = minf(max_hp, hp + amount)
	_update_damage_visuals()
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
