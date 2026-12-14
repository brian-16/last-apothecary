class_name Player
extends CharacterBody2D

## Px to either side a blocked step may slide the player to line up with a gap.
const CORNER_ASSIST := 6

## When false the player ignores movement input (e.g. during door travel).
var input_enabled := true
## True while a menu (the Book) is open over the game: the player stands
## still but the world keeps running.
var ui_blocked := false

## Station this body is working at (one station per body), or null.
var occupied_station: Station = null

var _speed: float
## Last direction faced: "down", "up", "left" or "right". Kept while idle.
var _facing := "down"

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("player")
	CharacterLooks.apply(_sprite, CharacterLooks.WIZARD)  # same scale as everyone
	_speed = Config.get_value("player.move_speed", 80.0)


func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO
	if input_enabled and not ui_blocked:
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * _speed
	move_and_slide()
	_assist_corner(direction, delta)
	_update_animation()


## Walking straight into a wall just beside a narrow gap (the garden's
## one-tile terrace stairs) slides the player sideways into line with it,
## so they don't have to line up to the pixel.
func _assist_corner(direction: Vector2, delta: float) -> void:
	var straight := (direction.x == 0.0) != (direction.y == 0.0)
	if not straight or get_slide_collision_count() == 0:
		return
	var forward := direction.normalized() * 2.0
	if not test_move(global_transform, forward):
		return  # not blocked ahead
	var across := Vector2(absf(direction.y), absf(direction.x)).normalized()
	for offset in range(1, CORNER_ASSIST + 1):
		for side: float in [-1.0, 1.0]:
			var shift := across * side * offset
			if not test_move(global_transform, shift) \
					and not test_move(global_transform.translated(shift), forward):
				global_position += across * side * minf(offset, _speed * delta)
				return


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
