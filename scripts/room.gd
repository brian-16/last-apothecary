class_name Room
extends Node2D
## Root of a room scene (Store, Garden). Arrival points are Marker2D
## children of "Spawns", named after the room you arrive from.
##
## A room is cols x rows cells of 16 px from its origin; the camera follows
## the player inside that rect (a room the size of the screen stays still).
## Walkers (workers, customers) ask route() for a path over a grid of those
## cells: a cell is solid if it is listed in blocked_cells (written by the
## level generator) or, with probe_physics, if a walker's body standing in
## it would hit a wall or furniture collider (layer 1). Things placed at
## runtime (Build menu) call refresh_area() to re-probe the cells they
## cover.

const CELL := 16
## Where in its cell a waypoint lies: centred across, 12 px down, so a
## walker's 14x10 body (feet at the point) clears the cell's edges instead
## of grazing the wall above and catching on its corners.
const WAYPOINT := Vector2(8, 12)
## A walker's body (its bottom at the feet): the collision box of the
## player, workers and customers, sized for their CHARACTER_SCALE art.
const BODY_SIZE := Vector2(14, 10)
## Collision layer of walls and furniture.
const SOLID_MASK := 1

@export var room_id: StringName
@export var cols := 30
@export var rows := 17
## Room cells (x, y) a walker can't stand in.
@export var blocked_cells: PackedVector2Array
## Also mark cells solid by testing the walker body against colliders.
@export var probe_physics := false
## Cell rects where the Build menu may place furniture (store floor).
@export var build_rects: Array[Rect2i] = []

var _grid := AStarGrid2D.new()
var _probe_shape := RectangleShape2D.new()


func _ready() -> void:
	_grid.region = Rect2i(0, 0, cols, rows)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = WAYPOINT
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for cell in blocked_cells:
		_grid.set_point_solid(Vector2i(cell))
	_probe_shape.size = BODY_SIZE
	if probe_physics:
		_probe_when_ready.call_deferred()


func _probe_when_ready() -> void:
	# Static bodies join the physics space during the first physics frame.
	await get_tree().physics_frame
	await get_tree().physics_frame
	refresh_area(Rect2i(0, 0, cols, rows))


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


## The room's area in global coordinates.
func global_rect() -> Rect2:
	return Rect2(global_position, Vector2(cols, rows) * CELL)


## Called by Main as the camera arrives at / leaves this room. A
## CanvasModulate tints the whole canvas, not just its room, so a room's own
## ambience (the store's warm dim light) is only on while it's on screen.
func set_current(current: bool) -> void:
	for node in find_children("*", "CanvasModulate", false, false):
		(node as CanvasModulate).visible = current


# --- Walk grid ------------------------------------------------------------------

## Waypoints (global) from one global point to another: a point in each
## cell between them (see WAYPOINT), then the target itself. If the
## target's cell is blocked the path ends at the nearest open cell instead.
func route(from: Vector2, to: Vector2) -> Array[Vector2]:
	var start := _open_cell(cell_of(from))
	var goal_cell := cell_of(to)
	var goal := _open_cell(goal_cell)
	var path: Array[Vector2] = []
	var cells := _grid.get_id_path(start, goal, true)
	for i in range(1, cells.size()):
		path.append(to_global(_grid.get_point_position(cells[i])))
	if goal == goal_cell:
		if not path.is_empty():
			path.pop_back()  # walk to the exact point instead of its cell centre
		path.append(to)
	elif path.is_empty():
		path.append(to_global(_grid.get_point_position(goal)))
	return path


## True if a walker can get from one global point to the other.
func is_reachable(from: Vector2, to: Vector2) -> bool:
	var start := _open_cell(cell_of(from))
	var goal := cell_of(to)
	if _grid.is_point_solid(goal):
		return false
	var cells := _grid.get_id_path(start, goal)
	return not cells.is_empty() and cells[-1] == goal


## A random spot (global) in an open cell inside the given global rect.
func random_open_point(area: Rect2) -> Vector2:
	var cells: Array[Vector2i] = []
	var a := cell_of(area.position)
	var b := cell_of(area.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var cell := Vector2i(x, y)
			if _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell):
				cells.append(cell)
	if cells.is_empty():
		return area.get_center()
	var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-3.0, 3.0))
	return to_global(_grid.get_point_position(cells.pick_random()) + jitter)


