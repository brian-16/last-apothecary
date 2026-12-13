class_name Station
extends Area2D
## A crafting station (Seed Forge, Cauldron). Its recipe book (design doc
## §7: all recipe knowledge lives in the stations) comes from
## data/config.json "recipes.<config_key>": [{id, name, inputs, outputs,
## job_time}]. Standing on the station: "open_book" (Tab) opens the book;
## "interact" (E) quick-starts the first recipe.
##
## Cancellation Rule (design doc §2): the job needs its occupant for the full
## duration. If the occupant is off the station for longer than
## stations.leave_grace seconds, the job is cancelled and its inputs are
## lost (no refund). One body per station, one station per body.

signal job_started
signal job_completed
signal job_cancelled

## Word used in messages: "Brew" (Cauldron) or "Fuse" (Seed Forge).
@export var job_name := "Brew"
## Key under "recipes" in data/config.json holding this station's recipes.
@export var config_key := "cauldron"
@export var book_title := "Cauldron Book"
@export var station_color := Color.WHITE

const BAR_WIDTH := 32.0
const BUSY_TINT := 0.35
const FILL_COLOR := Color(0.3, 0.9, 0.35)
const AWAY_COLOR := Color(0.95, 0.2, 0.2)

var recipes: Array = []

var _leave_grace: float
var _recipe: Dictionary = {}
var _job_time := 1.0

var _player_inside: Player
var _occupant: Player
var _elapsed := 0.0
var _away_time := 0.0

@onready var _body: ColorRect = $Body
@onready var _bar: Node2D = $Bar
@onready var _bar_fill: ColorRect = $Bar/Fill


func _ready() -> void:
	_leave_grace = Config.get_value("stations.leave_grace", 0.5)
	recipes = Config.get_value("recipes.%s" % config_key, [])
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_show_idle()


func is_busy() -> bool:
	return _occupant != null


# _input (not _unhandled_input): Godot's GUI consumes Tab for focus
# navigation before unhandled input runs.
func _input(event: InputEvent) -> void:
	if _player_inside == null or not _player_inside.input_enabled or is_busy():
		return
	if event.is_action_pressed("open_book"):
		var book := get_tree().get_first_node_in_group("book_ui") as BookUI
		if book:
			book.open(self, _player_inside)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and not recipes.is_empty():
		start_recipe(recipes[0], _player_inside)
		get_viewport().set_input_as_handled()


## Starts a recipe if the station and occupant are free and the inputs are
## in stock (they are consumed now). Returns true if the job started.
func start_recipe(recipe: Dictionary, occupant: Player) -> bool:
	if is_busy() or occupant.occupied_station != null:
		return false
	var inputs: Dictionary = recipe.get("inputs", {})
	if not Inventory.remove_all(inputs):
		print("Not enough %ss" % Inventory.first_missing(inputs))
		return false
	_recipe = recipe
	_job_time = float(recipe.get("job_time", 5.0))
	_start(occupant)
	return true


func _process(delta: float) -> void:
	if not is_busy():
		return

	_elapsed += delta
	if _occupant == _player_inside:
		_away_time = 0.0
	else:
		_away_time += delta
		if _away_time > _leave_grace:
			_cancel()
			return

	if _elapsed >= _job_time:
		_complete()
	else:
		_update_bar()


func _start(occupant: Player) -> void:
	_occupant = occupant
	_occupant.occupied_station = self
	_elapsed = 0.0
	_away_time = 0.0
	_body.color = station_color.lerp(Color.WHITE, BUSY_TINT)
	_bar.visible = true
	_update_bar()
	print("%s Started: %s" % [job_name, _recipe.get("name", "?")])
	job_started.emit()


func _complete() -> void:
	var outputs: Dictionary = _recipe.get("outputs", {})
	for item: String in outputs:
		Inventory.add(item, int(outputs[item]))
	print("%s Complete: %s" % [job_name, _recipe.get("name", "?")])
	_release()
	job_completed.emit()


## Inputs were consumed in start_recipe and are not refunded.
func _cancel() -> void:
	print("%s Cancelled: %s" % [job_name, _recipe.get("name", "?")])
	_release()
	job_cancelled.emit()


func _release() -> void:
	if _occupant and _occupant.occupied_station == self:
		_occupant.occupied_station = null
	_occupant = null
	_elapsed = 0.0
	_away_time = 0.0
	_show_idle()


func _show_idle() -> void:
	_body.color = station_color
	_bar.visible = false


func _update_bar() -> void:
	_bar_fill.size.x = floorf(BAR_WIDTH * clampf(_elapsed / _job_time, 0.0, 1.0))
	_bar_fill.color = FILL_COLOR if _away_time == 0.0 else AWAY_COLOR


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player_inside = body


func _on_body_exited(body: Node2D) -> void:
	if body == _player_inside:
		_player_inside = null
