class_name EffectsLayer
extends Node2D
## Pooled projectiles, explosions and floating texts drawn in a single canvas item.

var game: Node = null
var bullets: Array[Dictionary] = []
var rockets: Array[Dictionary] = []
var explosions: Array[Dictionary] = []
var texts: Array[Dictionary] = []
var _text_pool: Array[Label] = []
var _sparks: Array[CPUParticles2D] = []
var _spark_idx := 0
var _had_draw := false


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
	if bullets.size() >= 160:
		return
	bullets.append({"pos": pos, "vel": dir * speed, "life": 1.5, "dmg": damage, "player": from_player, "color": color})


func spawn_rocket(pos: Vector2, dir: Vector2, speed: float, damage: float, radius: float) -> void:
	rockets.append({"pos": pos, "vel": dir * speed, "life": 2.4, "dmg": damage, "radius": radius})


func explode(pos: Vector2, radius: float, big: bool = false) -> void:
	explosions.append({"pos": pos, "r": radius, "t": 0.0, "dur": 0.42 if big else 0.3, "big": big, "spark": false})
	if _sparks.size() > 0:
		var sp := _sparks[_spark_idx]
		_spark_idx = (_spark_idx + 1) % _sparks.size()
		sp.position = pos
		sp.amount = 26 if big else 14
		sp.restart()
		sp.emitting = true
	Audio.play_sfx("big_explosion" if big else "explosion", -3.0 if big else -6.0, randf_range(0.9, 1.1))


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


func _physics_process(delta: float) -> void:
	if game == null:
		return
	var space := get_world_2d().direct_space_state
	var cam_pos: Vector2 = game.camera.position if game.camera != null else Vector2.ZERO
	# Bullets
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		b.life = float(b.life) - delta
		var old_pos: Vector2 = b.pos
		var new_pos: Vector2 = old_pos + (b.vel as Vector2) * delta
		var hit := false
		var q := PhysicsRayQueryParameters2D.create(old_pos, new_pos, 1)
		if not space.intersect_ray(q).is_empty():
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
					hit = true
		if hit or float(b.life) <= 0.0 or new_pos.distance_to(cam_pos) > 2000.0:
			if hit:
				explosions.append({"pos": new_pos, "r": 11.0, "t": 0.0, "dur": 0.12, "big": false, "spark": true})
			bullets.remove_at(i)
		else:
			b.pos = new_pos
	# Rockets
	for i in range(rockets.size() - 1, -1, -1):
		var r: Dictionary = rockets[i]
		r.life = float(r.life) - delta
		var vel: Vector2 = r.vel
		vel.y += 90.0 * delta
		r.vel = vel
		var old_pos: Vector2 = r.pos
		var new_pos: Vector2 = old_pos + vel * delta
		var hit := false
		var q := PhysicsRayQueryParameters2D.create(old_pos, new_pos, 1)
		if not space.intersect_ray(q).is_empty():
			hit = true
		if not hit and game.is_enemy_near(new_pos, 36.0):
			hit = true
		if hit or float(r.life) <= 0.0:
			game.rocket_explode(new_pos, float(r.radius), float(r.dmg))
			rockets.remove_at(i)
		else:
			r.pos = new_pos
	# Explosions
	for i in range(explosions.size() - 1, -1, -1):
		var e: Dictionary = explosions[i]
		e.t = float(e.t) + delta
		if float(e.t) >= float(e.dur):
			explosions.remove_at(i)
	# Floating texts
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
	var active := bullets.size() > 0 or rockets.size() > 0 or explosions.size() > 0
	if active or _had_draw:
		queue_redraw()
	_had_draw = active


func _draw() -> void:
	for b in bullets:
		var dir: Vector2 = (b.vel as Vector2).normalized()
		var pos: Vector2 = b.pos
		draw_line(pos, pos - dir * 22.0, b.color, 3.0, true)
		draw_circle(pos, 2.5, Color(1, 1, 1, 0.95))
	for r in rockets:
		var dir: Vector2 = (r.vel as Vector2).normalized()
		var pos: Vector2 = r.pos
		draw_circle(pos - dir * 22.0, 5.0, Color(1.0, 0.75, 0.2, 0.85))
		draw_line(pos, pos - dir * 20.0, Color(0.92, 0.94, 0.98), 5.0, true)
		draw_circle(pos, 4.5, Color(1.0, 0.35, 0.1))
	for e in explosions:
		var k: float = clampf(float(e.t) / float(e.dur), 0.0, 1.0)
		var radius: float = float(e.r) * (0.35 + 0.65 * ease(k, 0.4))
		var alpha := 1.0 - k
		var pos: Vector2 = e.pos
		if bool(e.spark):
			draw_circle(pos, radius, Color(1.0, 0.9, 0.5, alpha))
		else:
			draw_circle(pos, radius, Color(1.0, 0.35, 0.08, 0.55 * alpha))
			draw_circle(pos, radius * 0.62, Color(1.0, 0.65, 0.15, 0.75 * alpha))
			draw_circle(pos, radius * 0.3, Color(1.0, 0.95, 0.8, 0.9 * alpha))
