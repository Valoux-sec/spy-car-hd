class_name Helicopter
extends Node2D
## Boss helicopter that hovers above the player and fires bursts.

signal destroyed(heli)
signal shot_fired(pos: Vector2, dir: Vector2, dmg: float)

var hp := 180.0
var max_hp := 180.0
var active := false
var dead := false
var player_ref: PlayerCar = null
var game_ref: Node = null
var shoot_timer := 1.2
var hit_radius := 72.0
var reward := 150
var _t := 0.0
var _rotor: Sprite2D
var _body: Sprite2D
var _hit_flash := 0.0


func _ready() -> void:
	z_index = 3
	_body = Sprite2D.new()
	_body.texture = UI.tex("res://assets/sprites/vehicles/heli.png")
	var sprite_scale := 1.0 / (3.0 * CarBase.VEHICLE_TEX_SCALE)
	_body.scale = Vector2.ONE * sprite_scale
	add_child(_body)
	_rotor = Sprite2D.new()
	_rotor.texture = UI.tex("res://assets/sprites/vehicles/heli_rotor.png")
	_rotor.scale = Vector2.ONE * sprite_scale
	_rotor.position = Vector2(-4, -30)
	add_child(_rotor)


func _physics_process(delta: float) -> void:
	if dead or not active or player_ref == null:
		return
	_t += delta
	var target := player_ref.global_position + Vector2(sin(_t * 1.4) * 150.0, -270.0)
	position = position.lerp(target, 1.0 - exp(-2.2 * delta))
	_rotor.rotation += delta * 26.0
	if _hit_flash > 0.0:
		_hit_flash -= delta
		_body.modulate = Color(2.2, 2.2, 2.2)
	elif _body.modulate != Color.WHITE:
		_body.modulate = Color.WHITE
	shoot_timer -= delta
	if shoot_timer <= 0.0:
		shoot_timer = 1.25
		var from_pos := global_position + Vector2(0, 26)
		var dir := (player_ref.global_position - from_pos).normalized()
		shot_fired.emit(from_pos, dir, 9.0)
		shot_fired.emit(from_pos, dir.rotated(0.16), 9.0)
		shot_fired.emit(from_pos, dir.rotated(-0.16), 9.0)
		Audio.play_sfx("gun_heavy", -14.0, 0.8)


func take_damage(amount: float, _from_pos: Vector2 = Vector2.ZERO) -> void:
	if dead:
		return
	hp -= amount
	_hit_flash = 0.1
	if hp <= 0.0:
		dead = true
		destroyed.emit(self)
