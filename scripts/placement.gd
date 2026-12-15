class_name Placement
extends Node2D
## Placement mode, started from the Book's Shop tab. A ghost of the piece
## follows the mouse, snapped to the 16 px grid, green where it can go and
## red where it can't. Press and drag to the cell you want, then let go to
## drop a ghost there (a plain click drops it where you clicked; you can
## place several). Garden Plots paint instead: pressing on open ground
## drops a ghost plot at once, and while the button is held every valid
## cell the mouse passes over gets one too (a stroke fills the cells
## between frames, so a fast drag leaves no gaps); letting go ends the
## stroke, and moving the mouse afterwards adds nothing. A dropped ghost can be dragged to another cell before
## confirming (a Garden Plot is easy to nudge onto the right tile);
## clicking a ghost without dragging, or right clicking, takes it back.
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
## (Garden.can_place_plot). A Harvest Basket goes on any open garden
## cells off the plots.
##
## Moving furniture: left-click and hold (or drag) on a Cauldron, Seed
## Forge, Display Shelf, Customer Counter or Harvest Basket picks it up; a
## ghost follows the mouse and letting go puts it down there if it fits
## (same rules as placing a new one, ignoring its own old spot), or back
## where it was if not. Right click or Esc while dragging puts it back. A
## counter with customers in line, or a station the player is using, can't
## be moved; a worker's station can (the job keeps going while the worker
## walks over), and whoever uses the piece is re-routed to its new spot
## (Worker.on_furniture_moved).
##
## Turning counters round: R while placing or moving a Customer Counter
## flips which side customers line up on (the ghost shows it); a right
## click on a placed counter with nobody in line flips it in place, if its
## new spots are open and reachable.
##
## Moving decor: the store's floor props (tables, stools, plants, crates,
## barrels, shelves: any solid Prop standing on the floor) can be picked up
## the same way. They move freely on a PROP_SNAP px grid, must stand on the
## shop floor clear of walls, other furniture, stations and everyone's
## working spots, and mustn't wall a spot off. Things resting on a prop
## (the mugs on the tables) move with it. Wall decorations stay put.
##
## Selling: a quick click (no drag) on a piece pops a "Sell +Ng" button
## over it (a Cauldron or Seed Forge opens its book instead, which has
## the Sell button with its queue): SELL_REFUND of its build price comes back. Its potions move to
## other tables, its job is cancelled, and its workers find something else.

const VALID_COLOR := Color(0.35, 1.0, 0.4, 0.55)
const INVALID_COLOR := Color(1.0, 0.3, 0.25, 0.55)
const STATION_SCENE := preload("res://scenes/Station.tscn")
const SHELF_SCENE := preload("res://scenes/PotionDisplay.tscn")
const COUNTER_SCENE := preload("res://scenes/CustomerCounter.tscn")
const PLOT_SOIL := preload("res://assets/art/plot_soil.png")
const BASKET_SCENE := preload("res://scenes/HarvestBasket.tscn")
## Seconds a press must be held on furniture before it's picked up (moving
## the mouse a few px picks it up at once).
const DRAG_HOLD := 0.2
const DRAG_SLOP := 3.0
## Share of the build price paid back when a piece is sold.
const SELL_REFUND := 0.33
## Grid (px) a moved prop's origin snaps to.
const PROP_SNAP := 4.0
const CELL := Room.CELL

## Node name stem for each kind ("Counter4", "Cauldron2"...).
const NAMES := {"cauldron": "Cauldron", "seed_forge": "SeedForge",
	"display_shelf": "PotionDisplay", "customer_counter": "Counter", "harvest_basket": "Basket"}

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
	"harvest_basket": {"room": &"garden", "size": Vector2i(2, 2), "label": "Harvest Basket",
		"texture": preload("res://assets/art/basket.png")},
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
## The counter being placed / moved is turned round (CustomerCounter.flipped).
var _flip := false
var _bar: Control
var _summary: Label
var _totals: Label
var _confirm: Button
## Moving a piece already built: the node, where it was, and the press that
## may start a drag.
var _drag_node: Node2D
var _drag_from := Vector2.ZERO
var _press_node: Node2D
var _press_pos := Vector2.ZERO
var _press_time := 0.0
## A ghost (pending index) being dragged to another cell, and the cell
## it started on; or -2 while a press on open ground may drag a new ghost.
var _ghost_drag := -1
var _ghost_drag_from := Vector2i.ZERO
## Painting Garden Plots: the left button is held, and the last cell the
## stroke reached (the next frame's stroke runs on from there).
var _painting := false
var _paint_last := Vector2i.ZERO
## Moving a Prop: where its origin would go, the props riding on it, and
## the offset from the mouse to its origin.
var _prop_origin := Vector2.ZERO
var _riders: Array[Prop] = []
var _grab_offset := Vector2.ZERO
## The Sell button over a clicked piece, and that piece.
var _sell_popup: Node2D
var _sell_node: Node2D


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
	_hint.position = Vector2(0, 212)
	_hint.size = Vector2(480, 14)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = false
	layer.add_child(_hint)
	_build_bar(layer)


