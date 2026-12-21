class_name CarBase
extends CharacterBody2D
## Arcade side-scroller car controller (kinematic, raycast ground following).

signal fell_in_pit
signal body_crash(impact_speed: float)
signal figure_completed(points: int)

# Values measured from the original HTML5 game (Box2D, 24 px per metre, 60 fps):
# gravity 11 m/s² = 264 px/s², forward top speed 478 px/s reached in ~1.9 s (≈250 px/s²),
# original reverse top speed 2× forward (≈956 px/s; the player now brakes to a stop then
# reverses at 0.45× forward), reverse acceleration ≈ 225 px/s²,
# coast braking ≈ 200 px/s², jump ≈ 116 px/s upward, air rotation ±1.25 rad/s.
# Nitro adds 293 px/s² along the nose in air (cap 720 px/s) and +11% top speed on the ground;
# the nitro upgrade (nitro_boost_mult) scales both.
# The player car does not use these drive constants: its pedals follow the Hill Climb Racing
# APK (HCR_* constants below). They remain the base for the enemy and racer cars.
const BASE_MAX_SPEED := 478.0
const BASE_ACCEL := 250.0
const AIR_GRAVITY := 264.0
# Original PostSolve: a car body (not a wheel) touching the ground costs hit(0.5 * impulse),
# with impulse = (1 + 0.1) * 1 kg * normal speed (the original car body is forced to 1 kg by
# SetMassData, restitution 0.1) and the original 24 px/m ratio: 0.5 * 1.1 / 24.
const BODY_CRASH_DAMAGE := 0.023
# Fallback wheel geometry for vehicles without a WHEEL_LAYOUTS entry.
const WHEEL_RADIUS := 15.0
const WHEEL_MOUNT_Y := 20.0
const CHASSIS_HALF_HEIGHT := 35.0
# Only used while slipping on ice: the original wheels lock as soon as no drive key is held.
const SLOPE_GRAVITY := 420.0
const REVERSE_ACCEL_FACTOR := 0.9
const COAST_DECEL := 200.0
const AIR_ROT_SPEED := 1.25
const NITRO_AIR_ACCEL := 293.0
const NITRO_AIR_MAX_SPEED := 720.0
const NITRO_GROUND_SPEED_MULT := 1.11
# Hill Climb Racing 1.75.1, Jeep "Hill Climber" (libgame.so: constructor 0x68646c, gas 0x6878a0,
# brake/reverse 0x687b9c, idle 0x687e88, shared update 0x687454, base car 0x631360). Box2D
# 2.2.1, 60 Hz, gravity 10 m/s². The Spy Car wheel radius 15.84 px stands for the HCR wheel
# radius 0.4 m → 39.6 px per metre. Chassis polygon (-1,-0.5)(1,-0.5)(1.5,0)(0,0.5)(-1.15,0.5)
# (-1.5,0.2), density 1: 2.2725 kg, centroid (-0.104, -0.025), I = 1.3255 kg·m²; wheels r 0.4 m,
# density 0.5 (0.251 kg, I = 0.0201), hubs at (±1.15, -1.0) under the chassis origin: combined
# 2.775 kg, CG 1.198 m above the ground and 0.085 m behind the middle. Rear-wheel drive.
# Stock car = upgrade level 0: top speed 28 rad/s (11.2 m/s → 443.5 px/s), tire friction 0.5,
# turbo cap 0.5, rate 1.0 (speed ×1.05^L, friction 0.5 × 1.115^(L−1) for L ≥ 1, cap ×1.15^L).
# Torque (no slip): gas 10 N·m → 8.62 m/s² (341 px/s²) × clamp(top ω − |ω wheel|, 0, 1) ×
# (0.5 + turbo); turbo builds while gas/reverse is held: += (0.35 + 0.75·turbo) × rate/s and
# decays otherwise: −= (1 + 4·turbo)/s. Brake pedal above 2.5 m/s (99 px/s): motor speed 0,
# 20 N·m on each wheel; below it, reverse: 10 N·m × clamp(...)^4.05 × (0.5 + 0.5·turbo).
# Tire friction (μ = 0.5, static loads Nr0 = 14.90 N rear / 12.85 N front, weight transfer
# m·a·h/L, front wheel rolling inertia I/r² = 0.126 kg) caps these torques; the rear wheel
# always spins first (gas needs 3.97 N·m, reverse 2.39 N·m, the stock motor gives 5 N·m):
#   gas:     Nr = Nr0 + m·a·h/L → a = μNr / (m + I/r²) = 3.42 m/s² → 135.4 px/s²;
#   reverse: Nr = Nr0 − m·a·h/L → a = 2.06 m/s² → 81.4 px/s²;
#   brake:   both wheels locked, N = m·g → a = μ·g = 5.0 m/s² → 198.0 px/s².
# accel = min(torque, friction): the torque fade only shapes the last rad/s below the top
# speed (~430 px/s stock) and turbo changes little on the flat (the tires already slip).
# No pedal: motor torque 0, wheels free, no engine braking.
# Air: 20 N·m on the chassis (α = 20 / 1.3255 = 15.09 rad/s²) drives the spin toward
# ±HCR_AIR_SPIN: gas = backflip after 5 air frames, brake = frontflip at once, applied only
# toward the target.
# Kinematic port: the wheels do not slip, so acceleration is the smaller of the torque and
# the traction limit above; gravity (AIR_GRAVITY), jump, nitro, HUD and the enemies' drive
# remain Spy Car HD's own.
const HCR_WHEEL_RADIUS := 15.84
const HCR_TOP_SPEED := 443.5
const HCR_BASE_ACCEL := 341.0
const HCR_TRACTION_FWD := 135.4
const HCR_TRACTION_REV := 81.4
const HCR_BRAKE_DECEL := 198.0
const HCR_BRAKE_SPEED := 99.0
const HCR_TURBO_CAP := 0.5
const HCR_TURBO_RATE := 1.0
const HCR_REVERSE_POWER := 4.05
const HCR_AIR_ACCEL := 15.09
const HCR_AIR_GAS_DELAY := 5
# Air spin (rad/s) the pedals drive toward: about 230°/s. The 1 rad/s cap of the first HCR
# port left the car almost uncontrollable in the air; a normal hop now turns by about half
# a radian and a long jump gives a full flip.
const HCR_AIR_SPIN := 4.0
# Faces with a normal.y above this are walls, ramp end caps or ceilings (0 = vertical face,
# -1 = flat ground): only faces below it count as drivable ground or as a landing floor.
const FLOOR_NORMAL_Y := -0.45
# Airborne collisions against faces with a normal.y below this are up-facing surfaces.
const AIR_FLOOR_NORMAL_Y := -0.5
# Ground roll (hold the rotation key): the nose lifts around the rear wheel, the body can
# roll backward over its bumper and roof, or forward when the brake key is held while
# already tilted. Gravity comes from the support geometry, so the car settles either on its
# wheels (0/2π) or upside down on its roof (π) and never rights itself automatically: the
# player has to rotate it off the roof. The rotation rate matches the original game.
const PITCH_RATE := 1.25
const PITCH_GRAVITY := 0.16
const PITCH_GRAVITY_MAX := 11.0
const PITCH_DAMPING := 1.6
const PITCH_SLIDE_DECEL := 260.0
# Up to this pitch the car keeps driving forward while the rear bumper drags (as in the original).
const PITCH_DRIVE_ANGLE := PI * 0.5
# Landings within this angle of the ground tangent are absorbed by the wheels and stay
# grounded: the car is upright on its wheels, not tilted on its bumper or roof.
const LAND_FLAT_ANGLE := 0.2
# Landing catch: a touchdown on the tail or nose up to this tilt from the ground tangent
# (rad, about 77°) is absorbed by the wheels. The chassis pivots down onto its wheels from
# the tail/nose contact instead of rolling over its roof. Past it the body takes the impact
# (crash, rollover).
const LAND_WHEEL_ANGLE := 1.35
# Caught landing: fall of the chassis down onto its wheels (rad/s², capped at PITCH_FALL_MAX).
const PITCH_FALL_ACCEL := 7.0
const PITCH_FALL_MAX := 2.2
# Ground-roll pedals (gas, brake) do not roll the chassis closer to upright than this tilt:
# there the car is on its wheels and gravity drops it back onto both wheels.
const PITCH_ROLL_MIN_TILT := 0.7
# Collision probes sit this far inside the body outline and the wheel circles, so they stay off
# the ground while rolling and only walls or obstacles can contain them.
const PITCH_PROBE_INSET := 4.0
const PITCH_WHEEL_PROBE_POINTS := 12
# Convex hull of the car body sprite (local px, y down, centred on the sprite): the shape
# that rolls on the ground. The visual centre offset is applied when building pitch supports.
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
# Convex hulls of the racer car bodies the player drives in the race missions (same convention
# as PITCH_HULL, computed from the sprite silhouettes): each racer rolls on its own outline.
const PITCH_HULLS := {
	"bike1": [
		Vector2(-44.9, 7.6), Vector2(-40.6, -8.1), Vector2(7.6, -29.4), Vector2(11.4, -29.4),
		Vector2(33.9, -13.1), Vector2(39.8, -3.2), Vector2(44.9, 9.8), Vector2(44.9, 12.4),
		Vector2(35.9, 23.1), Vector2(21.1, 29.4), Vector2(-10.4, 29.4), Vector2(-42.2, 13.2),
		Vector2(-44.9, 8.9),
	],
	"bike2": [
		Vector2(-44.9, 8.4), Vector2(-40.6, -8.2), Vector2(6.6, -29.9), Vector2(11.6, -29.9),
		Vector2(14.8, -28.2), Vector2(34.1, -12.6), Vector2(44.9, 9.8), Vector2(44.9, 11.6),
		Vector2(35.8, 23.1), Vector2(21.6, 28.9), Vector2(18.1, 29.9), Vector2(-9.4, 29.9),
		Vector2(-42.8, 12.8),
	],
	"police": [
		Vector2(-77.4, 7.6), Vector2(-73.2, -2.2), Vector2(-69.9, -5.2), Vector2(-2.4, -27.4),
		Vector2(4.4, -27.4), Vector2(72.1, -4.4), Vector2(74.6, -3.2), Vector2(77.4, -0.6),
		Vector2(77.4, 14.2), Vector2(72.2, 23.9), Vector2(70.4, 25.8), Vector2(-21.1, 24.4),
		Vector2(-53.2, 22.4), Vector2(-70.2, 20.2), Vector2(-72.2, 19.2), Vector2(-77.4, 11.2),
	],
	"mustang2": [
		Vector2(-79.4, -10.1), Vector2(-77.2, -11.4), Vector2(-14.2, -25.4), Vector2(2.2, -25.4),
		Vector2(75.9, -3.1), Vector2(79.4, 14.4), Vector2(79.4, 18.2), Vector2(76.4, 21.2),
		Vector2(65.6, 24.2), Vector2(61.2, 24.8), Vector2(-25.9, 25.4), Vector2(-62.4, 21.4),
		Vector2(-76.4, 15.1), Vector2(-78.1, 13.1), Vector2(-79.4, -1.1),
	],
	"lambo": [
		Vector2(-80.9, 3.1), Vector2(-79.8, -28.4), Vector2(11.4, -18.2), Vector2(75.1, 1.8),
		Vector2(80.9, 14.8), Vector2(80.9, 25.9), Vector2(78.9, 28.4), Vector2(54.4, 28.4),
		Vector2(-30.8, 25.4), Vector2(-65.2, 19.4), Vector2(-80.9, 7.9),
	],
	"mustang1a": [
		Vector2(-111.9, 9.8), Vector2(-92.4, -18.9), Vector2(-87.6, -21.6), Vector2(-71.4, -25.4),
		Vector2(-15.6, -29.9), Vector2(0.4, -29.1), Vector2(46.8, -18.2), Vector2(58.8, -14.4),
		Vector2(68.8, -8.4), Vector2(110.9, 25.1), Vector2(104.8, 27.2), Vector2(96.9, 28.6),
		Vector2(-27.8, 30.4), Vector2(-64.8, 26.2), Vector2(-105.9, 14.4), Vector2(-110.6, 11.4),
	],
	"humvy2": [
		Vector2(-89.4, 16.9), Vector2(-86.9, 1.2), Vector2(-85.9, -3.6), Vector2(-85.1, -4.8),
		Vector2(-32.8, -36.9), Vector2(-26.2, -36.9), Vector2(75.1, -1.2), Vector2(89.4, 4.9),
		Vector2(89.4, 20.8), Vector2(83.1, 28.6), Vector2(79.8, 31.9), Vector2(70.9, 34.6),
		Vector2(64.4, 35.6), Vector2(31.4, 36.9), Vector2(-78.9, 36.9), Vector2(-85.4, 30.6),
		Vector2(-89.4, 25.6),
	],
}
# Heli, scraps and effects use the original art upscaled x3 (x2 HD factor), so they are
# drawn at 1 / (3 * VEHICLE_TEX_SCALE).
const VEHICLE_TEX_SCALE := 2.0
# Vehicle bodies, wheels and gun modules are HD vector art (tools/redraw_vehicle_bodies.py
# and tools/redraw_vehicle_parts.py) at 12 texture pixels per on-screen pixel at scale 1, so
# they are all drawn at 1 / VEHICLE_HD_PX.
const VEHICLE_HD_PX := 12.0
# Wheel placement comes from the original templates: raw wheel x/y/width, the
# adjustments made by the original createWheels(), then multiplied by 1 / 0.79
# because the original body sprites were drawn at scale 0.79 while the remake
# draws the same art at full source-image pixel size (times scale_factor).
# Each layout: [rear wheel (x, y, diameter), front wheel (x, y, diameter), ground_y].
# ground_y is the wheel-bottom line below the body centre (before scale_factor).
const WHEEL_LAYOUTS := {
	"spycar": [Vector3(-43.61, 13.61, 31.65), Vector3(47.59, 15.19, 28.35), 29.43],
	"spycar_super": [Vector3(-47.28, 11.90, 38.61), Vector3(46.01, 15.51, 30.70), 31.20],
	"lambo": [Vector3(-48.23, 18.67, 34.43), Vector3(41.01, 19.30, 34.43), 36.52],
	"bike": [Vector3(-31.33, 14.94, 32.15), Vector3(33.16, 17.91, 28.48), 32.15],
	"mustang1": [Vector3(-37.59, 16.33, 34.18), Vector3(47.22, 16.84, 34.18), 33.92],
	"mustang1a": [Vector3(-45.19, 18.86, 34.18), Vector3(39.62, 19.37, 34.18), 36.46],
	"mustang2": [Vector3(-41.77, 17.28, 34.18), Vector3(42.28, 16.77, 34.18), 34.37],
	"humvy": [Vector3(-61.20, 28.10, 42.53), Vector3(55.44, 28.23, 42.53), 49.49],
	"police": [Vector3(-35.63, 15.38, 28.10), Vector3(43.35, 15.38, 28.10), 29.43],
}

