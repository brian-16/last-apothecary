extends Node2D
## Owns both rooms (both stay instanced and simulated), the player, the
## camera and the door-travel fade. The camera follows the player, kept
## inside the current room (both rooms are bigger than the screen and
## scroll; the garden sits well below the store so they never overlap).
##
## The mouse wheel zooms the camera in steps that keep the pixel art crisp:
## every world pixel always covers a whole number of screen pixels. At 1x
## and the 2x zoom-in the game renders as usual (a 480x270 viewport scaled
## up); zoomed out (2/3 at a 3x window: each world pixel 2 screen pixels)
## it renders at the window's resolution (canvas_items stretch) so nothing
## is dropped. The HUD looks exactly the same throughout: its text is still
## rasterized at base size (oversampling_override) and its stars are drawn
## in whole pixels (RatingLabel).

@onready var _player: Player = $Player
@onready var _camera: Camera2D = $Camera2D
@onready var _fader: ColorRect = $FadeLayer/Fader
@onready var _day_cycle: DayCycle = $DayCycle

var _rooms: Dictionary = {}  # room_id -> Room
var _current_room: StringName = &"store"
var _traveling := false

const DEBUG_GOLD := 1000
## The viewport's base size (project display settings).
const BASE_VIEW := Vector2(480, 270)
## Zoomed-out steps that would show a view wider than this (px) are skipped:
## past it you'd mostly see the void around a room.
const MAX_VIEW_WIDTH := 1000.0
## The closest zoom-in.
const MAX_ZOOM := 2.0

var _zoom := 1.0


func _ready() -> void:
	print(Controls.describe())
	UiKit.apply_global_theme()
	# First child, so it sees Esc last (after the Book, placement, popups).
	var pause_menu := PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	move_child(pause_menu, 0)
	var summary := EndOfDayPanel.new()
	summary.name = "EndOfDayPanel"
	add_child(summary)
	var worker_menu := WorkerMenu.new()
	worker_menu.name = "WorkerMenu"
	add_child(worker_menu)
	var auto_buy := SeedAutoBuy.new()
	auto_buy.name = "SeedAutoBuy"
	add_child(auto_buy)
	var harvest_feed: CanvasLayer = preload("res://scripts/harvest_feed.gd").new()
	harvest_feed.name = "HarvestFeed"
	add_child(harvest_feed)
	_style_hud()
	var minimap: CanvasLayer = preload("res://scripts/minimap.gd").new()
	minimap.name = "Minimap"
	add_child(minimap)
	for room: Room in $Rooms.get_children():
		_rooms[room.room_id] = room
		for door in room.get_doors():
			door.player_entered.connect(_on_door_entered)
	Critters.populate(_rooms)
	_update_camera()
	_update_ambience()
	_day_cycle.phase_changed.connect(_on_phase_changed)
	_day_cycle.start()


func _process(_delta: float) -> void:
	_update_camera()


## The room the player is in (store or garden).
func current_room() -> Room:
	return _rooms[_current_room]


## The HUD readouts sit on an Oakhold plank along the top of the screen.
func _style_hud() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	var plank := Panel.new()
	plank.name = "TopBar"
	plank.position = Vector2(0, -2)
	plank.size = Vector2(480, 18)
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plank.add_theme_stylebox_override("panel", UiKit.box("panel_flat", Vector4i(4, 4, 4, 4)))
	plank.self_modulate = Color(0.42, 0.3, 0.2, 0.92)  # dark wood, so the white text reads
	hud.add_child(plank)
	hud.move_child(plank, 0)


## Centres the camera (anchored at its top-left) on the player, clamped to
## the current room (a room smaller than the view sits in its middle), on
## whole pixels.
func _update_camera() -> void:
	var rect := (_rooms[_current_room] as Room).global_rect()
	var view := get_viewport().get_visible_rect().size / _camera.zoom
	var top_left := _player.global_position - view / 2.0
	for axis in 2:
		if rect.size[axis] <= view[axis]:
			top_left[axis] = rect.position[axis] - (view[axis] - rect.size[axis]) / 2.0
		else:
			top_left[axis] = clampf(top_left[axis], rect.position[axis], rect.end[axis] - view[axis])
	_camera.global_position = top_left.round()


# --- Zoom ------------------------------------------------------------------------

## The camera's current zoom (1.0 normal, below 1 zoomed out).
func zoom_level() -> float:
	return _zoom


## The zoom steps for the window's size, most zoomed out first: n/k for a
## window k times the base size (each world pixel n screen pixels), then
## 1x and the 2x zoom-in.
func zoom_levels() -> Array[float]:
	var window := Vector2(get_window().size)
	var k := maxi(1, floori(minf(window.x / BASE_VIEW.x, window.y / BASE_VIEW.y)))
	var levels: Array[float] = []
	for n in range(1, k):
		var z := float(n) / k
		if BASE_VIEW.x / z <= MAX_VIEW_WIDTH:
			levels.append(z)
	levels.append(1.0)
	levels.append(MAX_ZOOM)
	return levels


## Moves one zoom step out (-1) or in (+1).
func zoom_step(direction: int) -> void:
	var levels := zoom_levels()
	var index := 0
	for i in levels.size():  # the step nearest the current zoom
		if absf(levels[i] - _zoom) < absf(levels[index] - _zoom):
			index = i
	set_zoom(levels[clampi(index + direction, 0, levels.size() - 1)])


func set_zoom(value: float) -> void:
	_zoom = value
	_camera.zoom = Vector2(value, value)
	# Below 1x the viewport must render at the window's resolution, or the
	# shrunken art would drop pixels.
	get_window().content_scale_mode = (Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if value < 1.0
		else Window.CONTENT_SCALE_MODE_VIEWPORT)
	# ...but text keeps being rasterized at its base size (then scaled up
	# whole pixels), so the HUD and every panel look exactly as at 1x.
	get_window().oversampling_override = 1.0 if value < 1.0 else 0.0
	_update_camera()
	_camera.reset_physics_interpolation()


## Debug: G adds gold for testing. Mouse wheel: zoom.
func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_step(1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		get_viewport().set_input_as_handled()
		return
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
	_travel_to(door.target_room, door)


## Door travel is atomic: input frozen for the full travel time
## (fade out, switch room, fade in). World timers keep running. You come
## out at the far side of the door you took (door.arrive_at).
func _travel_to(target: StringName, door: Door = null) -> void:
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
	_player.global_position = door.arrival_position(room) if door else room.get_spawn_position(from)
	_player.reset_physics_interpolation()
	_update_camera()
	_update_ambience()

	var fade_in := create_tween()
	fade_in.tween_property(_fader, "color:a", 0.0, half)
	await fade_in.finished

	_player.input_enabled = true
	_traveling = false
