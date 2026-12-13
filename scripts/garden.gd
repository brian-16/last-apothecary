class_name Garden
extends Room
## The terraced garden: three stepped terraces of plots against the top
## treeline, one flight of stone stairs up their middle (see
## tools/build_levels.py). The terrace walls and curbs collide, so workers
## can't walk straight lines across the hill: they ask route() for a path
## over a grid of the room's 16 px cells, which goes round the walls and up
## the stairs.

const CELL := 16
const COLS := 30
const ROWS := 17
## Where in its cell a waypoint lies: centred across, 12 px down, so a
## walker's 12x8 body (feet at the point) clears the cell's edges instead of
## grazing the wall above and catching on its corners.
const WAYPOINT := Vector2(8, 12)

## Room cells (x, y) a walker can't stand in: hedge, terrace walls (not the
## stairs), curbs and solid props. Written by the level generator.
@export var blocked_cells: PackedVector2Array

var _grid := AStarGrid2D.new()


func _ready() -> void:
	_grid.region = Rect2i(0, 0, COLS, ROWS)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = WAYPOINT
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for cell in blocked_cells:
		_grid.set_point_solid(Vector2i(cell))


## Waypoints (global) from one global point to another: a point in each
## cell between them (see WAYPOINT), then the target itself. If the
## target's cell is blocked the path ends at the nearest open cell instead.
func route(from: Vector2, to: Vector2) -> Array[Vector2]:
	var start := _open_cell(_cell_of(from))
	var goal_cell := _cell_of(to)
	var goal := _open_cell(goal_cell)
	var path: Array[Vector2] = []
	var cells := _grid.get_id_path(start, goal)
	for i in range(1, cells.size()):
		path.append(to_global(_grid.get_point_position(cells[i])))
	if goal == goal_cell:
		if not path.is_empty():
			path.pop_back()  # walk to the exact point instead of its cell centre
		path.append(to)
	elif path.is_empty():
		path.append(to_global(_grid.get_point_position(goal)))
	return path


## A random spot (global) in an open cell inside the given global rect.
func random_open_point(area: Rect2) -> Vector2:
	var cells: Array[Vector2i] = []
	var a := _cell_of(area.position)
	var b := _cell_of(area.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var cell := Vector2i(x, y)
			if _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell):
				cells.append(cell)
	if cells.is_empty():
		return area.get_center()
	var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-3.0, 3.0))
	return to_global(_grid.get_point_position(cells.pick_random()) + jitter)


func _cell_of(global_point: Vector2) -> Vector2i:
	var p := to_local(global_point)
	return Vector2i(clampi(floori(p.x / CELL), 0, COLS - 1), clampi(floori(p.y / CELL), 0, ROWS - 1))


## The cell itself if open, else the nearest open cell.
func _open_cell(cell: Vector2i) -> Vector2i:
	if not _grid.is_point_solid(cell):
		return cell
	for radius in range(1, maxi(COLS, ROWS)):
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
