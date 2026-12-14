class_name Station
extends Area2D
## A crafting station (Seed Forge, Cauldron). Its recipe book (design doc
## §7: all recipe knowledge lives in the stations) comes from
## data/recipes.json "recipes.<config_key>": [{id, name, inputs, outputs,
## job_time}]. Standing on the station, "open_book" (Tab) or "interact" (E)
## opens the book; recipes are started from there.
##
## A job is run by an occupant: the player, or the Worker assigned to the
## station (a Brewer at the Cauldron, a Fuser at the Seed Forge). With an
## assigned worker standing at the station, recipes started from the book
## go to the worker, so the player can walk away while it runs; the worker
## also starts recipes on its own whenever the station is idle, choosing
## what the shop needs most (pick_auto_recipe).
##
## Cancellation Rule (design doc §2): the job needs its occupant for the full
## duration. If the occupant is off the station for longer than
## stations.leave_grace seconds, the job is cancelled and its inputs are
## lost (no refund). One body per station, one station per body.

signal job_started
signal job_completed
signal job_cancelled

## Word used in messages: "Brew" (Cauldron) or "Fuse" (Seed Forge).
@export var job_name := "Brew"
## Key under "recipes" in data/recipes.json holding this station's recipes.
@export var config_key := "cauldron"
@export var book_title := "Cauldron Book"
## Sprite drawn for the station (Cauldron hearth, Seed Forge oven).
@export var texture: Texture2D

const BAR_WIDTH := 32.0
## Sprite modulate while a job runs (brightened so busy stations glow).
const BUSY_MODULATE := Color(1.3, 1.2, 1.05)
const FILL_COLOR := Color(0.3, 0.9, 0.35)
const AWAY_COLOR := Color(0.95, 0.2, 0.2)

var recipes: Array = []
## The Worker posted here (set by the worker when it arrives), or null.
var assigned_worker: Worker

var _leave_grace: float
var _recipe: Dictionary = {}
var _job_time := 1.0

var _player_inside: Player
var _bodies_inside: Array[Node2D] = []
## Player or Worker running the current job (both have occupied_station).
var _occupant: Node2D
var _elapsed := 0.0
var _away_time := 0.0
var _moved_grace := 0.0
## Seconds a moved station waits for its worker to arrive.
const MOVED_GRACE := 8.0

@onready var _body: Sprite2D = $Body
@onready var _bar: Node2D = $Bar
@onready var _bar_fill: ColorRect = $Bar/Fill


func _ready() -> void:
	add_to_group("stations")
	_leave_grace = Config.get_value("stations.leave_grace", 0.5)
	recipes = Config.get_value("recipes.%s" % config_key, [])
	_body.texture = texture
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_show_idle()


## Footprint used for placement (2x2 cells round the origin).
const FOOTPRINT := Vector2(32, 32)


static func all(tree: SceneTree, key: String) -> Array[Station]:
	var out: Array[Station] = []
	for node in tree.get_nodes_in_group("stations"):
		if (node as Station).config_key == key and not node.is_queued_for_deletion():
			out.append(node as Station)
	return out


## The player is standing at this station.
func has_player() -> bool:
	return _player_inside != null


func is_busy() -> bool:
	return _occupant != null


## Who runs a recipe the player starts from the book: the assigned worker
## if it's standing here and free, else the player.
func book_occupant(player: Player) -> Node2D:
	if assigned_worker and assigned_worker in _bodies_inside and assigned_worker.occupied_station == null:
		return assigned_worker
	return player


# _input (not _unhandled_input): Godot's GUI consumes Tab for focus
# navigation before unhandled input runs.
func _input(event: InputEvent) -> void:
	if _player_inside == null or not _player_inside.input_enabled or is_busy():
		return
	if event.is_action_pressed("open_book") or event.is_action_pressed("interact"):
		var book := get_tree().get_first_node_in_group("book_ui") as BookUI
		if book:
			book.open(self, _player_inside)
			get_viewport().set_input_as_handled()


## Starts a recipe if the station and occupant are free and the inputs are
## in stock (they are consumed now). occupant is a Player or Worker.
## Returns true if the job started.
func start_recipe(recipe: Dictionary, occupant: Node2D) -> bool:
	if is_busy() or occupant.get("occupied_station") != null:
		return false
	var inputs: Dictionary = recipe.get("inputs", {})
	if not Inventory.remove_all(inputs):
		print("Not enough %s" % Inventory.display_name(Inventory.first_missing(inputs)))
		return false
	_recipe = recipe
	_job_time = float(recipe.get("job_time", 5.0))
	_start(occupant)
	return true


