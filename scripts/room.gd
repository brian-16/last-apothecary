class_name Room
extends Node2D
## Root of a room scene (Store, Garden). Arrival points are Marker2D
## children of "Spawns", named after the room you arrive from.

@export var room_id: StringName


func get_doors() -> Array[Door]:
	var doors: Array[Door] = []
	for node in find_children("*", "Door", true, false):
		doors.append(node as Door)
	return doors


func get_spawn_position(from_room: StringName) -> Vector2:
	var marker := get_node_or_null("Spawns/" + String(from_room)) as Marker2D
	if marker == null:
		push_warning("Room %s has no spawn for '%s'" % [room_id, from_room])
		return global_position + Vector2(240, 135)
	return marker.global_position


## Called by Main as the camera arrives at / leaves this room. A
## CanvasModulate tints the whole canvas, not just its room, so a room's own
## ambience (the store's warm dim light) is only on while it's on screen.
func set_current(current: bool) -> void:
	for node in find_children("*", "CanvasModulate", false, false):
		(node as CanvasModulate).visible = current