var speed := 0.0
var grounded := false
var ground_normal := Vector2.UP
var ground_tangent := Vector2.RIGHT
var air_velocity := Vector2.ZERO
var angular_vel := 0.0
var facing := 1
var engine_accel := BASE_ACCEL
var max_speed := BASE_MAX_SPEED
var jump_force := 116.0
var reverse_mult := 1.0
var nitro_boost := false
var nitro_boost_mult := 1.0
var air_control := false
var air_spin := 0.0
# Hill Climb Racing pedal model (player car): free wheels with no pedal, turbo built while the
# gas or reverse pedal is held, brake/reverse threshold, chassis torque in the air.
var hcr_drive := false
var hcr_turbo := 0.0
# Physics frames spent in the air since the last ground contact (gas air control needs > 5).
var air_frames := 0
var pitching := false
# Landing catch in progress (see _land): the chassis falls back onto its wheels.
var pitch_catch := false
var pitch := 0.0
var pitch_vel := 0.0
var pitch_support := 0
var pitch_pivot := Vector2.ZERO
var pitch_slide := 0.0
var pitch_hull: Array = PITCH_HULL
var _pitch_probes: Array = []
# Figure scoring: aerial stunts (figures) are scored once per flight at landing.
const FIGURE_PITCH_THRESHOLD := 0.5
const FIGURE_ROTATION_THRESHOLD := 1.0
const FIGURE_MIN_AIR_TIME := 10
const FIGURE_MAX_AIR_TIME := 120
const FIGURE_BACKFLIP_POINTS := 100
const FIGURE_FRONTFLIP_POINTS := 100
const FIGURE_SIDESWIPE_POINTS := 50
const FIGURE_GRAND_SLAM_POINTS := 200
var figure_score := 0
var figure_in_progress := false
var figure_start_pitch := 0.0
var figure_rotation := 0.0
var figure_points := 0
# Local geometry used by the pitch supports: the body sprite centre offset, its scale,
# and the actual wheel circles as Vector3(centre_x, centre_y, radius).
var _pitch_body_offset := 0.0
var _pitch_hull_scale := 1.0
var _pitch_wheels: Array[Vector3] = []
var slippery := false
# Traction multiplier (player tires upgrade): softens the ice penalty; enemies keep 1.0.
var grip_mult := 1.0
var active := true
var wheel_offsets: Array[float] = [-46.0, 46.0]
var last_safe_pos := Vector2.ZERO
var visual_root: Node2D
var body_sprite: Sprite2D
var gun_sprite: Sprite2D
var wheel_sprites: Array[Sprite2D] = []
var gun_base_pos := Vector2(-8, -30)
var body_scale := 1.0
var gun_kick := 0.0
# Progressive damage stages, least to most damaged: stage i shows below DAMAGE_THRESHOLDS[i].
const DAMAGE_THRESHOLDS := [0.90, 0.76, 0.62, 0.48, 0.34]
var _damage_sprites: Array[Sprite2D] = []
var _damage_stage := -1


