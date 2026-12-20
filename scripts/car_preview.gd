class_name CarPreview
extends Control
## Composite preview of a car (wheels behind the body, gun above) used in menus.
## vehicle_id "" shows the Spy Car with the equipped paint, otherwise a racer vehicle.

var body_sprite: Sprite2D
var gun_sprite: Sprite2D
var wheels: Array[Sprite2D] = []
var base_scale := 0.55
var animate := true
var vehicle_id := ""
var _t := 0.0
var _wheel_rot := 0.0
var _base_y := 0.0
var _wheel_radii: Array[float] = [CarBase.WHEEL_RADIUS, CarBase.WHEEL_RADIUS]


func _init() -> void:
	custom_minimum_size = Vector2(360, 200)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# Wheels first, then the body over them (tires sit in its wheel arches), then the gun.
	for i in range(2):
		var w := Sprite2D.new()
		add_child(w)
		wheels.append(w)
	body_sprite = Sprite2D.new()
	add_child(body_sprite)
	gun_sprite = Sprite2D.new()
	add_child(gun_sprite)
	refresh()
	resized.connect(_layout)


func refresh() -> void:
	if body_sprite == null:
		return
	var body_tex: Texture2D
	var gun_tex: Texture2D
	var wheel_tex: Texture2D
	if vehicle_id != "" and GameData.VEHICLES.has(vehicle_id):
		body_tex = GameData.vehicle_texture(vehicle_id, "body")
		gun_tex = GameData.vehicle_texture(vehicle_id, "gun")
		wheel_tex = GameData.vehicle_texture(vehicle_id, "wheel")
	else:
		body_tex = GameData.get_body_texture()
		gun_tex = GameData.get_gun_texture()
		wheel_tex = UI.tex("res://assets/sprites/vehicles/spycar_wheel.png")
	body_sprite.texture = body_tex
	gun_sprite.texture = gun_tex
	for w in wheels:
		w.texture = wheel_tex
	_layout()


func _body_key() -> String:
	if vehicle_id != "" and GameData.VEHICLES.has(vehicle_id):
		return str(GameData.VEHICLES[vehicle_id].body)
	return "spycar_super" if str(GameData.data.paint) == "super" else "spycar"


func _layout() -> void:
	if body_sprite == null:
		return
	var s := base_scale
	var px := 3.0 * s
	# HD body, wheels and gun are all 12 texture pixels per on-screen pixel at scale 1.
	var sp := px / CarBase.VEHICLE_HD_PX
	var part_sp := sp
	var c := size * 0.5
	var key := _body_key()
	var layout: Array = CarBase.layout_for(key)
	if layout.is_empty():
		return
	if vehicle_id != "" and GameData.VEHICLES.has(vehicle_id):
		# Centre the racer on its own outline (hull top to wheel bottoms) so every car
		# fits the same box whatever its size.
		var top := 0.0
		for p in CarBase.hull_for(key):
			top = minf(top, (p as Vector2).y)
		_base_y = c.y - (top + float(layout[2])) * 0.5 * px
	else:
		_base_y = c.y - 2.5 * px
	body_sprite.position = Vector2(c.x, _base_y)
	body_sprite.scale = Vector2(sp, sp)
	gun_sprite.position = Vector2(c.x - 8.0 * px, _base_y - 30.0 * px)
	gun_sprite.scale = Vector2(part_sp, part_sp)
	gun_sprite.rotation = -0.12
	var tex_w := maxf(float(wheels[0].texture.get_width()), 1.0) if wheels[0].texture != null else 1.0
	for i in range(2):
		var mount: Vector3 = layout[i]
		wheels[i].position = Vector2(c.x + mount.x * px, _base_y + mount.y * px)
		wheels[i].scale = Vector2.ONE * (mount.z * px / tex_w)
		_wheel_radii[i] = float(mount.z) * 0.5


func _process(delta: float) -> void:
	if not animate or body_sprite == null:
		return
	_t += delta
	_wheel_rot += delta * 2.4
	body_sprite.position.y = _base_y + sin(_t * 2.4) * 3.0
	gun_sprite.position.y = body_sprite.position.y - 30.0 * 3.0 * base_scale
	gun_sprite.rotation = -0.12 + sin(_t * 1.7) * 0.05
	for i in range(wheels.size()):
		# Same rolling as in game: each wheel turns at v / r (smaller wheels turn faster).
		wheels[i].rotation = _wheel_rot * CarBase.WHEEL_RADIUS / maxf(_wheel_radii[i], 1.0)
