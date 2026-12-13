extends Node2D
## Owns both rooms (both stay instanced and simulated), the player, the
## camera and the door-travel fade. The camera follows the player, kept
## inside the current room (a room the size of the screen, the garden,
## stays still; the bigger store scrolls).

@onready var _player: Player = $Player
@onready var _camera: Camera2D = $Camera2D
@onready var _fader: ColorRect = $FadeLayer/Fader
@onready var _day_cycle: DayCycle = $DayCycle

var _rooms: Dictionary = {}  # room_id -> Room
var _current_room: StringName = &"store"
var _traveling := false

const DEBUG_GOLD := 1000


func _ready() -> void:
	print(Controls.describe())
	for room: Room in $Rooms.get_children():
		_rooms[room.room_id] = room
		for door in room.get_doors():
			door.player_entered.connect(_on_door_entered)
	_update_camera()
	_update_ambience()
	_day_cycle.phase_changed.connect(_on_phase_changed)
	_day_cycle.start()


func _process(_delta: float) -> void:
	_update_camera()


## The room the player is in (store or garden).
func current_room() -> Room:
	return _rooms[_current_room]


## Centres the camera (anchored at its top-left) on the player, clamped to
## the current room, on whole pixels.
func _update_camera() -> void:
	var rect := (_rooms[_current_room] as Room).global_rect()
	var view := get_viewport().get_visible_rect().size
	var top_left := _player.global_position - view / 2.0
	top_left.x = clampf(top_left.x, rect.position.x, maxf(rect.position.x, rect.end.x - view.x))
	top_left.y = clampf(top_left.y, rect.position.y, maxf(rect.position.y, rect.end.y - view.y))
	_camera.global_position = top_left.round()


## Debug: G adds gold for testing.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_gold"):
		Inventory.add("gold", DEBUG_GOLD)
		print("[debug] +%d gold - now %d gold" % [DEBUG_GOLD, Inventory.count("gold")])
		get_viewport().set_input_as_handled()


## Door auto-opens for the Day phase and auto-closes otherwise; walk-ins
## only spawn during the Day.
func _on_phase_changed(phase: DayCycle.Phase, _day: int) -> void:
	var store: Room = _rooms[&"store"]
	var is_day := phase == DayCycle.Phase.DAY
	(store.get_node("DoorToOutside") as OutsideDoor).set_open(is_day)
	(store.get_node("CustomerSpawner") as CustomerSpawner).spawning_enabled = is_day


func _update_ambience() -> void:
	for id: StringName in _rooms:
		(_rooms[id] as Room).set_current(id == _current_room)


func _on_door_entered(door: Door) -> void:
	if _traveling:
		return
	_travel_to(door.target_room)


## Door travel is atomic: input frozen for the full travel time
## (fade out, switch room, fade in). World timers keep running.
func _travel_to(target: StringName) -> void:
	if not _rooms.has(target):
		push_error("No room with id '%s'" % target)
		return
	_traveling = true
	_player.input_enabled = false
	var half: float = float(Config.get_value("door.travel_time", 2.0)) * 0.5

	var fade_out := create_tween()
	fade_out.tween_property(_fader, "color:a", 1.0, half)
	await fade_out.finished

	var from := _current_room
	_current_room = target
	var room: Room = _rooms[target]
	_player.global_position = room.get_spawn_position(from)
	_player.reset_physics_interpolation()
	_update_camera()
	_update_ambience()

	var fade_in := create_tween()
	fade_in.tween_property(_fader, "color:a", 0.0, half)
	await fade_in.finished

	_player.input_enabled = true
	_traveling = false
