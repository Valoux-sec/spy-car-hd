class_name Garage
extends Control
## Garage screen: car preview, stats and upgrades.

var _coin_badge: PanelContainer
var _preview: CarPreview
var _paint_label: Label
var _stats_box: VBoxContainer
var _info_label: Label
var _rows_box: VBoxContainer


func _ready() -> void:
	UI.make_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.bg("res://assets/hd/garage_bg.webp"))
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
	var title := UI.outlined_label("GARAGE", 56, Color.WHITE, Color(0.02, 0.02, 0.08, 0.95), 10)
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

	# Left: car preview + stats
	var left_panel := UI.panel(Color(0.05, 0.08, 0.18, 0.9), Color(0.13, 0.83, 0.93, 0.35), 22, 18)
	left_panel.custom_minimum_size = Vector2(470, 0)
	body.add_child(left_panel)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left_panel.add_child(left)
	_preview = CarPreview.new()
	_preview.custom_minimum_size = Vector2(420, 200)
	_preview.base_scale = 0.66
	left.add_child(_preview)
	_paint_label = UI.label("Rouge agent", 26, UI.COL_CYAN, 700, true)
	_paint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_paint_label)
	left.add_child(UI.hsep())
	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 7)
	left.add_child(_stats_box)
	left.add_child(UI.hsep())
	_info_label = UI.label("", 18, UI.COL_MUTED, 600)
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_info_label)

	# Right: upgrades
	var right_panel := UI.panel(Color(0.05, 0.08, 0.18, 0.9), Color(0.13, 0.83, 0.93, 0.35), 22, 18)
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right_panel)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right_panel.add_child(right)
	var header := HBoxContainer.new()
	right.add_child(header)
	header.add_child(UI.label("AMÉLIORATIONS", 32, Color.WHITE, 800, true))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp2)
	header.add_child(UI.label("Les améliorations sont permanentes", 17, UI.COL_MUTED, 500))
	right.add_child(UI.hsep())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 7)
	scroll.add_child(_rows_box)

	_refresh()
	UI.apply_safe_area(self)


func _refresh() -> void:
	UI.refresh_coin_badge(_coin_badge)
	_preview.refresh()
	_paint_label.text = GameData.PAINTS[GameData.data.paint].name
	# Stats
	for c in _stats_box.get_children():
		c.queue_free()
	var stats := [
		["Vitesse", GameData.get_upgrade_level("engine"), 5, UI.COL_CYAN],
		["Adhérence", GameData.get_upgrade_level("grip"), 5, UI.COL_GREEN],
		["Blindage", GameData.get_upgrade_level("armor"), 5, UI.COL_PINK],
		["Mitrailleuse", GameData.get_upgrade_level("gun"), 4, UI.COL_GOLD],
		["Nitro", GameData.get_upgrade_level("nitro"), 4, UI.COL_CYAN],
		["Bonus cash", GameData.get_upgrade_level("cash"), 5, UI.COL_GOLD],
	]
	for s in stats:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_lbl := UI.label(s[0], 21, UI.COL_TEXT, 600)
		name_lbl.custom_minimum_size = Vector2(132, 0)
		row.add_child(name_lbl)
		var bar := UI.stat_bar(float(s[1]), float(s[2]), s[3], Vector2(180, 16))
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var val_lbl := UI.label("%d/%d" % [s[1], s[2]], 19, UI.COL_MUTED, 600)
		val_lbl.custom_minimum_size = Vector2(46, 0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(val_lbl)
		_stats_box.add_child(row)
	_info_label.text = "PV max : %d   •   Roquettes : %d   •   Bonus cash : +%d%%" % [
		int(GameData.get_max_health()), GameData.get_rocket_count(), GameData.get_upgrade_level("cash") * 5
	]
	# Upgrade rows
	for c in _rows_box.get_children():
		c.queue_free()
	for id in GameData.UPGRADE_ORDER:
		_rows_box.add_child(_make_upgrade_row(id))


func _make_upgrade_row(id: String) -> Control:
	var def: Dictionary = GameData.UPGRADES[id]
	var lvl := GameData.get_upgrade_level(id)
	var max_lvl := int(def.max)
	var cost := GameData.get_upgrade_cost(id)
	var row_panel := UI.panel(Color(0.07, 0.1, 0.22, 0.85), Color(1, 1, 1, 0.08), 16, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row_panel.add_child(row)
	row.add_child(UI.icon(def.icon, Vector2(52, 52)))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	var name_lbl := UI.label(def.name, 24, Color.WHITE, 700)
	info.add_child(name_lbl)
	var desc_lbl := UI.label(def.desc, 16, UI.COL_MUTED, 500)
	info.add_child(desc_lbl)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	for i in range(max_lvl):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(23, 6)
		pip.color = UI.COL_CYAN if i < lvl else Color(0.2, 0.25, 0.38, 0.9)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(pip)
	info.add_child(pips)
	var btn: Button
	if cost < 0:
		btn = UI.button("MAX", false, Vector2(146, 54), 24, "")
		btn.disabled = true
	else:
		var affordable := int(GameData.data.coins) >= cost
		btn = UI.button(UI.format_number(cost), affordable, Vector2(146, 54), 24, "")
		btn.icon = UI.tex("res://assets/ui/coin.png")
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 24)
		btn.disabled = not affordable
		btn.pressed.connect(func() -> void:
			if GameData.buy_upgrade(id):
				Audio.play_sfx("buy")
				_refresh()
			else:
				Audio.play_sfx("failed")
		)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(btn)
	return row_panel


func _back() -> void:
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("menu")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_back()
