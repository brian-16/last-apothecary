class_name PotionDisplay
extends StaticBody2D
## A Display Shelf: a table holding brewed potions for sale. The store has
## several (more can be bought from the Build menu); each keeps its own
## stock, and the Inventory's potion counts (the HUD) are the total over all
## shelves: add_potion / take_potion change both together.
##
## Each table shows at most MAX_TYPES different potion types (any number of
## bottles of each). Potions reach a table when a Brewer carries them over
## (the nearest table with room for that type: nearest_accepting) or, for
## a brew the player ran, on the emptiest table with room (stock_anywhere).
## With no room anywhere a Brewer holds its potions at the Cauldron until a
## table frees a slot (its last bottle of a type sells) or a new table is
## built; potions nobody is holding (the player's brews, a fired worker's)
## wait in a queue and go out the same way. A worker serving a customer
## walks to the nearest table with stock (nearest_stocked) and takes one.
##
## The shelf draws up to max_bottles bottles (two rows on the table top,
## each its type's icon from res://assets/potions/) and its exact count on
## the table front. The origin is the bottom centre of the table's
## footprint (its Y-sort origin); the table is solid (layers 1 and 5, like
## other furniture). Workers stand STAND_OFFSET from the origin to use it.
##
## Lucky Potions (Inventory.lucky_of) count as their base type here (for
## the two-types rule and count_of); their bottles glow gold with a
## twinkling star over them. take(id) by type gives a regular bottle first.

signal stock_changed

## Where a worker stands to use the shelf, relative to its origin.
const STAND_OFFSET := Vector2(0, 14)
## Footprint used for placement (cells it covers: 4 wide, 1 deep).
const FOOTPRINT := Vector2(54, 8)
## Different potion types one table can show.
const MAX_TYPES := 2

## Potions with no table to go on yet, oldest first (see the class doc).
static var waiting: Array[String] = []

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
	_place_waiting.call_deferred()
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


## The nearest table with room for a potion type, or null if none has.
static func nearest_accepting(tree: SceneTree, from: Vector2, id: String) -> PotionDisplay:
	var best: PotionDisplay = null
	for shelf in all(tree):
		if shelf.can_accept(id) and (best == null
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


## Puts a potion on a table with room for its type (one already showing
## it first, else the emptiest); returns false and queues it in `waiting`
## if no table has room.
static func stock_anywhere(tree: SceneTree, id: String) -> bool:
	var best: PotionDisplay = null
	for shelf in all(tree):
		if not shelf.can_accept(id):
			continue
		var has_type := shelf.count_of(id) > 0
		var best_has := best != null and best.count_of(id) > 0
		if best == null or (has_type and not best_has) \
				or (has_type == best_has and shelf.stock_count() < best.stock_count()):
			best = shelf
	if best:
		best.add_potion(id)
		return true
	waiting.append(id)
	Config.log_event("No display table has room for a %s - it waits for a free slot" % Inventory.display_name(id))
	return false


## Different potion types on this table.
func type_count() -> int:
	var types := {}
	for id in _stock:
		types[Inventory.base_id(id)] = true
	return types.size()


## True if a potion of this type can go on the table: it already shows that
## type, or shows fewer than MAX_TYPES.
func can_accept(id: String) -> bool:
	return count_of(id) > 0 or type_count() < MAX_TYPES


## Potions on this shelf.
func stock_count() -> int:
	return _stock.size()


## Potions of one type on this shelf.
func count_of(id: String) -> int:
	var base := Inventory.base_id(id)
	var n := 0
	for held in _stock:
		if Inventory.base_id(held) == base:
			n += 1
	return n


## Lucky Potions on this shelf.
func lucky_count() -> int:
	var n := 0
	for held in _stock:
		if Inventory.is_lucky(held):
			n += 1
	return n


## Potions waiting for a table, of a type (Lucky ones included).
static func waiting_count(id: String) -> int:
	var base := Inventory.base_id(id)
	var n := 0
	for held in waiting:
		if Inventory.base_id(held) == base:
			n += 1
	return n


## Takes one waiting potion of a type (a regular one first); false if none.
static func take_waiting(id: String) -> bool:
	var index := _index_of_type(waiting, id)
	if index < 0:
		return false
	waiting.remove_at(index)
	return true


## Index of the last potion of id's type in list (exactly id first), or -1.
static func _index_of_type(list: Array[String], id: String) -> int:
	var exact := list.rfind(id)
	if exact >= 0:
		return exact
	var base := Inventory.base_id(id)
	for i in range(list.size() - 1, -1, -1):
		if Inventory.base_id(list[i]) == base:
			return i
	return -1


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
	var id := _stock[randi() % _stock.size()]
	take(id)
	return id


## Takes one potion of a kind off the table (false if it has none): that
## exact id if there is one (a regular bottle for a base id), else a bottle
## of the same type.
func take(id: String) -> bool:
	var index := _index_of_type(_stock, id)
	if index < 0:
		return false
	id = _stock[index]
	_stock.remove_at(index)
	Inventory.remove_all({id: 1})
	_rebuild()
	if count_of(id) == 0:
		_place_waiting.call_deferred()  # a slot just opened
	return true


## Puts queued potions on any table that has room now.
func _place_waiting() -> void:
	if not is_inside_tree():
		return
	var still: Array[String] = []
	var queued := waiting.duplicate()
	waiting.clear()
	for id in queued:
		var shelf := nearest_accepting(get_tree(), global_position, id)
		if shelf:
			shelf.add_potion(id)
		else:
			still.append(id)
	waiting.append_array(still)


## Every potion on this table, for when it's sold: they go to other tables
## (or the waiting queue). The Inventory counts drop with them.
func clear_stock() -> Array[String]:
	var out := _stock.duplicate()
	for id in out:
		Inventory.remove_all({id: 1})
	_stock.clear()
	_rebuild()
	return out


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
		sprite.name = "%s_%d" % [id.replace(":", "_"), n + 1]
		sprite.texture = texture
		sprite.centered = false
		sprite.position = Vector2(roundf(x - size.x / 2.0), y - size.y)
		_potions.add_child(sprite)  # back row first, so the front row draws over it
		if Inventory.is_lucky(id):
			sprite.modulate = Lucky.BOTTLE_TINT
			var star := Lucky.sparkle(0.5)
			star.position = Vector2(size.x / 2.0 + 2.0, 1.0)
			sprite.add_child(star)
	stock_changed.emit()
