class_name Settings
extends Control
## Settings screen: volumes, fullscreen, save reset.

var _music_pct: Label
var _sfx_pct: Label
var _reset_btn: Button
var _fs_btn: Button
var _fs_on := false
var _reset_armed := false
var _reset_timer := 0.0


func _ready() -> void:
	UI.make_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.bg("res://assets/hd/menu_bg.webp"))
	add_child(UI.overlay(Color(0.02, 0.03, 0.09, 0.72)))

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
	var title := UI.outlined_label("PARAMÈTRES", 56, Color.WHITE, Color(0.02, 0.02, 0.08, 0.95), 10)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 96
	center.offset_bottom = -12
	add_child(center)
	var panel := UI.panel(Color(0.05, 0.08, 0.18, 0.94), Color(0.13, 0.83, 0.93, 0.4), 24, 28)
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)

	# Music
	var music_row := HBoxContainer.new()
	music_row.add_theme_constant_override("separation", 16)
	v.add_child(music_row)
	var ml := UI.label("Musique", 28, Color.WHITE, 700)
	ml.custom_minimum_size = Vector2(190, 0)
	ml.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	music_row.add_child(ml)
	var ms := HSlider.new()
	ms.min_value = 0.0
	ms.max_value = 1.0
	ms.step = 0.05
	ms.value = float(GameData.data.music)
	ms.custom_minimum_size = Vector2(360, 40)
	ms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ms.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.style_slider(ms)
	music_row.add_child(ms)
	_music_pct = UI.label("%d%%" % int(round(float(GameData.data.music) * 100.0)), 26, UI.COL_CYAN, 700)
	_music_pct.custom_minimum_size = Vector2(72, 0)
	_music_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	music_row.add_child(_music_pct)
	ms.value_changed.connect(func(val: float) -> void:
		GameData.data.music = val
		_music_pct.text = "%d%%" % int(round(val * 100.0))
		Audio.apply_volumes()
		GameData.save_game()
	)

	# SFX
	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 16)
	v.add_child(sfx_row)
	var sl := UI.label("Effets sonores", 28, Color.WHITE, 700)
	sl.custom_minimum_size = Vector2(190, 0)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sfx_row.add_child(sl)
	var ss := HSlider.new()
	ss.min_value = 0.0
	ss.max_value = 1.0
	ss.step = 0.05
	ss.value = float(GameData.data.sfx)
	ss.custom_minimum_size = Vector2(360, 40)
	ss.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ss.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.style_slider(ss)
	sfx_row.add_child(ss)
	_sfx_pct = UI.label("%d%%" % int(round(float(GameData.data.sfx) * 100.0)), 26, UI.COL_CYAN, 700)
	_sfx_pct.custom_minimum_size = Vector2(72, 0)
	_sfx_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sfx_row.add_child(_sfx_pct)
	ss.value_changed.connect(func(val: float) -> void:
		GameData.data.sfx = val
		_sfx_pct.text = "%d%%" % int(round(val * 100.0))
		Audio.apply_volumes()
		GameData.save_game()
	)
	ss.drag_ended.connect(func(_changed: bool) -> void: Audio.play_sfx("bonus", -6))

	var fs_sep := UI.hsep()
	v.add_child(fs_sep)

	# Fullscreen (big toggle button, easy to hit on a phone). Phones are always fullscreen,
	# so this option is only shown on desktop.
	var fs_row := HBoxContainer.new()
	fs_row.add_theme_constant_override("separation", 16)
	v.add_child(fs_row)
	var fl := UI.label("Plein écran", 28, Color.WHITE, 700)
	fl.custom_minimum_size = Vector2(190, 0)
	fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fs_row.add_child(fl)
	_fs_on = bool(GameData.data.fullscreen)
	_fs_btn = UI.button("", false, Vector2(220, 58), 25)
	_fs_btn.pressed.connect(_on_fullscreen_pressed)
	fs_row.add_child(_fs_btn)
	_update_fullscreen_button()
	if OS.has_feature("mobile"):
		fs_row.visible = false
		fs_sep.visible = false

	v.add_child(UI.hsep())

	# Reset save
	_reset_btn = UI.button("RÉINITIALISER LA SAUVEGARDE", false, Vector2(0, 64), 24, "")
	_reset_btn.pressed.connect(_on_reset_pressed)
	v.add_child(_reset_btn)
	var warn := UI.label("Efface la progression, les pièces et les améliorations.", 17, UI.COL_MUTED, 500)
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(warn)

	var back2 := UI.button("RETOUR", true, Vector2(0, 68), 28)
	back2.pressed.connect(_back)
	v.add_child(back2)
	UI.apply_safe_area(self)


func _update_fullscreen_button() -> void:
	_fs_btn.text = "ACTIVÉ" if _fs_on else "DÉSACTIVÉ"
	UI.apply_button_style(_fs_btn, _fs_on)


func _on_fullscreen_pressed() -> void:
	if OS.has_feature("mobile"):
		return
	_fs_on = not _fs_on
	GameData.data.fullscreen = _fs_on
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _fs_on else DisplayServer.WINDOW_MODE_WINDOWED)
	GameData.save_game()
	_update_fullscreen_button()


func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_timer = 3.0
		_reset_btn.text = "CONFIRMER ? (appuyez encore)"
		Audio.play_sfx("failed")
		return
	_reset_armed = false
	GameData.reset_save()
	_reset_btn.text = "SAUVEGARDE EFFACÉE"
	Audio.play_sfx("close")
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(_reset_btn):
		_reset_btn.text = "RÉINITIALISER LA SAUVEGARDE"


func _process(delta: float) -> void:
	if _reset_armed:
		_reset_timer -= delta
		if _reset_timer <= 0.0:
			_reset_armed = false
			_reset_btn.text = "RÉINITIALISER LA SAUVEGARDE"


func _back() -> void:
	var main := get_tree().current_scene
	if main and main.has_method("show_screen"):
		main.show_screen("menu")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_back()