## The confirm bar: "Garden Plot x3" over "Total: 60g | Remaining: 140g"
## (gold left after paying), with Confirm / Cancel buttons.
func _build_bar(layer: CanvasLayer) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box("panel_window", Vector4i(8, 8, 8, 8), Vector4(8, 5, 8, 5)))
	panel.position = Vector2(90, 228)
	panel.custom_minimum_size = Vector2(300, 38)
	panel.size = Vector2(300, 38)
	layer.add_child(panel)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(text)
	_summary = UiKit.label("")
	_summary.clip_text = true
	text.add_child(_summary)
	_totals = UiKit.label("")
	_totals.clip_text = true
	text.add_child(_totals)
	_confirm = UiKit.button("Confirm", Vector2(50, 16))
	_confirm.pressed.connect(confirm)
	box.add_child(_confirm)
	var cancel_button := UiKit.button("Cancel", Vector2(46, 16))
	cancel_button.pressed.connect(cancel)
	box.add_child(cancel_button)
	_bar = panel
	_bar.visible = false


## True while buying (placing new pieces), not while moving one.
func is_active() -> bool:
	return _kind != "" and _drag_node == null


func is_dragging() -> bool:
	return _drag_node != null


## Starts placement mode for a kind, at a price each (paid on confirm).
func begin(kind: String, price: int) -> void:
	_kind = kind
	_price = price
	_flip = false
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
	Config.log_event("Placement cancelled - %d ghost(s) dropped, nothing paid" % _pending.size())
	_end()


## Pays for every ghost and builds them.
func confirm() -> void:
	if not is_active():
		return
	if _pending.is_empty():
		Config.log_event("Nothing placed yet - click where the %s goes" % _kinds[_kind].label)
		return
	var total := _price * _pending.size()
	if not Inventory.remove_all({"gold": total}):
		Config.log_event("Not enough gold - %d %s cost %dg" % [_pending.size(), _plural(), total])
		return
	Config.log_event("Bought %d %s for %d gold" % [_pending.size(), _plural(), total])
	Ledger.record_build(total)
	var cells := _pending.duplicate()
	var flips: Array[bool] = []
	for sprite in _pending_sprites:
		flips.append(sprite.flip_h)
	_room = _pending_room
	_clear_pending()
	for i in cells.size():
		_place_at(cells[i], flips[i])
	_end()


func _end() -> void:
	_ghost_drag = -1
	_painting = false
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
	var total := _price * n
	var left := Inventory.count("gold") - total
	_summary.text = "%s x%d (%dg each)" % [_kinds[_kind].label, n, _price]
	_totals.text = "Total: %dg | Remaining: %dg" % [total, left]
	_totals.add_theme_color_override("font_color", UiKit.GOOD if left >= 0 else UiKit.BAD)
	_confirm.disabled = n == 0 or Inventory.count("gold") < _price * n


func _process(delta: float) -> void:
	if _press_node and _drag_node == null:
		_press_time += delta
		if _press_time >= DRAG_HOLD:
			_start_drag(_press_node)
	if _drag_node:
		_process_drag()
		return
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
	if _painting:
		# The release can land on the GUI (the Confirm bar) and never reach
		# _unhandled_input, so a stroke also ends once the button is up.
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_paint_to(get_global_mouse_position())
		else:
			_painting = false
	_aim(get_global_mouse_position())
	if not _can_afford_another():
		_hint.text = "Not enough gold for another - Enter: confirm   Esc: cancel"
	else:
		_hint.text = "Click or drag: place   Drag a ghost: move   Click a ghost / right click: remove   Enter: confirm"
		if _paints():
			_hint.text = "Hold and drag: paint plots   Click a ghost / right click: remove   Enter: confirm   Esc: cancel"
		if _painting:
			_hint.text = "Painting plots - let go to stop   Enter: confirm   Esc: cancel"
		if _ghost_drag >= 0:
			_hint.text = "Let go to move the ghost here"
		if _kind == "customer_counter":
			_hint.text += "   R: turn"


## Snaps the ghost to the cell under a (global) point and checks it.
func _aim(point: Vector2) -> void:
	var size: Vector2i = _kinds[_kind].size
	_cell = _room.cell_of(point - Vector2(size - Vector2i.ONE) * CELL / 2.0)
	_valid = _can_place(_cell) and (_can_afford_another() or _ghost_drag >= 0)
	var rect := _footprint_rect(_cell)
	_ghost.visible = true
	_ghost.flip_h = _flip and _kind == "customer_counter"
	_ghost.modulate = VALID_COLOR if _valid else INVALID_COLOR
	var tex_size := _ghost.texture.get_size()
	# Bottom-aligned and centred on the footprint (tall art rises above it).
	_ghost.global_position = Vector2(rect.get_center().x - tex_size.x / 2.0, rect.end.y - tex_size.y).round()
	if _ghost_drag >= 0 and _ghost_drag < _pending_sprites.size():
		_pending_sprites[_ghost_drag].visible = false
	queue_redraw()


