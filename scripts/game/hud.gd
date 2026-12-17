class_name GameHUD
extends CanvasLayer
## In-game HUD: bars, progress, touch controls, pause / win / lose overlays.

signal pause_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal next_pressed
signal garage_pressed

var touch := {"gas": false, "brake": false, "jump": false, "nitro": false, "rotate": false, "rocket_pressed": false}

var _hp_bar: ProgressBar
var _hp_label: Label
var _nitro_bar: ProgressBar
var _nitro_label: Label
var _progress_bar: ProgressBar
var _progress_label: Label
var _cash_label: Label
var _rocket_label: Label
var _level_label: Label
var _loc_label: Label
var _pause_overlay: Control
var _win_overlay: Control
var _lose_overlay: Control
var _flash: ColorRect
var _win_title: Label
var _win_stars: HBoxContainer
var _win_score: Label
var _win_breakdown: Label
var _win_coins: Label
var _win_trophies: Label
var _win_next_btn: Button
var _lose_coins: Label
var _hp_fill_green: StyleBoxFlat
var _hp_fill_gold: StyleBoxFlat
var _hp_fill_red: StyleBoxFlat
var _hp_state := 0
var _touch_only := false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_touch_only = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Safe-area root: HUD bars and touch buttons stay clear of notches and rounded corners.
	var safe := Control.new()
	safe.name = "SafeRoot"
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(safe)
	UI.register_safe_root(safe)

	_hp_fill_green = _fill_style(UI.COL_GREEN)
	_hp_fill_gold = _fill_style(UI.COL_GOLD)
	_hp_fill_red = _fill_style(UI.COL_RED)

	# Top-left: mission + health + nitro
	var tl := UI.panel(Color(0.04, 0.06, 0.15, 0.82), Color(0.13, 0.83, 0.93, 0.3), 18, 12)
	tl.position = Vector2(14, 12)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(tl)
	var tlv := VBoxContainer.new()
	tlv.add_theme_constant_override("separation", 5)
	tlv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(tlv)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tlv.add_child(head)
	_level_label = UI.label("MISSION 01", 27, Color.WHITE, 800, true)
	head.add_child(_level_label)
	_loc_label = UI.label("NÉONS CITY", 18, UI.COL_CYAN, 700, true)
	_loc_label.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_loc_label)
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tlv.add_child(hp_row)
	var hp_cap := UI.label("PV", 19, UI.COL_MUTED, 700)
	hp_cap.custom_minimum_size = Vector2(58, 0)
	hp_row.add_child(hp_cap)
	_hp_bar = _make_bar(UI.COL_GREEN, Vector2(250, 22))
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(_hp_bar)
	_hp_label = UI.label("100", 21, Color.WHITE, 800)
	_hp_label.custom_minimum_size = Vector2(54, 0)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_row.add_child(_hp_label)
	var ni_row := HBoxContainer.new()
	ni_row.add_theme_constant_override("separation", 8)
	ni_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tlv.add_child(ni_row)
	var ni_cap := UI.label("NITRO", 19, UI.COL_MUTED, 700)
	ni_cap.custom_minimum_size = Vector2(58, 0)
	ni_row.add_child(ni_cap)
	_nitro_bar = _make_bar(UI.COL_CYAN, Vector2(250, 15))
	_nitro_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ni_row.add_child(_nitro_bar)
	_nitro_label = UI.label("100", 19, UI.COL_CYAN, 800)
	_nitro_label.custom_minimum_size = Vector2(54, 0)
	_nitro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ni_row.add_child(_nitro_label)

	# Top-center: progress
	var tc := UI.panel(Color(0.04, 0.06, 0.15, 0.82), Color(1.0, 0.82, 0.25, 0.35), 18, 10)
	tc.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tc.offset_left = -232
	tc.offset_top = 12
	tc.offset_right = 232
	tc.offset_bottom = 84
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(tc)
	var tch := HBoxContainer.new()
	tch.add_theme_constant_override("separation", 12)
	tch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc.add_child(tch)
	tch.add_child(UI.icon("res://assets/ui/flag_goal.png", Vector2(44, 44)))
	_progress_bar = _make_bar(UI.COL_GOLD, Vector2(240, 20))
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tch.add_child(_progress_bar)
	_progress_label = UI.label("0%", 26, UI.COL_GOLD, 800)
	_progress_label.custom_minimum_size = Vector2(66, 0)
	_progress_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tch.add_child(_progress_label)

	# Top-right: cash, rockets, pause
	var tr := HBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -420
	tr.offset_top = 12
	tr.offset_right = -14
	tr.offset_bottom = 82
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.add_theme_constant_override("separation", 10)
	safe.add_child(tr)
	var cash_panel := UI.panel(Color(0.04, 0.06, 0.15, 0.82), Color(1.0, 0.82, 0.25, 0.45), 18, 10)
	cash_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch.add_child(UI.icon("res://assets/ui/coin.png", Vector2(34, 34)))
	_cash_label = UI.label("0", 28, UI.COL_GOLD, 800)
	_cash_label.custom_minimum_size = Vector2(72, 0)
	ch.add_child(_cash_label)
	cash_panel.add_child(ch)
	tr.add_child(cash_panel)
	var rocket_panel := UI.panel(Color(0.04, 0.06, 0.15, 0.82), Color(0.13, 0.83, 0.93, 0.4), 18, 10)
	rocket_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 6)
	rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rh.add_child(UI.icon("res://assets/ui/rocket.png", Vector2(36, 36)))
	_rocket_label = UI.label("x1", 28, Color.WHITE, 800)
	rh.add_child(_rocket_label)
	rocket_panel.add_child(rh)
	tr.add_child(rocket_panel)
	var pause_btn := Button.new()
	pause_btn.icon = UI.tex("res://assets/ui/pause_glyph.png")
	pause_btn.expand_icon = true
	pause_btn.custom_minimum_size = Vector2(68, 68)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pause_btn.add_theme_stylebox_override("normal", UI._stylebox(Color(0.04, 0.06, 0.15, 0.82), Color(0.13, 0.83, 0.93, 0.45), 18, 3, false))
	pause_btn.add_theme_stylebox_override("hover", UI._stylebox(Color(0.1, 0.16, 0.34, 0.95), Color(0.13, 0.83, 0.93, 1.0), 18, 3, false))
	pause_btn.add_theme_stylebox_override("pressed", UI._stylebox(Color(0.05, 0.08, 0.18, 0.95), Color(0.13, 0.83, 0.93, 0.8), 18, 3, false))
	pause_btn.pressed.connect(func() -> void:
		Audio.play_sfx("button")
		pause_pressed.emit()
	)
	tr.add_child(pause_btn)

	# Touch controls
	var brake_btn := _make_touch_btn("FREIN", "A / ←", Control.PRESET_BOTTOM_LEFT, 22, -154, 154, -22)
	brake_btn.button_down.connect(func() -> void: touch["brake"] = true)
	brake_btn.button_up.connect(func() -> void: touch["brake"] = false)
	safe.add_child(brake_btn)
	var jump_btn := _make_touch_btn("SAUT", "Espace", Control.PRESET_BOTTOM_LEFT, 170, -252, 284, -138)
	jump_btn.button_down.connect(func() -> void: touch["jump"] = true)
	jump_btn.button_up.connect(func() -> void: touch["jump"] = false)
	safe.add_child(jump_btn)
	var pitch_btn := _make_touch_btn("CABRER", "R", Control.PRESET_BOTTOM_LEFT, 22, -298, 154, -166)
	pitch_btn.button_down.connect(func() -> void: touch["rotate"] = true)
	pitch_btn.button_up.connect(func() -> void: touch["rotate"] = false)
	safe.add_child(pitch_btn)
	var gas_btn := _make_touch_btn("GAZ", "D / →", Control.PRESET_BOTTOM_RIGHT, -154, -154, -22, -22)
	gas_btn.button_down.connect(func() -> void: touch["gas"] = true)
	gas_btn.button_up.connect(func() -> void: touch["gas"] = false)
	safe.add_child(gas_btn)
	var nitro_btn := _make_touch_btn("NITRO", "Maj", Control.PRESET_BOTTOM_RIGHT, -292, -154, -176, -38)
	nitro_btn.button_down.connect(func() -> void: touch["nitro"] = true)
	nitro_btn.button_up.connect(func() -> void: touch["nitro"] = false)
	safe.add_child(nitro_btn)
	var rocket_btn := _make_touch_btn("ROCK.", "E", Control.PRESET_BOTTOM_RIGHT, -154, -282, -36, -164)
	rocket_btn.button_down.connect(func() -> void: touch["rocket_pressed"] = true)
	safe.add_child(rocket_btn)

	# Damage flash
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.1, 0.15, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	_build_pause_overlay(root)
	_build_win_overlay(root)
	_build_lose_overlay(root)


