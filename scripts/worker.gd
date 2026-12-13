class_name Worker
extends CharacterBody2D
## Generic staff member (design doc §10: all staff are workers, each hire
## has one rolled trait). Current job (prototype): tending the garden plots.
## Whenever it's free it takes the best job no other worker has claimed:
##  1. a ripe (READY) crop: harvest it (the bed is left empty), carry the
##     herbs to the basket and deposit them (adds that herb type, e.g.
##     "Mint", to the Inventory);
##  2. an empty bed: plant it with a random herb type (seeds are conjured
##     for now);
##  3. nothing to do: wander about the farm beds, pausing now and then, and
##     drop the stroll the moment a job turns up.
## Moves in straight lines (no colliding obstacles among the beds) and
## collides with walls only; workers pass through each other.
## Traits come from data/config.json "worker.traits".

enum State { IDLE, WANDER, WALK_TO_PLOT, PLANT, HARVEST, WALK_TO_BASKET, DEPOSIT }
enum Job { NONE, PLANT, HARVEST }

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

var state: State = State.IDLE
var trait_name := ""

var _speed: float
var _harvest_time: float
var _plant_time: float
var _idle_time: float
var _deposit_time: float
var _herbs_per_trip: int
var _target := Vector2.ZERO
var _wait_left := 0.0
var _plot: Crop
var _job: Job = Job.NONE
var _carrying := ""  # herb type picked at the last harvest

@onready var _body: ColorRect = $Body


func _ready() -> void:
	add_to_group("workers")
	_speed = Config.get_value("worker.move_speed", 60.0)
	_harvest_time = Config.get_value("worker.harvest_time", 3.0)
	_plant_time = Config.get_value("worker.plant_time", 2.0)
	_idle_time = Config.get_value("worker.idle_time", 2.0)
	_deposit_time = Config.get_value("worker.deposit_time", 1.0)
	_herbs_per_trip = int(Config.get_value("worker.herbs_per_trip", 1))
	_apply_trait()
	_choose_task()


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
		State.IDLE:
			_wait_left -= delta
			if _has_job():
				_choose_task()
			elif _wait_left <= 0.0:
				_enter_state(State.WANDER)
		State.WANDER:
			if _has_job():
				_choose_task()
			elif _step_toward_target():
				_enter_state(State.IDLE)
		State.WALK_TO_PLOT:
			if _step_toward_target():
				_enter_state(State.HARVEST if _job == Job.HARVEST else State.PLANT)
		State.PLANT:
			_wait_left -= delta
			if _wait_left <= 0.0:
				var herb := Inventory.random_type(Inventory.HERB)
				_plot.plant(herb)
				print("Worker planted %s in %s" % [herb, _plot.name])
				_release_plot()
				_choose_task()
		State.HARVEST:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_carrying = _plot.harvest()
				print("Worker harvested %s from %s" % [_carrying, _plot.name])
				_enter_state(State.WALK_TO_BASKET)
		State.WALK_TO_BASKET:
			if _step_toward_target():
				_enter_state(State.DEPOSIT)
		State.DEPOSIT:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_choose_task()


## Takes the best free job (harvest beats planting), or wanders.
func _choose_task() -> void:
	_job = Job.NONE
	_plot = _find_plot(Crop.Stage.READY)
	if _plot:
		_job = Job.HARVEST
	else:
		_plot = _find_plot(Crop.Stage.EMPTY)
		if _plot:
			_job = Job.PLANT
	if _job == Job.NONE:
		_enter_state(State.WANDER)
		return
	_plot_claims[_plot] = self
	_enter_state(State.WALK_TO_PLOT)


func _has_job() -> bool:
	return _find_plot(Crop.Stage.READY) != null or _find_plot(Crop.Stage.EMPTY) != null


func _enter_state(new_state: State) -> void:
	state = new_state
	velocity = Vector2.ZERO
	match state:
		State.IDLE:
			_wait_left = _idle_time * randf_range(0.5, 1.5)
		State.WANDER:
			_target = _random_farm_point()
		State.WALK_TO_PLOT:
			_target = _rect_center(_plot)
		State.PLANT:
			_wait_left = _plant_time
		State.HARVEST:
			_wait_left = _harvest_time
		State.WALK_TO_BASKET:
			_release_plot()
			_target = _rect_center(basket)
		State.DEPOSIT:
			Inventory.add(_carrying if _carrying != "" else Inventory.HERB, _herbs_per_trip)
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


## A random crop at the given stage that no other worker has claimed, or
## null if none.
func _find_plot(stage: Crop.Stage) -> Crop:
	var found: Array[Crop] = []
	for child in plots.get_children():
		var crop := child as Crop
		if crop == null or crop.stage != stage:
			continue
		var holder: Variant = _plot_claims.get(crop)
		if holder == null or not is_instance_valid(holder) or holder == self:
			found.append(crop)
	return found.pick_random() if not found.is_empty() else null


## Somewhere among the farm beds (the plots' bounding box, plus a margin).
func _random_farm_point() -> Vector2:
	var area := Rect2()
	for child in plots.get_children():
		var rect := (child as Control).get_global_rect()
		area = rect if area.size == Vector2.ZERO else area.merge(rect)
	area = area.grow(12.0)
	return Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))


func _release_plot() -> void:
	if _plot and _plot_claims.get(_plot) == self:
		_plot_claims.erase(_plot)


func _rect_center(rect: Control) -> Vector2:
	return rect.global_position + rect.size * 0.5
