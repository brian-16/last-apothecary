class_name PotionDisplay
extends StaticBody2D
## The Display Shelf behind the bar: a physical view of the potions in the
## Inventory, the same counts the HUD shows. It has one slot per potion type
## (the first slot_count of Inventory.potion_types: Healing Draught,
## Strength Tonic, Basic Sludge). A slot shows a little cluster of that
## type's bottles (up to max_bottles; the type's icon from
## res://assets/potions/) on the table top, with the exact count on the
## table front below it.
##
## Anything that changes the Inventory's potions updates it: a brew
## finishing, a Brewer putting a potion on the shelf (add_potion), a sale
## (take_potion). Customers are sold whatever is in stock.
##
## The origin is the bottom centre of the table's footprint (its Y-sort
## origin); the table is solid (layers 1 and 5, like other furniture).

signal stock_changed

@export var slot_count := 3
## Most bottles drawn per slot; the count label gives the exact number.
@export var max_bottles := 4
## Horizontal distance between slot centres on the table top.
@export var slot_spacing := 16.0
## Height of the table top above the origin (where potions stand).
@export var surface_height := 16.0

## Potion type id shown in each slot.
var _slot_types: Array[String] = []
var _count_labels: Array[Label] = []

@onready var _potions: Node2D = $Potions


func _ready() -> void:
	add_to_group("potion_display")
	for type in Inventory.potion_types.slice(0, slot_count):
		_slot_types.append(type.id)
	_make_count_labels()
	Inventory.changed.connect(_on_inventory_changed)
	_rebuild()


## Potions in stock, all types together.
func stock_count() -> int:
	return Inventory.count(Inventory.POTION)


## Potions of one type in stock.
func count_of(id: String) -> int:
	return Inventory.count(id)


## Puts a potion on the shelf (a Brewer delivering it). Always fits: the
## shelf is the stock.
func add_potion(id: String) -> bool:
	Inventory.add(id)
	return true


## Sells one potion (a random stocked type): returns its type id, or "" if
## there are none.
func take_potion() -> String:
	var stocked: Array[String] = []
	for type in Inventory.potion_types:
		if Inventory.count(type.id) > 0:
			stocked.append(type.id)
	if stocked.is_empty():
		return ""
	var id: String = stocked.pick_random()
	Inventory.remove_all({id: 1})
	return id


func _on_inventory_changed(item: String, _count: int) -> void:
	if Inventory.is_potion(item):
		_rebuild()


func _slot_x(i: int) -> float:
	return -slot_spacing * (slot_count - 1) / 2.0 + i * slot_spacing


## A count label per slot on the table front, below the slot.
func _make_count_labels() -> void:
	for i in _slot_types.size():
		var label := Label.new()
		label.name = "Count%d" % (i + 1)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(roundf(_slot_x(i) - 8.0), -surface_height + 1.0)
		label.size = Vector2(16, 10)
		label.z_index = 1
		add_child(label)
		_count_labels.append(label)


## Recreates the potion sprites: per slot a back row then a front row of
## two, so a well-stocked slot reads as a little cluster of bottles.
func _rebuild() -> void:
	for child in _potions.get_children():
		_potions.remove_child(child)
		child.queue_free()
	for i in _slot_types.size():
		var id := _slot_types[i]
		var count := Inventory.count(id)
		_count_labels[i].text = str(count) if count > 0 else ""
		var icon_path: String = Inventory.type_info(id).get("icon", "")
		var texture := load(icon_path) as Texture2D if icon_path != "" else null
		for n in mini(count, max_bottles):
			var sprite := Sprite2D.new()
			sprite.name = "%s_%d" % [id, n + 1]
			sprite.texture = texture
			sprite.centered = false
			var size := texture.get_size() if texture else Vector2(8, 12)
			var back: bool = n < 2
			var x: float = _slot_x(i) + (-3.0 if n % 2 == 0 else 3.0)
			var y: float = -surface_height - (4.0 if back else 0.0)
			sprite.position = Vector2(roundf(x - size.x / 2.0), y - size.y)
			_potions.add_child(sprite)
	# Back row first so the front row draws over it.
	var sprites := _potions.get_children()
	sprites.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.y < b.position.y)
	for i in sprites.size():
		_potions.move_child(sprites[i], i)
	stock_changed.emit()
