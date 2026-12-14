class_name Placement
extends Node2D
## Placement mode, started from the Book's Shop tab. A ghost of the piece
## follows the mouse, snapped to the 16 px grid, green where it can go and
## red where it can't. Each left click drops a ghost there (you can place
## several); clicking a ghost again, or right clicking it, takes it back.
## A bar at the bottom shows how many and the total price: Confirm (or
## Enter) pays for them all and builds them; Cancel (or Esc) drops them all
## and costs nothing. Gold is only taken on confirming, and you can't drop
## more ghosts than you can pay for. Store furniture (Cauldron, Seed Forge, Display Shelf, Customer
## Counter) goes in the store, a Garden Plot in the garden: while the
## player is in the other room a hint says where to go.
##
## Store furniture must stand on the shop floor (Room.build_rects) on free
## cells, off everyone's working spots (where customers line up, where
## staff stand at counters, shelves and stations, the doorways), and not
## over the player; a solid piece (shelf, counter) must also leave all of
## those spots reachable. A plot needs a free plantable cell
## (Garden.can_place_plot).

const VALID_COLOR := Color(0.35, 1.0, 0.4, 0.55)
const INVALID_COLOR := Color(1.0, 0.3, 0.25, 0.55)
const STATION_SCENE := preload("res://scenes/Station.tscn")
const SHELF_SCENE := preload("res://scenes/PotionDisplay.tscn")
const COUNTER_SCENE := preload("res://scenes/CustomerCounter.tscn")
const PLOT_SOIL := preload("res://assets/art/plot_soil.png")
const CELL := Room.CELL

## Node name stem for each kind ("Counter4", "Cauldron2"...).
const NAMES := {"cauldron": "Cauldron", "seed_forge": "SeedForge",
	"display_shelf": "PotionDisplay", "customer_counter": "Counter"}

## kind -> {room, size (cells), texture, label}
var _kinds := {
	"cauldron": {"room": &"store", "size": Vector2i(2, 2), "label": "Cauldron",
		"texture": preload("res://assets/art/cauldron.png")},
	"seed_forge": {"room": &"store", "size": Vector2i(2, 2), "label": "Seed Forge",
		"texture": preload("res://assets/art/seed_forge.png")},
	"display_shelf": {"room": &"store", "size": Vector2i(4, 1), "label": "Display Shelf",
		"texture": preload("res://assets/art/display_table.png")},
	"customer_counter": {"room": &"store", "size": Vector2i(1, 2), "label": "Customer Counter",
		"texture": preload("res://assets/art/counter_end.png")},
	"garden_plot": {"room": &"garden", "size": Vector2i(1, 1), "label": "Garden Plot",
		"texture": PLOT_SOIL},
}

const PENDING_COLOR := Color(1.0, 0.95, 0.75, 0.8)

var _kind := ""
var _price := 0
var _cell := Vector2i.ZERO
var _valid := false
var _room: Room
var _ghost: Sprite2D
var _hint: Label
## Ghosts dropped but not paid for yet: top-left cells, their sprites, and
## the room they're in.
var _pending: Array[Vector2i] = []
var _pending_sprites: Array[Sprite2D] = []
var _pending_room: Room
var _bar: Control
var _summary: Label
var _confirm: Button


func _ready() -> void:
	add_to_group("placement")
	z_index = 20
	_ghost = Sprite2D.new()
	_ghost.centered = false
	_ghost.visible = false
	add_child(_ghost)
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_hint = Label.new()
	_hint.position = Vector2(0, 222)
	_hint.size = Vector2(480, 14)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = false
	layer.add_child(_hint)
	_build_bar(layer)


## The confirm bar: "Garden Plot x3 - 60g" with Confirm / Cancel buttons.
func _build_bar(layer: CanvasLayer) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box("panel_window", Vector4i(8, 8, 8, 8), Vector4(8, 5, 8, 5)))
	panel.position = Vector2(100, 238)
	panel.custom_minimum_size = Vector2(280, 28)
	panel.size = Vector2(280, 28)
	layer.add_child(panel)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	_summary = UiKit.label("")
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary.clip_text = true
	box.add_child(_summary)
	_confirm = UiKit.button("Confirm", Vector2(50, 16))
	_confirm.pressed.connect(confirm)
	box.add_child(_confirm)
	var cancel_button := UiKit.button("Cancel", Vector2(46, 16))
	cancel_button.pressed.connect(cancel)
	box.add_child(cancel_button)
	_bar = panel
	_bar.visible = false


