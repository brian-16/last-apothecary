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
## go to the worker, so the player can walk away while it runs.
##
## What the worker makes is the player's call (next_recipe): the station
## has a queued recipe (picked in its book: click the station, or E / Tab
## standing at it) and an Auto toggle. With Auto off its worker makes only
## the queued recipe, waiting while its ingredients are out of stock; with
## Auto on it makes the most valuable thing it has the ingredients for
## (pick_auto_recipe). Gardeners plant for the queued recipes
## (herb_demand). A new station starts on Auto. While a job runs, its
## product's icon floats over the station.
##
## Cancellation Rule (design doc §2): the job needs its occupant for the full
## duration. If the occupant is off the station for longer than
## stations.leave_grace seconds, the job is cancelled and its inputs are
## lost (no refund). One body per station, one station per body.
##
## Traits: a Fast worker runs jobs brew_speed_multiplier times as fast
## (Worker.brew_speed); a Lucky one sometimes doubles the batch or turns a
## potion Lucky (Lucky.roll_brew), with a floating "x2!" / "Lucky!" over the
## station.
##
## While the Cauldron brews, hex puffs (HexEffect) rise from its pot, and a
## ring of them bursts out when the brew is done (gold for a Lucky one).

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
## Recipe id picked in the station's book ("" = none).
var queued_recipe := ""
## On: the worker picks the most valuable recipe in stock. Off: only the
## queued recipe.
var auto := true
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
## Seconds between hex puffs over a brewing Cauldron, and where they rise
## from (the pot's mouth, relative to the origin).
const PUFF_EVERY := 0.35
const PUFF_FROM := Vector2(0, -12)
## Over 1 so they glow through the store's dim amber tint.
const PUFF_TINTS: Array[Color] = [Color(1.5, 1.0, 1.9), Color(0.9, 1.8, 1.2), Color(1.8, 1.05, 1.5)]
const LUCKY_TINT := Color(2.0, 1.7, 0.6)
var _puff_left := 0.0

## The potion / seed being made, floating over the station while a job
## runs (hidden when idle).
var _craft_icon: Sprite2D
var _craft_bob: Tween
## Top-left of the station, clear of its progress bar and its worker's name.
const CRAFT_ICON_POS := Vector2(-22, -18)

@onready var _body: Sprite2D = $Body
@onready var _bar: Node2D = $Bar
@onready var _bar_fill: ColorRect = $Bar/Fill


func _ready() -> void:
	add_to_group("stations")
	_leave_grace = Config.get_value("stations.leave_grace", 0.5)
	recipes = Config.get_value("recipes.%s" % config_key, [])
	_body.texture = texture
	_craft_icon = Sprite2D.new()
	_craft_icon.name = "CraftIcon"
	_craft_icon.position = CRAFT_ICON_POS
	_craft_icon.z_index = 2
	_craft_icon.visible = false
	add_child(_craft_icon)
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
		Config.log_event("Not enough %s" % Inventory.display_name(Inventory.first_missing(inputs)))
		return false
	_recipe = recipe
	_job_time = float(recipe.get("job_time", 5.0))
	var speed := float(occupant.get("brew_speed")) if occupant is Worker else 1.0
	if speed > 0.0:
		_job_time /= speed
	_start(occupant)
	return true


## The recipe by id from this station's book (empty if unknown).
func recipe_by_id(id: String) -> Dictionary:
	for recipe: Dictionary in recipes:
		if recipe.get("id", "") == id:
			return recipe
	return {}


## Queues a recipe for this station's worker and turns Auto off, so the
## worker makes only that ("" clears the queue).
func queue_recipe(id: String) -> void:
	queued_recipe = id
	auto = false
	Config.log_event("%s queued: %s" % [name, recipe_by_id(id).get("name", "nothing")])


func set_auto(on: bool) -> void:
	auto = on
	Config.log_event("%s Auto %s" % [name, "ON" if on else "OFF"])


## What the worker should start now, or empty to wait: on Auto the most
## valuable recipe in stock, else the queued recipe if its ingredients are
## in stock.
func next_recipe() -> Dictionary:
	if auto:
		return pick_auto_recipe()
	var recipe := recipe_by_id(queued_recipe)
	if recipe.is_empty() or not Inventory.has_all(recipe.get("inputs", {})):
		return {}
	return recipe


## The queued recipe when it's what the worker is told to make (Auto off),
## else empty.
func manual_recipe() -> Dictionary:
	return {} if auto else recipe_by_id(queued_recipe)


## Herb id -> how many of it one round of every station's queued recipe
## (Auto off) needs: what the Gardeners should grow.
static func herb_demand(tree: SceneTree) -> Dictionary:
	var out := {}
	for node in tree.get_nodes_in_group("stations"):
		var station := node as Station
		if station.is_queued_for_deletion():
			continue
		var inputs: Dictionary = station.manual_recipe().get("inputs", {})
		for item: String in inputs:
			if Inventory.is_herb(item):
				out[item] = int(out.get(item, 0)) + int(inputs[item])
	return out


