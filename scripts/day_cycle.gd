class_name DayCycle
extends Node
## Day cycle (design doc §13): Morning (curation, door closed) -> Day
## (door open, walk-ins spawn) -> Evening (door closed; wages paid, the
## End of Day summary shown) -> next Morning. Phase lengths come from data/config.json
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
	if phase == Phase.MORNING:
		Ledger.reset()
	if phase == Phase.EVENING:
		_pay_wages()
	phase_changed.emit(phase, day)
	if phase == Phase.EVENING:
		var panel := get_tree().get_first_node_in_group("end_of_day_panel") as EndOfDayPanel
		if panel:
			panel.show_for(day)
	elif phase == Phase.MORNING:
		var panel := get_tree().get_first_node_in_group("end_of_day_panel") as EndOfDayPanel
		if panel:
			panel.close()


## Dusk: every worker is paid worker.daily_wage (design doc §10), as far as
## the gold goes.
func _pay_wages() -> void:
	var workers := get_tree().get_nodes_in_group("workers").size()
	var owed := workers * int(Config.get_value("worker.daily_wage", 10))
	var paid := mini(owed, Inventory.count("gold"))
	if paid > 0:
		Inventory.remove_all({"gold": paid})
	Ledger.record_wages(paid, workers)
	print("Day Over - Wages Paid: %dg to %d worker(s)%s" % [paid, workers,
		"" if paid == owed else " (short %dg)" % (owed - paid)])
