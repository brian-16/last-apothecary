class_name Customer
extends CharacterBody2D
## Walk-in customer. Walks along the sidewalk (from either end) to the door. If it's open,
## goes in and stands at the counter. If it's closed, shows an annoyed "!"
## and waits customers.closed_door_wait seconds: if the door reopens in
## that time it goes in at the reopen price multiplier (design doc §4),
## otherwise it walks on along the sidewalk (out the far end, exit_point)
## and frees itself. At the counter
## it waits base_patience x (0.5 + stars/10) seconds (design doc §5) to be
## served, showing the "!" bubble when nearly out of patience, then leaves.

## Emitted when the customer buys a potion.
signal served(customer: Customer)
## Emitted when the customer leaves without buying. reason is
## "door_closed" (gave up at a closed door) or "impatient" (waited too long
## at the counter).
signal walked_out(customer: Customer, reason: String)

enum State { WALK_TO_DOOR, WAIT_OUTSIDE, ENTER, WAIT_FOR_SPOT, IN_LINE, LEAVE }

## The heart that pops up in a speech bubble when a customer buys.
const HEART_SHEET := preload("res://assets/ui/PixelUIPickupFX/01_Collectibles/heart_pickup_loop_16_16x16_8f.png")
## Seconds the happy bubble stays up as they walk out.
const HAPPY_TIME := 2.6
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
## Bought a potion and is on the way out (can still be hired: Hiring).
var satisfied := false
## The end of the sidewalk it leaves by (global; set by the spawner: the
## end opposite the one it came from).
var exit_point := Vector2.ZERO
## Came up the sidewalk from the bottom and cuts across the back yard, in
## (and later out) by the hall's yard doorway (set by the spawner).
var via_yard := false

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
	add_to_group("customers")
	_speed = Config.get_value("customers.move_speed", 40.0)
	_wait_time = Config.get_value("customers.closed_door_wait", 8.0)
	_reopen_multiplier = Config.get_value("customers.reopen_price_multiplier", 0.8)
	_bubble_fraction = Config.get_value("customers.impatient_bubble_fraction", 0.3)
	_bubble.visible = false
	CharacterLooks.apply(_sprite, look)
	_bubble.position.y -= CharacterLooks.head_raise(look)
	_room = spawner.get_parent() as Room
	if via_yard:
		_path = [spawner.yard_sidewalk_position()]
		_path.append_array(_room.route(spawner.yard_sidewalk_position(), spawner.door_front_position(true)))
	else:
		_path = [spawner.door_front_position()]
	if exit_point == Vector2.ZERO:
		exit_point = spawner.exit_position()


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
				_path = _route(counter.spot_for(_place, look))
			if _follow_path():
				_facing = counter.customer_facing()  # towards the counter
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


## Can be hired now: waiting inside, or a happy customer who just paid and
## hasn't left yet.
func can_be_hired() -> bool:
	if is_queued_for_deletion():
		return false
	return is_in_line() or (satisfied and state == State.LEAVE)


## Where a Worker hired from this customer starts: where they stand, or
## just inside the door if they're already on their way out of it.
func hire_spot() -> Vector2:
	if state == State.LEAVE and _linger <= 0.0 and _path.size() <= 2:
		return spawner.inside_position()
	return global_position


## Called when a sale is made: a little hop of joy, a heart in a speech
## bubble over their head, and they walk out.
func serve() -> void:
	satisfied = true
	served.emit(self)
	_show_happy()
	_leave_from_counter()
	_linger = SERVED_LINGER


## Where coins pop out when this customer pays (global): just above the head.
func head_position() -> Vector2:
	return _bubble.global_position + Vector2(0, 4)


static var _heart_frames: SpriteFrames


func _show_happy() -> void:
	var bubble := Node2D.new()
	bubble.name = "HappyBubble"
	bubble.position = _bubble.position + Vector2(0, -12)
	bubble.z_index = 20
	add_child(bubble)
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", UiKit.box("tooltip", Vector4i(4, 4, 4, 4)))
	back.position = Vector2(-9, -9)
	back.size = Vector2(18, 16)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(back)
	var heart := AnimatedSprite2D.new()
	heart.sprite_frames = _hearts()
	heart.position = Vector2(0, -1)
	heart.scale = Vector2(0.75, 0.75)
	heart.play(&"default")
	bubble.add_child(heart)
	bubble.scale = Vector2(0.2, 0.2)
	var pop := create_tween()
	pop.tween_property(bubble, "scale", Vector2(1.15, 1.15), 0.12)
	pop.tween_property(bubble, "scale", Vector2.ONE, 0.08)
	pop.tween_interval(HAPPY_TIME)
	pop.tween_property(bubble, "modulate:a", 0.0, 0.3)
	pop.tween_callback(bubble.queue_free)
	# Two quick hops of joy.
	var base_y := _sprite.position.y
	var hop := create_tween()
	for i in 2:
		hop.tween_property(_sprite, "position:y", base_y - 3.0, 0.09).set_ease(Tween.EASE_OUT)
		hop.tween_property(_sprite, "position:y", base_y, 0.09).set_ease(Tween.EASE_IN)


static func _hearts() -> SpriteFrames:
	if _heart_frames:
		return _heart_frames
	_heart_frames = SpriteFrames.new()
	_heart_frames.set_animation_speed(&"default", 10.0)
	for i in 8:
		var atlas := AtlasTexture.new()
		atlas.atlas = HEART_SHEET
		atlas.region = Rect2(i * 16, 0, 16, 16)
		_heart_frames.add_frame(&"default", atlas)
	return _heart_frames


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
	_path = _route(spawner.inside_position(via_yard))
	_path.append(spawner.door_front_position(via_yard))
	_path.append_array(_way_out())
	state = State.LEAVE


func _enter() -> void:
	_bubble.visible = false
	_path = [spawner.inside_position(via_yard)]
	state = State.ENTER
	Config.log_event("Customer (%s) entering" % CharacterLooks.display_name(look))


func _start_patience() -> void:
	_patience = float(Config.get_value("customers.base_patience", 40.0)) * (0.5 + Rating.stars / 10.0)
	_patience_left = _patience


## Counts patience down; returns true (and leaves) once it runs out.
func _tick_patience(delta: float) -> bool:
	_patience_left -= delta
	_bubble.visible = _patience_left <= _patience * _bubble_fraction
	if _patience_left > 0.0:
		return false
	Config.log_event("Customer gave up waiting at the counter")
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
	_path = _route(counter.spot_for(_place, look))
	if state != State.IN_LINE:
		Config.log_event("Customer in line at %s (place %d, price x%.2f, patience %.0fs)" % [
			counter.name, _place + 1, price_multiplier, _patience_left])
	state = State.IN_LINE


## From outside its way in, back to the sidewalk and off the end of it.
func _way_out() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if via_yard and _room:
		out = _room.route(spawner.door_front_position(true), spawner.yard_sidewalk_position())
	out.append(exit_point)
	return out


func _route(to: Vector2) -> Array[Vector2]:
	return _room.route(global_position, to) if _room else [to]


func _start_waiting() -> void:
	_bubble.visible = true
	_wait_left = _wait_time
	state = State.WAIT_OUTSIDE
	Config.log_event("Customer waiting at closed door")


func _leave() -> void:
	_bubble.visible = false
	_path = _way_out()
	state = State.LEAVE
	Config.log_event("Customer left (door closed)")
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
