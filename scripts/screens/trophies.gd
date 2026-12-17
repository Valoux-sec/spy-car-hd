class_name Trophies
extends Control
## Achievements / trophies screen.

const CARD_SIZE := Vector2(294, 176)


func _ready() -> void:
	UI.make_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.bg("res://assets/hd/loc3_bg.webp"))
	add_child(UI.overlay(Color(0.02, 0.03, 0.09, 0.8)))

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
	var title := UI.outlined_label("SUCCÈS", 56, Color.WHITE, Color(0.02, 0.02, 0.08, 0.95), 10)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var unlocked := 0
	for t in GameData.data.trophies:
		if bool(t):
			unlocked += 1
	var count_panel := UI.panel(Color(0.04, 0.06, 0.15, 0.88), Color(1.0, 0.82, 0.25, 0.55), 24, 10)
	var count_lbl := UI.label("%d / %d débloqués" % [unlocked, GameData.TROPHIES.size()], 28, UI.COL_GOLD, 800)
	count_panel.add_child(count_lbl)
	count_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(count_panel)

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
	for i in range(GameData.TROPHIES.size()):
		grid.add_child(_make_card(i))
	UI.apply_safe_area(self)


func _make_card(i: int) -> Control:
	var def: Dictionary = GameData.TROPHIES[i]
	var earned := bool(GameData.data.trophies[i])
	var card := UI.panel(
		Color(0.06, 0.09, 0.2, 0.92) if earned else Color(0.04, 0.06, 0.13, 0.85),
		Color(1.0, 0.82, 0.25, 0.75) if earned else Color(0.3, 0.34, 0.45, 0.35),
		18, 14
	)
	card.custom_minimum_size = CARD_SIZE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var ic := UI.icon("res://assets/ui/ach%d.png" % i, Vector2(74, 74))
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if not earned:
		ic.modulate = Color(0.32, 0.36, 0.5, 0.85)
	row.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	row.add_child(v)
	v.add_child(UI.label(def.name, 24, UI.COL_GOLD if earned else Color(0.8, 0.85, 0.95), 800))
	var desc := UI.label(def.desc, 17, UI.COL_MUTED, 500)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	var prog := UI.label(("DÉBLOQUÉ" if earned else GameData.trophy_progress(def.id)), 18, UI.COL_GREEN if earned else UI.COL_CYAN, 700)
	v.add_child(prog)
	return card


func _back() -> void:
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("menu")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_back()
