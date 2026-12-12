extends Node
## Loads tunable numbers from data/config.json. Read values with dotted paths:
##   Config.get_value("door.travel_time", 2.0)

const CONFIG_PATH := "res://data/config.json"

var _data: Dictionary = {}


func _ready() -> void:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		push_error("Config: cannot open %s (%s)" % [CONFIG_PATH, error_string(FileAccess.get_open_error())])
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_data = parsed
	else:
		push_error("Config: %s is not a JSON object" % CONFIG_PATH)


func get_value(path: String, default: Variant = null) -> Variant:
	var node: Variant = _data
	for key in path.split("."):
		if node is Dictionary and (node as Dictionary).has(key):
			node = node[key]
		else:
			push_warning("Config: missing key '%s', using default %s" % [path, default])
			return default
	return node
