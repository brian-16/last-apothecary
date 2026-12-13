class_name OutsideDoor
extends ColorRect
## The store's door to the outside. Open/closed state is shown by colour.
## Toggle with the "toggle_door" action (O). Auto open/close at set times
## (design doc §4) comes later.

signal open_changed(is_open: bool)

const OPEN_COLOR := Color(0.35, 0.7, 0.35)
const CLOSED_COLOR := Color(0.6, 0.15, 0.15)

var is_open := true
## True if the door is closed because the player closed it (O), not the
## schedule. Walk-ins turned away by a manual close cost stars/rep.
var closed_manually := false


func _ready() -> void:
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_door"):
		set_open(not is_open, true)
		get_viewport().set_input_as_handled()


func set_open(value: bool, manual := false) -> void:
	if value == is_open:
		return
	is_open = value
	closed_manually = manual and not value
	_refresh()
	print("Door %s" % ("opened" if is_open else "closed"))
	open_changed.emit(is_open)


func _refresh() -> void:
	color = OPEN_COLOR if is_open else CLOSED_COLOR
