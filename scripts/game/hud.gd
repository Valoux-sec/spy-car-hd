class_name GameHUD
extends CanvasLayer
## In-game HUD: bars, progress, touch controls, pause / win / lose overlays.

signal pause_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal next_pressed
signal garage_pressed

const KEY_HINT := "GAZ : D / → / W / ↑ (en l'air : salto arrière)   •   FREIN : A / ← / S / ↓ (en l'air : salto avant)\nFREIN au sol : freiner puis reculer   •   Espace : saut   •   Maj : turbo   •   E : roquette"
const PAUSE_KEYS := "GAZ : D / → / W / ↑ (en l'air : salto arrière)  •  FREIN : A / ← / S / ↓ (frein puis recul ; en l'air : salto avant)  •  Espace saut  •  Maj turbo  •  E roquette"
const PAUSE_TOUCH := "GAZ : accélérer ; en l'air, salto arrière  •  FREIN : freiner puis reculer ; en l'air, salto avant  •  SAUT : bouton au-dessus de GAZ  •  TURBO : bouton au centre  •  ROQUETTE : bouton au-dessus de FREIN"

var touch := {"gas": false, "brake": false, "jump": false, "turbo": false, "rocket_pressed": false}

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
var _win_hint: Label
var _win_coins: Label
var _win_unlock: Label
var _win_trophies: Label
var _win_next_btn: Button
var _lose_coins: Label
var _hp_fill_green: StyleBoxFlat
var _hp_fill_gold: StyleBoxFlat
var _hp_fill_red: StyleBoxFlat
var _hp_state := 0
var _touch_only := false
var _flash_tween: Tween
var _last_hp_text := ""
var _last_nitro_text := ""
var _last_rockets_text := ""
var _last_cash_text := ""
var _last_progress_pct := -1
var _last_progress_value := -1.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_touch_only = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	# Debug/capture flag: force the touch HUD on desktop (store screenshots, probes).
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--touchui"):
		_touch_only = true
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

	# Top-left: mission + health + nitro (compact so the three top panels never overlap at 16:9)
	var tl := UI.panel(Color(0.04, 0.06, 0.15, 0.82), Color(0.13, 0.83, 0.93, 0.3), 18, 14)
	tl.position = Vector2(14, 12)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(tl)
	var tlv := VBoxContainer.new()
	tlv.add_theme_constant_override("separation", 4)
	tlv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(tlv)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tlv.add_child(head)
	_level_label = UI.label("MISSION 01", 26, Color.WHITE, 800, true)
	head.add_child(_level_label)
	_loc_label = UI.label("NÉONS CITY", 17, UI.COL_CYAN, 700, true)
	_loc_label.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_loc_label)
	tlv.add_child(UI.hsep(Color(0.13, 0.83, 0.93, 0.22), 1))
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 6)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tlv.add_child(hp_row)
	var hp_cap := UI.label("PV", 18, UI.COL_MUTED, 700)
	hp_cap.custom_minimum_size = Vector2(46, 0)
	hp_row.add_child(hp_cap)
	_hp_bar = _make_bar(UI.COL_GREEN, Vector2(200, 22))
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(_hp_bar)
	_hp_label = UI.label("100", 20, Color.WHITE, 800)
	_hp_label.custom_minimum_size = Vector2(44, 0)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_row.add_child(_hp_label)
	var ni_row := HBoxContainer.new()
	ni_row.add_theme_constant_override("separation", 6)
	ni_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tlv.add_child(ni_row)
	var ni_cap := UI.label("NITRO", 18, UI.COL_MUTED, 700)
	ni_cap.custom_minimum_size = Vector2(46, 0)
	ni_row.add_child(ni_cap)
	_nitro_bar = _make_bar(UI.COL_CYAN, Vector2(200, 14))
	_nitro_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ni_row.add_child(_nitro_bar)
	_nitro_label = UI.label("100", 18, UI.COL_CYAN, 800)
	_nitro_label.custom_minimum_size = Vector2(44, 0)
	_nitro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ni_row.add_child(_nitro_label)

	# Top-center: progress
	var tc := UI.panel(Color(0.04, 0.06, 0.15, 0.82), Color(1.0, 0.82, 0.25, 0.35), 18, 10)
	tc.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tc.offset_left = -205
	tc.offset_top = 12
	tc.offset_right = 205
	tc.offset_bottom = 84
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(tc)
	var tch := HBoxContainer.new()
	tch.add_theme_constant_override("separation", 10)
	tch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc.add_child(tch)
	tch.add_child(UI.icon("res://assets/ui/flag_goal.png", Vector2(40, 40)))
	_progress_bar = _make_bar(UI.COL_GOLD, Vector2(200, 20))
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tch.add_child(_progress_bar)
	_progress_label = UI.label("0%", 24, UI.COL_GOLD, 800)
	_progress_label.custom_minimum_size = Vector2(58, 0)
	_progress_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tch.add_child(_progress_label)

	# Top-right: cash, rockets, pause
	var tr := HBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -360
	tr.offset_top = 12
	tr.offset_right = -14
	tr.offset_bottom = 76
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.add_theme_constant_override("separation", 8)
	safe.add_child(tr)
	var cash_panel := UI.panel(Color(0.04, 0.06, 0.15, 0.82), Color(1.0, 0.82, 0.25, 0.45), 18, 8)
	cash_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 6)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch.add_child(UI.icon("res://assets/ui/coin.png", Vector2(32, 32)))
	_cash_label = UI.label("0", 26, UI.COL_GOLD, 800)
	_cash_label.custom_minimum_size = Vector2(64, 0)
	ch.add_child(_cash_label)
	cash_panel.add_child(ch)
	tr.add_child(cash_panel)
	var rocket_panel := UI.panel(Color(0.04, 0.06, 0.15, 0.82), Color(0.13, 0.83, 0.93, 0.4), 18, 8)
	rocket_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 6)
	rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rh.add_child(UI.icon("res://assets/ui/rocket.png", Vector2(34, 34)))
	_rocket_label = UI.label("x1", 26, Color.WHITE, 800)
	rh.add_child(_rocket_label)
	rocket_panel.add_child(rh)
	tr.add_child(rocket_panel)
	var pause_btn := Button.new()
	pause_btn.icon = UI.tex("res://assets/ui/pause_glyph.png")
	pause_btn.expand_icon = true
	pause_btn.custom_minimum_size = Vector2(64, 64)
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

	# Controls: touch buttons only on touch screens. On desktop the keyboard drives the
	# car and a single compact hint line replaces the touch boxes so the view stays clear.
	if _touch_only:
		# Touch controls, Hill Climb Racing: two big pedals in the bottom corners drive and
		# rotate the car. Right thumb: GAZ (accelerates; in the air it flips the car backward
		# for a backflip) with the small SAUT button just above. Left thumb: FREIN (brakes,
		# then reverses; in the air it flips the car forward for a frontflip) with the small
		# ROQUETTE button just above. A small TURBO button centered between the pedals
		# fires the nitro; the two pedals together simply cancel out.
		var brake_btn := _make_touch_btn("FREIN", Control.PRESET_BOTTOM_LEFT, 22, -212, 312, -22, Color("ff5a76"), 38, "RECUL  •  SALTO AVANT")
		brake_btn.button_down.connect(func() -> void: touch["brake"] = true)
		brake_btn.button_up.connect(func() -> void: touch["brake"] = false)
		safe.add_child(brake_btn)
		var rocket_btn := _make_touch_btn("ROQUETTE", Control.PRESET_BOTTOM_LEFT, 22, -308, 212, -224, Color("ff2e88"), 23, "", 22)
		rocket_btn.button_down.connect(func() -> void: touch["rocket_pressed"] = true)
		safe.add_child(rocket_btn)
		var gas_btn := _make_touch_btn("GAZ", Control.PRESET_BOTTOM_RIGHT, -312, -212, -22, -22, Color("4ade80"), 42, "SALTO ARRIÈRE EN L'AIR")
		gas_btn.button_down.connect(func() -> void: touch["gas"] = true)
		gas_btn.button_up.connect(func() -> void: touch["gas"] = false)
		safe.add_child(gas_btn)
		var jump_btn := _make_touch_btn("SAUT", Control.PRESET_BOTTOM_RIGHT, -212, -308, -22, -224, Color("ffd23f"), 23, "", 22)
		jump_btn.button_down.connect(func() -> void: touch["jump"] = true)
		jump_btn.button_up.connect(func() -> void: touch["jump"] = false)
		safe.add_child(jump_btn)
		var turbo_btn := _make_touch_btn("TURBO", Control.PRESET_CENTER_BOTTOM, -95, -106, 95, -22, Color("22d3ee"), 24, "", 22)
		turbo_btn.button_down.connect(func() -> void: touch["turbo"] = true)
		turbo_btn.button_up.connect(func() -> void: touch["turbo"] = false)
		safe.add_child(turbo_btn)
	else:
		var hint_panel := UI.panel(Color(0.04, 0.06, 0.15, 0.62), Color(0.13, 0.83, 0.93, 0.22), 18, 8)
		hint_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		hint_panel.offset_left = -520
		hint_panel.offset_right = 520
		hint_panel.offset_top = -82
		hint_panel.offset_bottom = -12
		hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hint_lbl := UI.label(KEY_HINT, 18, Color(0.86, 0.91, 1.0, 0.88), 600)
		hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint_panel.add_child(hint_lbl)
		safe.add_child(hint_panel)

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
	sb.shadow_color = Color(color.r, color.g, color.b, 0.35)
	sb.shadow_size = 4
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
	bg.border_color = Color(1, 1, 1, 0.22)
	bg.set_border_width_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(int(bar_size.y / 2.0))
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	return pb


