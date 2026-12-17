class_name CarBase
extends CharacterBody2D
## Arcade side-scroller car controller (kinematic, raycast ground following).

signal fell_in_pit

# Values measured from the original HTML5 game (Box2D, 24 px per metre, 60 fps):
# gravity 11 m/s² = 264 px/s², forward 230 px/s reached in ~0.4 s, brake/reverse 439 px/s²,
# reverse top speed 2.03× forward, coast braking 337 px/s², jump ≈ 116 px/s upward,
# air rotation ±1.25 rad/s. Nitro adds 293 px/s² along the nose in air (cap 720 px/s) and
# only +11% top speed on the ground.
const AIR_GRAVITY := 264.0
const WHEEL_RADIUS := 15.0
const WHEEL_MOUNT_Y := 20.0
const CHASSIS_HALF_HEIGHT := 35.0
# Only used while slipping on ice: the original wheels lock as soon as no drive key is held.
const SLOPE_GRAVITY := 420.0
const REVERSE_ACCEL_FACTOR := 0.744
const COAST_DECEL := 337.0
const AIR_ROT_SPEED := 1.25
const NITRO_AIR_ACCEL := 293.0
const NITRO_AIR_MAX_SPEED := 720.0
const NITRO_GROUND_SPEED_MULT := 1.11
# Ground wheelie (hold the rotation key): the nose lifts around the rear wheel, then the
# body rolls backward over its bumper and roof and lands on its wheels. The rotation rate,
# the balance point and the full backward roll (~5 s) match the original game.
const PITCH_RATE := 1.25
const PITCH_TIP_ANGLE := 1.31
const PITCH_GRAVITY := 5.5
const PITCH_SLIDE_DECEL := 260.0
# Up to this pitch the car keeps driving forward while the rear bumper drags (as in the original).
const PITCH_DRIVE_ANGLE := PI * 0.5
# Collision probes sit this far inside the body outline and the wheel circles, so they stay off
# the ground while rolling and only walls or obstacles can contain them.
const PITCH_PROBE_INSET := 4.0
const PITCH_WHEEL_PROBE_POINTS := 12
# Convex hull of the car body sprite (local px, y down): the shape that rolls on the ground.
const PITCH_HULL := [
	Vector2(-81.4, 5.6), Vector2(-81.4, 7.1), Vector2(-81.2, 8.8), Vector2(-78.2, 14.6),
	Vector2(-77.1, 16.2), Vector2(-76.8, 16.6), Vector2(-75.8, 17.4), Vector2(-68.8, 19.2),
	Vector2(-67.4, 19.4), Vector2(-34.9, 23.4), Vector2(58.6, 23.4), Vector2(65.6, 22.4),
	Vector2(68.4, 21.4), Vector2(70.2, 20.6), Vector2(70.6, 20.4), Vector2(81.2, 14.1),
	Vector2(81.4, 13.8), Vector2(81.4, 13.1), Vector2(81.2, 11.8), Vector2(81.1, 11.2),
	Vector2(80.6, 10.4), Vector2(77.6, 7.1), Vector2(74.1, 3.4), Vector2(68.2, -2.2),
	Vector2(66.1, -4.1), Vector2(61.6, -7.6), Vector2(59.8, -8.8), Vector2(56.9, -10.4),
	Vector2(51.4, -12.1), Vector2(-6.1, -23.2), Vector2(-7.2, -23.4), Vector2(-24.8, -23.4),
	Vector2(-36.2, -20.2), Vector2(-63.8, -12.4), Vector2(-69.4, -10.6), Vector2(-69.9, -10.4),
	Vector2(-77.6, -7.2), Vector2(-77.8, -7.1), Vector2(-79.2, -5.9), Vector2(-79.4, -5.4),
	Vector2(-81.2, 2.6),
]
# Convex hull of the golden supercar sprite (179×49 px local), the only paint with a different body.
const PITCH_HULL_SUPER := [
	Vector2(-89.0, -24.5), Vector2(-70.2, -24.5), Vector2(0.7, -22.5), Vector2(47.2, -17.2),
	Vector2(50.8, -16.5), Vector2(54.2, -15.5), Vector2(58.2, -13.5), Vector2(67.0, -8.5),
	Vector2(71.3, -5.5), Vector2(78.3, 0.5), Vector2(88.5, 10.8), Vector2(89.5, 12.3),
	Vector2(89.5, 15.2), Vector2(78.3, 21.7), Vector2(73.2, 23.5), Vector2(66.3, 24.5),
	Vector2(-27.3, 24.5), Vector2(-64.2, 19.5), Vector2(-67.8, 18.5), Vector2(-69.3, 17.5),
	Vector2(-89.5, -6.5),
]
# Vehicle sprites are HD textures at twice the pixel size of the original art, so the
# sprites are drawn at half scale to keep the same size on screen.
const VEHICLE_TEX_SCALE := 2.0
# Wheels and gun modules are redrawn vector art at twice the pixel size of the other
# vehicle sprites (see tools/redraw_vehicle_parts.py), so they are drawn at half scale
# again to keep the exact same size on screen.
const VEHICLE_PART_TEX_SCALE := 2.0

