extends Node
## Shop-wide item counts (herbs, potions, seeds...). Starting counts come
## from data/config.json "inventory.starting".
## Potions come in several types (data/config.json "potions": id, name,
## icon), each counted as its own item. A recipe output of POTION means
## "one potion of a random type".

signal changed(item: String, count: int)

const POTION := "potion"

## [{id, name, icon}] from config, in display order.
var potion_types: Array[Dictionary] = []

var _items: Dictionary = {}  # item name -> count


func _ready() -> void:
	var starting: Variant = Config.get_value("inventory.starting", {})
	if starting is Dictionary:
		for item: String in starting:
			_items[item] = int(starting[item])
	var types: Variant = Config.get_value("potions", [])
	if types is Array:
		for entry: Variant in types:
			if entry is Dictionary and entry.has("id"):
				potion_types.append(entry)


func count(item: String) -> int:
	return _items.get(item, 0)


func add(item: String, amount := 1) -> void:
	_items[item] = count(item) + amount
	changed.emit(item, _items[item])


## Adds a recipe's outputs ({item: amount}); each POTION becomes a potion
## of a random type. Returns the items actually added.
func add_outputs(outputs: Dictionary) -> Dictionary:
	var added := {}
	for item: String in outputs:
		for i in int(outputs[item]):
			var real_item := random_potion() if item == POTION else item
			if real_item == "":
				continue
			add(real_item)
			added[real_item] = int(added.get(real_item, 0)) + 1
	return added


## A random potion type id, or "" if none are configured.
func random_potion() -> String:
	return potion_types.pick_random().id if not potion_types.is_empty() else ""


## Potions in stock, all types together.
func potion_count() -> int:
	var total := 0
	for type in potion_types:
		total += count(type.id)
	return total


## Removes one potion of a random type in stock; returns its id, or "" if
## there are none.
func take_potion() -> String:
	var in_stock: Array[String] = []
	for type in potion_types:
		if count(type.id) > 0:
			in_stock.append(type.id)
	if in_stock.is_empty():
		return ""
	var id: String = in_stock.pick_random()
	remove_all({id: 1})
	return id


## Display name for an item: a potion type's configured name, else the id.
func display_name(item: String) -> String:
	for type in potion_types:
		if type.id == item:
			return type.name
	return item


## True if every item in costs ({item: amount}) is available.
func has_all(costs: Dictionary) -> bool:
	for item: String in costs:
		if count(item) < int(costs[item]):
			return false
	return true


## Removes every item in costs if all are available; returns false (and
## removes nothing) otherwise.
func remove_all(costs: Dictionary) -> bool:
	if not has_all(costs):
		return false
	for item: String in costs:
		_items[item] = count(item) - int(costs[item])
		changed.emit(item, _items[item])
	return true


## First item in costs that isn't available, or "" if all are.
func first_missing(costs: Dictionary) -> String:
	for item: String in costs:
		if count(item) < int(costs[item]):
			return item
	return ""
