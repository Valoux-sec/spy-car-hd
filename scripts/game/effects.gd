class_name EffectsLayer
extends Node2D
## Pooled projectiles, muzzle flashes, casings, smoke, explosions and floating texts
## drawn in a single canvas item.

const MAX_BULLETS := 160
const MAX_PUFFS := 120
const MAX_CASINGS := 60
const MAX_FLASHES := 48
const MAX_RINGS := 24
const MAX_DEBRIS := 140
const MAX_SCRAPS := 96
const MAX_ROCKETS := 16
const MAX_EXPLOSIONS := 24

var game: Node = null
var bullets: Array[Dictionary] = []
var rockets: Array[Dictionary] = []
var explosions: Array[Dictionary] = []
var texts: Array[Dictionary] = []
var flashes: Array[Dictionary] = []
var puffs: Array[Dictionary] = []
var casings: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var debris: Array[Dictionary] = []
var scraps: Array[Dictionary] = []
var _scrap_tex: Dictionary = {}
var _text_pool: Array[Label] = []
var _sparks: Array[CPUParticles2D] = []
var _spark_idx := 0
var _had_draw := false
var _ray := PhysicsRayQueryParameters2D.new()


func _ready() -> void:
	z_index = 6
	var tex := UI.soft_circle_texture()
	for i in range(6):
		var sp := CPUParticles2D.new()
		sp.emitting = false
		sp.one_shot = true
		sp.amount = 16
		sp.lifetime = 0.4
		sp.explosiveness = 1.0
		sp.direction = Vector2.UP
		sp.spread = 180.0
		sp.initial_velocity_min = 90.0
		sp.initial_velocity_max = 280.0
		sp.gravity = Vector2(0, 520)
		sp.scale_amount_min = 0.25
		sp.scale_amount_max = 0.7
		sp.texture = tex
		var grad := Gradient.new()
		grad.set_color(0, Color(1.0, 0.95, 0.6, 1.0))
		grad.set_color(1, Color(1.0, 0.25, 0.05, 0.0))
		sp.color_ramp = grad
		add_child(sp)
		_sparks.append(sp)


func spawn_bullet(pos: Vector2, dir: Vector2, speed: float, damage: float, from_player: bool, color: Color = Color(1.0, 0.85, 0.3)) -> void:
	if bullets.size() >= MAX_BULLETS:
		return
	bullets.append({"pos": pos, "vel": dir * speed, "life": 1.5, "dmg": damage, "player": from_player, "color": color})


func muzzle_flash(pos: Vector2, dir: Vector2, color: Color = Color(1.0, 0.85, 0.35), size: float = 1.0) -> void:
	_add_flash(pos, dir, color, size, 0.075, "muzzle")
	_add_puff(pos + dir * 8.0, dir * 28.0 + Vector2(0, -16), 0.26, 4.2 * size, Color(0.68, 0.68, 0.72), 0.26)


func spawn_casing(pos: Vector2, dir: Vector2, color: Color = Color(1.0, 0.82, 0.35)) -> void:
	if casings.size() >= MAX_CASINGS:
		casings.remove_at(0)
	var back := -dir.normalized() if dir.length_squared() > 0.001 else Vector2.LEFT
	casings.append({
		"pos": pos + back * 8.0 + Vector2(0, -3),
		"vel": back * randf_range(50.0, 90.0) + Vector2(randf_range(-25.0, 25.0), randf_range(-150.0, -95.0)),
		"rot": randf() * TAU,
		"rot_vel": randf_range(-14.0, 14.0),
		"t": 0.0,
		"dur": randf_range(0.45, 0.7),
		"color": color,
	})


func spawn_rocket(pos: Vector2, dir: Vector2, speed: float, damage: float, radius: float) -> void:
	if rockets.size() >= MAX_ROCKETS:
		rockets.remove_at(0)
	var d := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	rockets.append({"pos": pos, "vel": d * speed, "life": 2.4, "dmg": damage, "radius": radius, "age": 0.0, "smoke_timer": 0.0})
	# Launch smoke puff behind the pod.
	var back := -d
	for i in range(5):
		_add_puff(pos + back * randf_range(2.0, 14.0) + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)), back * randf_range(40.0, 120.0) + Vector2(randf_range(-18.0, 18.0), randf_range(-30.0, 6.0)), randf_range(0.3, 0.55), randf_range(5.0, 9.0), Color(0.72, 0.7, 0.68), 0.45)


