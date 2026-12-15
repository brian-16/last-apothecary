extends Node
## Loads tunable numbers from data/config.json, plus the crafting data
## (herbs, seeds, potions and station recipes) from data/recipes.json,
## merged in at the top level. Read values with dotted paths:
##   Config.get_value("door.travel_time", 2.0)
##   Config.get_value("recipes.cauldron", [])

const CONFIG_PATH := "res://data/config.json"
const RECIPES_PATH := "res://data/recipes.json"

var _data: Dictionary = {}
## Print the play-by-play event log (who planted what, every customer in
## line, each sale...)? Off by default (data/config.json debug.log_events):
## a print costs milliseconds (stdout is synchronous), and a big staff
## logs many lines a second, which was a large part of the lag in a busy
## shop. Flip it at runtime to trace things while testing.
var log_events := false


func _ready() -> void:
	_data = _load(CONFIG_PATH)
	_data.merge(_load(RECIPES_PATH), true)
	log_events = bool(get_value("debug.log_events", false))


## Logs one play-by-play event line, if log_events is on.
func log_event(message: String) -> void:
	if log_events:
		print(message)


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
