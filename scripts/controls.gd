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
	["open_book", "Open / close the Book at Recipes (a station's book when at one)"],
	["hire", "Hire the customer waiting in line next to you (50 gold); or click a waiting customer"],
	["assign_worker", "Cycle the nearby worker's job: Garden > Brewer > Fuser > Server"],
	["build_menu", "Open the Book at the Shop: buy stations, plots and seeds"],
	["seed_inventory", "Open the Book at Seeds: the seeds and herbs you own"],
	["worker_panel", "Open the Book at Workers: reassign workers"],
	["toggle_door", "Open / close the shop door"],
	["next_phase", "Skip to the next phase of the day"],
	["debug_gold", "Debug: add 1000 gold"],
]

## Keys handled outside the InputMap actions above.
const EXTRAS: Array[Array] = [
	["Tab / B / I / P (book open)", "Turn to that tab (closes the book if it's showing)"],
	["Esc", "Pause menu: settings, controls, Main Menu, Quit (pauses the game)"],
	["M / Map button", "Show / hide the minimap"],
	["Esc / X / click outside (book)", "Close the book (the game keeps running behind it)"],
	["Left click (book tabs)", "Turn to the clicked tab"],
	["W / S, E (Recipes)", "Select a recipe, brew it yourself (standing at a station)"],
	["Left click (a station's recipe)", "Queue it for the station's worker (Auto off)"],
	["Auto, < > (a station's book)", "Auto: most valuable in stock. < >: post a worker there"],
	["Left click (Shop)", "Start placing a station / plot / basket"],
	["- / + (Shop seeds)", "Change how many seeds to buy, then click Buy"],
	["Auto (Shop seeds)", "Auto-buy: at 0 seeds, buy up to 20 (herb under cap, 50g kept)"],
	["Auto All (Shop seeds)", "Auto-buy on for every seed (or off for all when all are on)"],
	["Left click (Workers)", "Give that worker the clicked job, or Fire them"],
	["Left click (Sell)", "Sell one herb or potion to the merchant, or All of that kind"],
	["Left click / drag (placing)", "Drop a ghost where you let go; drag a ghost to another cell (click one to remove it)"],
	["Hold left + drag (placing plots)", "Paint ghost plots on every free grass tile you pass over; let go to stop"],
	["Right click (placing)", "Remove the ghost under the mouse (or the last one)"],
	["R (placing / moving a counter)", "Turn the counter round (customers on the other side)"],
	["Right click (a counter)", "Turn a placed counter round (nobody in line)"],
	["Enter (placing)", "Confirm: pay for all the ghosts and build them"],
	["Esc (placing)", "Cancel: drop all the ghosts, nothing is paid"],
	["Left click (seed popup)", "Plant the clicked seed in the plot"],
	["Left drag (a station)", "Pick up a Cauldron, Seed Forge, shelf, counter or basket and move it"],
	["Left drag (store decor)", "Move a table, stool, plant, crate, barrel or cabinet (what's on it comes too)"],
	["Left click / hold (a pigeon)", "Shoo it off, or pick it up and let it go"],
	["Left click (Cauldron / Forge)", "Open its book: queue, Auto, worker, Sell"],
	["Left click (other furniture)", "Show a Sell button over it (33% of its price back)"],
	["Left click (a worker)", "Open its menu: change its job, or fire it"],
	["Hold and drag (a worker)", "Pick up an idle or walking worker and set it down elsewhere"],
	["Mouse wheel", "Zoom the camera out (see more of the room) or back in"],
	["< > / tabs (End of Day)", "Switch between the Summary and the per-worker breakdown"],
	["Left click (a customer)", "Show a Hire button (waiting, or just paid); click it to hire"],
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


## [keys, what they do] for every control, in display order (Pause menu).
static func entries() -> Array[Array]:
	var out: Array[Array] = []
	for entry in ACTIONS:
		out.append([keys_for(entry[0]), entry[1]])
	out.append_array(EXTRAS)
	return out


static func describe() -> String:
	var lines: PackedStringArray = ["=== Controls ==="]
	for entry in ACTIONS:
		lines.append("  %-28s %s" % [keys_for(entry[0]), entry[1]])
	for entry in EXTRAS:
		lines.append("  %-28s %s" % [entry[0], entry[1]])
	return "\n".join(lines)
