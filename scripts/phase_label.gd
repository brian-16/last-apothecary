extends Label
## Top-left HUD text showing the current phase and the seconds left in it,
## e.g. "Day: 120s".

@export var day_cycle: DayCycle


func _process(_delta: float) -> void:
	text = "%s: %ds" % [DayCycle.phase_name(day_cycle.phase), ceili(day_cycle.time_left)]