func impact(pos: Vector2, dir: Vector2, color: Color) -> void:
	_add_flash(pos, dir, color, 0.9, 0.11, "impact")
	_add_ring(pos, 22.0, 0.18, color, 2.2)
	for i in range(7):
		var ang := randf_range(-PI, PI)
		_add_debris(pos, Vector2(cos(ang), sin(ang)) * randf_range(80.0, 210.0), randf_range(0.16, 0.32), color.lerp(Color.WHITE, 0.4), randf_range(5.0, 9.0))
	_add_puff(pos, Vector2(randf_range(-15.0, 15.0), randf_range(-35.0, -10.0)), 0.32, randf_range(5.0, 8.0), Color(0.55, 0.55, 0.6), 0.35)


func spawn_scraps(pos: Vector2, parts: Array, facing: int, scale_factor: float, car_rot: float, base_vel: Vector2) -> void:
	if parts.is_empty():
		return
	# Original Scarp: each template part becomes a tumbling sprite that falls and fades.
	var draw_scale := scale_factor / (3.0 * CarBase.VEHICLE_TEX_SCALE)
	for part in parts:
		var tex_name := str(part.get("tex", ""))
		if tex_name == "":
			continue
		var tex: Texture2D = _scrap_tex.get(tex_name, null)
		if tex == null:
			tex = UI.tex("res://assets/sprites/scraps/%s.png" % tex_name)
			_scrap_tex[tex_name] = tex
		if tex == null:
			continue
		if scraps.size() >= MAX_SCRAPS:
			scraps.remove_at(0)
		var local := Vector2(float(part.get("x", 0.0)) * float(facing), float(part.get("y", 0.0))) * scale_factor
		var off := local.rotated(car_rot)
		var pop := Vector2.from_angle(randf() * TAU)
		if off.length_squared() > 4.0:
			pop = pop.lerp(off.normalized(), 0.7).normalized()
		var part_scale := float(part.get("s", 1.0)) * draw_scale
		var lift := clampf(minf(tex.get_width(), tex.get_height()) * 0.5 * part_scale * 0.55, 3.0, 18.0)
		scraps.append({
			"tex": tex, "pos": pos + off + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)),
			"vel": base_vel * 0.3 + pop * randf_range(70.0, 190.0) + Vector2(0.0, randf_range(-220.0, -70.0)),
			"rot": randf() * TAU, "rot_vel": randf_range(-8.0, 8.0),
			"t": 0.0, "dur": randf_range(0.85, 1.35), "fade": 0.4,
			"scale": part_scale, "lift": lift,
		})


func explode(pos: Vector2, radius: float, big: bool = false, volume_db: float = -100.0) -> void:
	if explosions.size() >= MAX_EXPLOSIONS:
		explosions.remove_at(0)
	explosions.append({"pos": pos, "r": radius, "t": 0.0, "dur": 0.42 if big else 0.3, "big": big, "seed": randf() * TAU})
	_add_flash(pos, Vector2.RIGHT, Color(1.0, 0.85, 0.5), 2.2 if big else 1.3, 0.1, "impact")
	_add_ring(pos, radius * 0.95, 0.34 if big else 0.25, Color(1.0, 0.78, 0.4), 5.0 if big else 3.5)
	var puff_count := 10 if big else 6
	for i in range(puff_count):
		var ang := randf_range(-PI, PI)
		var sp := randf_range(25.0, 95.0) * (1.35 if big else 1.0)
		_add_puff(pos + Vector2(randf_range(-radius * 0.3, radius * 0.3), randf_range(-radius * 0.3, radius * 0.3)), Vector2(cos(ang) * sp, sin(ang) * sp - 22.0), randf_range(0.45, 0.85), randf_range(10.0, 20.0) * (1.5 if big else 1.0), Color(0.42, 0.4, 0.44), 0.5)
	var debris_count := 16 if big else 8
	for i in range(debris_count):
		var ang2 := randf_range(-PI, PI)
		var sp2 := randf_range(120.0, 320.0) * (1.25 if big else 1.0)
		_add_debris(pos, Vector2(cos(ang2), sin(ang2)) * sp2 + Vector2(0, -40), randf_range(0.25, 0.55), Color(1.0, 0.75, 0.3) if i % 3 != 0 else Color(1.0, 0.95, 0.75), randf_range(6.0, 14.0))
	if _sparks.size() > 0:
		var sp := _sparks[_spark_idx]
		_spark_idx = (_spark_idx + 1) % _sparks.size()
		sp.position = pos
		sp.amount = 26 if big else 14
		sp.restart()
		sp.emitting = true
	var vol := volume_db if volume_db > -99.0 else (-3.0 if big else -6.0)
	Audio.play_sfx("big_explosion" if big else "explosion", vol, randf_range(0.9, 1.1))


