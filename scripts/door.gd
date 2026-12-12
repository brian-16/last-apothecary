class_name Door
extends Area2D
## A doorway trigger. Emits when the player steps into it.

signal player_entered(door: Door)

## room_id of the Room this door leads to.
@export var target_room: StringName


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player_entered.emit(self)