var speed := 0.0
var grounded := false
var ground_normal := Vector2.UP
var ground_tangent := Vector2.RIGHT
var air_velocity := Vector2.ZERO
var angular_vel := 0.0
var facing := 1
var engine_accel := 590.0
var max_speed := 230.0
var jump_force := 116.0
var reverse_mult := 1.0
var nitro_boost := false
var nitro_boost_mult := 1.0
var air_control := false
var air_spin := 0.0
var pitching := false
var pitch := 0.0
var pitch_vel := 0.0
# Forced roll direction after a wall block: 0 free, +1 finishes the flip, -1 unrolls onto the wheels.
var pitch_roll := 0
# Blocked frames since the last accepted pose once the key is released.
var pitch_stalled := 0
var pitch_support := 0
var pitch_pivot := Vector2.ZERO
var pitch_slide := 0.0
var pitch_hull: Array = PITCH_HULL
var pitch_ground_rid: RID
var pitch_ground_shape := -1
var _pitch_probes: Array = []
var slippery := false
var active := true
var wheel_offsets: Array[float] = [-46.0, 46.0]
var wheel_spin := 0.0
var last_safe_pos := Vector2.ZERO
var visual_root: Node2D
var body_sprite: Sprite2D
var gun_sprite: Sprite2D
var wheel_sprites: Array[Sprite2D] = []
var gun_base_pos := Vector2(-8, -30)
var body_scale := 1.0


func setup_visuals(body_tex: Texture2D, gun_tex: Texture2D, wheel_tex: Texture2D, scale_factor: float = 1.0) -> void:
	body_scale = scale_factor
	visual_root = Node2D.new()
	add_child(visual_root)
	var sprite_scale := scale_factor / (3.0 * VEHICLE_TEX_SCALE)
	var part_scale := sprite_scale / VEHICLE_PART_TEX_SCALE
	body_sprite = Sprite2D.new()
	body_sprite.texture = body_tex
	body_sprite.scale = Vector2.ONE * sprite_scale
	visual_root.add_child(body_sprite)
	for off in wheel_offsets:
		var w := Sprite2D.new()
		w.texture = wheel_tex
		w.position = Vector2(off, WHEEL_MOUNT_Y) * scale_factor
		w.scale = Vector2.ONE * part_scale
		visual_root.add_child(w)
		wheel_sprites.append(w)
	gun_sprite = Sprite2D.new()
	gun_sprite.texture = gun_tex
	gun_sprite.position = gun_base_pos * scale_factor
	gun_sprite.scale = Vector2.ONE * part_scale
	gun_sprite.rotation = -0.1
	visual_root.add_child(gun_sprite)


