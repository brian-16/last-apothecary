class_name Controls
extends RefCounted
## The game's controls, printed to the console at startup (Main). Keys are
## read from the InputMap, so the list always matches project.godot; keep
## CONTROLS.md (repo root) in step when adding an action.

## [input action, what it does], in display order.
const ACTIONS: Array[Array] = [
	["move_up", "Move up"],
	["move_down", "Move down"],
	["move_left", "Move left"],
	["move_right", "Move right"],
	["interact", "Interact: open a station's book, brew/fuse in it, sell to a customer at a counter, pick a seed for an empty garden plot"],
	["open_book", "Open / close the station book"],
	["hire", "Hire the customer waiting in line next to you (50 gold)"],
	["assign_worker", "Cycle the nearby worker's job: Garden > Brewer > Fuser > Server"],
	["build_menu", "Open / close the Build & Seed Shop (pauses the game)"],
	["seed_inventory", "Show / hide the Seed Inventory"],
	["worker_panel", "Open / close the Worker panel (reassign workers)"],
	["toggle_door", "Open / close the shop door"],
	["next_phase", "Skip to the next phase of the day"],
	["debug_gold", "Debug: add 1000 gold"],
]

## Keys handled outside the InputMap actions above.
const EXTRAS: Array[Array] = [
	["W / S (book open)", "Select a recipe"],
	["Esc (book open)", "Close the book"],
	["Left click (book open)", "Brew/fuse the clicked recipe"],
	["Left click (shop open)", "Buy the clicked station or seed"],
	["Left click (placing)", "Place the bought station / plot"],
	["Right click / Esc (placing)", "Cancel placing (refunds the gold)"],
	["Left click (seed popup)", "Plant the clicked seed in the plot"],
	["Left click (Worker panel)", "Give that worker the clicked job"],
]


## "E / Space" style list of the keys bound to an action.
static func keys_for(action: StringName) -> String:
	var names: PackedStringArray = []
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key == null:
			continue
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		names.append(OS.get_keycode_string(code))
	return " / ".join(names)


static func describe() -> String:
	var lines: PackedStringArray = ["=== Controls ==="]
	for entry in ACTIONS:
		lines.append("  %-28s %s" % [keys_for(entry[0]), entry[1]])
	for entry in EXTRAS:
		lines.append("  %-28s %s" % [entry[0], entry[1]])
	return "\n".join(lines)
