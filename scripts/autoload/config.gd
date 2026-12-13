extends Node
## Loads tunable numbers from data/config.json, plus the crafting data
## (herbs, seeds, potions and station recipes) from data/recipes.json,
## merged in at the top level. Read values with dotted paths:
##   Config.get_value("door.travel_time", 2.0)
##   Config.get_value("recipes.cauldron", [])

const CONFIG_PATH := "res://data/config.json"
const RECIPES_PATH := "res://data/recipes.json"

var _data: Dictionary = {}


func _ready() -> void:
	_data = _load(CONFIG_PATH)
	_data.merge(_load(RECIPES_PATH), true)


func _load(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Config: cannot open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_error("Config: %s is not a JSON object" % path)
	return {}


func get_value(path: String, default: Variant = null) -> Variant:
	var node: Variant = _data
	for key in path.split("."):
		if node is Dictionary and (node as Dictionary).has(key):
			node = node[key]
		else:
			push_warning("Config: missing key '%s', using default %s" % [path, default])
			return default
	return node
