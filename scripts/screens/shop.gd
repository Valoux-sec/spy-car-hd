class_name Shop
extends Control
## Shop screen: car paints and rocket packs.

var _coin_badge: PanelContainer
var _paints_box: VBoxContainer
var _rocket_box: VBoxContainer


func _ready() -> void:
	UI.make_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.bg("res://assets/hd/shop_bg.webp"))
	add_child(UI.overlay(Color(0.02, 0.03, 0.09, 0.58)))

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
	var title := UI.outlined_label("BOUTIQUE", 56, Color.WHITE, Color(0.02, 0.02, 0.08, 0.95), 10)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_coin_badge = UI.coin_badge()
	_coin_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_coin_badge)

	var body := HBoxContainer.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 28
	body.offset_top = 96
	body.offset_right = -28
	body.offset_bottom = -18
	body.add_theme_constant_override("separation", 18)
	add_child(body)

	# Left: paints
	var left_panel := UI.panel(Color(0.05, 0.08, 0.18, 0.9), Color(0.13, 0.83, 0.93, 0.35), 22, 18)
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left_panel)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left_panel.add_child(left)
	left.add_child(UI.label("PEINTURES", 32, Color.WHITE, 800, true))
	left.add_child(UI.hsep())
	_paints_box = VBoxContainer.new()
	_paints_box.add_theme_constant_override("separation", 8)
	_paints_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_paints_box)

	# Right: rockets
	var right_panel := UI.panel(Color(0.05, 0.08, 0.18, 0.9), Color(1.0, 0.82, 0.25, 0.35), 22, 18)
	right_panel.custom_minimum_size = Vector2(430, 0)
	body.add_child(right_panel)
	_rocket_box = VBoxContainer.new()
	_rocket_box.add_theme_constant_override("separation", 12)
	right_panel.add_child(_rocket_box)

	_refresh()
	UI.apply_safe_area(self)


func _refresh() -> void:
	UI.refresh_coin_badge(_coin_badge)
	for c in _paints_box.get_children():
		c.queue_free()
	for id in GameData.PAINT_ORDER:
		_paints_box.add_child(_make_paint_row(id))
	for c in _rocket_box.get_children():
		c.queue_free()
	_build_rocket_panel()


func _make_paint_row(id: String) -> Control:
	var def: Dictionary = GameData.PAINTS[id]
	var owned := GameData.owns_paint(id)
	var equipped: bool = str(GameData.data.paint) == id
	var row_panel := UI.panel(Color(0.07, 0.1, 0.22, 0.85), Color(1, 1, 1, 0.08), 16, 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row_panel.add_child(row)
	var swatch := TextureRect.new()
	swatch.texture = UI.tex(def.tex)
	swatch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	swatch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	swatch.custom_minimum_size = Vector2(160, 60)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(swatch)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	info.add_child(UI.label(def.name, 26, Color.WHITE, 700))
	info.add_child(UI.label("Carrosserie HD", 16, UI.COL_MUTED, 500))
	var btn: Button
	if equipped:
		btn = UI.button("ÉQUIPÉE", false, Vector2(168, 56), 24, "")
		btn.disabled = true
	elif owned:
		btn = UI.button("ÉQUIPER", false, Vector2(168, 56), 24, "")
		btn.pressed.connect(func() -> void:
			GameData.select_paint(id)
			Audio.play_sfx("button")
			_refresh()
		)
	else:
		var cost := int(def.cost)
		var affordable := int(GameData.data.coins) >= cost
		btn = UI.button(UI.format_number(cost), affordable, Vector2(168, 56), 24, "")
		btn.icon = UI.tex("res://assets/ui/coin.png")
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 24)
		btn.disabled = not affordable
		btn.pressed.connect(func() -> void:
			if GameData.buy_paint(id):
				Audio.play_sfx("buy")
				_refresh()
			else:
				Audio.play_sfx("failed")
		)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(btn)
	return row_panel


func _build_rocket_panel() -> void:
	_rocket_box.add_child(UI.label("ROQUETTES", 32, Color.WHITE, 800, true))
	_rocket_box.add_child(UI.hsep())
	var ic := UI.icon("res://assets/ui/rocket.png", Vector2(150, 130))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rocket_box.add_child(ic)
	var lvl := GameData.get_rocket_count()
	var count_lbl := UI.label("%d / 3 par mission" % lvl, 30, UI.COL_GOLD, 800, true)
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rocket_box.add_child(count_lbl)
	var desc := UI.label("Les roquettes infligent de gros dégâts de zone et détruisent les ennemis blindés. Chaque pack ajoute une roquette à chaque mission.", 18, UI.COL_MUTED, 500)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rocket_box.add_child(desc)
	var cost := GameData.get_next_rocket_cost()
	var btn: Button
	if cost < 0:
		btn = UI.button("NIVEAU MAX", false, Vector2(0, 62), 26, "")
		btn.disabled = true
	else:
		var affordable := int(GameData.data.coins) >= cost
		btn = UI.button("+1 ROQUETTE   %s" % UI.format_number(cost), affordable, Vector2(0, 62), 25, "")
		btn.icon = UI.tex("res://assets/ui/coin.png")
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 26)
		btn.disabled = not affordable
		btn.pressed.connect(func() -> void:
			if GameData.buy_rocket_pack():
				Audio.play_sfx("buy")
				_refresh()
			else:
				Audio.play_sfx("failed")
		)
	_rocket_box.add_child(btn)
	var tip := UI.panel(Color(0.1, 0.08, 0.04, 0.7), Color(1.0, 0.82, 0.25, 0.3), 14, 12)
	var tip_lbl := UI.label("Astuce : les roquettes visent l'ennemi le plus proche. Touche E au clavier ou le bouton ROQUETTE sur téléphone.", 17, Color(1.0, 0.9, 0.65), 500)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_child(tip_lbl)
	_rocket_box.add_child(tip)


func _back() -> void:
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("menu")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_back()
