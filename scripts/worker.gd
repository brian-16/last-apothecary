class_name Worker
extends CharacterBody2D
## Generic staff member (design doc §10: all staff are workers, each hire
## has one rolled trait). Current job (prototype): garden plot loop - walk
## to a ripe (READY) crop no other worker has claimed, harvest it (which
## replants it), walk to the basket, deposit (adds herbs to the Inventory),
## repeat. With no ripe crop free it waits where it is until one ripens. Moves in straight lines (the garden has no interior
## obstacles) and collides with walls only; workers pass through each other.
## Traits come from data/config.json "worker.traits".

enum State { WAIT_FOR_CROP, WALK_TO_PLOT, HARVEST, WALK_TO_BASKET, DEPOSIT }

const ARRIVE_DISTANCE := 1.0

## Plot -> Worker currently heading to / harvesting it, shared by all
## workers so they spread out over the plots.
static var _plot_claims: Dictionary = {}

## Parent node whose Crop children are the plots.
@export var plots: Node
## Control (basket sprite) the worker deposits into.
@export var basket: Control
## Trait id from worker.traits ("" = no trait, e.g. the starting worker).
@export var trait_id := ""

var state: State = State.WALK_TO_PLOT
var trait_name := ""

var _speed: float
var _harvest_time: float
var _deposit_time: float
var _herbs_per_trip: int
var _target := Vector2.ZERO
var _wait_left := 0.0
var _plot: Crop

@onready var _body: ColorRect = $Body


func _ready() -> void:
	add_to_group("workers")
	_speed = Config.get_value("worker.move_speed", 60.0)
	_harvest_time = Config.get_value("worker.harvest_time", 3.0)
	_deposit_time = Config.get_value("worker.deposit_time", 1.0)
	_herbs_per_trip = int(Config.get_value("worker.herbs_per_trip", 1))
	_apply_trait()
	_enter_state(State.WALK_TO_PLOT)


static func find_trait(id: String) -> Dictionary:
	for t: Dictionary in Config.get_value("worker.traits", []):
		if t.get("id", "") == id:
			return t
	return {}


func _apply_trait() -> void:
	if trait_id == "":
		return
	var t := find_trait(trait_id)
	if t.is_empty():
		push_warning("Worker: unknown trait '%s'" % trait_id)
		return
	trait_name = t.get("name", trait_id)
	_speed *= float(t.get("speed_multiplier", 1.0))
	_herbs_per_trip = int(t.get("herbs_per_trip", _herbs_per_trip))
	var c: Array = t.get("color", [])
	if c.size() == 3:
		_body.color = Color(c[0], c[1], c[2])


func _exit_tree() -> void:
	_release_plot()


func _physics_process(delta: float) -> void:
	match state:
		State.WAIT_FOR_CROP:
			if _find_ripe_plot():
				_enter_state(State.WALK_TO_PLOT)
		State.WALK_TO_PLOT:
			if _step_toward_target():
				_enter_state(State.HARVEST)
		State.HARVEST:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_plot.harvest()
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
			_plot = _find_ripe_plot()
			if _plot == null:
				state = State.WAIT_FOR_CROP
				return
			_plot_claims[_plot] = self
			_target = _rect_center(_plot)
		State.HARVEST:
			_wait_left = _harvest_time
		State.WALK_TO_BASKET:
			_release_plot()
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


## A random ripe crop no other worker has claimed, or null if none.
func _find_ripe_plot() -> Crop:
	var ripe: Array[Crop] = []
	for child in plots.get_children():
		var crop := child as Crop
		if crop == null or not crop.is_ready():
			continue
		var holder: Variant = _plot_claims.get(crop)
		if holder == null or not is_instance_valid(holder) or holder == self:
			ripe.append(crop)
	return ripe.pick_random() if not ripe.is_empty() else null


func _release_plot() -> void:
	if _plot and _plot_claims.get(_plot) == self:
		_plot_claims.erase(_plot)


func _rect_center(rect: Control) -> Vector2:
	return rect.global_position + rect.size * 0.5
