class_name Garden
extends Room
## The terraced garden: three stepped terraces against the top treeline, one
## flight of stone stairs up their middle, a meadow below and a ruined field
## to the east (see tools/build_levels.py); bigger than the screen, so the
## camera follows the player round it. The
## terrace walls and curbs collide, so workers walk Room.route() paths round
## the walls and up the stairs (blocked_cells comes from the generator).
##
## Plots: the garden starts with a few; the player places more from the
## Build menu (can_place_plot / add_plot) on any free soil or grass cell
## (plantable_cells: not the path, stairs, walls, a stone or other clutter),
## one plot per cell. Grass tufts don't count: a plot laid over one hides
## it. Pressing interact (E) next to an empty plot opens the SeedPopup to
## pick one of the player's seeds for it.

const PLOT_SCENE := preload("res://scenes/Crop.tscn")
## How close (px, from the player's feet to the plot's centre) the player
## must be to choose a seed for a plot.
const PLOT_REACH := 22.0

## Cells (x, y) where a plot may be placed. Written by the level generator.
@export var plantable_cells: PackedVector2Array

var _plantable := {}  # Vector2i -> true

@onready var _plots: Node = $Plots


func _ready() -> void:
	super()
	for cell in plantable_cells:
		_plantable[Vector2i(cell)] = true
	for crop in plots():
		_hide_tufts(cell_of(crop.global_position + Vector2(8, 8)))


func plots() -> Array[Crop]:
	var out: Array[Crop] = []
	for child in _plots.get_children():
		if child is Crop and not child.is_queued_for_deletion():
			out.append(child as Crop)
	return out


## True if a new plot can go in this cell: plantable ground, no plot there
## yet.
func can_place_plot(cell: Vector2i) -> bool:
	if not _plantable.has(cell) or not is_cell_open(cell):
		return false
	for crop in plots():
		if cell_of(crop.global_position + Vector2(8, 8)) == cell:
			return false
	for basket in HarvestBasket.all(get_tree()):
		var top_left := cell_of(basket.global_position - Vector2(HarvestBasket.FOOTPRINT.x / 2.0, HarvestBasket.FOOTPRINT.y) + Vector2.ONE)
		if Rect2i(top_left, Vector2i(2, 2)).has_point(cell):
			return false
	return true


## Puts a new empty plot in a cell; returns it.
func add_plot(cell: Vector2i) -> Crop:
	var crop: Crop = PLOT_SCENE.instantiate()
	crop.name = "Plot%d" % (_plots.get_child_count() + 1)
	_plots.add_child(crop)
	crop.position = Vector2(cell) * CELL
	_hide_tufts(cell)
	return crop


## Hides the grass tufts standing in a cell (a plot now covers it).
func _hide_tufts(cell: Vector2i) -> void:
	for node in get_node("Decor").get_children():
		var prop := node as Node2D
		if prop and String(prop.name).begins_with("Tuft") and cell_of(prop.global_position - Vector2(0, 1)) == cell:
			prop.visible = false


## The empty, unreserved plot nearest the player's feet within reach, or null.
func plot_for_seed(feet: Vector2) -> Crop:
	var best: Crop = null
	var best_dist := PLOT_REACH
	for crop in plots():
		if not crop.can_reserve():
			continue
		var dist := feet.distance_to(crop.global_position + Vector2(8, 8))
		if dist <= best_dist:
			best = crop
			best_dist = dist
	return best


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not player.input_enabled or not contains(player.global_position):
		return
	var crop := plot_for_seed(player.global_position)
	if crop == null:
		return
	var popup := get_tree().get_first_node_in_group("seed_popup") as SeedPopup
	if popup:
		get_viewport().set_input_as_handled()
		popup.open(crop)