func place_on_ground(pos: Vector2, ray_up: float = 320.0, ray_down: float = 420.0) -> void:
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(pos + Vector2(0, -ray_up), pos + Vector2(0, ray_down), 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		position = pos
		_reset_pitch()
		grounded = false
		last_safe_pos = pos
		return
	var n: Vector2 = hit.normal
	if n.y > 0.0:
		n = -n
	ground_normal = n
	ground_tangent = _tangent_from_normal(n)
	position = hit.position + Vector2(0, -CHASSIS_HALF_HEIGHT)
	rotation = ground_tangent.angle()
	_reset_pitch()
	grounded = true
	speed = 0.0
	air_velocity = Vector2.ZERO
	air_spin = 0.0
	last_safe_pos = position


func _tangent_from_normal(n: Vector2) -> Vector2:
	var t := Vector2(-n.y, n.x)
	if t.x < 0.0:
		t = -t
	return t


func get_throttle(_delta: float) -> float:
	return 0.0


func consume_jump() -> bool:
	return false


func get_rotate() -> float:
	# Air rotation input: negative = nose up, positive = nose down.
	return 0.0


func get_pitch() -> float:
	# Ground rotation input: negative = nose up (wheelie).
	return 0.0


func _physics_process(delta: float) -> void:
	if not active:
		return
	var throttle := get_throttle(delta)
	var want_jump := consume_jump()
	if grounded:
		_update_grounded(delta, throttle, want_jump)
	else:
		_update_air(delta, throttle, want_jump)
	_update_visuals(delta)


func _update_grounded(delta: float, throttle: float, want_jump: bool) -> void:
	air_spin = 0.0
	if pitching:
		_update_pitching(delta, throttle, want_jump)
		return
	if want_jump:
		_do_jump()
		return
	if get_pitch() < -0.05:
		_start_pitch()
		_update_pitching(delta, throttle, false)
		return
	_apply_drive(delta, throttle)
	if slippery:
		speed += SLOPE_GRAVITY * ground_tangent.y * delta
		speed *= 1.0 - 0.025 * delta
	speed = maxf(speed, -max_speed * reverse_mult)
	rotation = lerp_angle(rotation, ground_tangent.angle(), clampf((7.0 if slippery else 18.0) * delta, 0.0, 1.0))
	var new_pos := position + ground_tangent * speed * delta
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(new_pos + Vector2(0, -26), new_pos + Vector2(0, 100), 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		grounded = false
		air_velocity = ground_tangent * speed
		angular_vel = 0.0
		move_and_collide(ground_tangent * speed * delta)
		return
	var n: Vector2 = hit.normal
	if n.y > 0.0:
		n = -n
	var t := _tangent_from_normal(n)
	ground_normal = n
	ground_tangent = t
	var target_pos: Vector2 = hit.position + Vector2(0, -CHASSIS_HALF_HEIGHT)
	if target_pos.y < position.y - 55.0:
		# Too steep to climb in one frame: stop against the ledge.
		speed = 0.0
		return
	var motion := target_pos - position
	if motion.length() > 120.0:
		speed = 0.0
		return
	position += motion
	last_safe_pos = position


func _apply_drive(delta: float, throttle: float) -> void:
	var grip := 0.5 if slippery else 1.0
	if throttle > 0.0:
		var top := max_speed * (NITRO_GROUND_SPEED_MULT if nitro_boost else 1.0)
		speed = move_toward(speed, top, engine_accel * grip * delta)
	elif throttle < 0.0:
		speed = move_toward(speed, -max_speed * reverse_mult, engine_accel * REVERSE_ACCEL_FACTOR * grip * delta)
	else:
		speed = move_toward(speed, 0.0, (55.0 if slippery else COAST_DECEL) * delta)
	speed = maxf(speed, -max_speed * reverse_mult)


func _start_pitch() -> void:
	pitching = true
	pitch = 0.0
	pitch_vel = PITCH_RATE
	pitch_roll = 0
	pitch_stalled = 0
	pitch_support = pitch_hull.size()
	pitch_slide = 0.0
	pitch_pivot = position + ground_tangent * wheel_offsets[0] - ground_normal * CHASSIS_HALF_HEIGHT
	if _pitch_probes.is_empty():
		# The hull does not change during play: build the probes once.
		for p in pitch_hull:
			var v: Vector2 = p
			_pitch_probes.append(v - v.normalized() * PITCH_PROBE_INSET)
		var wheel_r := WHEEL_RADIUS - PITCH_PROBE_INSET
		for off in wheel_offsets:
			for i in PITCH_WHEEL_PROBE_POINTS:
				var dir := Vector2.from_angle(TAU * float(i) / float(PITCH_WHEEL_PROBE_POINTS))
				_pitch_probes.append(Vector2(off, WHEEL_MOUNT_Y) + dir * wheel_r)
	_snap_pitch_pivot()


func _pitch_reach(idx: int, sinp: float, cosp: float) -> float:
	var hull_n := pitch_hull.size()
	if idx < hull_n:
		var p: Vector2 = pitch_hull[idx]
		return -p.x * sinp + p.y * cosp
	var wx: float = wheel_offsets[0] if idx == hull_n else wheel_offsets[1]
	return -wx * sinp + WHEEL_MOUNT_Y * cosp + WHEEL_RADIUS


func _pitch_offx(idx: int, sinp: float, cosp: float) -> float:
	var hull_n := pitch_hull.size()
	if idx < hull_n:
		var p: Vector2 = pitch_hull[idx]
		return p.x * cosp + p.y * sinp
	var wx: float = wheel_offsets[0] if idx == hull_n else wheel_offsets[1]
	return wx * cosp + WHEEL_MOUNT_Y * sinp


func _pitch_origin(support: int, angle: float) -> Vector2:
	var sinp := sin(angle)
	var cosp := cos(angle)
	return pitch_pivot - ground_tangent * _pitch_offx(support, sinp, cosp) + ground_normal * _pitch_reach(support, sinp, cosp)


func _snap_pitch_pivot(strict: bool = false) -> bool:
	# Keep the contact point on the real ground (slopes, small steps).
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(pitch_pivot + Vector2(0, -26.0), pitch_pivot + Vector2(0, 60.0), 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	var n: Vector2 = hit.normal
	if n.y > 0.0:
		n = -n
	if n.dot(ground_normal) <= 0.25:
		# A face too steep to roll on: ignored while rolling, no ground when strict.
		return not strict
	pitch_pivot = hit.position
	ground_normal = n
	ground_tangent = _tangent_from_normal(n)
	pitch_ground_rid = hit.rid
	pitch_ground_shape = int(hit.get("shape", -1))
	return true


func _switch_pitch_support(new_support: int, angle: float) -> void:
	if new_support == pitch_support:
		return
	var origin := _pitch_origin(pitch_support, angle)
	var sinp := sin(angle)
	var cosp := cos(angle)
	pitch_pivot = origin + ground_tangent * _pitch_offx(new_support, sinp, cosp) - ground_normal * _pitch_reach(new_support, sinp, cosp)
	pitch_support = new_support


func _reset_pitch() -> void:
	pitching = false
	pitch = 0.0
	pitch_vel = 0.0
	pitch_roll = 0
	pitch_stalled = 0
	pitch_slide = 0.0
	pitch_support = 0
	pitch_pivot = Vector2.ZERO
	pitch_ground_rid = RID()
	pitch_ground_shape = -1


func _finish_pitch() -> void:
	_reset_pitch()
	grounded = true
	last_safe_pos = position


func _pitch_blocked(pos: Vector2, rot: float) -> bool:
	# The probes (body outline and wheel circles, inset) stay off the ground while rolling,
	# so only walls or obstacles can contain them.
	var space := get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = 1
	q.collide_with_areas = false
	q.exclude = [get_rid()]
	for lp in _pitch_probes:
		q.position = pos + (lp as Vector2).rotated(rot)
		for hit in space.intersect_point(q, 6):
			if hit.get("rid") == pitch_ground_rid and int(hit.get("shape", -1)) == pitch_ground_shape:
				continue
			return true
	return false


func _try_stand_up() -> bool:
	# Blocked in both roll directions: stand back on both wheels in place when that pose is clear.
	var old_pivot := pitch_pivot
	var old_support := pitch_support
	var old_normal := ground_normal
	var old_tangent := ground_tangent
	var old_rid := pitch_ground_rid
	var old_shape := pitch_ground_shape
	var hull_n := pitch_hull.size()
	# Rear wheel contact at pitch 0 (sin = 0, cos = 1), keeping the car centre in place.
	pitch_pivot = position + ground_tangent * _pitch_offx(hull_n, 0.0, 1.0) - ground_normal * _pitch_reach(hull_n, 0.0, 1.0)
	pitch_support = hull_n
	if _snap_pitch_pivot(true):
		var upright_pos := _pitch_origin(hull_n, 0.0)
		var upright_rot := ground_tangent.angle()
		if not _pitch_blocked(upright_pos, upright_rot):
			position = upright_pos
			rotation = upright_rot
			_finish_pitch()
			return true
	pitch_pivot = old_pivot
	pitch_support = old_support
	ground_normal = old_normal
	ground_tangent = old_tangent
	pitch_ground_rid = old_rid
	pitch_ground_shape = old_shape
	return false


func _update_pitching(delta: float, throttle: float, want_jump: bool) -> void:
	if want_jump:
		_do_jump_from_pitch()
		return
	var old_pitch := pitch
	var old_pivot := pitch_pivot
	var old_support := pitch_support
	var old_normal := ground_normal
	var old_tangent := ground_tangent
	var driven := get_pitch() < -0.05
	if driven:
		pitch_roll = 0
		pitch_vel = PITCH_RATE
	elif pitch_roll != 0:
		# After a wall stop: +1 finishes the flip away from the wall, -1 unrolls back onto the wheels.
		pitch_vel = pitch_roll * PITCH_RATE
	elif pitch >= PITCH_TIP_ANGLE and pitch_vel > 0.0:
		# Released past the balance point: gravity tips the car over and it rolls back onto its wheels.
		pitch_roll = 1
		pitch_vel = PITCH_RATE
	else:
		pitch_vel += PITCH_GRAVITY * sin(pitch - PITCH_TIP_ANGLE) * delta
	var hull_n := pitch_hull.size()
	var next_pitch := pitch + pitch_vel * delta
	if next_pitch >= TAU:
		# Full backward roll done: back upright on both wheels.
		_switch_pitch_support(hull_n + 1, TAU)
		if not _snap_pitch_pivot():
			_leave_ground_from_pitch()
			return
		position = _pitch_origin(hull_n + 1, TAU)
		rotation = ground_tangent.angle()
		_finish_pitch()
		return
	if next_pitch <= 0.0:
		# The nose fell back down: back upright on both wheels.
		_switch_pitch_support(hull_n, 0.0)
		if not _snap_pitch_pivot():
			_leave_ground_from_pitch()
			return
		position = _pitch_origin(hull_n, 0.0)
		rotation = ground_tangent.angle()
		_finish_pitch()
		return
	pitch = next_pitch
	var sinp := sin(pitch)
	var cosp := cos(pitch)
	var best := 0
	var best_reach := _pitch_reach(0, sinp, cosp)
	for i in range(1, hull_n + 2):
		var r := _pitch_reach(i, sinp, cosp)
		if r > best_reach + 0.000001:
			best_reach = r
			best = i
	var tail_drive := driven and pitch < PITCH_DRIVE_ANGLE
	var back_on_wheel := false
	if best != pitch_support:
		var was_rear_wheel := pitch_support == hull_n
		_switch_pitch_support(best, pitch)
		back_on_wheel = best == hull_n
		if was_rear_wheel and best != hull_n and not tail_drive:
			# The rear wheel leaves the ground: keep the forward momentum as a short slide.
			pitch_slide = speed
			speed = 0.0
	if pitch_support == hull_n or tail_drive:
		# Engine, brakes and coasting work as usual. Up to PITCH_DRIVE_ANGLE the tail drags on
		# the ground while the car keeps driving forward, as in the original.
		if back_on_wheel:
			# Back on the rear wheel after rolling on the body: keep the slide momentum.
			speed = pitch_slide
		_apply_drive(delta, throttle)
		pitch_pivot += ground_tangent * speed * delta
		pitch_slide = 0.0
	else:
		# Rolling on the body: the car keeps sliding, then stops.
		if speed != 0.0:
			pitch_slide = maxf(pitch_slide, speed)
			speed = 0.0
		pitch_pivot += ground_tangent * pitch_slide * delta
		pitch_slide = move_toward(pitch_slide, 0.0, PITCH_SLIDE_DECEL * delta)
	if not _snap_pitch_pivot():
		_leave_ground_from_pitch()
		return
	var next_pos := _pitch_origin(pitch_support, pitch)
	var next_rot := ground_tangent.angle() - pitch
	if _pitch_blocked(next_pos, next_rot):
		# A wall or an obstacle is in the way: the wheelie stalls against it.
		pitch = old_pitch
		pitch_pivot = old_pivot
		pitch_support = old_support
		ground_normal = old_normal
		ground_tangent = old_tangent
		speed = 0.0
		pitch_slide = 0.0
		pitch_vel = 0.0
		if driven:
			# While the key is held the wheelie stalls; once released, try unrolling onto the wheels.
			pitch_stalled = 0
			pitch_roll = -1
		elif pitch_stalled == 0:
			# First blocked frame: try the other direction (unroll, or finish the flip away from the wall).
			pitch_stalled = 1
			pitch_roll = 1 if pitch_roll == 0 else -pitch_roll
		else:
			# The other direction is blocked too: stand back up when there is room, else keep alternating.
			if _try_stand_up():
				return
			pitch_stalled += 1
			pitch_roll = -pitch_roll if pitch_roll != 0 else 1
		return
	position = next_pos
	rotation = next_rot
	pitch_stalled = 0


func _do_jump_from_pitch() -> void:
	# Jump from a wheelie: keep the current tilt and leave the ground upward.
	var vel := ground_tangent * (speed + pitch_slide)
	_reset_pitch()
	grounded = false
	air_velocity = vel + Vector2(0.0, -jump_force)
	angular_vel = 0.0
	air_spin = 0.0


func _leave_ground_from_pitch() -> void:
	# The ground vanished under the car (pit or ledge): keep spinning in the air.
	var vel := ground_tangent * (speed + pitch_slide)
	var spin := -pitch_vel
	_reset_pitch()
	grounded = false
	air_velocity = vel
	angular_vel = spin
	air_spin = 0.0


func _update_air(delta: float, _throttle: float, want_jump: bool = false) -> void:
	air_velocity.y += AIR_GRAVITY * delta
	if want_jump:
		air_velocity.y -= jump_force
	if air_control:
		var rot := get_rotate()
		if absf(rot) > 0.05:
			angular_vel = rot * AIR_ROT_SPEED
	rotation += angular_vel * delta
	air_spin += angular_vel * delta
	if nitro_boost:
		var nose := Vector2(1.0, 0.0).rotated(rotation) * float(facing)
		if air_velocity.x < NITRO_AIR_MAX_SPEED:
			air_velocity += nose * NITRO_AIR_ACCEL * nitro_boost_mult * delta
			if nose.x > 0.0 and air_velocity.x > NITRO_AIR_MAX_SPEED:
				air_velocity.x = NITRO_AIR_MAX_SPEED
	var motion := air_velocity * delta
	var col := move_and_collide(motion)
	if col:
		var n := col.get_normal()
		if n.y < -0.5 and air_velocity.y >= 0.0:
			_land(n, col.get_position())
			return
		air_velocity = air_velocity.slide(n) * 0.9
		var rem := col.get_remainder().slide(n)
		if rem.length() > 0.001:
			var col2 := move_and_collide(rem)
			if col2 and col2.get_normal().y < -0.5 and air_velocity.y >= 0.0:
				_land(col2.get_normal(), col2.get_position())
				return
	# Land on the wheels as soon as the car reaches ground-follow height (the collider
	# sits higher than the wheels, so waiting for a collider hit would dip the car).
	if air_velocity.y >= 0.0:
		var space := get_world_2d().direct_space_state
		var land_q := PhysicsRayQueryParameters2D.create(position, position + Vector2(0, CHASSIS_HALF_HEIGHT + 2.0), 1)
		land_q.exclude = [get_rid()]
		var land_hit := space.intersect_ray(land_q)
		if not land_hit.is_empty():
			_land(land_hit.normal, land_hit.position)
			return
	if position.y > 1900.0:
		_respawn_from_pit()


func _land(n: Vector2, hit_pos: Vector2) -> void:
	_reset_pitch()
	if n.y > 0.0:
		n = -n
	grounded = true
	ground_normal = n
	ground_tangent = _tangent_from_normal(n)
	speed = air_velocity.dot(ground_tangent)
	air_velocity = Vector2.ZERO
	angular_vel = 0.0
	air_spin = 0.0
	rotation = ground_tangent.angle()
	# Use the ground point under the car centre: on angled landings the collider
	# contact point can be far ahead or behind the centre.
	var gy := hit_pos.y - n.x * (position.x - hit_pos.x) / n.y
	position = Vector2(position.x, gy - CHASSIS_HALF_HEIGHT)
	last_safe_pos = position


func _respawn_from_pit() -> void:
	position = last_safe_pos
	_reset_pitch()
	speed = 0.0
	air_velocity = Vector2.ZERO
	angular_vel = 0.0
	air_spin = 0.0
	rotation = 0.0
	grounded = true
	fell_in_pit.emit()


func _do_jump() -> void:
	if grounded:
		grounded = false
		air_velocity = ground_tangent * speed + Vector2(0, -jump_force)
		angular_vel = 0.0
		air_spin = 0.0
	else:
		# The original jump impulse can be applied again in mid-air once the cooldown is over.
		air_velocity.y -= jump_force


func bounce(force: float) -> void:
	_reset_pitch()
	rotation = ground_tangent.angle()
	grounded = false
	air_velocity = Vector2(speed * 1.05, -force)
	angular_vel = 0.0
	air_spin = 0.0


func _update_visuals(delta: float) -> void:
	var vx := speed if grounded else air_velocity.x
	wheel_spin += vx * delta / WHEEL_RADIUS
	for w in wheel_sprites:
		w.rotation = wheel_spin
	if visual_root:
		visual_root.scale.x = float(facing)


func aim_gun_at(target: Vector2) -> void:
	if gun_sprite == null:
		return
	var local_dir := (target - gun_sprite.global_position).rotated(-global_rotation)
	if facing < 0:
		local_dir.x = -local_dir.x
	var ang := local_dir.angle()
	gun_sprite.rotation = ang
	gun_sprite.flip_v = local_dir.x < 0.0