## A spot (global, a cell's waypoint exactly) for an idle stroll inside
## the global rect: an open cell whose four neighbours are open too (so
## the walker isn't brushing a wall or furniture corner when it stops),
## that can be reached from `from` and is at least min_dist away. Falls
## back to random_open_point if nowhere fits.
func random_roam_point(area: Rect2, from: Vector2, min_dist := 0.0) -> Vector2:
	var cells: Array[Vector2i] = []
	var a := cell_of(area.position)
	var b := cell_of(area.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var cell := Vector2i(x, y)
			if _roomy(cell):
				cells.append(cell)
	cells.shuffle()
	var start := _open_cell(cell_of(from))
	for cell in cells:
		var point := to_global(_grid.get_point_position(cell))
		if point.distance_to(from) < min_dist:
			continue
		var steps := _grid.get_id_path(start, cell)
		if not steps.is_empty() and steps[-1] == cell:
			return point
	return random_open_point(area)


## The open floor point (a cell's waypoint) nearest a global point.
func nearest_open_point(global_point: Vector2) -> Vector2:
	return to_global(_grid.get_point_position(_open_cell(cell_of(global_point))))


func _roomy(cell: Vector2i) -> bool:
	for c in [cell, cell + Vector2i.LEFT, cell + Vector2i.RIGHT, cell + Vector2i.UP, cell + Vector2i.DOWN]:
		if not _grid.is_in_boundsv(c) or _grid.is_point_solid(c):
			return false
	return true


## The cell (room grid coordinates) under a global point, clamped to the room.
func cell_of(global_point: Vector2) -> Vector2i:
	var p := to_local(global_point)
	return Vector2i(clampi(floori(p.x / CELL), 0, cols - 1), clampi(floori(p.y / CELL), 0, rows - 1))


## True if the global point lies inside the room.
func contains(global_point: Vector2) -> bool:
	return global_rect().has_point(global_point)


## True if the Build menu may put furniture on this cell (floor inside one
## of build_rects; it may still be taken).
func is_buildable(cell: Vector2i) -> bool:
	for rect in build_rects:
		if rect.has_point(cell):
			return true
	return false


func is_cell_open(cell: Vector2i) -> bool:
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


## Global top-left corner of a cell.
func cell_position(cell: Vector2i) -> Vector2:
	return to_global(Vector2(cell) * CELL)


func set_cell_solid(cell: Vector2i, solid: bool) -> void:
	if _grid.is_in_boundsv(cell):
		_grid.set_point_solid(cell, solid)


## Re-tests the cells in a rect (grid coordinates) against the colliders
## (blocked_cells stay solid). Call after adding or removing furniture.
func refresh_area(cells: Rect2i) -> void:
	var space := get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _probe_shape
	query.collision_mask = SOLID_MASK
	query.collide_with_areas = false
	var fixed := {}
	for cell in blocked_cells:
		fixed[Vector2i(cell)] = true
	var area := cells.intersection(Rect2i(0, 0, cols, rows))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if fixed.has(cell):
				continue
			var feet := to_global(Vector2(cell) * CELL + WAYPOINT)
			query.transform = Transform2D(0.0, feet - Vector2(0, BODY_SIZE.y / 2.0))
			# Only walls, furniture and solid tiles are on SOLID_MASK.
			_grid.set_point_solid(cell, not space.intersect_shape(query, 1).is_empty())


## The cell itself if open, else the nearest open cell.
func _open_cell(cell: Vector2i) -> Vector2i:
	if not _grid.is_point_solid(cell):
		return cell
	for radius in range(1, maxi(cols, rows)):
		var best := Vector2i(-1, -1)
		var best_dist := INF
		for y in range(cell.y - radius, cell.y + radius + 1):
			for x in range(cell.x - radius, cell.x + radius + 1):
				var c := Vector2i(x, y)
				if _grid.is_in_boundsv(c) and not _grid.is_point_solid(c):
					var dist := Vector2(c - cell).length()
					if dist < best_dist:
						best = c
						best_dist = dist
		if best.x >= 0:
			return best
	return cell
