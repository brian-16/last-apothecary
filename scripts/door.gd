class_name Door
extends Area2D
## A doorway trigger. Emits when the player steps into it.

signal player_entered(door: Door)

## room_id of the Room this door leads to.
@export var target_room: StringName
## The Spawns marker in the target room where you come out. Empty: the one
## named after this room (its main door). Rooms joined by two doors use it
## to tell the second doorway apart.
@export var arrive_at: StringName


## Where someone stepping through this door ends up (global).
func arrival_position(target: Room) -> Vector2:
	var from := (get_parent() as Room).room_id if get_parent() is Room else &""
	return target.get_spawn_position(arrive_at if arrive_at != &"" else from)


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player_entered.emit(self)