func float_text(pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	var lbl: Label
	if _text_pool.size() > 0:
		lbl = _text_pool.pop_back()
	else:
		lbl = Label.new()
		lbl.add_theme_font_override("font", UI.font(800, true))
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.08, 0.95))
		lbl.add_theme_constant_override("outline_size", 6)
		lbl.z_index = 10
		add_child(lbl)
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.position = pos + Vector2(-24, -44)
	lbl.modulate.a = 1.0
	lbl.visible = true
	texts.append({"lbl": lbl, "t": 0.0, "dur": 0.8, "y": pos.y - 44.0})


func _add_flash(pos: Vector2, dir: Vector2, color: Color, size: float, dur: float, kind: String) -> void:
	if flashes.size() >= MAX_FLASHES:
		flashes.remove_at(0)
	flashes.append({"pos": pos, "dir": dir, "color": color, "size": size, "t": 0.0, "dur": dur, "kind": kind, "rot": randf_range(-0.35, 0.35) if kind == "muzzle" else randf() * TAU})


func _add_puff(pos: Vector2, vel: Vector2, dur: float, radius: float, color: Color, alpha: float = 0.45) -> void:
	if puffs.size() >= MAX_PUFFS:
		puffs.remove_at(0)
	puffs.append({"pos": pos, "vel": vel, "t": 0.0, "dur": dur, "r": radius, "color": color, "alpha": alpha})


func _add_ring(pos: Vector2, radius: float, dur: float, color: Color, width: float) -> void:
	if rings.size() >= MAX_RINGS:
		rings.remove_at(0)
	rings.append({"pos": pos, "r": radius, "t": 0.0, "dur": dur, "color": color, "w": width})


func _add_debris(pos: Vector2, vel: Vector2, dur: float, color: Color, length: float) -> void:
	if debris.size() >= MAX_DEBRIS:
		debris.remove_at(0)
	debris.append({"pos": pos, "vel": vel, "t": 0.0, "dur": dur, "color": color, "len": length})


