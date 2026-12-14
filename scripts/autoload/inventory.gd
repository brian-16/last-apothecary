extends Node
## Shop-wide item counts. Starting counts come from data/config.json
## "inventory.starting".
##
## Herbs, seeds and potions are categories with several concrete types
## (data/recipes.json "herbs", "seeds", "potions": [{id, name, ...}]),
## each type counted as its own item, e.g.
## {"Mint": 2, "Root": 1, "healing_draught": 1}.
## The category name stands for "any type" wherever an item is named:
##  - count("herb") is the total of all herb types;
##  - remove_all({"herb": 1}) takes one herb of whichever type is most
##    plentiful (recipe inputs);
##  - add("potion") adds a potion of a random type (recipe outputs).
## Each herb type is capped at inventory.herb_cap (herb_cap()): adding past
## it keeps the count at the cap (Gardeners stop harvesting and planting a
## herb that's at its cap, and auto-buy stops buying its seed).

signal changed(item: String, count: int)

const HERB := "herb"
const POTION := "potion"
const SEED := "seed"

## Category name -> [{id, name, ...}] from config, in display order.
var categories: Dictionary = {}
var herb_types: Array[Dictionary] = []
var potion_types: Array[Dictionary] = []
var seed_types: Array[Dictionary] = []

var _items: Dictionary = {}  # concrete item id -> count
var _herb_cap: int


func _ready() -> void:
	herb_types = _load_types("herbs")
	potion_types = _load_types("potions")
	seed_types = _load_types("seeds")
	categories = {HERB: herb_types, POTION: potion_types, SEED: seed_types}
	_herb_cap = int(Config.get_value("inventory.herb_cap", 50))
	var starting: Variant = Config.get_value("inventory.starting", {})
	if starting is Dictionary:
		for item: String in starting:
			_items[item] = int(starting[item])


func is_category(item: String) -> bool:
	return categories.has(item)


func count(item: String) -> int:
	if is_category(item):
		var total := 0
		for type: Dictionary in categories[item]:
			total += int(_items.get(type.id, 0))
		return total
	return _items.get(item, 0)


## Adds amount of item; a category adds that many random types.
func add(item: String, amount := 1) -> void:
	if is_category(item):
		for i in amount:
			var id := random_type(item)
			if id != "":
				add(id)
		return
	var total := count(item) + amount
	if amount > 0 and is_herb(item) and total > _herb_cap:
		total = maxi(count(item), _herb_cap)
	_items[item] = total
	changed.emit(item, _items[item])


## Adds a recipe's outputs ({item: amount}), resolving categories to random
## types. Returns the concrete items added ({id: amount}).
func add_outputs(outputs: Dictionary) -> Dictionary:
	var added := roll_outputs(outputs)
	for id: String in added:
		add(id, added[id])
	return added


## Resolves a recipe's outputs ({item: amount}) to concrete types without
## adding them: categories become random types. Returns {id: amount}.
func roll_outputs(outputs: Dictionary) -> Dictionary:
	var rolled := {}
	for item: String in outputs:
		for i in int(outputs[item]):
			var id := random_type(item) if is_category(item) else item
			if id != "":
				rolled[id] = int(rolled.get(id, 0)) + 1
	return rolled


func is_potion(id: String) -> bool:
	for type: Dictionary in potion_types:
		if type.id == id:
			return true
	return false


## Most of any one herb type the shop can hold.
func herb_cap() -> int:
	return _herb_cap


## Room left under the cap for a herb type (0 when full).
func herb_room(herb: String) -> int:
	return maxi(_herb_cap - count(herb), 0)


func is_herb(id: String) -> bool:
	for type: Dictionary in herb_types:
		if type.id == id:
			return true
	return false


## A random type id of a category, or "" if it has none.
func random_type(category: String) -> String:
	var types: Array = categories.get(category, [])
	return types.pick_random().id if not types.is_empty() else ""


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
		for i in int(costs[item]):
			_remove_one(_most_plentiful(item) if is_category(item) else item)
	return true


## First item in costs that isn't available, or "" if all are.
func first_missing(costs: Dictionary) -> String:
	for item: String in costs:
		if count(item) < int(costs[item]):
			return item
	return ""


## Display name: a type's configured name, else the item id capitalized.
func display_name(item: String) -> String:
	for types: Array in categories.values():
		for type: Dictionary in types:
			if type.id == item:
				return type.get("name", item)
	return item.capitalize()


## The config entry for a type id, or {} if it isn't one.
func type_info(id: String) -> Dictionary:
	for types: Array in categories.values():
		for type: Dictionary in types:
			if type.id == id:
				return type
	return {}


func _remove_one(item: String) -> void:
	_items[item] = count(item) - 1
	changed.emit(item, _items[item])


func _most_plentiful(category: String) -> String:
	var best := ""
	for type: Dictionary in categories[category]:
		if best == "" or count(type.id) > count(best):
			best = type.id
	return best


func _load_types(key: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var types: Variant = Config.get_value(key, [])
	if types is Array:
		for entry: Variant in types:
			if entry is Dictionary and entry.has("id"):
				out.append(entry)
	return out