func is_active() -> bool:
	return _kind != ""


## Starts placement mode for a kind, at a price each (paid on confirm).
func begin(kind: String, price: int) -> void:
	_kind = kind
	_price = price
	_ghost.texture = _kinds[kind].texture
	_hint.visible = true
	_bar.visible = true
	_update_bar()


## How many ghosts are waiting to be confirmed.
func pending_count() -> int:
	return _pending.size()


## Drops every ghost; nothing is paid.
func cancel() -> void:
	if not is_active():
		return
	print("Placement cancelled - %d ghost(s) dropped, nothing paid" % _pending.size())
	_end()


## Pays for every ghost and builds them.
func confirm() -> void:
	if not is_active():
		return
	if _pending.is_empty():
		print("Nothing placed yet - click where the %s goes" % _kinds[_kind].label)
		return
	var total := _price * _pending.size()
	if not Inventory.remove_all({"gold": total}):
		print("Not enough gold - %d %s cost %dg" % [_pending.size(), _plural(), total])
		return
	print("Bought %d %s for %d gold" % [_pending.size(), _plural(), total])
	var cells := _pending.duplicate()
	_room = _pending_room
	_clear_pending()
	for cell: Vector2i in cells:
		_place_at(cell)
	_end()


func _end() -> void:
	_clear_pending()
	_kind = ""
	_ghost.visible = false
	_hint.visible = false
	_bar.visible = false
	queue_redraw()


func _clear_pending() -> void:
	for sprite in _pending_sprites:
		sprite.queue_free()
	_pending.clear()
	_pending_sprites.clear()
	_pending_room = null


func _plural() -> String:
	var label: String = _kinds[_kind].label
	return label + ("s" if _pending.size() != 1 else "")


func _update_bar() -> void:
	var n := _pending.size()
	_summary.text = "%s x%d - %dg  (gold %d)" % [_kinds[_kind].label, n, _price * n, Inventory.count("gold")]
	_confirm.disabled = n == 0 or Inventory.count("gold") < _price * n


func _process(_delta: float) -> void:
	if not is_active():
		return
	var main := get_tree().current_scene
	var here: Room = main.current_room() if main.has_method("current_room") else null
	var info: Dictionary = _kinds[_kind]
	_update_bar()
	if here == null or here.room_id != info.room:
		_room = null
		_ghost.visible = false
		_hint.text = "Walk to the %s to place the %s" % [info.room, info.label]
		queue_redraw()
		return
	_room = here
	_aim(get_global_mouse_position())
	if not _can_afford_another():
		_hint.text = "Not enough gold for another - Enter: confirm   Esc: cancel"
	else:
		_hint.text = "Click: place   Click a ghost / right click: remove   Enter: confirm"


## Snaps the ghost to the cell under a (global) point and checks it.
func _aim(point: Vector2) -> void:
	var size: Vector2i = _kinds[_kind].size
	_cell = _room.cell_of(point - Vector2(size - Vector2i.ONE) * CELL / 2.0)
	_valid = _can_place(_cell) and _can_afford_another()
	var rect := _footprint_rect(_cell)
	_ghost.visible = true
	_ghost.modulate = VALID_COLOR if _valid else INVALID_COLOR
	var tex_size := _ghost.texture.get_size()
	# Bottom-aligned and centred on the footprint (tall art rises above it).
	_ghost.global_position = Vector2(rect.get_center().x - tex_size.x / 2.0, rect.end.y - tex_size.y).round()
	queue_redraw()


func _can_afford_another() -> bool:
	return Inventory.count("gold") >= _price * (_pending.size() + 1)


