class_name Customer
extends CharacterBody2D
## Walk-in customer. Walks down the sidewalk to the door. If it's open,
## goes in and stands at the counter. If it's closed, shows an annoyed "!"
## and waits customers.closed_door_wait seconds: if the door reopens in
## that time it goes in at the reopen price multiplier (design doc §4),
## otherwise it walks off down the sidewalk and frees itself. At the counter
## it waits base_patience x (0.5 + stars/10) seconds (design doc §5) to be
## served, showing the "!" bubble when nearly out of patience, then leaves.

## Emitted when the customer buys a potion.
signal served(customer: Customer)
## Emitted when the customer leaves without buying. reason is
## "door_closed" (gave up at a closed door) or "impatient" (waited too long
## at the counter).
signal walked_out(customer: Customer, reason: String)

enum State { WALK_TO_DOOR, WAIT_OUTSIDE, ENTER, WAIT_FOR_SPOT, IN_LINE, LEAVE }

## Tint after buying (walks out happy).
const HAPPY_MODULATE := Color(0.6, 1.0, 0.6)
## Seconds a served customer stays put (while the coins pop) before leaving.
const SERVED_LINGER := 0.7

const ARRIVE_DISTANCE := 1.0
## Seconds between looks for a free place in line while all are full.
const SPOT_RETRY := 0.5

var spawner: CustomerSpawner
## Which character sprite set this customer wears (CharacterLooks), set by
## the spawner; kept when the customer is hired as a worker.
var look: StringName = CharacterLooks.WIZARD
var state: State = State.WALK_TO_DOOR
## Price multiplier for this customer's purchase (reduced if kept waiting).
var price_multiplier := 1.0
## The counter whose line this customer is in, or null.
var counter: CustomerCounter

var _speed: float
var _wait_time: float
var _reopen_multiplier: float
var _wait_left := 0.0
var _patience := 0.0
var _patience_left := 0.0
var _bubble_fraction: float
var _path: Array[Vector2] = []
var _facing := "down"
var _place := -1  # place in the counter's line (0 = front)
var _room: Room
## Seconds to stay put after being served (while the coins pop) before
## turning to leave.
var _linger := 0.0

@onready var _bubble: Node2D = $Bubble
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	_speed = Config.get_value("customers.move_speed", 40.0)
	_wait_time = Config.get_value("customers.closed_door_wait", 8.0)
	_reopen_multiplier = Config.get_value("customers.reopen_price_multiplier", 0.8)
	_bubble_fraction = Config.get_value("customers.impatient_bubble_fraction", 0.3)
	_bubble.visible = false
	CharacterLooks.apply(_sprite, look)
	_bubble.position.y -= CharacterLooks.head_raise(look)
	_room = spawner.get_parent() as Room
	_path = [spawner.door_front_position()]


func _physics_process(delta: float) -> void:
	match state:
		State.WALK_TO_DOOR:
			if _follow_path():
				if spawner.door.is_open:
					_enter()
				else:
					_start_waiting()
		State.WAIT_OUTSIDE:
			if spawner.door.is_open:
				price_multiplier = _reopen_multiplier
				_enter()
			else:
				_wait_left -= delta
				if _wait_left <= 0.0:
					_leave()
		State.ENTER:
			if _follow_path():
				_start_patience()
				_find_line()
		State.WAIT_FOR_SPOT:
			if _tick_patience(delta):
				return
			_wait_left -= delta
			if _wait_left <= 0.0:
				_find_line()
		State.IN_LINE:
			if _tick_patience(delta):
				return
			var place := counter.place_of(self) if is_instance_valid(counter) else -1
			if place < 0:
				_find_line()
			elif place != _place:  # the line moved up
				_place = place
				_path = _route(counter.spot_position(_place))
			if _follow_path():
				_facing = "left"  # towards the counter
		State.LEAVE:
			if _linger > 0.0:
				_linger -= delta
				velocity = Vector2.ZERO
			elif _follow_path():
				queue_free()
	_update_animation()


