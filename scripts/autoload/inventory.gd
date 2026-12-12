extends Node
## Shop-wide item counts (herbs, potions, seeds...). Starting counts come
## from data/config.json "inventory.starting".

signal changed(item: String, count: int)

var _items: Dictionary = {}  # item name -> count


func _ready() -> void:
	var starting: Variant = Config.get_value("inventory.starting", {})
	if starting is Dictionary:
		for item: String in starting:
			_items[item] = int(starting[item])


func count(item: String) -> int:
	return _items.get(item, 0)


func add(item: String, amount := 1) -> void:
	_items[item] = count(item) + amount
	changed.emit(item, _items[item])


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