func _fill_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(6)
	return sb


func _make_bar(color: Color, bar_size: Vector2) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = 100.0
	pb.show_percentage = false
	pb.custom_minimum_size = bar_size
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.04, 0.1, 0.92)
	bg.set_corner_radius_all(int(bar_size.y / 2.0))
	bg.border_color = Color(1, 1, 1, 0.18)
	bg.set_border_width_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(int(bar_size.y / 2.0))
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	return pb


func _make_touch_btn(text: String, hint: String, preset: int, left: float, top: float, right: float, bottom: float) -> Button:
	var touch_only := _touch_only
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.keep_pressed_outside = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UI.font(800, true))
	b.add_theme_font_size_override("font_size", 29 if touch_only else 24)
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.94))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", UI.COL_CYAN)
	b.add_theme_stylebox_override("normal", UI._stylebox(Color(0.05, 0.08, 0.18, 0.55), Color(0.13, 0.83, 0.93, 0.5), 26, 3, false))
	b.add_theme_stylebox_override("hover", UI._stylebox(Color(0.08, 0.13, 0.28, 0.72), Color(0.13, 0.83, 0.93, 0.9), 26, 3, false))
	b.add_theme_stylebox_override("pressed", UI._stylebox(Color(0.1, 0.2, 0.35, 0.88), Color(1, 1, 1, 0.9), 26, 3, false))
	b.set_anchors_preset(preset)
	b.offset_left = left
	b.offset_top = top
	b.offset_right = right
	b.offset_bottom = bottom
	if not touch_only:
		var h := UI.label(hint, 15, Color(0.85, 0.9, 1, 0.75), 600)
		h.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		h.offset_top = -30
		h.offset_bottom = -10
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(h)
	return b


