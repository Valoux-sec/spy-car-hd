class_name SceneryFX
extends Node
## Per-location atmosphere over the scenery: coloured haze behind the action, weather
## particles in front, an aurora glow for the arctic base and a soft vignette.
## Purely visual, no gameplay effect. The haze sits just above the game background
## (bg_layer = -10); particles and vignette sit above the world and below the HUD (layer 10).

const LAYER_HAZE := -9
const LAYER_FX := 2

## Everything that changes with the location lives in this table:
##   haze  — colour of the low haze band (alpha 0 at its top to that colour at the bottom)
##   rect  — particle emission rectangle: centre (x, y) then half-size (w, h), as
##           fractions of the viewport, so it follows any screen shape
##   fx    — weather particles: count, lifetime, optional preprocess seconds, direction,
##           spread (degrees), gravity, velocity range, scale range, colour tints,
##           peak alpha, optional fade_in (lifetime fraction) and additive blending
##   glow  — true to pulse the aurora halo (arctic base only)
const LOCATIONS := {
	1: {  # Néons City: slow glowing specks drifting up from the streets
		"haze": Color(0.42, 0.20, 0.72, 0.26),
		"rect": Rect2(0.5, 0.52, 0.52, 0.42),
		"fx": {
			"amount": 30, "lifetime": 8.5, "preprocess": 4.0,
			"direction": Vector2(0.25, -1.0), "spread": 55.0, "gravity": Vector2(0, -5),
			"vel": Vector2(9, 26), "scale": Vector2(0.10, 0.26),
			"tints": [Color(0.25, 0.95, 1.0), Color(1.0, 0.35, 0.85), Color(0.72, 0.52, 1.0)],
			"alpha": 0.85, "additive": true,
		},
	},
	2: {  # Canyon Ardant: golden dust and embers floating in the sunset light
		"haze": Color(1.00, 0.62, 0.30, 0.22),
		"rect": Rect2(0.5, 0.56, 0.52, 0.38),
		"fx": {
			"amount": 36, "lifetime": 9.0, "preprocess": 4.0,
			"direction": Vector2(0.55, -1.0), "spread": 48.0, "gravity": Vector2(0, -3),
			"vel": Vector2(8, 24), "scale": Vector2(0.08, 0.26),
			"tints": [Color(1.0, 0.86, 0.50), Color(1.0, 0.70, 0.35), Color(1.0, 0.55, 0.35)],
			"alpha": 0.75, "additive": true,
		},
	},
	3: {  # Port Industriel: broad translucent haze wisps over the water
		"haze": Color(0.22, 0.62, 0.60, 0.22),
		"rect": Rect2(0.5, 0.62, 0.5, 0.14),
		"fx": {
			"amount": 14, "lifetime": 12.0, "preprocess": 6.0,
			"direction": Vector2(1.0, -0.04), "spread": 14.0, "gravity": Vector2.ZERO,
			"vel": Vector2(10, 24), "scale": Vector2(2.2, 4.6),
			"tints": [Color(0.78, 0.96, 0.92), Color(0.92, 0.98, 0.95)],
			"alpha": 0.10, "fade_in": 0.25,
		},
	},
	4: {  # Base Arctique: falling snowflakes drifting in the polar wind + aurora halo
		"haze": Color(0.55, 0.78, 1.00, 0.20),
		"rect": Rect2(0.5, -0.025, 0.523, 0.014),
		"glow": true,
		"fx": {
			"amount": 80, "lifetime": 10.0, "preprocess": 5.0,
			"direction": Vector2(0.16, 1.0), "spread": 8.0, "gravity": Vector2(0, 5),
			"vel": Vector2(52, 96), "scale": Vector2(0.10, 0.30),
			"tints": [Color(1.0, 1.0, 1.0), Color(0.92, 0.96, 1.0)],
			"alpha": 0.92, "fade_in": 0.06,
		},
	},
}

var location_id := 1
var _front: CanvasLayer = null
var _haze: TextureRect = null
var _vignette: TextureRect = null
var _glow: TextureRect = null
var _particles: CPUParticles2D = null
var _rect := Rect2(0.5, 0.5, 0.5, 0.4)
var _t := 0.0


