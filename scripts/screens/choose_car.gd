class_name ChooseCar
extends Control
## Vehicle screen of the race missions (original "HOT RACING - CHOOSE YOUR CAR"): the 7
## racer cars are unlocked with the total stars and only change the look, the upgrades
## and the stats stay those of the Spy Car. level_id 0 = roster view from the missions
## screen (no race to start, the choice is still saved).

const CARD_SIZE := Vector2(290, 206)
const PREVIEW_SIZE := Vector2(262, 100)
const PREVIEW_SCALE := 0.35
const CARD_BG := Color(0.05, 0.08, 0.18, 0.95)
const BORDER := Color(0.13, 0.83, 0.93, 0.45)
const BORDER_LOCKED := Color(0.3, 0.34, 0.45, 0.4)

var level_id := 10
var _selected := ""
var _hovered := ""
var _cards: Dictionary = {}
var _start_btn: Button
var _info_lbl: Label


func _ready() -> void:
	UI.make_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.bg("res://assets/hd/garage_bg.webp"))
	add_child(UI.overlay(Color(0.02, 0.03, 0.09, 0.6)))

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
	var title := UI.outlined_label("VÉHICULES", 56, Color.WHITE, Color(0.02, 0.02, 0.08, 0.95), 10)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	if level_id > 0:
		var race_lbl := UI.label("COURSE %d" % level_id, 27, UI.COL_CYAN, 800, true)
		race_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(race_lbl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(_star_badge())

	# Racer cards: 4 columns x 2 rows
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 92
	center.offset_bottom = -100
	add_child(center)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	center.add_child(grid)
	_selected = GameData.get_race_vehicle()
	for id in GameData.VEHICLE_ORDER:
		var card := _make_card(id)
		grid.add_child(card)
		_cards[id] = card

	# Bottom bar: info + start
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 30
	bottom.offset_right = -30
	bottom.offset_top = -92
	bottom.offset_bottom = -16
	bottom.add_theme_constant_override("separation", 18)
	add_child(bottom)
	_info_lbl = UI.label("", 23, UI.COL_TEXT, 600)
	_info_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_lbl.clip_text = true
	bottom.add_child(_info_lbl)
	if level_id > 0:
		_start_btn = UI.button("DÉMARRER !", true, Vector2(340, 70), 32)
		_start_btn.pressed.connect(_start)
		bottom.add_child(_start_btn)
		# Race prize scale, shown before the start so the race income is known.
		var prize_lbl := UI.label(_prize_text(), 20, UI.COL_GOLD, 700)
		prize_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		prize_lbl.offset_left = 30
		prize_lbl.offset_right = -30
		prize_lbl.offset_top = -128
		prize_lbl.offset_bottom = -102
		prize_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prize_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(prize_lbl)

	_refresh()
	UI.apply_safe_area(self)


func _prize_text() -> String:
	var places := ["1er", "2e", "3e"]
	var parts: Array[String] = []
	for i in range(mini(places.size(), GameData.RACE_PRIZES.size())):
		parts.append("%s %s pièces" % [places[i], UI.format_number(int(GameData.RACE_PRIZES[i]))])
	var rest: Array[String] = []
	for i in range(3, GameData.RACE_PRIZES.size()):
		rest.append(UI.format_number(int(GameData.RACE_PRIZES[i])))
	if rest.size() > 0:
		parts.append("puis %s pièces" % ", ".join(PackedStringArray(rest)))
	return "Prime à l'arrivée : " + "  •  ".join(PackedStringArray(parts))


func _star_badge() -> PanelContainer:
	var badge := UI.panel(Color(0.04, 0.06, 0.15, 0.88), Color(0.13, 0.83, 0.93, 0.5), 24, 10)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UI.icon("res://assets/ui/star.png", Vector2(40, 40)))
	h.add_child(UI.label("%d / 36 étoiles" % GameData.total_stars(), 30, UI.COL_TEXT, 800))
	badge.add_child(h)
	return badge


func _make_card(id: String) -> PanelContainer:
	var v: Dictionary = GameData.VEHICLES[id]
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.clip_contents = true
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb := StyleBoxFlat.new()
	sb.bg_color = CARD_BG
	sb.border_color = BORDER_LOCKED
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	sb.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", sb)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)

	var preview := CarPreview.new()
	preview.vehicle_id = id
	preview.base_scale = PREVIEW_SCALE
	preview.custom_minimum_size = PREVIEW_SIZE
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(preview)

	var name_lbl := UI.label(str(v.name), 25, Color.WHITE, 800, true)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var star := UI.icon("res://assets/ui/star.png", Vector2(24, 24))
	row.add_child(star)
	var cost_lbl := UI.label("%d étoiles" % int(v.stars), 23, UI.COL_GOLD, 800)
	row.add_child(cost_lbl)

	var state_lbl := UI.label("", 19, UI.COL_MUTED, 600)
	state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(state_lbl)

	card.set_meta("sb", sb)
	card.set_meta("preview", preview)
	card.set_meta("name_lbl", name_lbl)
	card.set_meta("star", star)
	card.set_meta("cost_lbl", cost_lbl)
	card.set_meta("state_lbl", state_lbl)
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_pick(id))
	card.mouse_entered.connect(func() -> void: _hover_card(id, true))
	card.mouse_exited.connect(func() -> void: _hover_card(id, false))
	return card


