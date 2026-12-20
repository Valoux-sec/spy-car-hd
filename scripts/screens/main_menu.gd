class_name MainMenu
extends Control
## Main menu screen.

var _bg: TextureRect
var _t := 0.0


func _ready() -> void:
	UI.make_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = UI.bg("res://assets/hd/menu_bg.webp")
	add_child(_bg)
	add_child(UI.overlay(Color(0.02, 0.03, 0.1, 0.36)))

	# Top-right badges
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top.offset_left = -560
	top.offset_top = 20
	top.offset_right = -36
	top.offset_bottom = 92
	top.alignment = BoxContainer.ALIGNMENT_END
	add_child(top)
	var coin_badge := UI.coin_badge()
	UI.refresh_coin_badge(coin_badge)
	top.add_child(coin_badge)
	var star_badge := UI.panel(10)
	star_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	sh.add_child(UI.icon("res://assets/ui/star.png", Vector2(40, 40)))
	sh.add_child(UI.label("%d / 36 étoiles" % GameData.total_stars(), 30, UI.COL_TEXT))
	star_badge.add_child(sh)
	top.add_child(star_badge)

	# Left column: title + buttons
	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 64
	left.offset_top = 26
	left.offset_right = 720
	left.offset_bottom = -40
	left.add_theme_constant_override("separation", 0)
	add_child(left)

	var title := UI.outlined_label("SPY CAR", 132, Color.WHITE)
	left.add_child(title)
	var accent := ColorRect.new()
	accent.color = UI.COL_ORANGE
	accent.custom_minimum_size = Vector2(170, 8)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(accent)
	var sub := UI.label("HD EDITION", 40, UI.COL_GOLD)
	left.add_child(sub)
	var tag := UI.label("ACTION  ·  POURSUITE  ·  ARCADE", 20, Color(0.92, 0.95, 0.99, 0.9))
	left.add_child(tag)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	left.add_child(spacer)

	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 10)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(menu)

	var play := UI.button("JOUER", true, Vector2(460, 86), 42, "button", "orange")
	play.pressed.connect(func() -> void: _go("levels"))
	menu.add_child(play)
	var garage := UI.button("GARAGE", false, Vector2(460, 64), 31, "button", "yellow")
	garage.pressed.connect(func() -> void: _go("garage"))
	menu.add_child(garage)
	var shop := UI.button("BOUTIQUE", false, Vector2(460, 64), 31, "button", "green")
	shop.pressed.connect(func() -> void: _go("shop"))
	menu.add_child(shop)
	var trophies := UI.button("SUCCÈS", false, Vector2(460, 64), 31, "button", "blue")
	trophies.pressed.connect(func() -> void: _go("trophies"))
	menu.add_child(trophies)
	var settings := UI.button("PARAMÈTRES", false, Vector2(460, 64), 31, "button", "slate")
	settings.pressed.connect(func() -> void: _go("settings"))
	menu.add_child(settings)

	# Footer
	var footer := HBoxContainer.new()
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 64
	footer.offset_right = -40
	footer.offset_top = -46
	footer.offset_bottom = -12
	add_child(footer)
	footer.add_child(UI.label("Remake Godot 4  ·  d'après Spy Car 1.3.8", 19, Color(0.88, 0.92, 0.97, 0.82)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(sp)
	if not OS.has_feature("mobile"):
		footer.add_child(UI.label("Entrée : jouer", 19, Color(0.88, 0.92, 0.97, 0.82)))
	UI.apply_safe_area(self)


func _go(screen: String) -> void:
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen(screen)


func _process(delta: float) -> void:
	_t += delta
	if _bg:
		var s := 1.04 + sin(_t * 0.25) * 0.012
		_bg.pivot_offset = size * 0.5
		_bg.scale = Vector2(s, s)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			Audio.play_sfx("button")
			_go("levels")
