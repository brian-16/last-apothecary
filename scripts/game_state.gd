class_name GameState
extends RefCounted
## Starting and leaving a run. The world (rooms, stations, plots, workers,
## customers, the day) lives in Main.tscn and is rebuilt fresh every time
## it's loaded; what outlives a scene change - the autoloads (Inventory,
## Rating) and the static caches some classes share - is put back to its
## starting values here, so a New Game is always Day 1 Morning from scratch.

const TITLE_SCENE := "res://scenes/TitleScreen.tscn"
const MAIN_SCENE := "res://scenes/Main.tscn"


## Resets every piece of state that survives a scene change.
static func reset() -> void:
	Inventory.reset()
	Rating.reset()
	Ledger.reset()
	PotionDisplay.waiting.clear()
	SeedAutoBuy.targets.clear()
	Worker.reset_shared()


## Resets all state and loads the game at Day 1 Morning.
static func new_game(tree: SceneTree) -> void:
	tree.paused = false
	reset()
	tree.change_scene_to_file(MAIN_SCENE)


## Leaves the run and goes back to the Title Screen.
static func to_title(tree: SceneTree) -> void:
	tree.paused = false
	tree.change_scene_to_file(TITLE_SCENE)


## Puts the window back to its normal rendering (Main's zoom changes it).
static func reset_window(window: Window) -> void:
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.oversampling_override = 0.0