func _ready() -> void:
	var cfg: Dictionary = LOCATIONS.get(location_id, LOCATIONS[1])
	var back := CanvasLayer.new()
	back.layer = LAYER_HAZE
	add_child(back)
	_front = CanvasLayer.new()
	_front.layer = LAYER_FX
	add_child(_front)
	_build_haze(back, cfg.haze)
	_build_vignette()
	if cfg.get("glow", false):
		_build_aurora_glow()
	else:
		set_process(false)
	_rect = cfg.rect
	_build_particles(cfg.fx)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	_t += delta
	if _glow != null:
		_glow.modulate = Color(1.0, 1.0, 1.0, 0.55 + 0.35 * sin(_t * 0.65))


func _radial_texture(center: Color, edge: Color, mid_offset: float, mid: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, center)
	g.set_color(1, edge)
	g.add_point(mid_offset, mid)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 128
	gt.height = 128
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	return gt


func _full_rect_texture(gt: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(t)
	return t


func _build_haze(parent: CanvasLayer, c: Color) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(c.r, c.g, c.b, 0.0))
	g.set_color(1, c)
	g.add_point(0.5, Color(c.r, c.g, c.b, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 8
	gt.height = 64
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	_haze = TextureRect.new()
	_haze.texture = gt
	_haze.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_haze.stretch_mode = TextureRect.STRETCH_SCALE
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_haze)


func _build_vignette() -> void:
	var gt := _radial_texture(
		Color(0.02, 0.01, 0.06, 0.0), Color(0.02, 0.01, 0.06, 0.46),
		0.62, Color(0.02, 0.01, 0.06, 0.04))
	_vignette = _full_rect_texture(gt)


func _build_aurora_glow() -> void:
	var gt := _radial_texture(
		Color(0.35, 1.0, 0.62, 0.34), Color(0.10, 0.85, 0.50, 0.0),
		0.5, Color(0.25, 0.95, 0.58, 0.14))
	_glow = _full_rect_texture(gt)


func _fade_ramp(peak: float, fade_in: float) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	g.add_point(fade_in, Color(1, 1, 1, peak))
	g.add_point(1.0 - fade_in, Color(1, 1, 1, peak))
	return g


func _tint_ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	var n := colors.size()
	g.set_color(0, colors[0])
	g.set_color(1, colors[n - 1])
	for i in range(1, n - 1):
		g.add_point(float(i) / float(n - 1), colors[i])
	return g


func _build_particles(cfg: Dictionary) -> void:
	var p := CPUParticles2D.new()
	p.local_coords = false
	p.emitting = true
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.texture = UI.soft_circle_texture()
	p.amount = cfg.amount
	p.lifetime = cfg.lifetime
	p.preprocess = cfg.preprocess
	p.direction = cfg.direction
	p.spread = cfg.spread
	p.gravity = cfg.gravity
	p.initial_velocity_min = cfg.vel.x
	p.initial_velocity_max = cfg.vel.y
	p.scale_amount_min = cfg.scale.x
	p.scale_amount_max = cfg.scale.y
	p.color_initial_ramp = _tint_ramp(cfg.tints)
	p.color_ramp = _fade_ramp(cfg.alpha, cfg.get("fade_in", 0.15))
	if cfg.get("additive", false):
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = mat
	_front.add_child(p)
	_particles = p


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_vignette.position = Vector2.ZERO
	_vignette.size = vs
	var hb := vs.y * 0.52
	_haze.position = Vector2(0.0, vs.y - hb)
	_haze.size = Vector2(vs.x, hb)
	if _glow != null:
		_glow.size = Vector2(vs.x * 0.95, vs.y * 0.48)
		_glow.position = Vector2(vs.x * 0.05, -vs.y * 0.08)
	if _particles != null:
		_particles.position = Vector2(vs.x * _rect.position.x, vs.y * _rect.position.y)
		_particles.emission_rect_extents = Vector2(vs.x * _rect.size.x, vs.y * _rect.size.y)