func _build_pause_overlay(root: Control) -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.visible = false
	root.add_child(_pause_overlay)
	_pause_overlay.add_child(UI.overlay(Color(0.02, 0.03, 0.09, 0.74)))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)
	var panel := UI.panel(Color(0.05, 0.08, 0.18, 0.97), Color(0.13, 0.83, 0.93, 0.5), 24, 28)
	panel.custom_minimum_size = Vector2(540, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var title := UI.outlined_label("PAUSE", 64, Color.WHITE, Color(0.02, 0.02, 0.08, 0.95), 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(UI.hsep())
	var resume := UI.button("REPRENDRE", true, Vector2(0, 72), 33)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	v.add_child(resume)
	var restart := UI.button("RECOMMENCER", false, Vector2(0, 64), 28)
	restart.pressed.connect(func() -> void: restart_pressed.emit())
	v.add_child(restart)
	var garage := UI.button("GARAGE", false, Vector2(0, 64), 28)
	garage.pressed.connect(func() -> void: garage_pressed.emit())
	v.add_child(garage)
	var menu := UI.button("MENU PRINCIPAL", false, Vector2(0, 64), 28)
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	v.add_child(menu)


func _build_win_overlay(root: Control) -> void:
	_win_overlay = Control.new()
	_win_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_win_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_win_overlay.visible = false
	root.add_child(_win_overlay)
	_win_overlay.add_child(UI.overlay(Color(0.02, 0.03, 0.09, 0.78)))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_win_overlay.add_child(center)
	var panel := UI.panel(Color(0.05, 0.08, 0.18, 0.97), Color(1.0, 0.82, 0.25, 0.6), 24, 28)
	panel.custom_minimum_size = Vector2(780, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	_win_title = UI.outlined_label("MISSION ACCOMPLIE", 54, UI.COL_GOLD, Color(0.02, 0.02, 0.08, 0.95), 10)
	_win_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_win_title)
	_win_stars = HBoxContainer.new()
	_win_stars.alignment = BoxContainer.ALIGNMENT_CENTER
	_win_stars.add_theme_constant_override("separation", 12)
	v.add_child(_win_stars)
	_win_score = UI.label("SCORE 0", 35, Color.WHITE, 800, true)
	_win_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_win_score)
	_win_breakdown = UI.label("", 20, UI.COL_MUTED, 500)
	_win_breakdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_win_breakdown)
	_win_coins = UI.label("+ 0 pièces", 33, UI.COL_GOLD, 800, true)
	_win_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_win_coins)
	_win_trophies = UI.label("", 20, UI.COL_CYAN, 700)
	_win_trophies.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_trophies.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_win_trophies)
	v.add_child(UI.hsep())
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	v.add_child(btns)
	_win_next_btn = UI.button("MISSION SUIVANTE", true, Vector2(296, 68), 26)
	_win_next_btn.pressed.connect(func() -> void: next_pressed.emit())
	btns.add_child(_win_next_btn)
	var replay := UI.button("REJOUER", false, Vector2(178, 68), 25)
	replay.pressed.connect(func() -> void: restart_pressed.emit())
	btns.add_child(replay)
	var menu := UI.button("MENU", false, Vector2(152, 68), 25)
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	btns.add_child(menu)