## The recipe a worker should start on its own, from those whose
## ingredients are in stock (empty if none), by what the shop needs:
##  - Potions (Cauldron): first a potion the display tables are out of or
##    low on (fewer than LOW_STOCK, counting ones waiting for a table) that
##    a table has room for, the dearest first, the scarcest on a tie. Next
##    the dearest potion a table has room for. A potion no table can take
##    only as a last resort (its worker would hold it until a slot frees).
##  - Seeds (Seed Forge): the seed you have fewest of (one you're out of
##    first), the dearest on a tie.
## So Basic Sludge and Mint Seeds, the cheapest, are only made when they
## are what's missing or nothing better can be made.
func pick_auto_recipe() -> Dictionary:
	var best: Dictionary = {}
	var best_score := -INF
	for recipe: Dictionary in recipes:
		if not Inventory.has_all(recipe.get("inputs", {})):
			continue
		var score := _demand_score(recipe)
		if best.is_empty() or score > best_score:
			best = recipe
			best_score = score
	return best


## Potions on display (or queued for a table) below this count are "low".
const LOW_STOCK := 3


## How much the shop wants a recipe's product right now (higher = sooner).
## Tiers are 1000 apart; within a tier, dearer and scarcer score higher.
func _demand_score(recipe: Dictionary) -> float:
	var outputs: Dictionary = recipe.get("outputs", {})
	if outputs.is_empty():
		return -INF
	var id: String = outputs.keys()[0]
	var price: float = float(Inventory.type_info(id).get("price", 0))
	if not Inventory.is_potion(id):
		var have := Inventory.count(id)
		return (1000.0 if have == 0 else 0.0) - have * 10.0 + price / 100.0
	var shelves := PotionDisplay.all(get_tree())
	var stock := PotionDisplay.waiting.count(id)
	var room := shelves.is_empty()  # with no tables, potions go to the Inventory
	for shelf in shelves:
		stock += shelf.count_of(id)
		room = room or shelf.can_accept(id)
	if not room:
		return price  # last resort
	if stock < LOW_STOCK:
		return 2000.0 + price * 10.0 - stock
	return 1000.0 + price - stock * 0.01


func _process(delta: float) -> void:
	if not is_busy():
		return

	_elapsed += delta
	if _moved_grace > 0.0:
		_moved_grace -= delta
	if _occupant in _bodies_inside:
		_away_time = 0.0
		_moved_grace = 0.0
	elif _moved_grace > 0.0:
		_away_time = 0.0  # its worker is walking to the new spot
	else:
		_away_time += delta
		if _away_time > _leave_grace:
			_cancel()
			return

	if _elapsed >= _job_time:
		_complete()
	else:
		_update_bar()


func _start(occupant: Node2D) -> void:
	_occupant = occupant
	_occupant.set("occupied_station", self)
	_elapsed = 0.0
	_away_time = 0.0
	_body.modulate = BUSY_MODULATE
	_bar.visible = true
	_update_bar()
	print("%s Started: %s%s" % [job_name, _recipe.get("name", "?"),
		" (by the %s)" % occupant.get("assignment_name") if occupant is Worker else ""])
	job_started.emit()


## The products go to the Inventory, except what a Worker occupant takes
## to carry (a Brewer carries its potions to a Display Shelf). Potions from
## a brew the player ran go straight onto the emptiest shelf.
func _complete() -> void:
	var made := Inventory.roll_outputs(_recipe.get("outputs", {}))
	var names: PackedStringArray = []
	for item: String in made:
		names.append("%d %s" % [made[item], Inventory.display_name(item)])
	print("%s Complete: %s -> %s" % [job_name, _recipe.get("name", "?"), ", ".join(names)])
	var rest := made
	if _occupant is Worker:
		rest = (_occupant as Worker).take_products(made)
	for item: String in rest:
		if Inventory.is_potion(item):
			for i in int(rest[item]):
				PotionDisplay.stock_anywhere(get_tree(), item)
		else:
			Inventory.add(item, rest[item])
	_release()
	job_completed.emit()


## Stops the current job (its inputs are lost), e.g. when its worker is
## fired or the station is sold.
func cancel_job() -> void:
	if is_busy():
		_cancel()


## After the station is moved, its worker has a few seconds to walk to the
## new spot before the job counts as abandoned.
func relocated() -> void:
	_moved_grace = MOVED_GRACE


## Inputs were consumed in start_recipe and are not refunded.
func _cancel() -> void:
	print("%s Cancelled: %s" % [job_name, _recipe.get("name", "?")])
	_release()
	job_cancelled.emit()


func _release() -> void:
	if _occupant and _occupant.get("occupied_station") == self:
		_occupant.set("occupied_station", null)
	_occupant = null
	_elapsed = 0.0
	_away_time = 0.0
	_show_idle()


func _show_idle() -> void:
	_body.modulate = Color.WHITE
	_bar.visible = false


func _update_bar() -> void:
	_bar_fill.size.x = floorf(BAR_WIDTH * clampf(_elapsed / _job_time, 0.0, 1.0))
	_bar_fill.color = FILL_COLOR if _away_time == 0.0 else AWAY_COLOR


func _on_body_entered(body: Node2D) -> void:
	if body is Player or body is Worker:
		_bodies_inside.append(body)
	if body is Player:
		_player_inside = body


func _on_body_exited(body: Node2D) -> void:
	_bodies_inside.erase(body)
	if body == _player_inside:
		_player_inside = null