## At the front of a counter's line, ready to be served.
func is_waiting_at_counter() -> bool:
	return state == State.IN_LINE and _place == 0 and _path.is_empty() and is_instance_valid(counter)


## Inside and waiting: in a line (any place) or for a place in one.
func is_in_line() -> bool:
	return state == State.IN_LINE or state == State.WAIT_FOR_SPOT


## Seconds spent waiting inside so far (0 if not waiting).
func waited_time() -> float:
	return _patience - _patience_left if is_in_line() else 0.0


## Called when a sale is made: turn happy (green) and walk out.
func serve() -> void:
	_sprite.modulate = HAPPY_MODULATE
	served.emit(self)
	_leave_from_counter()
	_linger = SERVED_LINGER


## Where coins pop out when this customer pays (global): just above the head.
func head_position() -> Vector2:
	return _bubble.global_position + Vector2(0, 4)


## Hired by the player (Hiring): leave the queue and disappear; a Worker
## takes this customer's place.
func leave_to_work() -> void:
	spawner.release_counter_spot(self)
	state = State.LEAVE
	queue_free()


func _leave_from_counter() -> void:
	_bubble.visible = false
	spawner.release_counter_spot(self)
	counter = null
	_path = _route(spawner.inside_position())
	_path.append_array([spawner.door_front_position(), spawner.exit_position()])
	state = State.LEAVE


func _enter() -> void:
	_bubble.visible = false
	_path = [spawner.inside_position()]
	state = State.ENTER
	print("Customer (%s) entering" % CharacterLooks.display_name(look))


func _start_patience() -> void:
	_patience = float(Config.get_value("customers.base_patience", 40.0)) * (0.5 + Rating.stars / 10.0)
	_patience_left = _patience


## Counts patience down; returns true (and leaves) once it runs out.
func _tick_patience(delta: float) -> bool:
	_patience_left -= delta
	_bubble.visible = _patience_left <= _patience * _bubble_fraction
	if _patience_left > 0.0:
		return false
	print("Customer gave up waiting at the counter")
	walked_out.emit(self, "impatient")
	_leave_from_counter()
	return true


## Joins the shortest line with room, or waits inside if all are full.
func _find_line() -> void:
	counter = spawner.claim_counter_spot(self)
	if counter == null:
		state = State.WAIT_FOR_SPOT
		_wait_left = SPOT_RETRY
		return
	_place = counter.place_of(self)
	_path = _route(counter.spot_position(_place))
	if state != State.IN_LINE:
		print("Customer in line at %s (place %d, price x%.2f, patience %.0fs)" % [
			counter.name, _place + 1, price_multiplier, _patience_left])
	state = State.IN_LINE


func _route(to: Vector2) -> Array[Vector2]:
	return _room.route(global_position, to) if _room else [to]


func _start_waiting() -> void:
	_bubble.visible = true
	_wait_left = _wait_time
	state = State.WAIT_OUTSIDE
	print("Customer waiting at closed door")


func _leave() -> void:
	_bubble.visible = false
	_path = [spawner.exit_position()]
	state = State.LEAVE
	print("Customer left (door closed)")
	walked_out.emit(self, "door_closed")


## Wizard sprite (like the player and workers): idle when standing, walk
## otherwise, facing the dominant axis of movement.
func _update_animation() -> void:
	if velocity.is_zero_approx():
		_sprite.play("idle_" + _facing)
		return
	if absf(velocity.x) >= absf(velocity.y):
		_facing = "right" if velocity.x > 0.0 else "left"
	else:
		_facing = "down" if velocity.y > 0.0 else "up"
	_sprite.play("walk_" + _facing)


## Walks the waypoint list in order; returns true once it is empty.
func _follow_path() -> bool:
	while not _path.is_empty():
		var to_target := _path[0] - global_position
		var dist := to_target.length()
		if dist <= ARRIVE_DISTANCE:
			global_position = _path.pop_front()
			continue
		var speed := minf(_speed, dist / get_physics_process_delta_time())
		velocity = to_target / dist * speed
		move_and_slide()
		return false
	velocity = Vector2.ZERO
	return true