func _physics_process(delta: float) -> void:
	if game == null:
		return
	if bullets.is_empty() and rockets.is_empty() and explosions.is_empty() and texts.is_empty() and flashes.is_empty() and puffs.is_empty() and casings.is_empty() and rings.is_empty() and debris.is_empty() and scraps.is_empty():
		if _had_draw:
			queue_redraw()
			_had_draw = false
		return
	_update_ambient(delta)
	var space := get_world_2d().direct_space_state
	_ray.collision_mask = 1
	_update_scraps(delta, space)
	var cam_pos: Vector2 = game.camera.position if game.camera != null else Vector2.ZERO
	# Bullets
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		b.life = float(b.life) - delta
		var old_pos: Vector2 = b.pos
		var new_pos: Vector2 = old_pos + (b.vel as Vector2) * delta
		var hit := false
		var hit_player := false
		_ray.from = old_pos
		_ray.to = new_pos
		if not space.intersect_ray(_ray).is_empty():
			hit = true
		if not hit:
			if bool(b.player):
				if game.damage_enemies_at(new_pos, 16.0, float(b.dmg), old_pos):
					hit = true
				elif game.damage_props_at(new_pos, 14.0, float(b.dmg)):
					hit = true
			else:
				var p: PlayerCar = game.player
				if p != null and not p.dead and new_pos.distance_to(p.global_position) < 38.0:
					p.take_damage(float(b.dmg), old_pos)
					hit_player = true
					hit = true
		if hit or float(b.life) <= 0.0 or new_pos.distance_to(cam_pos) > 2000.0:
			if hit and not hit_player:
				impact(new_pos, (b.vel as Vector2).normalized(), b.color)
			bullets.remove_at(i)
		else:
			b.pos = new_pos
	# Rockets
	for i in range(rockets.size() - 1, -1, -1):
		var r: Dictionary = rockets[i]
		r.life = float(r.life) - delta
		r.age = float(r.age) + delta
		var vel: Vector2 = r.vel
		vel.y += 90.0 * delta
		r.vel = vel
		var old_pos: Vector2 = r.pos
		var new_pos: Vector2 = old_pos + vel * delta
		var hit := false
		_ray.from = old_pos
		_ray.to = new_pos
		if not space.intersect_ray(_ray).is_empty():
			hit = true
		if not hit and game.is_enemy_near(new_pos, 36.0):
			hit = true
		if hit or float(r.life) <= 0.0:
			game.rocket_explode(new_pos, float(r.radius), float(r.dmg))
			rockets.remove_at(i)
		else:
			r.pos = new_pos
			r.smoke_timer = float(r.smoke_timer) - delta
			if float(r.smoke_timer) <= 0.0:
				r.smoke_timer = 0.025
				var back := -vel.normalized()
				_add_puff(old_pos + back * 12.0 + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)), back * randf_range(10.0, 35.0) + Vector2(randf_range(-10.0, 10.0), randf_range(-18.0, 2.0)), randf_range(0.3, 0.5), randf_range(4.0, 7.0), Color(0.55, 0.52, 0.5), 0.4)
	var active := not bullets.is_empty() or not rockets.is_empty() or not explosions.is_empty() or not flashes.is_empty() or not puffs.is_empty() or not casings.is_empty() or not rings.is_empty() or not debris.is_empty() or not scraps.is_empty()
	if active or _had_draw:
		queue_redraw()
	_had_draw = active


func _update_scraps(delta: float, space: PhysicsDirectSpaceState2D) -> void:
	for i in range(scraps.size() - 1, -1, -1):
		var sc: Dictionary = scraps[i]
		sc.t = float(sc.t) + delta
		if float(sc.t) >= float(sc.dur) + float(sc.fade):
			scraps.remove_at(i)
			continue
		var v: Vector2 = sc.vel
		v.y += 620.0 * delta
		var old_pos: Vector2 = sc.pos
		var new_pos := old_pos + v * delta
		sc.rot = float(sc.rot) + float(sc.rot_vel) * delta
		if v.y > 0.0:
			var lift: float = float(sc.lift)
			_ray.from = old_pos + Vector2(0.0, -lift)
			_ray.to = new_pos + Vector2(0.0, 14.0)
			var hit := space.intersect_ray(_ray)
			if not hit.is_empty():
				var n: Vector2 = hit.normal
				if n.y > 0.0:
					n = -n
				new_pos.y = float(hit.position.y) - lift
				if v.dot(n) < -110.0:
					v = v.bounce(n) * 0.42
					v.x *= 0.72
					sc.rot_vel = float(sc.rot_vel) * 0.55
				else:
					v = Vector2(v.x * 0.5, 0.0)
					sc.rot_vel = float(sc.rot_vel) * 0.6
					if absf(v.x) < 10.0:
						v.x = 0.0
						sc.rot_vel = 0.0
		sc.vel = v
		sc.pos = new_pos


