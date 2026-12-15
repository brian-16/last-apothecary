class_name Pigeon
extends Node2D
## A street pigeon: pure scenery. It idles, pecks and waddles about inside
## its patch (a global rect, `area`). Click one and it flutters off to
## another spot in its patch; press and hold to pick it up (it flaps in
## your hand, following the mouse) and let go to set it loose. Only while
## the player is in the pigeon's room (the camera is there).
##
## Art: assets/characters/Pidgeon Sprite Sheet.png, 32x32 frames: idle,
## peck, walk, flap (one row each, facing right). Feet at the node's
## origin, so it Y-sorts with the room's furniture and people.

signal fluttered(pigeon: Pigeon)

const SHEET := preload("res://assets/characters/Pidgeon Sprite Sheet.png")
const SCALE := 0.8
## Click radius round the bird's body (px).
const GRAB_RADIUS := 9.0
const WALK_SPEED := 14.0
const FLY_SPEED := 120.0
## How long a press must last (s) before it's a grab, not a shoo.
const HOLD := 0.18

enum State { IDLE, PECK, WALK, FLY, HELD }

## Where this pigeon may wander and land (global).
var area := Rect2()
var state := State.IDLE

static var _frames: SpriteFrames

var _sprite: AnimatedSprite2D
var _timer := 0.0
var _target := Vector2.ZERO
var _pressed := false
var _press_time := 0.0
var _flight: Tween


func _ready() -> void:
	add_to_group("pigeons")
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames()
	_sprite.offset = Vector2(0, -6)
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.flip_h = randf() < 0.5
	add_child(_sprite)
	_idle()


static func frames() -> SpriteFrames:
	if _frames:
		return _frames
	_frames = SpriteFrames.new()
	_frames.remove_animation(&"default")
	for row in 4:
		var anim: StringName = [&"idle", &"peck", &"walk", &"fly"][row]
		_frames.add_animation(anim)
		_frames.set_animation_speed(anim, [5.0, 8.0, 8.0, 14.0][row])
		for i in 4:
			var atlas := AtlasTexture.new()
			atlas.atlas = SHEET
			atlas.region = Rect2(i * 32, row * 32, 32, 32)
			_frames.add_frame(anim, atlas)
	return _frames


func _process(delta: float) -> void:
	if _pressed:
		_press_time += delta
		if _press_time >= HOLD and state != State.HELD:
			_grab()
	match state:
		State.HELD:
			global_position = get_global_mouse_position() + Vector2(0, 6)
		State.WALK:
			var step := WALK_SPEED * delta
			var to := _target - global_position
			if to.length() <= step:
				global_position = _target
				_idle()
			else:
				global_position += to.normalized() * step
		State.IDLE, State.PECK:
			_timer -= delta
			if _timer <= 0.0:
				_next()


func _idle() -> void:
	state = State.IDLE
	_sprite.play(&"idle")
	_timer = randf_range(1.0, 3.5)


## Picks what to do next: peck, wander a few px, or stand about.
func _next() -> void:
	var roll := randf()
	if roll < 0.35:
		state = State.PECK
		_sprite.play(&"peck")
		_timer = randf_range(0.8, 1.6)
	elif roll < 0.75:
		var to := global_position + Vector2(randf_range(-24, 24), randf_range(-10, 10))
		_target = _clamped(to)
		state = State.WALK
		_sprite.play(&"walk")
		_sprite.flip_h = _target.x < global_position.x
	else:
		_idle()


func _clamped(point: Vector2) -> Vector2:
	if area.has_area():
		return point.clamp(area.position, area.end)
	return point


## True if a global point is on the bird.
func hit(point: Vector2) -> bool:
	return point.distance_to(global_position + Vector2(0, -6)) <= GRAB_RADIUS


## True while the player is in the same room (the bird is on screen).
func _in_view() -> bool:
	var main := get_tree().current_scene
	if main == null or not main.has_method("current_room"):
		return true
	var room: Node = main.current_room()
	return room != null and room.is_ancestor_of(self)


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		var at := to_global((make_input_local(click) as InputEventMouseButton).position)
		if state == State.FLY or not _in_view() or not hit(at):
			return
		get_viewport().set_input_as_handled()
		_pressed = true
		_press_time = 0.0
	elif _pressed:
		get_viewport().set_input_as_handled()
		_pressed = false
		if state == State.HELD:
			Config.log_event("Let the pigeon go")
		flutter_away()


## Picked up: it flaps in place under the mouse.
func _grab() -> void:
	if _flight:
		_flight.kill()
	state = State.HELD
	_sprite.play(&"fly")
	z_index = 10
	Config.log_event("Grabbed a pigeon")


## Startled: flaps up and off in an arc to another spot in its patch.
func flutter_away() -> void:
	if _flight:
		_flight.kill()
	var to := global_position
	for i in 8:
		to = _clamped(Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))) \
				if area.has_area() else global_position + Vector2(randf_range(-60, 60), randf_range(-30, 30))
		if to.distance_to(global_position) > 30.0:
			break
	state = State.FLY
	z_index = 10
	_sprite.play(&"fly")
	_sprite.flip_h = to.x < global_position.x
	var from := global_position
	var time := clampf(from.distance_to(to) / FLY_SPEED, 0.5, 1.4)
	var height := randf_range(18.0, 30.0)
	_flight = create_tween()
	_flight.tween_method(func(t: float) -> void:
		global_position = from.lerp(to, t) + Vector2(0, -sin(t * PI) * height), 0.0, 1.0, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_flight.tween_callback(_land)
	fluttered.emit(self)


func _land() -> void:
	z_index = 0
	_idle()
