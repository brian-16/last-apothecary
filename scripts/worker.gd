class_name Worker
extends CharacterBody2D
## Generic staff member (design doc §10: all staff are workers).
## Current job (prototype): garden plot loop - walk to a random plot,
## harvest, walk to the basket, deposit (adds herbs to the Inventory), repeat. Moves in straight lines
## (the garden has no interior obstacles) and collides with walls only.

enum State { WALK_TO_PLOT, HARVEST, WALK_TO_BASKET, DEPOSIT }

const ARRIVE_DISTANCE := 1.0

## Parent node whose ColorRect children are the plots.
@export var plots: Node
## ColorRect the worker deposits into.
@export var basket: ColorRect

var state: State = State.WALK_TO_PLOT

var _speed: float
var _harvest_time: float
var _deposit_time: float
var _herbs_per_trip: int
var _target := Vector2.ZERO
var _wait_left := 0.0
var _plot_index := -1


func _ready() -> void:
	_speed = Config.get_value("worker.move_speed", 60.0)
	_harvest_time = Config.get_value("worker.harvest_time", 3.0)
	_deposit_time = Config.get_value("worker.deposit_time", 1.0)
	_herbs_per_trip = int(Config.get_value("worker.herbs_per_trip", 1))
	_enter_state(State.WALK_TO_PLOT)


func _physics_process(delta: float) -> void:
	match state:
		State.WALK_TO_PLOT:
			if _step_toward_target():
				_enter_state(State.HARVEST)
		State.HARVEST:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_enter_state(State.WALK_TO_BASKET)
		State.WALK_TO_BASKET:
			if _step_toward_target():
				_enter_state(State.DEPOSIT)
		State.DEPOSIT:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_enter_state(State.WALK_TO_PLOT)


func _enter_state(new_state: State) -> void:
	state = new_state
	velocity = Vector2.ZERO
	match state:
		State.WALK_TO_PLOT:
			_target = _rect_center(_pick_plot())
		State.HARVEST:
			_wait_left = _harvest_time
		State.WALK_TO_BASKET:
			_target = _rect_center(basket)
		State.DEPOSIT:
			Inventory.add("herb", _herbs_per_trip)
			_wait_left = _deposit_time


## Moves toward _target; returns true once arrived.
func _step_toward_target() -> bool:
	var to_target := _target - global_position
	var dist := to_target.length()
	if dist <= ARRIVE_DISTANCE:
		global_position = _target
		velocity = Vector2.ZERO
		return true
	# Don't overshoot on the last frame.
	var speed := minf(_speed, dist / get_physics_process_delta_time())
	velocity = to_target / dist * speed
	move_and_slide()
	return false


## Random plot, never the same one twice in a row.
func _pick_plot() -> ColorRect:
	var rects: Array[ColorRect] = []
	for child in plots.get_children():
		if child is ColorRect:
			rects.append(child)
	var index := randi() % rects.size()
	if rects.size() > 1 and index == _plot_index:
		index = (index + 1 + randi() % (rects.size() - 1)) % rects.size()
	_plot_index = index
	return rects[index]


func _rect_center(rect: ColorRect) -> Vector2:
	return rect.global_position + rect.size * 0.5
