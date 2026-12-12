class_name DayCycle
extends Node
## Day cycle (design doc §13): Morning (curation, door closed) -> Day
## (door open, walk-ins spawn) -> Evening (door closed; wages and summary
## later) -> next Morning. Phase lengths come from data/config.json
## "day_cycle". Call start() once listeners are connected.
## Debug builds: the "next_phase" action (N) skips to the next phase.

signal phase_changed(phase: Phase, day: int)

enum Phase { MORNING, DAY, EVENING }

const DURATION_KEYS := {
	Phase.MORNING: "day_cycle.morning_duration",
	Phase.DAY: "day_cycle.day_duration",
	Phase.EVENING: "day_cycle.evening_duration",
}
const DEFAULT_DURATIONS := {
	Phase.MORNING: 60.0,
	Phase.DAY: 360.0,
	Phase.EVENING: 60.0,
}

var day := 0
var phase: Phase = Phase.MORNING
var time_left := 0.0

var _durations: Dictionary = {}  # Phase -> seconds
var _running := false


func _ready() -> void:
	for p: Phase in DURATION_KEYS:
		_durations[p] = float(Config.get_value(DURATION_KEYS[p], DEFAULT_DURATIONS[p]))


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed("next_phase"):
		advance_phase()
		get_viewport().set_input_as_handled()


func start() -> void:
	day = 1
	_running = true
	_enter(Phase.MORNING)


func _process(delta: float) -> void:
	if not _running:
		return
	time_left -= delta
	if time_left <= 0.0:
		var overflow := -time_left
		advance_phase()
		time_left -= overflow


## Ends the current phase now and moves to the next one.
func advance_phase() -> void:
	match phase:
		Phase.MORNING:
			_enter(Phase.DAY)
		Phase.DAY:
			_enter(Phase.EVENING)
		Phase.EVENING:
			day += 1
			_enter(Phase.MORNING)


func phase_duration() -> float:
	return _durations[phase]


## 0.0 at the start of the current phase, 1.0 at its end.
func phase_progress() -> float:
	return clampf(1.0 - time_left / phase_duration(), 0.0, 1.0)


static func phase_name(p: Phase) -> String:
	return (Phase.keys()[p] as String).capitalize()


func _enter(new_phase: Phase) -> void:
	phase = new_phase
	time_left = _durations[phase]
	print("Day %d - %s" % [day, phase_name(phase)])
	if phase == Phase.EVENING:
		# Wages aren't simulated yet (design doc §10: 10g/worker at day end).
		print("Day Over - Wages Paid")
	phase_changed.emit(phase, day)
