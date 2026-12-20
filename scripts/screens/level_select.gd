class_name LevelSelect
extends Control
## Level selection screen: 12 mission cards (4 columns x 3 rows).

const CARD_SIZE := Vector2(292, 188)


func _ready() -> void:
	UI.make_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.bg("res://assets/hd/loc1_bg.webp"))
	add_child(UI.overlay(Color(0.02, 0.03, 0.09, 0.78)))

	# Top bar
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 30
	top.offset_top = 16
	top.offset_right = -30
	top.offset_bottom = 92
	top.add_theme_constant_override("separation", 18)
	add_child(top)
	var back := UI.back_button(_back)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(back)
	var title := UI.outlined_label("MISSIONS", 56, Color.WHITE)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	# Racer roster and unlock progress, visible before the race missions (10-12).
	var unlocked := 0
	for vid in GameData.VEHICLE_ORDER:
		if GameData.is_vehicle_unlocked(vid):
			unlocked += 1
	var vehicles_btn := UI.button("VÉHICULES %d/%d" % [unlocked, GameData.VEHICLE_ORDER.size()], false, Vector2(236, 56), 26, "button", "yellow")
	vehicles_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vehicles_btn.pressed.connect(_open_vehicles)
	top.add_child(vehicles_btn)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var coin_badge := UI.coin_badge()
	UI.refresh_coin_badge(coin_badge)
	coin_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(coin_badge)

	# Grid
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 90
	center.offset_bottom = -12
	add_child(center)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	center.add_child(grid)
	for n in range(1, 13):
		grid.add_child(_make_card(n))
	UI.apply_safe_area(self)


func _make_card(n: int) -> Control:
	var unlocked := GameData.is_level_unlocked(n)
	var loc := GameData.get_location(n)
	var stars := int(GameData.data.stars[n - 1])
	var best := int(GameData.data.best_scores[n - 1])

	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.clip_contents = true
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb := UI.card_stylebox(UI.CARD_BORDER if unlocked else UI.CARD_BORDER_LOCKED)
	card.add_theme_stylebox_override("panel", sb)

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(root)

	var preview := TextureRect.new()
	preview.texture = UI.tex(GameData.LOCATION_PREVIEWS[loc])
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.45, 0.48, 0.6, 1)
	root.add_child(preview)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.1, 0.62)
	shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -80
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	var num := UI.outlined_label("%02d" % n, 52, Color.WHITE)
	num.position = Vector2(12, 0)
	root.add_child(num)

	# Location tag on a dark pill so the gold text stays readable over bright previews.
	var loc_pill := PanelContainer.new()
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.05, 0.07, 0.1, 0.78)
	pill_sb.set_corner_radius_all(6)
	pill_sb.content_margin_left = 8
	pill_sb.content_margin_right = 8
	pill_sb.content_margin_top = 2
	pill_sb.content_margin_bottom = 2
	loc_pill.add_theme_stylebox_override("panel", pill_sb)
	loc_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loc_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	loc_pill.offset_left = -10
	loc_pill.offset_top = 10
	loc_pill.offset_right = -10
	loc_pill.offset_bottom = 10
	loc_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	loc_pill.grow_vertical = Control.GROW_DIRECTION_END
	root.add_child(loc_pill)
	var loc_lbl := UI.label(GameData.LOCATION_NAMES[loc].to_upper(), 18, UI.COL_GOLD)
	loc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	loc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loc_pill.add_child(loc_lbl)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 12
	bottom.offset_right = -12
	bottom.offset_top = -80
	bottom.offset_bottom = -6
	bottom.add_theme_constant_override("separation", 0)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	var name_lbl := UI.label(GameData.LOCATION_NAMES[loc], 23, Color.WHITE)
	bottom.add_child(name_lbl)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(row)
	row.add_child(UI.stars_row(stars, 27.0))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sp)
	var score_lbl := UI.label(("Record %s" % UI.format_number(best)) if best > 0 else "Pas encore joué", 15, UI.COL_MUTED)
	score_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(score_lbl)

	if not unlocked:
		bottom.visible = false
		var lock := ColorRect.new()
		lock.color = Color(0.02, 0.03, 0.09, 0.72)
		lock.set_anchors_preset(Control.PRESET_FULL_RECT)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(lock)
		var lv := VBoxContainer.new()
		lv.set_anchors_preset(Control.PRESET_FULL_RECT)
		lv.alignment = BoxContainer.ALIGNMENT_CENTER
		lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(lv)
		var l1 := UI.label("VERROUILLÉ", 30, Color(0.8, 0.86, 0.98))
		l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.add_child(l1)
		var l2 := UI.label("Terminez la mission %d" % (n - 1), 17, UI.COL_MUTED)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.add_child(l2)

	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_activate(n, unlocked, card)
	)
	card.mouse_entered.connect(func() -> void:
		card.pivot_offset = card.size * 0.5
		var tw := create_tween()
		tw.tween_property(card, "scale", Vector2(1.04, 1.04), 0.12)
		sb.border_color = UI.COL_GOLD if unlocked else Color(0.5, 0.55, 0.62, 0.7)
	)
	card.mouse_exited.connect(func() -> void:
		var tw := create_tween()
		tw.tween_property(card, "scale", Vector2.ONE, 0.12)
		sb.border_color = UI.CARD_BORDER if unlocked else UI.CARD_BORDER_LOCKED
	)
	return card


func _activate(n: int, unlocked: bool, card: Control) -> void:
	if not unlocked:
		Audio.play_sfx("failed")
		card.pivot_offset = card.size * 0.5
		var tw := create_tween()
		tw.tween_property(card, "position:x", card.position.x + 8, 0.04)
		tw.tween_property(card, "position:x", card.position.x - 8, 0.06)
		tw.tween_property(card, "position:x", card.position.x, 0.04)
		return
	Audio.play_sfx("button")
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		# Race missions (10-12) start with the car selection screen.
		if n >= 10:
			main.show_screen("choose_car", {"level": n})
		else:
			main.show_screen("game", {"level": n})


func _open_vehicles() -> void:
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("choose_car", {"level": 0})


func _back() -> void:
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("menu")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_back()
