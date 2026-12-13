class_name PotionDisplay
extends StaticBody2D
## The Display Shelf behind the bar: brewed potions go into the Inventory,
## and the player stocks them here by standing at the shelf and pressing
## "stock_shelf" (F). The shelf has slot_count slots, one potion type
## each, holding up to per_slot potions, every one shown as a potion
## Sprite2D (the type's icon from res://assets/potions/) on the table top.
## Customers can only be sold what's on the shelf: CounterService calls
## take_potion(), which removes one physical potion.
##
## The origin is the bottom centre of the table's footprint (its Y-sort
## origin); the table is solid (layers 1 and 5, like other furniture).

signal stock_changed

@export var slot_count := 3
@export var per_slot := 4
## Horizontal distance between slot centres on the table top.
@export var slot_spacing := 16.0
## Height of the table top above the origin (where potions stand).
@export var surface_height := 16.0

## [{id, count}] per slot; id "" means the slot is free.
var _slots: Array[Dictionary] = []
var _player_inside: Player

@onready var _potions: Node2D = $Potions
@onready var _hint: Label = $Hint
@onready var _area: Area2D = $InteractArea


func _ready() -> void:
	add_to_group("potion_display")
	for i in slot_count:
		_slots.append({"id": "", "count": 0})
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _update_hint())
	_rebuild()


## Potions on display, all types together.
func stock_count() -> int:
	var total := 0
	for slot in _slots:
		total += slot.count
	return total


## Count of one potion type on display.
func count_of(id: String) -> int:
	for slot in _slots:
		if slot.id == id:
			return slot.count
	return 0


## Moves potions from the Inventory onto the shelf, as many as fit;
## returns how many were placed.
func stock_from_inventory() -> int:
	var placed := 0
	for type in Inventory.potion_types:
		var id: String = type.id
		var have := Inventory.count(id)
		if have <= 0:
			continue
		var slot := _slot_for(id)
		if slot.is_empty():
			continue  # every slot holds another type
		var moved := mini(have, per_slot - int(slot.count))
		if moved <= 0:
			continue
		Inventory.remove_all({id: moved})
		slot.id = id
		slot.count += moved
		placed += moved
	if placed > 0:
		_rebuild()
	return placed


## Puts one potion of type id on the shelf (a Brewer delivering it); returns
## false if there's no room for it.
func add_potion(id: String) -> bool:
	var slot := _slot_for(id)
	if slot.is_empty() or int(slot.count) >= per_slot:
		return false
	slot.id = id
	slot.count += 1
	_rebuild()
	return true


## Sells one potion off the shelf (a random stocked type): removes its
## sprite and returns its type id, or "" if the shelf is empty.
func take_potion() -> String:
	var stocked: Array[Dictionary] = []
	for slot in _slots:
		if slot.count > 0:
			stocked.append(slot)
	if stocked.is_empty():
		return ""
	var slot: Dictionary = stocked.pick_random()
	var id: String = slot.id
	slot.count -= 1
	if slot.count == 0:
		slot.id = ""
	_rebuild()
	return id


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("stock_shelf") or _player_inside == null:
		return
	if not _player_inside.input_enabled or _player_inside.occupied_station != null:
		return
	get_viewport().set_input_as_handled()
	var placed := stock_from_inventory()
	if placed > 0:
		print("Stocked %d potion(s) on the shelf (%d on display)" % [placed, stock_count()])
	elif Inventory.count(Inventory.POTION) == 0:
		print("No potions to stock - brew some first")
	else:
		print("The shelf is full")


## The slot already holding id (one slot per type), else a free one,
## else {}.
func _slot_for(id: String) -> Dictionary:
	for slot in _slots:
		if slot.id == id:
			return slot
	for slot in _slots:
		if slot.id == "":
			return slot
	return {}


## Recreates the potion sprites: per slot a back row then a front row of
## two, so a full slot reads as a little cluster of bottles.
func _rebuild() -> void:
	for child in _potions.get_children():
		child.queue_free()
	var first_x := -slot_spacing * (slot_count - 1) / 2.0
	for i in _slots.size():
		var slot: Dictionary = _slots[i]
		if slot.count <= 0:
			continue
		var icon_path: String = Inventory.type_info(slot.id).get("icon", "")
		var texture := load(icon_path) as Texture2D if icon_path != "" else null
		for n in slot.count:
			var sprite := Sprite2D.new()
			sprite.name = "%s_%d" % [slot.id, n + 1]
			sprite.texture = texture
			sprite.centered = false
			var size := texture.get_size() if texture else Vector2(8, 12)
			var back: bool = n < 2
			var x: float = first_x + i * slot_spacing + (-3.0 if n % 2 == 0 else 3.0)
			var y: float = -surface_height - (4.0 if back else 0.0)
			sprite.position = Vector2(roundf(x - size.x / 2.0), y - size.y)
			_potions.add_child(sprite)
	# Back row first so the front row draws over it.
	var sprites := _potions.get_children()
	sprites.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.y < b.position.y)
	for i in sprites.size():
		_potions.move_child(sprites[i], i)
	stock_changed.emit()
	_update_hint()


func _update_hint() -> void:
	if _hint == null:
		return
	_hint.visible = _player_inside != null
	if stock_count() >= slot_count * per_slot:
		_hint.text = "Shelf full"
	elif Inventory.count(Inventory.POTION) > 0:
		_hint.text = "F: stock shelf"
	else:
		_hint.text = "Shelf: %d" % stock_count()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player_inside = body
		_update_hint()


func _on_body_exited(body: Node2D) -> void:
	if body == _player_inside:
		_player_inside = null
		_update_hint()
