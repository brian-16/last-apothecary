class_name Player
extends CharacterBody2D

## When false the player ignores movement input (e.g. during door travel).
var input_enabled := true

## Station this body is working at (one station per body), or null.
var occupied_station: Station = null

var _speed: float
## Last direction faced: "down", "up", "left" or "right". Kept while idle.
var _facing := "down"

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("player")
	_speed = Config.get_value("player.move_speed", 80.0)


func _physics_process(_delta: float) -> void:
	var direction := Vector2.ZERO
	if input_enabled:
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * _speed
	move_and_slide()
	_update_animation()


## Idle when not moving, Walk otherwise, facing the dominant axis of
## movement (horizontal wins ties so diagonals read as side-on).
func _update_animation() -> void:
	if velocity.is_zero_approx():
		_sprite.play("idle_" + _facing)
		return
	if absf(velocity.x) >= absf(velocity.y):
		_facing = "right" if velocity.x > 0.0 else "left"
	else:
		_facing = "down" if velocity.y > 0.0 else "up"
	_sprite.play("walk_" + _facing)