func _build_lose_overlay(root: Control) -> void:
	_lose_overlay = Control.new()
	_lose_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lose_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_lose_overlay.visible = false
	root.add_child(_lose_overlay)
	_lose_overlay.add_child(UI.overlay(Color(0.05, 0.01, 0.03, 0.78)))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lose_overlay.add_child(center)
	var panel := UI.panel(Color(0.08, 0.05, 0.12, 0.97), Color(0.88, 0.11, 0.28, 0.6), 24, 28)
	panel.custom_minimum_size = Vector2(690, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var title := UI.outlined_label("VÉHICULE DÉTRUIT", 56, Color(1.0, 0.35, 0.42), Color(0.02, 0.02, 0.08, 0.95), 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	_lose_coins = UI.label("", 24, UI.COL_GOLD, 700)
	_lose_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_lose_coins)
	v.add_child(UI.hsep())
	var retry := UI.button("RÉESSAYER", true, Vector2(0, 72), 33)
	retry.pressed.connect(func() -> void: restart_pressed.emit())
	v.add_child(retry)
	var garage := UI.button("GARAGE", false, Vector2(0, 64), 28)
	garage.pressed.connect(func() -> void: garage_pressed.emit())
	v.add_child(garage)
	var menu := UI.button("MENU PRINCIPAL", false, Vector2(0, 64), 28)
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	v.add_child(menu)


func setup(level_id: int, location_name: String, max_hp: float, max_nitro: float, rockets: int, is_race: bool) -> void:
	_level_label.text = "MISSION %02d" % level_id
	_loc_label.text = location_name.to_upper()
	_hp_bar.max_value = max_hp
	_hp_bar.value = max_hp
	_hp_label.text = str(int(max_hp))
	_nitro_bar.max_value = max_nitro
	_nitro_bar.value = max_nitro
	_nitro_label.text = str(int(max_nitro))
	_rocket_label.text = "x%d" % rockets
	_cash_label.text = "0"
	_progress_bar.value = 0.0
	_progress_label.text = "0%"
	_win_next_btn.visible = level_id < 12
	if is_race:
		_win_title.text = "COURSE TERMINÉE"


func set_health(hp: float, max_hp: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_label.text = str(int(ceil(hp)))
	var ratio := hp / maxf(max_hp, 1.0)
	var state := 0 if ratio > 0.5 else (1 if ratio > 0.25 else 2)
	if state != _hp_state:
		_hp_state = state
		_hp_bar.add_theme_stylebox_override("fill", _hp_fill_green if state == 0 else (_hp_fill_gold if state == 1 else _hp_fill_red))


func set_nitro(n: float, max_n: float) -> void:
	_nitro_bar.max_value = max_n
	_nitro_bar.value = n
	_nitro_label.text = str(int(n))


func set_rockets(n: int) -> void:
	_rocket_label.text = "x%d" % n


func set_cash(n: int) -> void:
	_cash_label.text = UI.format_number(n)


func set_progress(ratio: float) -> void:
	var r := clampf(ratio, 0.0, 1.0)
	_progress_bar.value = r * _progress_bar.max_value
	_progress_label.text = "%d%%" % int(r * 100.0)


func flash_damage() -> void:
	_flash.color.a = 0.28
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.35)


func show_pause(v: bool) -> void:
	_pause_overlay.visible = v


func show_win(data: Dictionary) -> void:
	_win_title.text = str(data.get("title", "MISSION ACCOMPLIE"))
	_win_score.text = "SCORE  %s" % UI.format_number(int(data.get("score", 0)))
	_win_breakdown.text = str(data.get("breakdown", ""))
	_win_coins.text = "+ %s pièces" % UI.format_number(int(data.get("coins", 0)))
	var trophies: Array = data.get("trophies", [])
	_win_trophies.text = ("Succès débloqué : " + ", ".join(trophies)) if trophies.size() > 0 else ""
	_win_next_btn.visible = int(data.get("level", 1)) < 12
	for c in _win_stars.get_children():
		c.queue_free()
	var stars := int(data.get("stars", 1))
	for i in range(3):
		var s := UI.icon("res://assets/ui/star.png", Vector2(92, 92))
		if i >= stars:
			s.modulate = Color(0.25, 0.28, 0.4, 0.8)
		_win_stars.add_child(s)
		s.pivot_offset = Vector2(46, 46)
		s.scale = Vector2.ZERO
		var tw := create_tween()
		tw.tween_interval(0.12 + i * 0.16)
		tw.tween_property(s, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_win_overlay.visible = true
	_win_overlay.modulate.a = 0.0
	var tw2 := create_tween()
	tw2.tween_property(_win_overlay, "modulate:a", 1.0, 0.25)


func show_lose(data: Dictionary) -> void:
	_lose_coins.text = "Argent conservé : +%s pièces (25%%)" % UI.format_number(int(data.get("kept", 0)))
	_lose_overlay.visible = true
	_lose_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_lose_overlay, "modulate:a", 1.0, 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _pause_overlay.visible:
			resume_pressed.emit()
