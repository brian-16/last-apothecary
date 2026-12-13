class_name PotionDisplay
extends StaticBody2D
## A Display Shelf: a table holding brewed potions for sale. The store has
## several (more can be bought from the Build menu); each keeps its own
## stock, and the Inventory's potion counts (the HUD) are the total over all
## shelves: add_potion / take_potion change both together.
##
## Potions reach a shelf when a Brewer carries them over (it picks the
## nearest shelf) or, for a brew the player ran, on whichever shelf holds
## fewest (stock_anywhere). A worker serving a customer walks to the nearest
## shelf with stock (nearest_stocked) and takes one bottle.
##
## The shelf draws up to max_bottles bottles (two rows on the table top,
## each its type's icon from res://assets/potions/) and its exact count on
## the table front. The origin is the bottom centre of the table's
## footprint (its Y-sort origin); the table is solid (layers 1 and 5, like
## other furniture). Workers stand STAND_OFFSET from the origin to use it.

signal stock_changed

## Where a worker stands to use the shelf, relative to its origin.
const STAND_OFFSET := Vector2(0, 14)
## Footprint used for placement (cells it covers: 4 wide, 1 deep).
const FOOTPRINT := Vector2(54, 8)

## Most bottles drawn; the count label gives the exact number.
@export var max_bottles := 12
## Horizontal distance between bottles in a row.
@export var bottle_spacing := 8.0
## Height of the table top above the origin (where potions stand).
@export var surface_height := 16.0

var _stock: Array[String] = []  # potion type ids, oldest first
var _count_label: Label

@onready var _potions: Node2D = $Potions


func _ready() -> void:
	add_to_group("potion_display")
	_count_label = Label.new()
	_count_label.name = "Count"
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.position = Vector2(-12, -surface_height + 1.0)
	_count_label.size = Vector2(24, 10)
	_count_label.z_index = 1
	add_child(_count_label)
	_rebuild()


static func all(tree: SceneTree) -> Array[PotionDisplay]:
	var out: Array[PotionDisplay] = []
	for node in tree.get_nodes_in_group("potion_display"):
		if not node.is_queued_for_deletion():
			out.append(node as PotionDisplay)
	return out


## The shelf with stock nearest a point, or null if every shelf is empty.
static func nearest_stocked(tree: SceneTree, from: Vector2) -> PotionDisplay:
	var best: PotionDisplay = null
	for shelf in all(tree):
		if shelf.stock_count() > 0 and (best == null
				or from.distance_to(shelf.global_position) < from.distance_to(best.global_position)):
			best = shelf
	return best


## The shelf nearest a point (stocked or not), or null if there are none.
static func nearest(tree: SceneTree, from: Vector2) -> PotionDisplay:
	var best: PotionDisplay = null
	for shelf in all(tree):
		if best == null or from.distance_to(shelf.global_position) < from.distance_to(best.global_position):
			best = shelf
	return best


## Puts a potion on the emptiest shelf (or straight into the Inventory if
## the store has no shelf).
static func stock_anywhere(tree: SceneTree, id: String) -> void:
	var best: PotionDisplay = null
	for shelf in all(tree):
		if best == null or shelf.stock_count() < best.stock_count():
			best = shelf
	if best:
		best.add_potion(id)
	else:
		Inventory.add(id)


## Potions on this shelf.
func stock_count() -> int:
	return _stock.size()


## Potions of one type on this shelf.
func count_of(id: String) -> int:
	return _stock.count(id)


## Puts a potion on the shelf.
func add_potion(id: String) -> bool:
	_stock.append(id)
	Inventory.add(id)
	_rebuild()
	return true


## Takes one potion (a random stocked type): returns its type id, or "" if
## the shelf is empty.
func take_potion() -> String:
	if _stock.is_empty():
		return ""
	var index := randi() % _stock.size()
	var id := _stock[index]
	_stock.remove_at(index)
	Inventory.remove_all({id: 1})
	_rebuild()
	return id


## Where a worker stands to use the shelf (global).
func stand_position() -> Vector2:
	return global_position + STAND_OFFSET


## Recreates the bottle sprites: a back row then a front row, so a full
## shelf reads as rows of bottles.
func _rebuild() -> void:
	for child in _potions.get_children():
		_potions.remove_child(child)
		child.queue_free()
	_count_label.text = str(_stock.size()) if not _stock.is_empty() else ""
	var per_row := ceili(max_bottles / 2.0)
	var shown := mini(_stock.size(), max_bottles)
	for n in shown:
		var id := _stock[n]
		var icon_path: String = Inventory.type_info(id).get("icon", "")
		var texture := load(icon_path) as Texture2D if icon_path != "" else null
		var size := texture.get_size() if texture else Vector2(8, 12)
		var back := n < per_row
		var col := n % per_row
		var x := -bottle_spacing * (per_row - 1) / 2.0 + col * bottle_spacing
		var y := -surface_height - (4.0 if back else 0.0)
		var sprite := Sprite2D.new()
		sprite.name = "%s_%d" % [id, n + 1]
		sprite.texture = texture
		sprite.centered = false
		sprite.position = Vector2(roundf(x - size.x / 2.0), y - size.y)
		_potions.add_child(sprite)  # back row first, so the front row draws over it
	stock_changed.emit()
