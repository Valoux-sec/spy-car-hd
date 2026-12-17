class_name CarPreview
extends Control
## Composite preview of the player car (body + gun + wheels) used in menus.

var body_sprite: Sprite2D
var gun_sprite: Sprite2D
var wheels: Array[Sprite2D] = []
var base_scale := 0.55
var animate := true
var _t := 0.0
var _wheel_rot := 0.0
var _base_y := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(360, 200)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	body_sprite = Sprite2D.new()
	add_child(body_sprite)
	gun_sprite = Sprite2D.new()
	add_child(gun_sprite)
	for i in range(2):
		var w := Sprite2D.new()
		add_child(w)
		wheels.append(w)
	refresh()
	resized.connect(_layout)


func refresh() -> void:
	if body_sprite == null:
		return
	body_sprite.texture = GameData.get_body_texture()
	gun_sprite.texture = GameData.get_gun_texture()
	var wt: Texture2D = UI.tex("res://assets/sprites/vehicles/spycar_wheel.png")
	for w in wheels:
		w.texture = wt
	_layout()


func _layout() -> void:
	if body_sprite == null:
		return
	var s := base_scale
	var px := 3.0 * s
	var sp := s / CarBase.VEHICLE_TEX_SCALE
	var part_sp := sp / CarBase.VEHICLE_PART_TEX_SCALE
	var c := size * 0.5
	_base_y = c.y - 4.0 * px
	body_sprite.position = Vector2(c.x, _base_y)
	body_sprite.scale = Vector2(sp, sp)
	gun_sprite.position = Vector2(c.x - 8.0 * px, _base_y - 30.0 * px)
	gun_sprite.scale = Vector2(part_sp, part_sp)
	gun_sprite.rotation = -0.12
	wheels[0].position = Vector2(c.x - 46.0 * px, _base_y + 22.0 * px)
	wheels[1].position = Vector2(c.x + 46.0 * px, _base_y + 22.0 * px)
	for w in wheels:
		w.scale = Vector2(part_sp, part_sp)


func _process(delta: float) -> void:
	if not animate or body_sprite == null:
		return
	_t += delta
	_wheel_rot += delta * 2.4
	body_sprite.position.y = _base_y + sin(_t * 2.4) * 3.0
	gun_sprite.position.y = body_sprite.position.y - 30.0 * 3.0 * base_scale
	gun_sprite.rotation = -0.12 + sin(_t * 1.7) * 0.05
	for w in wheels:
		w.rotation = _wheel_rot