func _refresh() -> void:
	var total := GameData.total_stars()
	for id in GameData.VEHICLE_ORDER:
		var v: Dictionary = GameData.VEHICLES[id]
		var card: PanelContainer = _cards[id]
		var unlocked := GameData.is_vehicle_unlocked(id)
		_style_border(id)
		var preview: CarPreview = card.get_meta("preview")
		var name_lbl: Label = card.get_meta("name_lbl")
		var star: TextureRect = card.get_meta("star")
		var cost_lbl: Label = card.get_meta("cost_lbl")
		var state_lbl: Label = card.get_meta("state_lbl")
		preview.modulate = Color.WHITE if unlocked else Color(0.42, 0.46, 0.6, 0.85)
		name_lbl.add_theme_color_override("font_color", Color.WHITE if unlocked else UI.COL_MUTED)
		star.modulate = Color.WHITE if unlocked else Color(0.36, 0.41, 0.58, 0.9)
		cost_lbl.add_theme_color_override("font_color", UI.COL_GOLD if unlocked else UI.COL_MUTED)
		if not unlocked:
			var missing := maxi(1, int(v.stars) - total)
			state_lbl.text = "Encore %d étoile%s (%d/%d)" % [missing, "s" if missing > 1 else "", mini(total, int(v.stars)), int(v.stars)]
			state_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.8, 0.9))
		elif id == _selected:
			state_lbl.text = "SÉLECTIONNÉ"
			state_lbl.add_theme_color_override("font_color", UI.COL_CYAN)
		else:
			state_lbl.text = "Débloqué"
			state_lbl.add_theme_color_override("font_color", UI.COL_GREEN)
	if _start_btn != null:
		_start_btn.disabled = _selected == ""
	if _selected != "":
		_info_lbl.text = "Véhicule : %s   •   mêmes améliorations et mêmes stats que le Spy Car" % str(GameData.VEHICLES[_selected].name)
		_info_lbl.add_theme_color_override("font_color", UI.COL_TEXT)
	elif level_id > 0:
		_info_lbl.text = "Choisis un véhicule. Gagne des étoiles avec le score des missions."
		_info_lbl.add_theme_color_override("font_color", UI.COL_MUTED)
	else:
		_info_lbl.text = "Gagne des étoiles avec le score des missions pour débloquer les véhicules."
		_info_lbl.add_theme_color_override("font_color", UI.COL_MUTED)


func _card_border(id: String, hovered: bool) -> Color:
	if id == _selected:
		return UI.COL_CYAN
	if not GameData.is_vehicle_unlocked(id):
		return BORDER_LOCKED
	return Color(0.13, 0.83, 0.93, 0.9) if hovered else BORDER


func _style_border(id: String) -> void:
	var card: PanelContainer = _cards[id]
	var sb: StyleBoxFlat = card.get_meta("sb")
	sb.border_color = _card_border(id, _hovered == id)
	sb.set_border_width_all(3 if id == _selected else 2)


func _hover_card(id: String, entering: bool) -> void:
	if entering:
		_hovered = id
	elif _hovered == id:
		_hovered = ""
	_style_border(id)
	var card: PanelContainer = _cards[id]
	card.pivot_offset = card.size * 0.5
	var tw := create_tween()
	tw.tween_property(card, "scale", Vector2(1.035, 1.035) if entering else Vector2.ONE, 0.12)


func _pick(id: String) -> void:
	if not GameData.is_vehicle_unlocked(id):
		Audio.play_sfx("failed")
		var missing := maxi(1, int(GameData.VEHICLES[id].stars) - GameData.total_stars())
		_info_lbl.text = "Encore %d étoile%s pour %s (%d/%d étoiles)." % [missing, "s" if missing > 1 else "", str(GameData.VEHICLES[id].name), GameData.total_stars(), int(GameData.VEHICLES[id].stars)]
		_info_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.65))
		var card: PanelContainer = _cards[id]
		card.pivot_offset = card.size * 0.5
		var tw := create_tween()
		tw.tween_property(card, "rotation", 0.022, 0.04)
		tw.tween_property(card, "rotation", -0.022, 0.06)
		tw.tween_property(card, "rotation", 0.0, 0.04)
		return
	if _selected == id or not GameData.select_vehicle(id):
		return
	Audio.play_sfx("button")
	_selected = id
	_refresh()


func _start() -> void:
	if level_id <= 0 or _selected == "" or not GameData.select_vehicle(_selected):
		Audio.play_sfx("failed")
		return
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("game", {"level": level_id})


func _back() -> void:
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("levels")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_back()
