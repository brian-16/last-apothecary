class_name Station
extends Area2D
## A crafting station (Seed Forge, Cauldron). The player stands on it and
## presses "interact" to start a timed job.
##
## Cancellation Rule (design doc §2): the job needs its occupant for the full
## duration. If the occupant is off the station for longer than
## stations.leave_grace seconds, the job is cancelled and its inputs are
## lost (no refund). One body per station, one station per body.
## Inputs/outputs per station come from data/config.json
## ("stations.<config_key>.inputs" / ".outputs", {item: amount}).

signal job_started
signal job_completed
signal job_cancelled

## Word used in messages: "Brew" (Cauldron) or "Fuse" (Seed Forge).
@export var job_name := "Brew"
## Key under "stations" in data/config.json holding this station's timings.
@export var config_key := "cauldron"
@export var station_color := Color.WHITE

const BAR_WIDTH := 32.0
const BUSY_TINT := 0.35
const FILL_COLOR := Color(0.3, 0.9, 0.35)
const AWAY_COLOR := Color(0.95, 0.2, 0.2)

var _job_time: float
var _leave_grace: float
var _inputs: Dictionary = {}
var _outputs: Dictionary = {}

var _player_inside: Player
var _occupant: Player
var _elapsed := 0.0
var _away_time := 0.0

@onready var _body: ColorRect = $Body
@onready var _bar: Node2D = $Bar
@onready var _bar_fill: ColorRect = $Bar/Fill


func _ready() -> void:
	_job_time = Config.get_value("stations.%s.job_time" % config_key, 5.0)
	_leave_grace = Config.get_value("stations.leave_grace", 0.5)
	_inputs = Config.get_value("stations.%s.inputs" % config_key, {})
	_outputs = Config.get_value("stations.%s.outputs" % config_key, {})
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_show_idle()


func is_busy() -> bool:
	return _occupant != null


func _process(delta: float) -> void:
	if not is_busy():
		if _player_inside and _player_inside.occupied_station == null \
				and Input.is_action_just_pressed("interact"):
			_try_start(_player_inside)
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


func _try_start(occupant: Player) -> void:
	if not Inventory.remove_all(_inputs):
		print("Not enough %ss" % Inventory.first_missing(_inputs))
		return
	_start(occupant)


func _start(occupant: Player) -> void:
	_occupant = occupant
	_occupant.occupied_station = self
	_elapsed = 0.0
	_away_time = 0.0
	_body.color = station_color.lerp(Color.WHITE, BUSY_TINT)
	_bar.visible = true
	_update_bar()
	print("%s Started" % job_name)
	job_started.emit()


func _complete() -> void:
	for item: String in _outputs:
		Inventory.add(item, int(_outputs[item]))
	print("%s Complete" % job_name)
	_release()
	job_completed.emit()


## Inputs were consumed in _try_start and are not refunded.
func _cancel() -> void:
	print("%s Cancelled" % job_name)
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