func _update_ambient(delta: float) -> void:
	for i in range(flashes.size() - 1, -1, -1):
		var f: Dictionary = flashes[i]
		f.t = float(f.t) + delta
		if float(f.t) >= float(f.dur):
			flashes.remove_at(i)
	for i in range(puffs.size() - 1, -1, -1):
		var pf: Dictionary = puffs[i]
		pf.t = float(pf.t) + delta
		if float(pf.t) >= float(pf.dur):
			puffs.remove_at(i)
			continue
		var pv: Vector2 = pf.vel
		pv *= maxf(0.0, 1.0 - 1.6 * delta)
		pv.y -= 16.0 * delta
		pf.vel = pv
		pf.pos = (pf.pos as Vector2) + pv * delta
	for i in range(casings.size() - 1, -1, -1):
		var c: Dictionary = casings[i]
		c.t = float(c.t) + delta
		if float(c.t) >= float(c.dur):
			casings.remove_at(i)
			continue
		var cv: Vector2 = c.vel
		cv.y += 620.0 * delta
		c.vel = cv
		c.pos = (c.pos as Vector2) + cv * delta
		c.rot = float(c.rot) + float(c.rot_vel) * delta
	for i in range(rings.size() - 1, -1, -1):
		var rg: Dictionary = rings[i]
		rg.t = float(rg.t) + delta
		if float(rg.t) >= float(rg.dur):
			rings.remove_at(i)
	for i in range(debris.size() - 1, -1, -1):
		var db: Dictionary = debris[i]
		db.t = float(db.t) + delta
		if float(db.t) >= float(db.dur):
			debris.remove_at(i)
			continue
		var dv: Vector2 = db.vel
		dv.y += 420.0 * delta
		db.vel = dv
		db.pos = (db.pos as Vector2) + dv * delta
	for i in range(explosions.size() - 1, -1, -1):
		var e: Dictionary = explosions[i]
		e.t = float(e.t) + delta
		if float(e.t) >= float(e.dur):
			explosions.remove_at(i)
	for i in range(texts.size() - 1, -1, -1):
		var tx: Dictionary = texts[i]
		tx.t = float(tx.t) + delta
		var k: float = float(tx.t) / float(tx.dur)
		var lbl: Label = tx.lbl
		lbl.position.y = float(tx.y) - 52.0 * k
		lbl.modulate.a = clampf(1.0 - k * k, 0.0, 1.0)
		if k >= 1.0:
			lbl.visible = false
			_text_pool.append(lbl)
			texts.remove_at(i)