func _make_touch_btn(text: String, preset: int, left: float, top: float, right: float, bottom: float, accent: Color, font_size: int, touch_hint: String = "", radius: int = 32) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.keep_pressed_outside = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UI.font(800, true))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.96))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	var hover_bg := Color(0.08 + accent.r * 0.08, 0.11 + accent.g * 0.08, 0.24 + accent.b * 0.08, 0.8)
	var pressed_bg := Color(0.04 + accent.r * 0.32, 0.06 + accent.g * 0.32, 0.12 + accent.b * 0.32, 0.92)
	# Thicker top border = colour accent without an extra draw call.
	var sb_normal := UI._stylebox(Color(0.05, 0.08, 0.18, 0.62), Color(accent.r, accent.g, accent.b, 0.62), radius, 3, false)
	sb_normal.border_width_top = 6
	var sb_hover := UI._stylebox(hover_bg, Color(accent.r, accent.g, accent.b, 1.0), radius, 3, false)
	sb_hover.border_width_top = 6
	var sb_pressed := UI._stylebox(pressed_bg, Color(1, 1, 1, 0.92), radius, 3, false)
	sb_pressed.border_width_top = 6
	b.add_theme_stylebox_override("normal", sb_normal)
	b.add_theme_stylebox_override("hover", sb_hover)
	b.add_theme_stylebox_override("pressed", sb_pressed)
	b.set_anchors_preset(preset)
	b.offset_left = left
	b.offset_top = top
	b.offset_right = right
	b.offset_bottom = bottom
	if touch_hint != "":
		var hint_col := Color(lerpf(1.0, accent.r, 0.35), lerpf(1.0, accent.g, 0.35), lerpf(1.0, accent.b, 0.35), 0.85)
		var th := UI.label(touch_hint, 16, hint_col, 700)
		th.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		th.offset_top = -40
		th.offset_bottom = -14
		th.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		th.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(th)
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
	panel.custom_minimum_size = Vector2(640, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var title := UI.outlined_label("PAUSE", 64, Color.WHITE, Color(0.02, 0.02, 0.08, 0.95), 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(UI.hsep())
	var controls_lbl := UI.label(PAUSE_TOUCH if _touch_only else PAUSE_KEYS, 17, UI.COL_MUTED, 600)
	controls_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(controls_lbl)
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
	_win_hint = UI.label("", 21, Color(1.0, 0.86, 0.45), 700)
	_win_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_win_hint)
	_win_coins = UI.label("+ 0 pièces", 33, UI.COL_GOLD, 800, true)
	_win_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_win_coins)
	_win_unlock = UI.label("", 24, UI.COL_GREEN, 800)
	_win_unlock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_unlock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_win_unlock)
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
	_last_hp_text = ""
	_last_nitro_text = ""
	_last_rockets_text = ""
	_last_cash_text = ""
	_last_progress_pct = -1
	_last_progress_value = -1.0
	_hp_state = -1
	set_health(max_hp, max_hp)
	set_nitro(max_nitro, max_nitro)
	set_rockets(rockets)
	set_cash(0)
	set_progress(0.0)
	_win_next_btn.visible = level_id < 12
	_win_title.text = "COURSE TERMINÉE" if is_race else "MISSION ACCOMPLIE"


