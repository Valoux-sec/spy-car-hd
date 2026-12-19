class_name UI
extends RefCounted
## Shared visual helpers for all menus and HUD (HD dark-neon style).

const COL_CYAN := Color("22d3ee")
const COL_PINK := Color("ff2e88")
const COL_GOLD := Color("ffd23f")
const COL_RED := Color("e11d48")
const COL_GREEN := Color("34d399")
const COL_TEXT := Color("eef2ff")
const COL_MUTED := Color("93a4c8")

static var _fonts: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _circle_tex_cache: Dictionary = {}
static var _soft_tex: Texture2D = null
static var safe_insets := Vector4.ZERO
static var _safe_roots: Array[Control] = []


static func clear_cache() -> void:
	_fonts.clear()
	_tex_cache.clear()
	_circle_tex_cache.clear()
	_soft_tex = null
	_safe_roots.clear()


static func clear_safe_roots() -> void:
	_safe_roots.clear()


static func register_safe_root(root: Control) -> void:
	if root == null:
		return
	if not _safe_roots.has(root):
		_safe_roots.append(root)
	_layout_safe_root(root)


static func _layout_safe_root(root: Control) -> void:
	root.anchor_left = 0.0
	root.anchor_top = 0.0
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.offset_left = safe_insets.x
	root.offset_top = safe_insets.y
	root.offset_right = -safe_insets.z
	root.offset_bottom = -safe_insets.w


static func set_safe_insets(left: float, top: float, right: float, bottom: float) -> void:
	var new_insets := Vector4(maxf(left, 0.0), maxf(top, 0.0), maxf(right, 0.0), maxf(bottom, 0.0))
	if new_insets.is_equal_approx(safe_insets):
		return
	safe_insets = new_insets
	if _safe_roots.is_empty():
		return
	var alive: Array[Control] = []
	for root in _safe_roots:
		if is_instance_valid(root) and root.is_inside_tree():
			_layout_safe_root(root)
			alive.append(root)
	_safe_roots = alive


## Moves the screen content into a safe-area root. Backgrounds and dim overlays (tagged
## "fullbleed") stay edge to edge; HUD and buttons stay clear of notches and rounded corners.
static func apply_safe_area(screen: Control) -> void:
	if screen == null:
		return
	var safe := Control.new()
	safe.name = "SafeRoot"
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(safe)
	var move: Array[Node] = []
	for c in screen.get_children():
		if c == safe:
			continue
		if c is CanvasItem and c.has_meta("fullbleed"):
			continue
		move.append(c)
	for c in move:
		c.reparent(safe, false)
	register_safe_root(safe)


static func soft_circle_texture() -> Texture2D:
	if _soft_tex != null:
		return _soft_tex
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size * 0.5, size * 0.5)
	for y in range(size):
		for x in range(size):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c) / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_soft_tex = ImageTexture.create_from_image(img)
	return _soft_tex


## Crisp antialiased disc used for slider grabbers and other round UI accents.
static func circle_texture(fill: Color, border: Color, size: int = 28) -> Texture2D:
	var key := "%s_%s_%d" % [fill.to_html(), border.to_html(), size]
	if _circle_tex_cache.has(key):
		return _circle_tex_cache[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2((size - 1) * 0.5, (size - 1) * 0.5)
	var r := size * 0.5 - 1.0
	for y in range(size):
		for x in range(size):
			var d := Vector2(x, y).distance_to(c)
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			if a <= 0.0:
				continue
			var col := fill
			if border.a > 0.0 and d > r - 3.0:
				col = fill.lerp(border, clampf(d - (r - 3.0) + 0.5, 0.0, 1.0))
			col.a = clampf(col.a * a, 0.0, 1.0)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_circle_tex_cache[key] = tex
	return tex


## Neon track + cyan fill + round grabber, matching the rest of the UI.
static func style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.03, 0.05, 0.12, 0.95)
	track.border_color = Color(1, 1, 1, 0.16)
	track.set_border_width_all(1)
	track.set_corner_radius_all(5)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_CYAN
	fill.set_corner_radius_all(5)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	var fill_hi := fill.duplicate() as StyleBoxFlat
	fill_hi.bg_color = Color("67e8f9")
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	s.add_theme_icon_override("grabber", circle_texture(Color("22d3ee"), Color("eef2ff"), 26))
	s.add_theme_icon_override("grabber_highlight", circle_texture(Color("67e8f9"), Color.WHITE, 28))
	s.add_theme_icon_override("grabber_disabled", circle_texture(Color(0.4, 0.45, 0.55), Color(0.7, 0.75, 0.85), 26))


static func font(weight: int = 700, italic: bool = false) -> Font:
	var key := "%d_%s" % [weight, italic]
	if _fonts.has(key):
		return _fonts[key]
	var base: FontFile = load("res://assets/fonts/RobotoCondensed-Bold.ttf")
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {"wght": weight}
	if italic:
		fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.17, 1), Vector2.ZERO)
	_fonts[key] = fv
	return fv


static func tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			t = res
	else:
		push_warning("Texture manquante : %s" % path)
	_tex_cache[path] = t
	return t