func _draw() -> void:
	# Smoke first so fire, tracers and flashes stay readable on top.
	for pf in puffs:
		var pk := clampf(float(pf.t) / float(pf.dur), 0.0, 1.0)
		var pr := float(pf.r) * (0.65 + 0.9 * pk)
		var pa := (1.0 - pk) * float(pf.alpha)
		var pc: Color = pf.color
		draw_circle(pf.pos, pr, Color(pc.r, pc.g, pc.b, pa))
	for rg in rings:
		var rk := clampf(float(rg.t) / float(rg.dur), 0.0, 1.0)
		var rr := float(rg.r) * (0.25 + 0.75 * ease(rk, 0.35))
		var rc: Color = rg.color
		draw_arc(rg.pos, rr, 0.0, TAU, 32, Color(rc.r, rc.g, rc.b, (1.0 - rk) * 0.8), float(rg.w) * (1.0 - 0.5 * rk), true)
	for s in scraps:
		var st: float = float(s.t)
		var sa := 1.0
		if st > float(s.dur):
			sa = clampf(1.0 - (st - float(s.dur)) / float(s.fade), 0.0, 1.0)
		var stex: Texture2D = s.tex
		var ssize := Vector2(stex.get_width(), stex.get_height())
		draw_set_transform(s.pos, float(s.rot), Vector2.ONE * float(s.scale))
		draw_texture_rect(stex, Rect2(-ssize * 0.5, ssize), false, Color(1.0, 1.0, 1.0, sa))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for c in casings:
		var ck := clampf(float(c.t) / float(c.dur), 0.0, 1.0)
		var ca := 1.0 - ck * ck
		var cdir := Vector2.from_angle(float(c.rot))
		var ccol: Color = c.color
		var cpos: Vector2 = c.pos
		draw_line(cpos - cdir * 3.2, cpos + cdir * 3.2, Color(ccol.r, ccol.g, ccol.b, ca), 2.4, true)
		draw_line(cpos - cdir * 2.0, cpos + cdir * 2.0, Color(1.0, 0.96, 0.75, ca), 1.0, true)
	for r in rockets:
		_draw_rocket(r)
	for b in bullets:
		var dir: Vector2 = (b.vel as Vector2).normalized()
		var pos: Vector2 = b.pos
		var col: Color = b.color
		draw_line(pos - dir * 34.0, pos, Color(col.r, col.g, col.b, 0.22), 8.0, true)
		draw_line(pos - dir * 26.0, pos, Color(col.r, col.g, col.b, 0.85), 3.0, true)
		draw_line(pos - dir * 14.0, pos, Color(1.0, 0.97, 0.85, 0.95), 1.5, true)
		draw_circle(pos, 3.2, Color(1.0, 0.98, 0.9, 0.95))
	for e in explosions:
		var k: float = clampf(float(e.t) / float(e.dur), 0.0, 1.0)
		var radius: float = float(e.r) * (0.35 + 0.65 * ease(k, 0.4))
		var alpha := 1.0 - k
		var pos: Vector2 = e.pos
		var big: bool = bool(e.big)
		var seed_ang: float = float(e.seed)
		# Soft outer glow, then irregular fireball lobes, hot core and radial spikes.
		draw_circle(pos, radius * 1.35, Color(1.0, 0.4, 0.08, 0.14 * alpha))
		var lobes := 6 if big else 4
		for i in range(lobes):
			var ang := seed_ang + float(i) * TAU / float(lobes) + 0.35 * sin(float(i) * 2.1 + seed_ang)
			var dist := radius * (0.42 + 0.12 * sin(float(i) * 1.7 + seed_ang))
			var lr := radius * (0.5 + 0.12 * cos(float(i) * 2.3 + seed_ang))
			draw_circle(pos + Vector2.from_angle(ang) * dist, lr, Color(1.0, 0.32, 0.06, 0.55 * alpha))
		draw_circle(pos, radius * 0.85, Color(1.0, 0.42, 0.08, 0.6 * alpha))
		draw_circle(pos, radius * 0.55, Color(1.0, 0.68, 0.18, 0.8 * alpha))
		draw_circle(pos, radius * 0.28, Color(1.0, 0.95, 0.8, 0.95 * alpha))
		var spikes := 8 if big else 6
		for i in range(spikes):
			var ang2 := seed_ang + float(i) * TAU / float(spikes)
			var d := Vector2.from_angle(ang2)
			var inner := radius * 0.55
			var outer := radius * (1.1 + 0.35 * (1.0 - k)) * (1.0 if i % 2 == 0 else 0.78)
			draw_line(pos + d * inner, pos + d * outer, Color(1.0, 0.82, 0.45, 0.6 * alpha), 3.0 if big else 2.0, true)
	for f in flashes:
		_draw_flash(f)
	for db in debris:
		var dk := clampf(float(db.t) / float(db.dur), 0.0, 1.0)
		var da := 1.0 - dk
		var dcol: Color = db.color
		var dv: Vector2 = db.vel
		var dpos: Vector2 = db.pos
		draw_line(dpos, dpos - dv.normalized() * float(db.len), Color(dcol.r, dcol.g, dcol.b, da), 2.0, true)