func set_health(hp: float, max_hp: float) -> void:
	if not is_equal_approx(_hp_bar.max_value, max_hp):
		_hp_bar.max_value = max_hp
	if not is_equal_approx(_hp_bar.value, hp):
		_hp_bar.value = hp
	var hp_text := str(int(ceil(hp)))
	if hp_text != _last_hp_text:
		_last_hp_text = hp_text
		_hp_label.text = hp_text
	var ratio := hp / maxf(max_hp, 1.0)
	var state := 0 if ratio > 0.5 else (1 if ratio > 0.25 else 2)
	if state != _hp_state:
		_hp_state = state
		_hp_bar.add_theme_stylebox_override("fill", _hp_fill_green if state == 0 else (_hp_fill_gold if state == 1 else _hp_fill_red))


func set_nitro(n: float, max_n: float) -> void:
	if not is_equal_approx(_nitro_bar.max_value, max_n):
		_nitro_bar.max_value = max_n
	if not is_equal_approx(_nitro_bar.value, n):
		_nitro_bar.value = n
	var n_text := str(int(n))
	if n_text != _last_nitro_text:
		_last_nitro_text = n_text
		_nitro_label.text = n_text


func set_rockets(n: int) -> void:
	var r_text := "x%d" % n
	if r_text != _last_rockets_text:
		_last_rockets_text = r_text
		_rocket_label.text = r_text