func _wheel_layout(body_tex: Texture2D) -> Array:
	if body_tex == null:
		return []
	return layout_for(body_tex.resource_path.get_file().get_basename())


static func layout_for(body_key: String) -> Array:
	if body_key == "spycar_super":
		return WHEEL_LAYOUTS["spycar_super"]
	if body_key.begins_with("spycar"):
		return WHEEL_LAYOUTS["spycar"]
	if body_key.begins_with("bike"):
		return WHEEL_LAYOUTS["bike"]
	if body_key.begins_with("humvy"):
		return WHEEL_LAYOUTS["humvy"]
	if WHEEL_LAYOUTS.has(body_key):
		return WHEEL_LAYOUTS[body_key]
	return []


static func hull_for(body_key: String) -> Array:
	if body_key == "spycar_super":
		return PITCH_HULL_SUPER
	if PITCH_HULLS.has(body_key):
		return PITCH_HULLS[body_key]
	return PITCH_HULL


func setup_visuals(body_tex: Texture2D, gun_tex: Texture2D, wheel_tex: Texture2D, scale_factor: float = 1.0) -> void:
	body_scale = scale_factor
	visual_root = Node2D.new()
	add_child(visual_root)
	var sprite_scale := scale_factor / VEHICLE_HD_PX
	var part_scale := sprite_scale
	body_sprite = Sprite2D.new()
	body_sprite.texture = body_tex
	body_sprite.scale = Vector2.ONE * sprite_scale
	var layout := _wheel_layout(body_tex)
	_pitch_probes.clear()
	_pitch_body_offset = 0.0
	_pitch_hull_scale = 1.0
	_pitch_wheels.clear()
	if not layout.is_empty():
		# Keep the original wheel bottoms on the physics ground plane (local y = CHASSIS_HALF_HEIGHT).
		visual_root.position.y = CHASSIS_HALF_HEIGHT - float(layout[2]) * scale_factor
		_pitch_body_offset = visual_root.position.y
		_pitch_hull_scale = scale_factor
		var tex_w := maxf(float(wheel_tex.get_width()), 1.0) if wheel_tex != null else 1.0
		for i in range(2):
			var mount: Vector3 = layout[i]
			var w := Sprite2D.new()
			w.texture = wheel_tex
			w.position = Vector2(mount.x, mount.y) * scale_factor
			w.scale = Vector2.ONE * (mount.z * scale_factor / tex_w)
			visual_root.add_child(w)
			wheel_sprites.append(w)
			_pitch_wheels.append(Vector3(
				mount.x * scale_factor,
				_pitch_body_offset + mount.y * scale_factor,
				mount.z * 0.5 * scale_factor))
	else:
		_pitch_hull_scale = scale_factor
		for off in wheel_offsets:
			var w := Sprite2D.new()
			w.texture = wheel_tex
			w.position = Vector2(off, WHEEL_MOUNT_Y) * scale_factor
			w.scale = Vector2.ONE * part_scale
			visual_root.add_child(w)
			wheel_sprites.append(w)
			_pitch_wheels.append(Vector3(off * scale_factor, WHEEL_MOUNT_Y * scale_factor, WHEEL_RADIUS * scale_factor))
	# Added after the wheels so the body covers their upper part: the HD arches are cut
	# around the wheel mounts and the tires sit inside them.
	visual_root.add_child(body_sprite)
	# Widen the collision box to the rolling body hull so an airborne wall contact keeps the
	# whole visual outline outside the wall.
	var hull_half_w := 0.0
	for p in pitch_hull:
		hull_half_w = maxf(hull_half_w, absf((p as Vector2).x * _pitch_hull_scale))
	for child in get_children():
		if child is CollisionShape2D and (child as CollisionShape2D).shape is RectangleShape2D:
			var shape_rect := (child as CollisionShape2D).shape as RectangleShape2D
			shape_rect.size.x = maxf(shape_rect.size.x, hull_half_w * 2.0)
	gun_sprite = Sprite2D.new()
	gun_sprite.texture = gun_tex
	gun_sprite.position = gun_base_pos * scale_factor
	gun_sprite.scale = Vector2.ONE * part_scale
	gun_sprite.rotation = -0.1
	visual_root.add_child(gun_sprite)


func setup_damage_stages(texs: Array) -> void:
	if body_sprite == null:
		return
	for t in texs:
		if t == null:
			continue
		var s := _make_damage_sprite(t as Texture2D)
		_damage_sprites.append(s)