func _draw_rocket(r: Dictionary) -> void:
	var vel: Vector2 = r.vel
	if vel.length_squared() < 1.0:
		return
	var dir := vel.normalized()
	var perp := dir.orthogonal()
	var pos: Vector2 = r.pos
	var age: float = float(r.get("age", 0.0))
	var flick := 0.75 + 0.25 * sin(age * 58.0 + pos.x * 0.05)
	var flame_len := 18.0 * flick
	var tail := pos - dir * 13.0
	draw_circle(tail, 12.0, Color(1.0, 0.55, 0.15, 0.22))
	draw_colored_polygon(PackedVector2Array([tail, tail - dir * flame_len + perp * 4.0, tail - dir * flame_len * 0.55, tail - dir * flame_len - perp * 4.0]), Color(1.0, 0.62, 0.15, 0.9))
	draw_colored_polygon(PackedVector2Array([tail, tail - dir * flame_len * 0.6 + perp * 2.0, tail - dir * flame_len * 0.35, tail - dir * flame_len * 0.6 - perp * 2.0]), Color(1.0, 0.95, 0.7, 0.95))
	draw_colored_polygon(PackedVector2Array([pos - dir * 8.0 + perp * 4.5, pos - dir * 17.0 + perp * 9.0, pos - dir * 11.0 + perp * 4.5]), Color(0.85, 0.2, 0.12))
	draw_colored_polygon(PackedVector2Array([pos - dir * 8.0 - perp * 4.5, pos - dir * 17.0 - perp * 9.0, pos - dir * 11.0 - perp * 4.5]), Color(0.85, 0.2, 0.12))
	draw_colored_polygon(PackedVector2Array([pos + dir * 14.0, pos + dir * 7.0 + perp * 4.5, pos - dir * 11.0 + perp * 4.5, pos - dir * 11.0 - perp * 4.5, pos + dir * 7.0 - perp * 4.5]), Color(0.9, 0.93, 0.98))
	draw_colored_polygon(PackedVector2Array([pos + dir * 14.0, pos + dir * 7.0 + perp * 4.5, pos + dir * 7.0 - perp * 4.5]), Color(1.0, 0.3, 0.15))
	draw_line(pos - dir * 8.0, pos + dir * 5.0, Color(1.0, 1.0, 1.0, 0.7), 1.5, true)


func _draw_flash(f: Dictionary) -> void:
	var k := clampf(float(f.t) / float(f.dur), 0.0, 1.0)
	var a := 1.0 - k
	var pos: Vector2 = f.pos
	var s: float = float(f.size)
	var col: Color = f.color
	if str(f.kind) == "muzzle":
		var dir: Vector2 = f.dir
		if dir.length_squared() < 0.001:
			dir = Vector2.RIGHT
		dir = dir.normalized().rotated(float(f.get("rot", 0.0)))
		var perp := dir.orthogonal()
		var length := (26.0 + 10.0 * a) * s
		var w := 7.0 * s
		draw_circle(pos, 15.0 * s * (0.8 + 0.4 * a), Color(col.r, col.g, col.b, 0.22 * a))
		draw_circle(pos, 8.0 * s, Color(1.0, 0.95, 0.8, 0.55 * a))
		# Main cone + two side spikes (convex polygons only).
		draw_colored_polygon(PackedVector2Array([pos + dir * length, pos + dir * length * 0.28 + perp * w, pos - dir * 4.0 * s, pos + dir * length * 0.28 - perp * w]), Color(col.r, col.g, col.b, 0.9 * a))
		draw_colored_polygon(PackedVector2Array([pos + dir * length * 0.62, pos + dir * length * 0.22 + perp * w * 2.0, pos + dir * length * 0.12 + perp * w * 0.5]), Color(col.r, col.g, col.b, 0.75 * a))
		draw_colored_polygon(PackedVector2Array([pos + dir * length * 0.62, pos + dir * length * 0.22 - perp * w * 2.0, pos + dir * length * 0.12 - perp * w * 0.5]), Color(col.r, col.g, col.b, 0.75 * a))
		draw_colored_polygon(PackedVector2Array([pos + dir * length * 0.72, pos + dir * length * 0.25 + perp * w * 0.42, pos - dir * 1.5 * s, pos + dir * length * 0.25 - perp * w * 0.42]), Color(1.0, 0.98, 0.85, 0.95 * a))
	else:
		draw_circle(pos, 12.0 * s * (0.6 + 0.4 * a), Color(col.r, col.g, col.b, 0.35 * a))
		draw_circle(pos, 5.0 * s, Color(1.0, 0.95, 0.8, 0.85 * a))
		for i in range(4):
			var ang := float(i) * PI * 0.5 + float(f.get("rot", 0.0))
			var d := Vector2.from_angle(ang)
			draw_line(pos + d * 4.0 * s, pos + d * (12.0 + 6.0 * a) * s, Color(col.r, col.g, col.b, 0.85 * a), 2.0 * s, true)