func set_cash(n: int) -> void:
	var c_text := UI.format_number(n)
	if c_text != _last_cash_text:
		_last_cash_text = c_text
		_cash_label.text = c_text


func set_progress(ratio: float) -> void:
	var r := clampf(ratio, 0.0, 1.0)
	var v := r * _progress_bar.max_value
	if absf(v - _last_progress_value) >= 0.25:
		_last_progress_value = v
		_progress_bar.value = v
	var pct := int(r * 100.0)
	if pct != _last_progress_pct:
		_last_progress_pct = pct
		_progress_label.text = "%d%%" % pct


func flash_damage() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.color.a = 0.28
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, 0.35)


func release_touch() -> void:
	# Clear held touch buttons (pause, focus loss) so no input stays stuck.
	for k in touch.keys():
		touch[k] = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_touch()


func show_pause(v: bool) -> void:
	if v:
		release_touch()
	_pause_overlay.visible = v


func _coins_text(n: int) -> String:
	return "pièce" if absi(n) <= 1 else "pièces"


func show_win(data: Dictionary) -> void:
	release_touch()
	_win_title.text = str(data.get("title", "MISSION ACCOMPLIE"))
	_win_score.text = "SCORE  %s" % UI.format_number(int(data.get("score", 0)))
	_win_breakdown.text = str(data.get("breakdown", ""))
	var coins := int(data.get("coins", 0))
	_win_coins.text = "+ %s %s" % [UI.format_number(coins), _coins_text(coins)]
	var hint := str(data.get("star_hint", ""))
	_win_hint.text = hint
	_win_hint.visible = hint != ""
	var new_vehicles: Array = data.get("new_vehicles", [])
	if new_vehicles.size() == 1:
		_win_unlock.text = "Véhicule débloqué : %s !" % str(new_vehicles[0])
	elif new_vehicles.size() > 1:
		_win_unlock.text = "Véhicules débloqués : %s !" % ", ".join(PackedStringArray(new_vehicles))
	else:
		_win_unlock.text = ""
	_win_unlock.visible = _win_unlock.text != ""
	var trophies: Array = data.get("trophies", [])
	if trophies.size() == 1:
		_win_trophies.text = "Succès débloqué : " + ", ".join(trophies)
	elif trophies.size() > 1:
		_win_trophies.text = "Succès débloqués : " + ", ".join(trophies)
	else:
		_win_trophies.text = ""
	for c in _win_stars.get_children():
		_win_stars.remove_child(c)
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
	release_touch()
	var kept := int(data.get("kept", 0))
	if kept > 0:
		_lose_coins.text = "Argent conservé : +%s %s (25%%)" % [UI.format_number(kept), _coins_text(kept)]
	else:
		_lose_coins.text = "Aucun argent conservé"
	_lose_overlay.visible = true
	_lose_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_lose_overlay, "modulate:a", 1.0, 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _pause_overlay.visible:
			resume_pressed.emit()