func _draw() -> void:
	if not is_active():
		return
	if _pending_room:
		for cell in _pending:
			var r := Rect2(_pending_room.cell_position(cell), Vector2(_kinds[_kind].size) * CELL)
			draw_rect(r, Color(PENDING_COLOR, 0.2))
			draw_rect(r, PENDING_COLOR, false, 1.0)
	if _room == null:
		return
	var rect := _footprint_rect(_cell)
	var color := VALID_COLOR if _valid else INVALID_COLOR
	draw_rect(rect, Color(color, 0.25))
	draw_rect(rect, color, false, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not is_active():
		return
	var click := event as InputEventMouseButton
	if click and click.pressed and (click.button_index == MOUSE_BUTTON_LEFT or click.button_index == MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		if _room == null:
			return
		var point := (make_input_local(click) as InputEventMouseButton).position
		var under := _pending_at(_room.cell_of(point))
		if under >= 0:
			_remove_pending(under)
		elif click.button_index == MOUSE_BUTTON_RIGHT:
			if not _pending.is_empty():
				_remove_pending(_pending.size() - 1)
		else:
			_aim(point)
			if _valid:
				_add_pending(_cell)
			elif not _can_afford_another():
				print("Not enough gold for another %s" % _kinds[_kind].label)
			else:
				print("Can't place the %s there" % _kinds[_kind].label)
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		confirm()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()


## Index of the ghost whose footprint covers a cell, or -1.
func _pending_at(cell: Vector2i) -> int:
	if _pending_room != _room:
		return -1
	for i in _pending.size():
		if cell in _footprint_cells(_pending[i]):
			return i
	return -1


func _add_pending(cell: Vector2i) -> void:
	_pending_room = _room
	_pending.append(cell)
	var sprite := Sprite2D.new()
	sprite.texture = _ghost.texture
	sprite.centered = false
	sprite.modulate = PENDING_COLOR
	sprite.global_position = _ghost.global_position
	add_child(sprite)
	move_child(sprite, 0)
	_pending_sprites.append(sprite)
	print("Ghost %s #%d at %s - %dg so far" % [_kinds[_kind].label, _pending.size(), cell, _price * _pending.size()])
	_update_bar()
	queue_redraw()


func _remove_pending(index: int) -> void:
	_pending.remove_at(index)
	_pending_sprites[index].queue_free()
	_pending_sprites.remove_at(index)
	if _pending.is_empty():
		_pending_room = null
	_update_bar()
	queue_redraw()


## Cells covered by the ghosts not yet paid for.
func _pending_cells() -> Dictionary:
	var cells := {}
	if _pending_room == _room:
		for cell in _pending:
			for c in _footprint_cells(cell):
				cells[c] = true
	return cells


# --- Geometry ---------------------------------------------------------------------

## The footprint cells' global rect for a top-left cell.
func _footprint_rect(cell: Vector2i) -> Rect2:
	return Rect2(_room.cell_position(cell), Vector2(_kinds[_kind].size) * CELL)


func _footprint_cells(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var size: Vector2i = _kinds[_kind].size
	for y in size.y:
		for x in size.x:
			out.append(cell + Vector2i(x, y))
	return out


## The new piece's origin (global) for a top-left cell: a station's centre,
## or the bottom centre of a shelf's or counter's footprint.
func _origin(cell: Vector2i) -> Vector2:
	var rect := _footprint_rect(cell)
	if _kind in ["cauldron", "seed_forge"]:
		return rect.get_center()
	return Vector2(rect.get_center().x, rect.end.y)


## Where people will stand to use the new piece (global).
func _access_points(cell: Vector2i) -> Array[Vector2]:
	var origin := _origin(cell)
	match _kind:
		"cauldron", "seed_forge":
			return [origin + Worker.STATION_STAND_OFFSET]
		"display_shelf":
			return [origin + PotionDisplay.STAND_OFFSET]
		"customer_counter":
			var points: Array[Vector2] = [origin + CustomerCounter.STAFF_SPOT]
			for i in CustomerCounter.QUEUE_LENGTH:
				points.append(origin + CustomerCounter.FRONT_SPOT + CustomerCounter.QUEUE_STEP * i)
			return points
	return []


## Spots that must stay free and reachable: the doorways and where
## customers and staff stand at the existing counters, shelves and stations.
func _working_spots() -> Array[Vector2]:
	var points: Array[Vector2] = [_room.get_spawn_position(&"garden")]
	var spawner := _room.get_node_or_null("CustomerSpawner") as CustomerSpawner
	if spawner:
		points.append(spawner.inside_position())
	for counter in CustomerCounter.all(get_tree()):
		points.append(counter.staff_position())
		for i in CustomerCounter.QUEUE_LENGTH:
			points.append(counter.spot_position(i))
	for shelf in PotionDisplay.all(get_tree()):
		points.append(shelf.stand_position())
	for node in get_tree().get_nodes_in_group("stations"):
		points.append((node as Node2D).global_position + Worker.STATION_STAND_OFFSET)
	return points


## Cells under the (non-solid) stations, which other furniture can't share.
func _station_cells() -> Dictionary:
	var cells := {}
	for node in get_tree().get_nodes_in_group("stations"):
		var top_left := _room.cell_of((node as Node2D).global_position - Station.FOOTPRINT / 2.0 + Vector2.ONE)
		for y in 2:
			for x in 2:
				cells[top_left + Vector2i(x, y)] = true
	return cells


func _can_place(cell: Vector2i) -> bool:
	var footprint := _footprint_cells(cell)
	var ghosts := _pending_cells()
	for c in footprint:
		if ghosts.has(c):
			return false  # on another ghost
	if _kind == "garden_plot":
		return (_room as Garden).can_place_plot(cell)
	var stations := _station_cells()
	for c in footprint:
		if not _room.is_buildable(c) or not _room.is_cell_open(c) or stations.has(c):
			return false
	var taken := {}
	for c in footprint:
		taken[c] = true
	var spots := _working_spots()
	if _pending_room == _room:
		for ghost in _pending:
			spots.append_array(_access_points(ghost))
	for point in spots:
		if taken.has(_room.cell_of(point)):
			return false  # on someone's working spot
	var mine := _access_points(cell)
	for point in mine:
		if not _room.is_cell_open(_room.cell_of(point)) or ghosts.has(_room.cell_of(point)):
			return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and _footprint_rect(cell).grow(6.0).has_point(player.global_position):
		return false
	return _keeps_spots_reachable(footprint, spots + mine)


## A solid piece mustn't wall anything off: with its cells blocked, every
## working spot (and its own) must still be reachable from the garden door.
func _keeps_spots_reachable(footprint: Array[Vector2i], spots: Array[Vector2]) -> bool:
	if _kind != "display_shelf" and _kind != "customer_counter":
		return true
	var blocked := footprint.duplicate()
	for c: Vector2i in _pending_cells():
		blocked.append(c)
	for c in blocked:
		_room.set_cell_solid(c, true)
	var start := _room.get_spawn_position(&"garden")
	var ok := true
	for point in spots:
		if not _room.is_reachable(start, point):
			ok = false
			break
	for c in blocked:
		_room.set_cell_solid(c, false)
	return ok


# --- Placing -----------------------------------------------------------------------

## Builds one piece with its top-left at a cell (already paid for).
func _place_at(cell: Vector2i) -> void:
	var label: String = _kinds[_kind].label
	var origin := _origin(cell)
	var node: Node2D
	match _kind:
		"garden_plot":
			var crop := (_room as Garden).add_plot(cell)
			print("Placed a Garden Plot (%s)" % crop.name)
			return
		"cauldron", "seed_forge":
			var station: Station = STATION_SCENE.instantiate()
			var cauldron := _kind == "cauldron"
			station.job_name = "Brew" if cauldron else "Fuse"
			station.config_key = _kind
			station.book_title = "Cauldron Book" if cauldron else "Seed Forge Book"
			station.texture = _kinds[_kind].texture
			node = station
		"display_shelf":
			node = SHELF_SCENE.instantiate()
		"customer_counter":
			node = COUNTER_SCENE.instantiate()
	var parent: Node = _room.get_node_or_null("Counters") if _kind == "customer_counter" else _room
	node.name = _unique_name(parent, NAMES[_kind])
	parent.add_child(node)
	node.global_position = origin
	print("Placed a %s (%s) at %s" % [label, node.name, _room.to_local(origin)])
	if node is StaticBody2D:
		_refresh_grid_later(_room, Rect2i(cell - Vector2i(1, 2), _kinds[_kind].size + Vector2i(2, 3)))


func _unique_name(parent: Node, base: String) -> String:
	var n := 2
	while parent.has_node(base + str(n)):
		n += 1
	return base + str(n)


## The new collider joins the physics space on the next physics frame;
## re-probe the walk grid round it then.
func _refresh_grid_later(room: Room, cells: Rect2i) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	room.refresh_area(cells)
