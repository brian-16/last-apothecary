class_name Player
extends CharacterBody2D

## When false the player ignores movement input (e.g. during door travel).
var input_enabled := true

## Station this body is working at (one station per body), or null.
var occupied_station: Station = null

var _speed: float


func _ready() -> void:
	add_to_group("player")
	_speed = Config.get_value("player.move_speed", 80.0)


func _physics_process(_delta: float) -> void:
	var direction := Vector2.ZERO
	if input_enabled:
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * _speed
	move_and_slide()