## Shows (bobbing) the product of the job in progress, or hides the icon.
func _show_crafting(recipe: Dictionary) -> void:
	if _craft_bob:
		_craft_bob.kill()
		_craft_bob = null
	_craft_icon.position = CRAFT_ICON_POS
	var icon := ""
	for item: String in recipe.get("outputs", {}):
		icon = Inventory.type_info(item).get("icon", "")
	_craft_icon.texture = load(icon) as Texture2D if icon != "" else null
	_craft_icon.visible = _craft_icon.texture != null
	if _craft_icon.visible:
		_craft_bob = create_tween().set_loops()
		_craft_bob.tween_property(_craft_icon, "position:y", CRAFT_ICON_POS.y - 1.0, 0.4).set_trans(Tween.TRANS_SINE)
		_craft_bob.tween_property(_craft_icon, "position:y", CRAFT_ICON_POS.y, 0.4).set_trans(Tween.TRANS_SINE)


## The recipe the worker starts on Auto, from those whose ingredients are
## in stock (empty if none):
##  - Potions (Cauldron): the most valuable potion a display table has room
##    for (the scarcer on a tie). A potion no table can take only as a last
##    resort (its worker would hold it until a slot frees).
##  - Seeds (Seed Forge): the seed you have fewest of (one you're out of
##    first), the dearest on a tie.
## So Basic Sludge, the cheapest, is only made when nothing better can be.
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


## How much Auto wants a recipe's product right now (higher = sooner).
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
	var stock := PotionDisplay.waiting_count(id)
	var room := shelves.is_empty()  # with no tables, potions go to the Inventory
	for shelf in shelves:
		stock += shelf.count_of(id)
		room = room or shelf.can_accept(id)
	if not room:
		return price  # last resort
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

	if config_key == "cauldron":
		_puff_left -= delta
		if _puff_left <= 0.0:
			_puff_left = PUFF_EVERY * randf_range(0.7, 1.3)
			var jitter := Vector2(randf_range(-6.0, 6.0), randf_range(-3.0, 2.0))
			HexEffect.spawn(get_parent(), global_position + PUFF_FROM + jitter, PUFF_TINTS.pick_random(),
					randf_range(0.75, 1.05), randf_range(8.0, 14.0))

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
	_show_crafting(_recipe)
	Config.log_event("%s Started: %s%s (%.1fs)" % [job_name, _recipe.get("name", "?"),
		" (by the %s)" % occupant.get("assignment_name") if occupant is Worker else "", _job_time])
	job_started.emit()


## The products go to the Inventory, except what a Worker occupant takes
## to carry (a Brewer carries its potions to a Display Shelf). Potions from
## a brew the player ran go straight onto the emptiest shelf.
func _complete() -> void:
	var made := Inventory.roll_outputs(_recipe.get("outputs", {}))
	var luck := Lucky.roll_brew(_occupant, made)
	made = luck.made
	match luck.luck:
		"double":
			Config.log_event("Lucky %s: double batch!" % job_name.to_lower())
			Lucky.float_text(get_parent(), global_position + Vector2(0, -26), "x2!")
		"lucky_potion":
			Config.log_event("Lucky %s: a Lucky Potion!" % job_name.to_lower())
			Lucky.float_text(get_parent(), global_position + Vector2(0, -26), "Lucky!")
	if config_key == "cauldron":
		_hex_burst(LUCKY_TINT if luck.luck != "" else PUFF_TINTS[0])
	var names: PackedStringArray = []
	for item: String in made:
		names.append("%d %s" % [made[item], Inventory.display_name(item)])
	Config.log_event("%s Complete: %s -> %s" % [job_name, _recipe.get("name", "?"), ", ".join(names)])
	var rest := made
	if _occupant is Worker:
		var count := 0
		for item: String in made:
			count += int(made[item])
		Ledger.record_worker_craft(_occupant, count, config_key == "cauldron", luck.luck != "")
		rest = (_occupant as Worker).take_products(made)
	for item: String in rest:
		if Inventory.is_potion(item):
			for i in int(rest[item]):
				PotionDisplay.stock_anywhere(get_tree(), item)
		else:
			Inventory.add(item, rest[item])
	_release()
	job_completed.emit()


## A finished brew: a ring of hex puffs round the pot.
func _hex_burst(tint: Color) -> void:
	HexEffect.spawn(get_parent(), global_position + PUFF_FROM + Vector2(0, -4), tint, 1.5, 12.0)
	for i in 5:
		var angle := TAU * i / 5.0 + randf() * 0.4
		HexEffect.spawn(get_parent(), global_position + PUFF_FROM + Vector2.from_angle(angle) * Vector2(13, 7),
				tint, 0.85, 8.0)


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
	Config.log_event("%s Cancelled: %s" % [job_name, _recipe.get("name", "?")])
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
	_show_crafting({})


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