func _can_afford_another() -> bool:
	return Inventory.count("gold") >= _price * (_pending.size() + 1)


func _draw() -> void:
	if not is_active() and _drag_node == null:
		return
	if _kind == "prop":
		var prop_rect := _prop_rect(_drag_node as Prop, _prop_origin)
		var prop_color := VALID_COLOR if _valid else INVALID_COLOR
		draw_rect(prop_rect, Color(prop_color, 0.25))
		draw_rect(prop_rect, prop_color, false, 1.0)
		return
	if _pending_room:
		for i in _pending.size():
			if i == _ghost_drag:
				continue
			var cell := _pending[i]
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
	if _drag_node or _press_node or (not is_active() and _kind == ""):
		if _drag_input(event):
			return
	if not is_active():
		return
	var click := event as InputEventMouseButton
	if _painting:
		if click and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
			get_viewport().set_input_as_handled()
			_paint_to((make_input_local(click) as InputEventMouseButton).position)
			_painting = false
			return
		if event is InputEventMouseMotion:
			_paint_to((make_input_local(event) as InputEventMouseMotion).position)
			return
		if click:
			get_viewport().set_input_as_handled()  # other buttons wait for the stroke
			return
	if click and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed and _ghost_drag != -1:
		get_viewport().set_input_as_handled()
		_release_ghost((make_input_local(click) as InputEventMouseButton).position)
		return
	if click and click.pressed and (click.button_index == MOUSE_BUTTON_LEFT or click.button_index == MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		if _room == null:
			return
		var point := (make_input_local(click) as InputEventMouseButton).position
		var under := _pending_at(_room.cell_of(point))
		if click.button_index == MOUSE_BUTTON_LEFT and under < 0 and _paints():
			_painting = true
			_paint_last = _room.cell_of(point)
			_paint_to(point)
		elif click.button_index == MOUSE_BUTTON_LEFT:
			# Placed on release, so the ghost can be dragged to its cell first.
			_ghost_drag = under if under >= 0 else -2
			if under >= 0:
				_ghost_drag_from = _pending[under]
				_aim(point)
		elif under >= 0:
			_remove_pending(under)
		elif not _pending.is_empty():
			_remove_pending(_pending.size() - 1)
		return
	var key := event as InputEventKey
	if _rotate_key(event):
		return
	if key and key.pressed and not key.echo and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		confirm()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()


## Lets go of a press in placement mode: drops a new ghost where the mouse
## is, or moves the dragged ghost there (a ghost clicked without moving is
## taken back).
func _release_ghost(point: Vector2) -> void:
	var index := _ghost_drag
	if _room == null:
		_ghost_drag = -1
		return
	_aim(point)
	_ghost_drag = -1
	if index >= 0:
		if index >= _pending.size():
			return
		_pending_sprites[index].visible = true
		if _cell == _ghost_drag_from:
			_remove_pending(index)
		elif _can_place_moving(index, _cell):
			_pending[index] = _cell
			_pending_sprites[index].global_position = _ghost.global_position
			_pending_sprites[index].flip_h = _ghost.flip_h
			Config.log_event("Moved ghost %s #%d to %s" % [_kinds[_kind].label, index + 1, _cell])
		else:
			Config.log_event("Can't move the %s ghost there" % _kinds[_kind].label)
		_aim(point)
		return
	if _valid:
		_add_pending(_cell)
	elif not _can_afford_another():
		Config.log_event("Not enough gold for another %s" % _kinds[_kind].label)
	else:
		Config.log_event("Can't place the %s there" % _kinds[_kind].label)


## Garden Plots are painted (hold and drag) rather than dropped one by one.
func _paints() -> bool:
	return _kind == "garden_plot"


## Runs the paint stroke on from the last cell it reached to the cell under
## a (global) point, dropping a ghost plot on every valid cell on the way
## that has none yet (while there's gold for another).
func _paint_to(point: Vector2) -> void:
	if _room == null:
		_painting = false
		return
	var to := _room.cell_of(point)
	for cell in _line_cells(_paint_last, to):
		if _pending_at(cell) < 0 and _can_afford_another() and _can_place(cell):
			_add_pending(cell)
	_paint_last = to


## The grid cells on a straight line from one cell to another, both ends
## included (Bresenham).
static func _line_cells(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var d := (to - from).abs()
	var step := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	var err := d.x - d.y
	var c := from
	while true:
		cells.append(c)
		if c == to or cells.size() > 512:
			break
		var e2 := err * 2
		if e2 > -d.y:
			err -= d.y
			c.x += step.x
		if e2 < d.x:
			err += d.x
			c.y += step.y
	return cells


## True if pending ghost `index` may move to a cell (its own old cells
## don't count against it).
func _can_place_moving(index: int, cell: Vector2i) -> bool:
	var saved := _ghost_drag
	_ghost_drag = index
	var ok := _can_place(cell)
	_ghost_drag = saved
	return ok


## R while placing or moving a counter turns it round. True if used.
func _rotate_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_R or _kind != "customer_counter":
		return false
	get_viewport().set_input_as_handled()
	_flip = not _flip
	Config.log_event("Counter turned: customers on the %s" % ("left" if _flip else "right"))
	if _room:
		_aim(get_global_mouse_position())
	return true


## Turns a placed counter round where it stands (right click on it), if
## nobody is in line and its new spots are open and reachable.
func flip_counter(counter: CustomerCounter) -> bool:
	if counter.queue_size() > 0:
		Config.log_event("Can't turn %s - customers are lined up at it" % counter.name)
		return false
	var room := _room_of(counter)
	var spots := CustomerCounter.spots_at(counter.global_position, not counter.flipped)
	for point in spots:
		var cell := room.cell_of(point)
		if not room.contains(point) or not room.is_buildable(cell) or not room.is_cell_open(cell) \
				or not room.is_reachable(room.get_spawn_position(&"garden"), point):
			Config.log_event("Can't turn %s - no room on the other side" % counter.name)
			return false
	counter.flipped = not counter.flipped
	Config.log_event("Turned %s: customers on the %s" % [counter.name, "left" if counter.flipped else "right"])
	for worker in get_tree().get_nodes_in_group("workers"):
		(worker as Worker).on_furniture_moved(counter)
	return true


## Index of the ghost whose footprint covers a cell, or -1.
func _pending_at(cell: Vector2i) -> int:
	if _pending_room != _room:
		return -1
	for i in _pending.size():
		if i != _ghost_drag and cell in _footprint_cells(_pending[i]):
			return i
	return -1


func _add_pending(cell: Vector2i) -> void:
	_pending_room = _room
	_pending.append(cell)
	var sprite := Sprite2D.new()
	sprite.texture = _ghost.texture
	sprite.flip_h = _ghost.flip_h
	sprite.centered = false
	sprite.modulate = PENDING_COLOR
	add_child(sprite)
	var rect := _footprint_rect(cell)
	var tex_size := sprite.texture.get_size()
	# Bottom-aligned and centred on the footprint, like the aiming ghost.
	sprite.global_position = Vector2(rect.get_center().x - tex_size.x / 2.0, rect.end.y - tex_size.y).round()
	move_child(sprite, 0)
	_pending_sprites.append(sprite)
	Config.log_event("Ghost %s #%d at %s - %dg so far" % [_kinds[_kind].label, _pending.size(), cell, _price * _pending.size()])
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
		for i in _pending.size():
			if i == _ghost_drag:
				continue
			for c in _footprint_cells(_pending[i]):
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
func _access_points(cell: Vector2i, flip := _flip) -> Array[Vector2]:
	var origin := _origin(cell)
	match _kind:
		"cauldron", "seed_forge":
			return [origin + Worker.STATION_STAND_OFFSET]
		"display_shelf":
			return [origin + PotionDisplay.STAND_OFFSET]
		"customer_counter":
			return CustomerCounter.spots_at(origin, flip)
	return []


## Spots that must stay free and reachable: the doorways and where
## customers and staff stand at the existing counters, shelves and stations.
func _working_spots() -> Array[Vector2]:
	var points: Array[Vector2] = [_room.get_spawn_position(&"garden")]
	var spawner := _room.get_node_or_null("CustomerSpawner") as CustomerSpawner
	if spawner:
		points.append(spawner.inside_position())
		points.append(spawner.inside_position(true))
	for counter in CustomerCounter.all(get_tree()):
		if counter == _drag_node:
			continue
		points.append(counter.staff_position())
		for i in CustomerCounter.QUEUE_LENGTH:
			points.append(counter.spot_position(i))
	for shelf in PotionDisplay.all(get_tree()):
		if shelf != _drag_node:
			points.append(shelf.stand_position())
	for node in get_tree().get_nodes_in_group("stations"):
		if node == _drag_node:
			continue
		points.append((node as Node2D).global_position + Worker.STATION_STAND_OFFSET)
	return points


## Cells under the (non-solid) stations, which other furniture can't share.
func _station_cells() -> Dictionary:
	var cells := {}
	for node in get_tree().get_nodes_in_group("stations"):
		if node == _drag_node:
			continue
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
	if _kind == "harvest_basket":
		return _can_place_basket(footprint)
	var stations := _station_cells()
	for c in footprint:
		if not _room.is_buildable(c) or not _room.is_cell_open(c) or stations.has(c):
			return false
	var taken := {}
	for c in footprint:
		taken[c] = true
	var spots := _working_spots()
	if _pending_room == _room:
		for i in _pending.size():
			if i != _ghost_drag:
				spots.append_array(_access_points(_pending[i], _pending_sprites[i].flip_h))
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
func _place_at(cell: Vector2i, flip := false) -> void:
	var label: String = _kinds[_kind].label
	var origin := _origin(cell)
	var node: Node2D
	match _kind:
		"garden_plot":
			var crop := (_room as Garden).add_plot(cell)
			Config.log_event("Placed a Garden Plot (%s)" % crop.name)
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
			(node as CustomerCounter).flipped = flip
		"harvest_basket":
			node = BASKET_SCENE.instantiate()
	var parent: Node = _room.get_node_or_null("Counters") if _kind == "customer_counter" else _room
	node.name = _unique_name(parent, NAMES[_kind])
	parent.add_child(node)
	node.global_position = origin
	Config.log_event("Placed a %s (%s) at %s" % [label, node.name, _room.to_local(origin)])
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


## A basket needs open garden cells: no plot, no other basket, not on the
## player.
func _can_place_basket(footprint: Array[Vector2i]) -> bool:
	var garden := _room as Garden
	if garden == null:
		return false
	var taken := {}
	for crop in garden.plots():
		taken[garden.cell_of(crop.global_position + Vector2(8, 8))] = true
	for basket in HarvestBasket.all(get_tree()):
		if basket == _drag_node:
			continue
		for c in _cells_of(basket):
			taken[c] = true
	for c in footprint:
		if not garden.is_cell_open(c) or taken.has(c) or c.y < 1:
			return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and _drag_node == null and _footprint_rect(footprint[0]).grow(4.0).has_point(player.global_position):
		return false
	return true


# --- Moving furniture ---------------------------------------------------------------

## The placement kind of a built piece, or "" if it can't be moved.
func _kind_of(node: Node) -> String:
	if node is Station:
		return (node as Station).config_key
	if node is PotionDisplay:
		return "display_shelf"
	if node is CustomerCounter:
		return "customer_counter"
	if node is HarvestBasket:
		return "harvest_basket"
	return ""


## Every piece that can be picked up.
func _movables() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for group in ["stations", "potion_display", "customer_counters", "harvest_baskets"]:
		for node in get_tree().get_nodes_in_group(group):
			if not node.is_queued_for_deletion() and _kind_of(node) != "":
				out.append(node as Node2D)
	return out


## A piece's footprint (global rect), from its origin.
func _rect_of(node: Node2D) -> Rect2:
	var size := Vector2(_kinds[_kind_of(node)].size) * CELL
	if node is Station:
		return Rect2(node.global_position - size / 2.0, size)
	return Rect2(node.global_position - Vector2(size.x / 2.0, size.y), size)


func _cells_of(node: Node2D) -> Array[Vector2i]:
	var rect := _rect_of(node)
	var room := _room_of(node)
	var out: Array[Vector2i] = []
	if room == null:
		return out
	var top_left := room.cell_of(rect.position + Vector2.ONE)
	var size: Vector2i = _kinds[_kind_of(node)].size
	for y in size.y:
		for x in size.x:
			out.append(top_left + Vector2i(x, y))
	return out


func _room_of(node: Node) -> Room:
	var n := node.get_parent()
	while n and not n is Room:
		n = n.get_parent()
	return n as Room


## The piece under a (global) point in the room the player is in: its
## footprint, plus the art rising above it.
func _movable_at(point: Vector2) -> Node2D:
	var main := get_tree().current_scene
	var here: Room = main.current_room() if main.has_method("current_room") else null
	for node in _movables():
		if _room_of(node) != here:
			continue
		var rect := _rect_of(node)
		rect = rect.grow_individual(0, 14 if not node is Station else 4, 0, 0)
		if rect.has_point(point):
			return node
	return _prop_at(point, here)


## Mouse handling for picking up / dropping furniture; true if used.
func _drag_input(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	if click:
		var point := (make_input_local(click) as InputEventMouseButton).position
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed and _drag_node == null:
			hide_sell_button()
			if _character_at(point) or _pigeon_at(point):
				return false  # workers and customers have their own click menus; pigeons flutter
			var node := _movable_at(point)
			if node == null:
				return false
			get_viewport().set_input_as_handled()
			_press_node = node
			_press_pos = point
			_press_time = 0.0
			return true
		if click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
			var clicked_node := _press_node
			_press_node = null
			if clicked_node and _drag_node == null:
				get_viewport().set_input_as_handled()
				if clicked_node is Prop:
					pass  # decor has nothing to sell: only drag it
				elif clicked_node is Station:
					_open_station_book(clicked_node as Station)
				else:
					show_sell_button(clicked_node)
				return true
			if _drag_node:
				get_viewport().set_input_as_handled()
				_drop(point)
				return true
			return false
		if click.button_index == MOUSE_BUTTON_RIGHT and click.pressed and _drag_node:
			get_viewport().set_input_as_handled()
			_end_drag(false)
			return true
		if click.button_index == MOUSE_BUTTON_RIGHT and click.pressed and _press_node == null:
			var counter := _movable_at(point) as CustomerCounter
			if counter and not _character_at(point):
				get_viewport().set_input_as_handled()
				hide_sell_button()
				flip_counter(counter)
				return true
		return false
	var motion := event as InputEventMouseMotion
	if motion and _press_node and _drag_node == null:
		var point := (make_input_local(motion) as InputEventMouseMotion).position
		if point.distance_to(_press_pos) >= DRAG_SLOP:
			_start_drag(_press_node)
		return false
	if _drag_node and _rotate_key(event):
		return true
	if _drag_node and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_end_drag(false)
		return true
	return false


## Picks a piece up (if it can be moved now).
func _start_drag(node: Node2D) -> void:
	_press_node = null
	if not is_instance_valid(node) or _kind != "":
		return
	if node is Prop:
		_start_prop_drag(node as Prop)
		return
	var kind := _kind_of(node)
	if node is CustomerCounter and (node as CustomerCounter).queue_size() > 0:
		Config.log_event("Can't move %s - customers are lined up at it" % node.name)
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if node is Station and player and player.occupied_station == node:
		Config.log_event("Can't move %s while you're using it" % node.name)
		return
	_drag_node = node
	_drag_from = node.global_position
	_kind = kind
	_flip = node is CustomerCounter and (node as CustomerCounter).flipped
	_price = 0
	_room = _room_of(node)
	_ghost.texture = _kinds[kind].texture
	node.modulate = Color(1, 1, 1, 0.35)
	_set_solid(node, false)
	_hint.visible = true
	_hint.text = "Release to put the %s down   Right click / Esc: put it back" % _kinds[kind].label
	if node is CustomerCounter:
		_hint.text += "   R: turn"
	Config.log_event("Picked up %s" % node.name)


func _process_drag() -> void:
	if not is_instance_valid(_drag_node):
		_end_drag(false)
		return
	if _drag_node is Prop:
		_aim_prop(get_global_mouse_position())
		return
	_aim(get_global_mouse_position())


## Lets go: moves the piece to the aimed cell if it fits there.
func _drop(point: Vector2) -> void:
	if _drag_node is Prop:
		_drop_prop(point)
		return
	_aim(point)
	var node := _drag_node
	var turned := node is CustomerCounter and (node as CustomerCounter).flipped != _flip
	if _origin(_cell).distance_to(_drag_from) < 1.0 and not turned:
		# Put straight back down where it was: that was a click, not a move.
		_end_drag(false, true)
		show_sell_button(node)
		return
	_end_drag(_valid)


func _end_drag(move: bool, quiet := false) -> void:
	if _drag_node is Prop:
		_end_prop_drag(move, quiet)
		return
	var node := _drag_node
	var room := _room
	_drag_node = null
	_press_node = null
	if is_instance_valid(node):
		var old_cells := _cells_of(node)
		if move:
			node.global_position = _origin(_cell)
			if node is CustomerCounter:
				(node as CustomerCounter).flipped = _flip
			Config.log_event("Moved %s to %s" % [node.name, room.to_local(node.global_position)])
			if node is Station:
				(node as Station).relocated()
			for worker in get_tree().get_nodes_in_group("workers"):
				(worker as Worker).on_furniture_moved(node)
		else:
			node.global_position = _drag_from
			if not quiet:
				Config.log_event("Put %s back" % node.name)
		node.modulate = Color.WHITE
		_set_solid(node, true)
		if node is StaticBody2D and room:
			var area := Rect2i(old_cells[0] - Vector2i(1, 2), _kinds[_kind_of(node)].size + Vector2i(2, 3))
			_refresh_grid_later(room, area)
			var new_cells := _cells_of(node)
			_refresh_grid_later(room, Rect2i(new_cells[0] - Vector2i(1, 2), _kinds[_kind_of(node)].size + Vector2i(2, 3)))
	_kind = ""
	_ghost.visible = false
	_hint.visible = false
	queue_redraw()


## Turns a solid piece's collider off while it's carried (so the walk grid
## frees its old cells and it can be put back down near them).
func _set_solid(node: Node2D, solid: bool) -> void:
	var shape := node.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if node is StaticBody2D and shape:
		shape.set_deferred("disabled", not solid)
		if not solid and _room:
			var cells := _cells_of(node)
			var size: Vector2i = _kinds[_kind_of(node)].size
			for y in size.y:
				for x in size.x:
					_room.set_cell_solid(cells[0] + Vector2i(x, y), false)


# --- Moving decor (Props) ----------------------------------------------------------

## True for a prop that can be picked up: solid floor furniture in the
## store (not wall decorations, nor things resting on another prop).
func is_movable_prop(prop: Prop) -> bool:
	if prop == null or prop.is_queued_for_deletion() or not prop.solid or prop.lift > 0.0 or prop.texture == null:
		return false
	var room := _room_of(prop)
	return room != null and room.room_id == &"store"


## The movable prop drawn under a (global) point in a room, front-most
## (lowest on screen) first, or null.
func _prop_at(point: Vector2, room: Room) -> Prop:
	if room == null:
		return null
	var best: Prop = null
	for node in room.find_children("*", "Prop", true, false):
		var prop := node as Prop
		if not is_movable_prop(prop):
			continue
		var size := prop.texture.get_size()
		var art := Rect2(prop.global_position + Vector2(-floorf(size.x / 2.0), -size.y), size)
		if art.has_point(point) and (best == null or prop.global_position.y > best.global_position.y):
			best = prop
	return best


## A prop's floor footprint (global) if its origin were at `origin`.
func _prop_rect(prop: Prop, origin: Vector2) -> Rect2:
	if prop == null:
		return Rect2()
	return Rect2(origin - Vector2(prop.footprint.x / 2.0, prop.footprint.y), prop.footprint)


func _start_prop_drag(prop: Prop) -> void:
	_drag_node = prop
	_drag_from = prop.global_position
	_kind = "prop"
	_price = 0
	_room = _room_of(prop)
	_grab_offset = prop.global_position - _press_pos
	_prop_origin = prop.global_position
	_riders.clear()
	for node in _room.find_children("*", "Prop", true, false):
		var other := node as Prop
		if other != prop and other.lift > 0.0 and not other.solid \
				and other.global_position.distance_to(prop.global_position) <= 2.0:
			_riders.append(other)
	_ghost.texture = prop.texture
	_ghost.flip_h = false
	prop.modulate = Color(1, 1, 1, 0.35)
	for rider in _riders:
		rider.modulate = Color(1, 1, 1, 0.35)
	var shape := prop.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape:
		shape.set_deferred("disabled", true)
	_refresh_grid_later(_room, _prop_cells(prop, prop.global_position).grow(1))
	_hint.visible = true
	_hint.text = "Release to put the %s down   Right click / Esc: put it back" % _prop_label(prop)
	Config.log_event("Picked up %s" % prop.name)


func _prop_label(prop: Prop) -> String:
	return String(prop.name).rstrip("0123456789").capitalize()


## The grid cells (Rect2i) a prop's footprint touches at an origin.
func _prop_cells(prop: Prop, origin: Vector2) -> Rect2i:
	var rect := _prop_rect(prop, origin)
	var a := _room.cell_of(rect.position)
	var b := _room.cell_of(rect.end - Vector2(0.01, 0.01))
	return Rect2i(a, b - a + Vector2i.ONE)


## Snaps the carried prop to the mouse and checks the spot.
func _aim_prop(point: Vector2) -> void:
	var prop := _drag_node as Prop
	_prop_origin = (point + _grab_offset).snapped(Vector2(PROP_SNAP, PROP_SNAP))
	_valid = _can_place_prop(prop, _prop_origin)
	var size := prop.texture.get_size()
	_ghost.visible = true
	_ghost.modulate = VALID_COLOR if _valid else INVALID_COLOR
	_ghost.global_position = _prop_origin + Vector2(-floorf(size.x / 2.0), -size.y)
	queue_redraw()


## A prop can stand where its footprint is on the shop floor, clear of
## walls, furniture and stations, off everyone's working spots and the
## player, and leaves every working spot reachable.
func can_place_prop(prop: Prop, origin: Vector2) -> bool:
	var saved_room := _room
	_room = _room_of(prop)
	var ok := _can_place_prop(prop, origin)
	_room = saved_room
	return ok


func _can_place_prop(prop: Prop, origin: Vector2) -> bool:
	var rect := _prop_rect(prop, origin)
	if not _room.global_rect().encloses(rect):
		return false
	var cells := _prop_cells(prop, origin)
	var stations := _station_cells()
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var c := Vector2i(x, y)
			if not _room.is_buildable(c) or stations.has(c):
				return false
	# Walls and other furniture (its own collider is off while carried).
	var query := PhysicsShapeQueryParameters2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size - Vector2(0.5, 0.5)
	query.shape = box
	query.transform = Transform2D(0.0, rect.get_center())
	query.collision_mask = Room.SOLID_MASK
	query.exclude = [prop.get_rid()]
	if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	var spots := _working_spots()
	for point in spots:
		if _body_rect(point).intersects(rect):
			return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and _body_rect(player.global_position).intersects(rect):
		return false
	# Mark the cells a walker could no longer stand in, and check the spots.
	var blocked: Array[Vector2i] = []
	for y in range(cells.position.y - 1, cells.end.y + 1):
		for x in range(cells.position.x - 1, cells.end.x + 1):
			var c := Vector2i(x, y)
			if _room.is_cell_open(c) and _body_rect(_room.cell_position(c) + Room.WAYPOINT).intersects(rect):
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


## A walker's collision box (global) with its feet at a point.
func _body_rect(feet: Vector2) -> Rect2:
	return Rect2(feet - Vector2(Room.BODY_SIZE.x / 2.0, Room.BODY_SIZE.y), Room.BODY_SIZE)


func _drop_prop(point: Vector2) -> void:
	_aim_prop(point)
	if _prop_origin.distance_to(_drag_from) < 1.0:
		_end_prop_drag(false, true)
		return
	_end_prop_drag(_valid)


func _end_prop_drag(move: bool, quiet := false) -> void:
	var prop := _drag_node as Prop
	var room := _room
	_drag_node = null
	_press_node = null
	if is_instance_valid(prop):
		var old_cells := _prop_cells(prop, _drag_from)
		var target := _prop_origin if move else _drag_from
		var delta := target - prop.global_position
		prop.global_position = target
		for rider in _riders:
			if is_instance_valid(rider):
				rider.global_position += delta
				rider.modulate = Color.WHITE
		prop.modulate = Color.WHITE
		var shape := prop.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape:
			shape.set_deferred("disabled", false)
		if move:
			Config.log_event("Moved %s to %s" % [prop.name, room.to_local(target)])
		elif not quiet:
			Config.log_event("Put %s back" % prop.name)
		if room:
			_refresh_grid_later(room, old_cells.grow(1))
			_refresh_grid_later(room, _prop_cells(prop, prop.global_position).grow(1))
	_riders.clear()
	_kind = ""
	_ghost.visible = false
	_hint.visible = false
	queue_redraw()


# --- Selling -------------------------------------------------------------------------

## True if a worker or a waiting customer is under a (global) point.
func _character_at(point: Vector2) -> bool:
	for group in ["workers", "customers"]:
		for node in get_tree().get_nodes_in_group(group):
			var body := node as Node2D
			if body and Rect2(body.global_position + Vector2(-8, -26), Vector2(16, 30)).has_point(point):
				return true
	return false


## True if a pigeon is under a (global) point (it takes the click).
func _pigeon_at(point: Vector2) -> bool:
	for node in get_tree().get_nodes_in_group("pigeons"):
		if (node as Pigeon).hit(point):
			return true
	return false


## What a piece sells back for.
func refund_for(node: Node2D) -> int:
	return roundi(ShopTab.station_price(_kind_of(node)) * SELL_REFUND)


## Pops a "Sell +Ng" button over a placed piece.
func show_sell_button(node: Node2D) -> void:
	hide_sell_button()
	_sell_node = node
	_sell_popup = Node2D.new()
	_sell_popup.name = "SellPopup"
	add_child(_sell_popup)
	var rect := _rect_of(node)
	_sell_popup.global_position = Vector2(rect.get_center().x, rect.position.y - 14).round()
	var button := UiKit.button("Sell +%dg" % refund_for(node), Vector2(52, 15))
	button.position = Vector2(-26, -15)
	button.pressed.connect(_on_sell_pressed)
	_sell_popup.add_child(button)
	_sell_popup.scale = Vector2(0.4, 0.4)
	_sell_popup.create_tween().tween_property(_sell_popup, "scale", Vector2.ONE, 0.1)


## A click on a Cauldron / Seed Forge opens its book (queue, Auto,
## worker, Sell).
func _open_station_book(station: Station) -> void:
	var book := get_tree().get_first_node_in_group("book_ui") as BookUI
	var player := get_tree().get_first_node_in_group("player") as Player
	if book and player and not book.is_open():
		book.open(station, player)


func hide_sell_button() -> void:
	if is_instance_valid(_sell_popup):
		_sell_popup.queue_free()
	_sell_popup = null
	_sell_node = null


func _on_sell_pressed() -> void:
	var node := _sell_node
	hide_sell_button()
	if is_instance_valid(node):
		sell(node)


## Sells a placed piece for SELL_REFUND of its price. Returns the gold paid
## back (0 if it can't be sold now).
func sell(node: Node2D) -> int:
	var kind := _kind_of(node)
	if kind == "":
		return 0
	if node is CustomerCounter and (node as CustomerCounter).queue_size() > 0:
		Config.log_event("Can't sell %s - customers are lined up at it" % node.name)
		return 0
	var player := get_tree().get_first_node_in_group("player") as Player
	if node is Station and player and player.occupied_station == node:
		Config.log_event("Can't sell %s while you're using it" % node.name)
		return 0
	var refund := refund_for(node)
	var room := _room_of(node)
	var cells := _cells_of(node)
	if node is Station:
		(node as Station).cancel_job()
	node.remove_from_group("stations")
	node.remove_from_group("potion_display")
	node.remove_from_group("customer_counters")
	node.remove_from_group("harvest_baskets")
	for worker in get_tree().get_nodes_in_group("workers"):
		(worker as Worker).on_furniture_removed(node)
	if node is PotionDisplay:
		for id in (node as PotionDisplay).clear_stock():
			PotionDisplay.stock_anywhere(get_tree(), id)
	node.queue_free()
	Inventory.add("gold", refund)
	Ledger.record_refund(refund)
	Config.log_event("Sold %s for %d gold (%d%% of %dg)" % [node.name, refund, roundi(SELL_REFUND * 100), ShopTab.station_price(kind)])
	if node is StaticBody2D and room and not cells.is_empty():
		_refresh_grid_later(room, Rect2i(cells[0] - Vector2i(1, 2), _kinds[kind].size + Vector2i(2, 3)))
	return refund