static func label(text: String, size: int = 24, color: Color = COL_TEXT, weight: int = 700, italic: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight, italic))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func outlined_label(text: String, size: int, color: Color, outline: Color = Color(0.02, 0.02, 0.08, 0.95), outline_size: int = 8, italic: bool = true) -> Label:
	var l := label(text, size, color, 800, italic)
	l.add_theme_color_override("font_outline_color", outline)
	l.add_theme_constant_override("outline_size", outline_size)
	return l


static func _stylebox(bg: Color, border: Color, radius: int = 16, border_w: int = 2, shadow: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	if shadow:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 4)
	return sb


static func apply_button_style(b: Button, primary: bool) -> void:
	if primary:
		b.add_theme_stylebox_override("normal", _stylebox(Color("e11d48"), Color("ff8fa3"), 20, 3))
		b.add_theme_stylebox_override("hover", _stylebox(Color("f43f5e"), Color("ffd1da"), 20, 3))
		b.add_theme_stylebox_override("pressed", _stylebox(Color("be123c"), Color("ff8fa3"), 20, 3, false))
		b.add_theme_stylebox_override("disabled", _stylebox(Color(0.25, 0.22, 0.3, 0.8), Color(0.4, 0.4, 0.5, 0.5), 20, 3, false))
	else:
		b.add_theme_stylebox_override("normal", _stylebox(Color(0.07, 0.11, 0.25, 0.92), Color(0.13, 0.83, 0.93, 0.55), 20, 3))
		b.add_theme_stylebox_override("hover", _stylebox(Color(0.1, 0.17, 0.36, 0.98), Color(0.13, 0.83, 0.93, 1.0), 20, 3))
		b.add_theme_stylebox_override("pressed", _stylebox(Color(0.05, 0.08, 0.18, 0.98), Color(0.13, 0.83, 0.93, 0.8), 20, 3, false))
		b.add_theme_stylebox_override("disabled", _stylebox(Color(0.08, 0.1, 0.18, 0.7), Color(0.3, 0.36, 0.5, 0.4), 20, 3, false))


static func button(text: String, primary: bool = false, min_size: Vector2 = Vector2(340, 70), font_size: int = 31, sound: String = "button") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font(800, true))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1, 0.85))
	b.add_theme_color_override("font_disabled_color", Color(0.62, 0.68, 0.8, 0.7))
	apply_button_style(b, primary)
	if sound != "":
		b.pressed.connect(func() -> void: Audio.play_sfx(sound))
	return b


static func panel(bg: Color = Color(0.06, 0.09, 0.2, 0.9), border: Color = Color(0.13, 0.83, 0.93, 0.3), radius: int = 18, pad: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _stylebox(bg, border, radius, 2)
	sb.set_content_margin_all(pad)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func bg(path: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_meta("fullbleed", true)
	return t


static func overlay(color: Color = Color(0.02, 0.03, 0.09, 0.55)) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("fullbleed", true)
	return c


static func icon(path: String, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func hsep(color: Color = Color(1, 1, 1, 0.12), height: int = 2) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func format_number(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = " " + out
	return ("-" if n < 0 else "") + out


static func coin_badge() -> PanelContainer:
	var p := panel(Color(0.04, 0.06, 0.15, 0.88), Color(1.0, 0.82, 0.25, 0.55), 24, 10)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := icon("res://assets/ui/coin.png", Vector2(40, 40))
	var lbl := label("0", 32, COL_GOLD, 800)
	lbl.name = "Amount"
	h.add_child(ic)
	h.add_child(lbl)
	p.add_child(h)
	p.set_meta("amount_label", lbl)
	return p


static func refresh_coin_badge(badge: Control) -> void:
	var lbl: Label = badge.get_meta("amount_label")
	lbl.text = format_number(int(GameData.data.coins))


static func stars_row(count: int, star_size: float = 40.0, total: int = 3) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(total):
		var s := icon("res://assets/ui/star.png", Vector2(star_size, star_size))
		if i >= count:
			s.modulate = Color(0.36, 0.41, 0.58, 0.9)
		h.add_child(s)
	return h


static func stat_bar(value: float, max_value: float, color: Color, bar_size: Vector2 = Vector2(240, 16)) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0
	pb.max_value = max_value
	pb.value = value
	pb.show_percentage = false
	pb.custom_minimum_size = bar_size
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.03, 0.05, 0.12, 0.9)
	bg_sb.set_corner_radius_all(int(bar_size.y / 2.0))
	bg_sb.border_color = Color(1, 1, 1, 0.12)
	bg_sb.set_border_width_all(1)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = color
	fill_sb.set_corner_radius_all(int(bar_size.y / 2.0))
	pb.add_theme_stylebox_override("background", bg_sb)
	pb.add_theme_stylebox_override("fill", fill_sb)
	return pb


static func back_button(callback: Callable) -> Button:
	var b := button("←  RETOUR", false, Vector2(214, 64), 28)
	b.pressed.connect(callback)
	return b


static func make_full_rect(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0