func _make_damage_sprite(tex: Texture2D) -> Sprite2D:
	# Child of the body sprite: inherits its scale, facing flip and hit-flash modulate.
	var s := Sprite2D.new()
	s.texture = tex
	s.visible = false
	body_sprite.add_child(s)
	return s


func set_damage_fraction(frac: float) -> void:
	# Progressive stages: a few cracks early (subtle), then more cracks, the full cracks,
	# and finally the wreck. Only the current stage is drawn over the clean body.
	var count := _damage_sprites.size()
	if count == 0:
		return
	var stage := -1
	for i in range(count):
		var limit: float = float(DAMAGE_THRESHOLDS[mini(i, DAMAGE_THRESHOLDS.size() - 1)])
		if frac < limit:
			stage = i
	if stage == _damage_stage:
		return
	_damage_stage = stage
	for i in range(count):
		_damage_sprites[i].visible = i == stage


func place_on_ground(pos: Vector2, ray_up: float = 10.0, ray_down: float = 460.0) -> void:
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
	air_frames = 0
	hcr_turbo = 0.0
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
	air_frames = 0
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
		speed += SLOPE_GRAVITY * ground_tangent.y * delta / grip_mult
		speed *= 1.0 - 0.025 * delta
	speed = maxf(speed, -max_speed * reverse_mult)
	rotation = lerp_angle(rotation, ground_tangent.angle(), clampf((7.0 if slippery else 18.0) * delta, 0.0, 1.0))
	var space := get_world_2d().direct_space_state
	if absf(speed) > 0.001:
		# Probe ahead at chassis height: walls and steep faces (normal far from straight up)
		# must stop the car. Otherwise the ground ray below accepts the wall normal as a
		# slope to climb, or starts inside the wall and tunnels to the ground behind it.
		var probe_len := 78.0 + absf(speed) * delta + 4.0
		var wq := PhysicsRayQueryParameters2D.create(position, position + ground_tangent * signf(speed) * probe_len, 1)
		wq.exclude = [get_rid()]
		var wh := space.intersect_ray(wq)
		if not wh.is_empty() and wh.normal.y > FLOOR_NORMAL_Y:
			speed = 0.0
	var new_pos := position + ground_tangent * speed * delta
	var q := PhysicsRayQueryParameters2D.create(new_pos + Vector2(0, -26), new_pos + Vector2(0, 100), 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		_leave_ground(delta)
		return
	var n: Vector2 = hit.normal
	if n.y > 0.0:
		n = -n
	if n.y > FLOOR_NORMAL_Y:
		# Only a wall face or a ramp end cap was found: the ground ends here, so leave it
		# along the current driving direction instead of treating that face as a slope.
		_leave_ground(delta)
		return
	var target_pos: Vector2 = hit.position + Vector2(0, -CHASSIS_HALF_HEIGHT)
	if target_pos.y < position.y - 55.0:
		# Too steep to climb in one frame: stop against the ledge. Exception: under a low
		# deck (a road passing close over the road the car is on) the ground ray starts
		# above the deck and hits its top, which looks like an unclimbable step; gas and
		# reverse both keep hitting that top and the car wedges there for good. When a
		# deck is present above the car, follow the real ground underneath instead.
		var dq := PhysicsRayQueryParameters2D.create(position + Vector2(0, -90), position + Vector2(0, -16), 1)
		dq.exclude = [get_rid()]
		if space.intersect_ray(dq).is_empty():
			speed = 0.0
			return
		var lq := PhysicsRayQueryParameters2D.create(new_pos + Vector2(0, -6), new_pos + Vector2(0, 100), 1)
		lq.exclude = [get_rid()]
		hit = space.intersect_ray(lq)
		if hit.is_empty():
			speed = 0.0
			return
		n = hit.normal
		if n.y > 0.0:
			n = -n
		if n.y > FLOOR_NORMAL_Y:
			speed = 0.0
			return
		target_pos = hit.position + Vector2(0, -CHASSIS_HALF_HEIGHT)
		if target_pos.y < position.y - 55.0:
			speed = 0.0
			return
	if _ground_falls_away(space, speed):
		_leave_ground(delta)
		return
	var motion := target_pos - position
	if motion.length() > 120.0:
		speed = 0.0
		return
	ground_normal = n
	ground_tangent = _tangent_from_normal(n)
	position += motion
	last_safe_pos = position


func _ground_falls_away(space: PhysicsDirectSpaceState2D, spd: float) -> bool:
	# The car only stays on the ground while gravity keeps it in contact: when the ground
	# falls away faster than a free fall (hill top, crest), the car leaves the ground
	# instead of being glued to it. The ground is sampled a short time ahead against the
	# free-fall path from the ground under the car. A ramp end (no ground ahead) is
	# handled by the ground ray in _update_grounded.
	var horizon := 1.0 / 30.0
	var cq := PhysicsRayQueryParameters2D.create(position + Vector2(0, -26), position + Vector2(0, 100), 1)
	cq.exclude = [get_rid()]
	var chit := space.intersect_ray(cq)
	var base_y: float = position.y
	if not chit.is_empty():
		base_y = chit.position.y - CHASSIS_HALF_HEIGHT
	var ballistic_y := base_y + ground_tangent.y * spd * horizon + 0.5 * AIR_GRAVITY * horizon * horizon
	var bx := position.x + ground_tangent.x * spd * horizon
	var bq := PhysicsRayQueryParameters2D.create(Vector2(bx, ballistic_y - 26.0), Vector2(bx, ballistic_y + 100.0), 1)
	bq.exclude = [get_rid()]
	var bhit := space.intersect_ray(bq)
	if bhit.is_empty():
		return false
	var bn: Vector2 = bhit.normal
	if bn.y > 0.0:
		bn = -bn
	return bn.y <= FLOOR_NORMAL_Y and bhit.position.y - CHASSIS_HALF_HEIGHT > ballistic_y + 0.2


# Traction on the current surface for acceleration: 1.0 on firm ground, 0.5 on ice. The tires
# upgrade raises the ice factor (0.5 -> 0.75 at max); it never exceeds firm ground.
func surface_grip() -> float:
	return minf(1.0, 0.5 * grip_mult) if slippery else 1.0


func _leave_ground(delta: float) -> void:
	grounded = false
	air_frames = 0
	air_velocity = ground_tangent * speed
	angular_vel = 0.0
	move_and_collide(ground_tangent * speed * delta)


func _apply_drive(delta: float, throttle: float) -> void:
	if hcr_drive:
		_apply_hcr_drive(delta, throttle)
		return
	var grip := surface_grip()
	if throttle > 0.0:
		var top := max_speed * (NITRO_GROUND_SPEED_MULT * nitro_boost_mult if nitro_boost else 1.0)
		speed = move_toward(speed, top, engine_accel * grip * delta)
	elif throttle < 0.0:
		speed = move_toward(speed, -max_speed * reverse_mult, engine_accel * REVERSE_ACCEL_FACTOR * grip * delta)
	else:
		speed = move_toward(speed, 0.0, (55.0 if slippery else COAST_DECEL) * delta)
	speed = maxf(speed, -max_speed * reverse_mult)


func _hcr_turbo_build(delta: float) -> void:
	hcr_turbo = minf(hcr_turbo + (0.35 + 0.75 * hcr_turbo) * HCR_TURBO_RATE * delta, HCR_TURBO_CAP)


func _hcr_turbo_decay(delta: float) -> void:
	hcr_turbo = maxf(hcr_turbo - (1.0 + 4.0 * hcr_turbo) * delta, 0.0)


# Hill Climb Racing pedals on the ground (gas 0x6878a0, brake/reverse 0x687b9c, idle 0x687e88).
func _apply_hcr_drive(delta: float, throttle: float) -> void:
	var grip := surface_grip()
	if throttle > 0.0:
		# Gas: torque fades over the last rad/s below the top wheel speed, boosted by the turbo
		# that builds while the pedal is held (the shared HCR update runs after the motor); the
		# tires cap it at the rear-wheel traction limit.
		var top := max_speed * (NITRO_GROUND_SPEED_MULT * nitro_boost_mult if nitro_boost else 1.0)
		if speed < top:
			var f := clampf((top - absf(speed)) / HCR_WHEEL_RADIUS, 0.0, 1.0)
			var accel := minf(engine_accel * f * (0.5 + hcr_turbo), HCR_TRACTION_FWD) * grip
			speed = minf(speed + accel * delta, top)
		else:
			# Above the current top speed (nitro just ended, boost, steep descent): the motor
			# gives no torque, the car eases back to its top speed instead of keeping it.
			speed = move_toward(speed, top, HCR_TRACTION_FWD * grip * delta)
		_hcr_turbo_build(delta)
	elif throttle < 0.0:
		if speed > HCR_BRAKE_SPEED:
			# Brake pedal above 2.5 m/s: the two wheel motors hold the wheels at zero speed;
			# both tires slide, so the brake is limited to μ·g.
			speed = move_toward(speed, 0.0, HCR_BRAKE_DECEL * grip * delta)
			_hcr_turbo_decay(delta)
		else:
			# Below 2.5 m/s the same pedal reverses: much weaker torque (power 4.05), same top
			# speed, with half the turbo effect, capped by the front-loaded tire friction.
			if speed > -max_speed:
				var f := clampf((max_speed - absf(speed)) / HCR_WHEEL_RADIUS, 0.0, 1.0)
				var accel := minf(engine_accel * pow(f, HCR_REVERSE_POWER) * (0.5 + 0.5 * hcr_turbo), HCR_TRACTION_REV) * grip
				speed = maxf(speed - accel * delta, -max_speed)
			_hcr_turbo_build(delta)
	else:
		# No pedal: motor torque 0, the wheels roll free (no engine braking on the flat).
		_hcr_turbo_decay(delta)


func _start_pitch() -> void:
	pitching = true
	pitch = 0.0
	pitch_vel = PITCH_RATE
	pitch_support = pitch_hull.size()
	pitch_slide = 0.0
	var rear := _pitch_wheel_support(0)
	pitch_pivot = position + ground_tangent * rear.x - ground_normal * (rear.y + rear.z)
	_ensure_pitch_probes()
	_snap_pitch_pivot()


func _ensure_pitch_probes() -> void:
	if not _pitch_probes.is_empty():
		return
	# The hull and wheels do not change during play: build the probes once.
	# They follow the body sprite centre and the real wheel layout, so the body and
	# wheels stay on the ground while rolling.
	var hull_centre := Vector2(0.0, _pitch_body_offset)
	for p in pitch_hull:
		var v: Vector2 = p
		_pitch_probes.append(hull_centre + (v - v.normalized() * PITCH_PROBE_INSET) * _pitch_hull_scale)
	var wheel_n := _pitch_wheels.size() if not _pitch_wheels.is_empty() else wheel_offsets.size()
	for wi in range(wheel_n):
		var wheel := _pitch_wheel_support(wi)
		var wheel_r := maxf(wheel.z - PITCH_PROBE_INSET * _pitch_hull_scale, 0.0)
		for i in PITCH_WHEEL_PROBE_POINTS:
			var dir := Vector2.from_angle(TAU * float(i) / float(PITCH_WHEEL_PROBE_POINTS))
			_pitch_probes.append(Vector2(wheel.x, wheel.y) + dir * wheel_r)


func _pitch_hull_point(p: Vector2) -> Vector2:
	return Vector2(0.0, _pitch_body_offset) + p * _pitch_hull_scale


func _pitch_wheel_support(idx: int) -> Vector3:
	if idx < _pitch_wheels.size():
		return _pitch_wheels[idx]
	# No visuals configured: keep the old generic wheel geometry as a safe fallback.
	return Vector3(wheel_offsets[idx], WHEEL_MOUNT_Y, WHEEL_RADIUS)


func _pitch_reach(idx: int, sinp: float, cosp: float) -> float:
	var hull_n := pitch_hull.size()
	if idx < hull_n:
		var p := _pitch_hull_point(pitch_hull[idx])
		return -p.x * sinp + p.y * cosp
	var wheel := _pitch_wheel_support(idx - hull_n)
	return -wheel.x * sinp + wheel.y * cosp + wheel.z


func _pitch_best_support(angle: float) -> int:
	var sinp := sin(angle)
	var cosp := cos(angle)
	var hull_n := pitch_hull.size()
	var best := 0
	var best_reach := _pitch_reach(0, sinp, cosp)
	for i in range(1, hull_n + 2):
		var r := _pitch_reach(i, sinp, cosp)
		if r > best_reach + 0.000001:
			best_reach = r
			best = i
	return best


func _pitch_offx(idx: int, sinp: float, cosp: float) -> float:
	var hull_n := pitch_hull.size()
	if idx < hull_n:
		var p := _pitch_hull_point(pitch_hull[idx])
		return p.x * cosp + p.y * sinp
	var wheel := _pitch_wheel_support(idx - hull_n)
	return wheel.x * cosp + wheel.y * sinp


func _pitch_origin(support: int, angle: float) -> Vector2:
	var sinp := sin(angle)
	var cosp := cos(angle)
	return pitch_pivot - ground_tangent * _pitch_offx(support, sinp, cosp) + ground_normal * _pitch_reach(support, sinp, cosp)


func _snap_pitch_pivot() -> bool:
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
		# A face too steep to roll on: keep the current pivot and driving surface.
		return true
	pitch_pivot = hit.position
	ground_normal = n
	ground_tangent = _tangent_from_normal(n)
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
	pitch_catch = false
	pitch = 0.0
	pitch_vel = 0.0
	pitch_slide = 0.0
	pitch_support = 0
	pitch_pivot = Vector2.ZERO


func _finish_pitch() -> void:
	_reset_pitch()
	grounded = true
	air_frames = 0
	last_safe_pos = position


func _pitch_blocking_probe(pos: Vector2, rot: float) -> Variant:
	# The probes (body outline and wheel circles, inset) stay off the ground while rolling.
	# Terrain is split into many ground shapes (some overlap at seams), so a probe that only
	# grazes the driving surface a few pixels deep must not count as an obstacle; only hits
	# deeper in the terrain (steps, walls) block the roll.
	var space := get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = 1
	q.collide_with_areas = false
	q.exclude = [get_rid()]
	for lp in _pitch_probes:
		var wp := pos + (lp as Vector2).rotated(rot)
		q.position = wp
		var hits := space.intersect_point(q, 6)
		if hits.is_empty():
			continue
		var rq := PhysicsRayQueryParameters2D.create(wp + Vector2(0, -40.0), wp + Vector2(0, 6.0), 1)
		rq.exclude = [get_rid()]
		var rh := space.intersect_ray(rq)
		if not rh.is_empty():
			var hn: Vector2 = rh.normal
			if hn.y < FLOOR_NORMAL_Y and wp.y - float(rh.position.y) <= 24.0:
				# Grazing the top of the ground: not an obstacle.
				continue
		return wp
	return null


func _pitch_blocked_shift(p: Vector2) -> Vector2:
	# A blocked pose means one probe presses into a wall face. Return the horizontal slide
	# (away from that face) that clears it, or zero when there is no such way out.
	var space := get_world_2d().direct_space_state
	var probe := CircleShape2D.new()
	probe.radius = 1.0
	var sq := PhysicsShapeQueryParameters2D.new()
	sq.shape = probe
	sq.collision_mask = 1
	sq.exclude = [get_rid()]
	sq.transform = Transform2D(0.0, p)
	var info := space.get_rest_info(sq)
	if info.is_empty():
		return Vector2.ZERO
	var en: Vector2 = info.normal
	if absf(en.x) < 0.3:
		return Vector2.ZERO
	# Depth of the probe inside the face: cast from 30 px outside the wall back into it.
	var start := p + en * 30.0
	var rq := PhysicsRayQueryParameters2D.create(start, p - en * 12.0, 1)
	rq.exclude = [get_rid()]
	var rh := space.intersect_ray(rq)
	if rh.is_empty():
		return Vector2.ZERO
	var depth := maxf(30.0 - start.distance_to(rh.position), 0.0)
	# Move horizontally only so the pivot stays on the driving surface (max 12 px per step).
	return Vector2(signf(en.x) * minf(depth + 2.0, 12.0), 0.0)


func _pitch_height_at(angle: float) -> float:
	var support := _pitch_best_support(angle)
	return _pitch_reach(support, sin(angle), cos(angle))


func _pitch_gravity_accel(angle: float) -> float:
	# Gravity pulls the centre of mass down: the car rolls off its support hull towards the
	# nearest rest pose (wheels at 0/2π, roof at π) and stops at the balance corners.
	var eps := 0.01
	var slope := (_pitch_height_at(angle + eps) - _pitch_height_at(angle - eps)) / (2.0 * eps)
	return clampf(-PITCH_GRAVITY * slope, -PITCH_GRAVITY_MAX, PITCH_GRAVITY_MAX)


func _update_pitching(delta: float, throttle: float, want_jump: bool) -> void:
	if want_jump:
		_do_jump_from_pitch()
		return
	var old_pitch := pitch
	var old_pivot := pitch_pivot
	var old_support := pitch_support
	var old_normal := ground_normal
	var old_tangent := ground_tangent
	var rot_in := 0.0 if pitch_catch else get_pitch()
	var driven := absf(rot_in) > 0.05
	if pitch_catch:
		# Caught landing: the tire absorbed the air spin, the chassis pivots down onto its
		# wheels from the tail or nose contact instead of rolling over its roof.
		var fall := -1.0 if pitch < PI else 1.0
		pitch_vel = move_toward(pitch_vel, fall * PITCH_FALL_MAX, PITCH_FALL_ACCEL * delta)
	elif driven:
		# Backward (nose up) or forward (nose down) rotation at the original rate.
		pitch_vel = PITCH_RATE if rot_in < 0.0 else -PITCH_RATE
	else:
		pitch_vel += _pitch_gravity_accel(pitch) * delta
		pitch_vel *= maxf(0.0, 1.0 - PITCH_DAMPING * delta)
	var hull_n := pitch_hull.size()
	var next_pitch := pitch + pitch_vel * delta
	# The support geometry can settle the car a hair below 2*PI (upright) when it comes back
	# onto its wheels very slowly: finish the pitch once it is at rest there, otherwise it
	# would stay in the pitching state (brake rotates instead of reversing, the safe respawn
	# point stops updating) indefinitely.
	if not driven and absf(pitch_vel) < 0.05:
		if next_pitch >= TAU - 0.001:
			next_pitch = TAU
		elif next_pitch <= 0.001:
			next_pitch = 0.0
		elif next_pitch < 0.15 and _pitch_best_support(next_pitch) >= hull_n:
			# Racer wheel layouts whose front wheel sits a little lower than the rear one rest
			# on both wheels at a small positive pitch instead of 0: finish the pitch there too,
			# otherwise the car would stay in the pitching state on flat ground.
			next_pitch = 0.0
	if next_pitch >= TAU:
		# Back upright on the wheels after a full backward roll.
		var end_support := _pitch_best_support(TAU)
		_switch_pitch_support(end_support, TAU)
		if not _snap_pitch_pivot():
			_leave_ground_from_pitch()
			return
		position = _pitch_origin(end_support, TAU)
		rotation = ground_tangent.angle()
		_finish_pitch()
		return
	if next_pitch <= 0.0:
		# Back upright on the wheels when the nose falls back down (or after a forward roll).
		var end_support0 := _pitch_best_support(0.0)
		_switch_pitch_support(end_support0, 0.0)
		if not _snap_pitch_pivot():
			_leave_ground_from_pitch()
			return
		position = _pitch_origin(end_support0, 0.0)
		rotation = ground_tangent.angle()
		_finish_pitch()
		return
	pitch = next_pitch
	var best := _pitch_best_support(pitch)
	var tail_drive := driven and rot_in < 0.0 and pitch < PITCH_DRIVE_ANGLE
	var back_on_wheel := false
	if best != pitch_support:
		var was_on_wheel := pitch_support >= hull_n
		_switch_pitch_support(best, pitch)
		var on_wheel_now := best >= hull_n
		back_on_wheel = on_wheel_now and not was_on_wheel
		if was_on_wheel and not on_wheel_now and not tail_drive:
			# The wheels leave the ground: keep the forward momentum as a short slide.
			pitch_slide = speed
			speed = 0.0
		if pitch_catch and on_wheel_now:
			# Caught landing: the wheels take over, the car keeps its momentum.
			pitch_slide = speed
	if pitch_catch and best >= hull_n:
		# Caught landing over: back on the wheels, normal gravity and pedals apply again.
		pitch_catch = false
	if best >= hull_n or tail_drive or pitch_catch:
		# Engine, brakes and coasting work as usual. Up to PITCH_DRIVE_ANGLE the tail drags on
		# the ground while the car keeps driving forward, as in the original.
		if back_on_wheel:
			# Back on a wheel after rolling on the body: keep the slide momentum.
			speed = pitch_slide
		_apply_drive(delta, throttle)
		pitch_pivot += ground_tangent * speed * delta
		pitch_slide = 0.0
	else:
		# Rolling or resting on the body: the car keeps sliding, then stops.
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
	var blocker: Variant = _pitch_blocking_probe(next_pos, next_rot)
	if blocker != null:
		# The body outline presses into a wall or step: slide the pivot out of the obstacle
		# (away from its face) so the roll can continue. If there is no way out, the roll
		# stalls against it; nothing rights the car automatically.
		var freed := false
		for _attempt in 3:
			var slide := _pitch_blocked_shift(blocker)
			if slide == Vector2.ZERO:
				break
			pitch_pivot += slide
			if not _snap_pitch_pivot():
				break
			next_pos = _pitch_origin(pitch_support, pitch)
			next_rot = ground_tangent.angle() - pitch
			blocker = _pitch_blocking_probe(next_pos, next_rot)
			if blocker == null:
				freed = true
				break
		if not freed:
			# Blocked while upright on the wheels (no pedal rolling the chassis): gravity would
			# drop the car flat, so settle it on its wheels here instead of leaving it frozen
			# mid-pitch against the obstacle.
			if not driven and minf(pitch, TAU - pitch) < PITCH_ROLL_MIN_TILT:
				var rest_angle := 0.0 if pitch < PI else TAU
				var rest_support := _pitch_best_support(rest_angle)
				_switch_pitch_support(rest_support, rest_angle)
				if _snap_pitch_pivot():
					position = _pitch_origin(rest_support, rest_angle)
					rotation = ground_tangent.angle()
					_finish_pitch()
					return
			pitch = old_pitch
			pitch_pivot = old_pivot
			pitch_support = old_support
			ground_normal = old_normal
			ground_tangent = old_tangent
			speed = 0.0
			pitch_slide = 0.0
			pitch_vel = 0.0
			return
	position = next_pos
	rotation = next_rot


func _launch_from_pitch(vel: Vector2) -> void:
	# Leave the ground from a wheelie or from the roof: keep the current tilt and spin.
	var spin := -pitch_vel
	_reset_pitch()
	grounded = false
	air_frames = 0
	air_velocity = vel
	angular_vel = spin
	air_spin = 0.0


func _do_jump_from_pitch() -> void:
	_launch_from_pitch(ground_tangent * (speed + pitch_slide) + Vector2(0.0, -jump_force))


func _leave_ground_from_pitch() -> void:
	# The ground vanished under the car (pit or ledge): keep spinning in the air.
	_launch_from_pitch(ground_tangent * (speed + pitch_slide))


func get_air_rotation_speed() -> float:
	return AIR_ROT_SPEED


func _hcr_air(delta: float, throttle: float) -> void:
	# HCR pedals in the air: a 20 N·m torque on the chassis drives the spin toward
	# ±HCR_AIR_SPIN. Gas = backflip (nose up) but only after more than 5 frames in the air;
	# brake = frontflip (nose down) from the first frame. A pedal only pushes toward its
	# target and never slows an existing spin; with no pedal the spin is kept.
	if throttle > 0.0:
		if air_frames > HCR_AIR_GAS_DELAY:
			angular_vel -= HCR_AIR_ACCEL * clampf(HCR_AIR_SPIN + angular_vel, 0.0, 1.0) * delta
		_hcr_turbo_build(delta)
	elif throttle < 0.0:
		# Brake pedal in the air: motor braking (turbo decays) while the chassis still moves
		# forward faster than 2.5 m/s, reverse motor (turbo builds) otherwise.
		if air_velocity.x > HCR_BRAKE_SPEED:
			_hcr_turbo_decay(delta)
		else:
			_hcr_turbo_build(delta)
		angular_vel += HCR_AIR_ACCEL * clampf(HCR_AIR_SPIN - angular_vel, 0.0, 1.0) * delta
	else:
		_hcr_turbo_decay(delta)


func _begin_figure() -> void:
	figure_in_progress = true
	figure_start_pitch = rotation
	figure_rotation = 0.0
	figure_points = 0


func _update_figure() -> void:
	if not figure_in_progress:
		return
	var points := figure_points
	# A full turn is a grand slam, in either direction.
	if absf(figure_rotation) >= TAU:
		points = FIGURE_GRAND_SLAM_POINTS
	elif absf(angle_difference(figure_start_pitch, rotation)) >= FIGURE_PITCH_THRESHOLD:
		if figure_rotation < -FIGURE_ROTATION_THRESHOLD:
			points = FIGURE_BACKFLIP_POINTS
		elif figure_rotation > FIGURE_ROTATION_THRESHOLD:
			points = FIGURE_FRONTFLIP_POINTS
		else:
			points = FIGURE_SIDESWIPE_POINTS
	# Once a figure is earned, a later frame never lowers its value.
	figure_points = maxi(figure_points, points)


func _finish_figure() -> void:
	var valid_time := air_frames >= FIGURE_MIN_AIR_TIME and air_frames <= FIGURE_MAX_AIR_TIME
	if figure_in_progress and figure_points > 0 and valid_time:
		figure_score += figure_points
		figure_completed.emit(figure_points)
	figure_in_progress = false
	figure_points = 0


func _update_air(delta: float, throttle: float, want_jump: bool = false) -> void:
	if air_frames == 0:
		_begin_figure()
	air_frames += 1
	air_velocity.y += AIR_GRAVITY * delta
	if want_jump:
		air_velocity.y -= jump_force
	if hcr_drive:
		_hcr_air(delta, throttle)
	elif air_control:
		var rot := get_rotate()
		if absf(rot) > 0.05:
			angular_vel = rot * get_air_rotation_speed()
		else:
			# No rotation key held: stop the gentle balance tilt instead of spinning on.
			angular_vel = move_toward(angular_vel, 0.0, 40.0 * delta)
	rotation += angular_vel * delta
	air_spin += angular_vel * delta
	figure_rotation += angular_vel * delta
	_update_figure()
	if nitro_boost:
		# Thrust along the nose, capped at NITRO_AIR_MAX_SPEED along that direction.
		var nose := Vector2.RIGHT.rotated(rotation) * float(facing)
		var along := air_velocity.dot(nose)
		if along < NITRO_AIR_MAX_SPEED:
			air_velocity += nose * minf(NITRO_AIR_ACCEL * nitro_boost_mult * delta, NITRO_AIR_MAX_SPEED - along)
	var motion := air_velocity * delta
	if air_velocity.y >= 0.0:
		# Land on whichever part of the car body reaches the ground first (wheels, roof,
		# bumper, nose or tail) at its current rotation. The body hull decides the touchdown
		# (see _air_hull_touches), not the rectangular collision box. Nothing snaps the car
		# upright here: the support geometry decides if it lands on its wheels or stays
		# upside down.
		var space := get_world_2d().direct_space_state
		var land_q := PhysicsRayQueryParameters2D.create(position, position + Vector2(0, 260.0), 1)
		land_q.exclude = [get_rid()]
		var land_hit := space.intersect_ray(land_q)
		if not land_hit.is_empty():
			var n: Vector2 = land_hit.normal
			if n.y > 0.0:
				n = -n
			if n.y < AIR_FLOOR_NORMAL_Y and _air_hull_touches(n, land_hit.position):
				_land(n, land_hit.position)
				return
	var start_pos := position
	var col := move_and_collide(motion)
	if col:
		var n := col.get_normal()
		if n.y < AIR_FLOOR_NORMAL_Y:
			if air_velocity.dot(n) < -1.0 and _air_hull_touches(n, col.get_position()):
				# Rising or falling into an up-facing surface (ground or ramp): touch down.
				_land(n, col.get_position())
				return
			# The rectangular collision box can brush the ground in the middle of a flip while
			# the car body (pitch hull) is still above it, or a tilted corner can graze the
			# ground while moving away from it: let the jump/flip continue.
			position = start_pos + motion
		else:
			# Wall or ceiling.
			air_velocity = air_velocity.slide(n) * 0.9
			var rem := col.get_remainder().slide(n)
			if rem.length() > 0.001:
				var col2 := move_and_collide(rem)
				if col2:
					var n2 := col2.get_normal()
					if n2.y < AIR_FLOOR_NORMAL_Y and air_velocity.dot(n2) < -1.0:
						if _air_hull_touches(n2, col2.get_position()):
							_land(n2, col2.get_position())
							return
						# Continue along the wall slide (not the blocked original motion).
						position = start_pos + col.get_travel() + rem
						return
					if n2.y >= AIR_FLOOR_NORMAL_Y:
						air_velocity = air_velocity.slide(n2) * 0.9
	if position.y > 1900.0:
		_respawn_from_pit()


func _land(n: Vector2, hit_pos: Vector2) -> void:
	_finish_figure()
	if n.y > 0.0:
		n = -n
	var impact_vn := -air_velocity.dot(n)
	var gt := _tangent_from_normal(n)
	var gpitch := fposmod(gt.angle() - rotation, TAU)
	var support := _pitch_best_support(gpitch)
	# Landing catch: a touchdown on the tail or nose within LAND_WHEEL_ANGLE is absorbed by
	# the wheels: the chassis pivots down onto its wheels from the tail/nose contact instead
	# of rolling over its roof, with the pedals held or not.
	var caught := support < pitch_hull.size() and (gpitch <= LAND_WHEEL_ANGLE or gpitch >= TAU - LAND_WHEEL_ANGLE)
	var sinp := sin(gpitch)
	var cosp := cos(gpitch)
	var offx := _pitch_offx(support, sinp, cosp)
	var reach := _pitch_reach(support, sinp, cosp)
	_ensure_pitch_probes()
	grounded = true
	air_frames = 0
	ground_normal = n
	ground_tangent = gt
	# Contact point on the ground under the support (wheel, roof, bumper, nose or tail).
	var contact_x := position.x + gt.x * offx
	var gy := hit_pos.y - n.x * (contact_x - hit_pos.x) / n.y
	pitch_pivot = Vector2(contact_x, gy)
	# Angular velocity becomes rolling velocity: rotation = tangent angle - pitch.
	pitch_vel = -angular_vel
	if support >= pitch_hull.size():
		# Landing on a wheel: the tire contact absorbs the landing spin, so the car settles
		# onto its wheels instead of rolling over from the residual air rotation.
		pitch_vel = 0.0
	pitch_slide = 0.0
	speed = air_velocity.dot(gt)
	air_velocity = Vector2.ZERO
	angular_vel = 0.0
	air_spin = 0.0
	rotation = gt.angle()
	if gpitch < LAND_FLAT_ANGLE or gpitch > TAU - LAND_FLAT_ANGLE:
		# Upright landing: settle flat on the wheels under the car centre, without entering the
		# ground-roll state. This also handles the edge of a platform, where the lowest support
		# can hang over the gap while the ground under the car centre is solid.
		_reset_pitch()
		var space := get_world_2d().direct_space_state
		var fq := PhysicsRayQueryParameters2D.create(position + Vector2(0, -60.0), position + Vector2(0, 100.0), 1)
		fq.exclude = [get_rid()]
		var fhit := space.intersect_ray(fq)
		if not fhit.is_empty() and fhit.normal.y < AIR_FLOOR_NORMAL_Y:
			var fn: Vector2 = fhit.normal
			ground_normal = fn
			ground_tangent = _tangent_from_normal(fn)
			position = Vector2(position.x, fhit.position.y - CHASSIS_HALF_HEIGHT)
			rotation = ground_tangent.angle()
			last_safe_pos = position
		return
	pitch = gpitch
	pitch_support = support
	pitch_catch = caught
	pitching = true
	position = _pitch_origin(support, gpitch)
	rotation = gt.angle() - gpitch
	if support < pitch_hull.size() and impact_vn > 60.0:
		# The body (bumper, side or roof), not a wheel, took the landing.
		body_crash.emit(impact_vn)
	# Not recorded as a safe respawn point yet: the car may have landed on its bumper, side
	# or roof. _finish_pitch() records it once the car is upright on its wheels again.


func _air_hull_touches(n: Vector2, hit_pos: Vector2) -> bool:
	# Touchdown is decided by the body hull (wheels and outline), not by the rectangular
	# collision box: the hull touches the surface plane through the collision point when its
	# reach along the surface normal is at least the distance from the car origin to that
	# plane. Without this test, the box corners hit the ground in the middle of a salto
	# while the body is still in the air, and the car is dropped down onto the ground early.
	var gt := _tangent_from_normal(n)
	var gpitch := fposmod(gt.angle() - rotation, TAU)
	return (position - hit_pos).dot(n) <= _pitch_height_at(gpitch) + 0.1


func _respawn_from_pit() -> void:
	position = last_safe_pos
	_reset_pitch()
	speed = 0.0
	air_velocity = Vector2.ZERO
	angular_vel = 0.0
	air_spin = 0.0
	air_frames = 0
	figure_in_progress = false
	figure_rotation = 0.0
	figure_points = 0
	hcr_turbo = 0.0
	rotation = 0.0
	grounded = true
	fell_in_pit.emit()


func _do_jump() -> void:
	if pitching:
		# Jump from a wheelie or from the roof (e.g. enemy cars): keep the current tilt/spin.
		_do_jump_from_pitch()
		return
	grounded = false
	air_frames = 0
	air_velocity = ground_tangent * speed + Vector2(0, -jump_force)
	angular_vel = 0.0
	air_spin = 0.0


func bounce(force: float) -> void:
	if pitching:
		# Bounce from a wheelie or from the roof: keep the current orientation and spin.
		var vel := ground_tangent * (speed + pitch_slide)
		_launch_from_pitch(Vector2(vel.x * 1.05, -force))
		return
	_reset_pitch()
	rotation = ground_tangent.angle()
	grounded = false
	air_frames = 0
	air_velocity = Vector2(speed * 1.05, -force)
	angular_vel = 0.0
	air_spin = 0.0


func _update_visuals(delta: float) -> void:
	var vx := speed if grounded else air_velocity.x
	for i in range(wheel_sprites.size()):
		var w: Sprite2D = wheel_sprites[i]
		# Every wheel rolls at its own radius (v / r, like the original wheel bodies) and the
		# spin follows the mirror of a car facing left, so the wheels always roll forward.
		var radius := maxf(_pitch_wheel_support(i).z, 1.0)
		w.rotation = wrapf(w.rotation + vx * delta / radius * float(facing), -PI, PI)
	gun_kick = move_toward(gun_kick, 0.0, 90.0 * delta)
	if visual_root:
		visual_root.scale.x = float(facing)
	_apply_gun_pose()


func _apply_gun_pose() -> void:
	if gun_sprite != null:
		gun_sprite.position = gun_base_pos * body_scale - Vector2(gun_kick, 0.0).rotated(gun_sprite.rotation)
	if visual_root:
		visual_root.position.x = -gun_kick * 0.12 * float(facing)


func kick_gun(amount: float) -> void:
	gun_kick = maxf(gun_kick, amount)
	_apply_gun_pose()


func get_gun_direction() -> Vector2:
	if gun_sprite == null:
		return Vector2(facing, 0.0).rotated(global_rotation)
	var d := gun_sprite.global_transform.x
	if d.length_squared() < 0.0001:
		return Vector2(facing, 0.0).rotated(global_rotation)
	return d.normalized()


func get_visual_center() -> Vector2:
	if visual_root == null:
		return global_position
	return to_global(Vector2(0.0, visual_root.position.y))


func get_muzzle_position() -> Vector2:
	if gun_sprite == null:
		return global_position + Vector2(0, -30)
	return gun_sprite.global_position + get_gun_direction() * 30.0 * body_scale


func aim_gun_at(target: Vector2) -> void:
	if gun_sprite == null:
		return
	var local_dir := (target - gun_sprite.global_position).rotated(-global_rotation)
	if facing < 0:
		local_dir.x = -local_dir.x
	var ang := local_dir.angle()
	gun_sprite.rotation = ang
	gun_sprite.flip_v = local_dir.x < 0.0
	_apply_gun_pose()
