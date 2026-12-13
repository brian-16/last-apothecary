class_name Worker
extends CharacterBody2D
## A hired helper (design doc §10: all staff are workers, each hire has one
## rolled trait). Wears a character look (CharacterLooks: a hired customer
## keeps theirs; the starting worker is a wizard like the player); a label over its
## head gives its trait and assignment ("Fast Garden"). The player cycles
## the assignment by walking up to it and pressing "assign_worker" (C, see
## Hiring):
##  - Garden: tends the one-tile plots on the garden's three terraces,
##    standing beside the tile it works on (climbing the stairs between
##    terraces: garden walks follow Garden.route). Whenever it's free it
##    takes the best job no other worker has claimed:
##     1. a ripe (READY) crop: harvest it (the bed is left empty), carry
##        the herbs to the basket and deposit them (adds that herb type,
##        e.g. "Mint", to the Inventory);
##     2. an empty bed: plant it, using a fused seed from the Inventory if
##        there is one (a Mint Seed grows Mint), else a random herb type;
##     3. nothing to do: wander about the beds, dropping the stroll the
##        moment a job turns up.
##  - Brewer / Fuser: stands at the Cauldron / Seed Forge. Recipes the
##    player starts from the book are run by the worker (the player can walk
##    away), and whenever the station is idle the worker starts the recipe
##    whose product is scarcest, pulling the ingredients from the Inventory.
##    Fused seeds go to the Inventory. A Brewer instead carries the potions
##    it brews, shown in an ItemBubble over its head, to the Display Shelf,
##    puts them on it, and walks back to the Cauldron.
##  - Server: stands behind the bar and sells waiting customers potions off
##    the Display Shelf (through CounterService.sell), earning the gold.
## Serving on the way: a worker carrying potions to the shelf breaks off
## for any customer who has waited at the counter for worker.serve_after_wait
## seconds (and no one else is serving), sells them a potion from its hands,
## then carries on with the delivery (or, empty-handed, back to its post).
## Reassigning (C) mid-task lets the worker finish the task first: a brew or
## fuse, a delivery, a sale, or planting/harvesting/depositing herbs.
## Workers walk between the store and the garden through the door between
## them. Moves in straight lines between waypoints (in the store, around the
## bar via the passage below its end) and collides with walls and furniture;
## if it ever gets stuck on something it hops to its next waypoint.
## Traits come from data/config.json "worker.traits".

enum Assignment { GARDEN, BREWER, FUSER, SERVER }
enum State {
	IDLE, WANDER, WALK_TO_PLOT, PLANT, HARVEST, WALK_TO_BASKET, DEPOSIT,
	TRAVEL, CHANGING_ROOM, AT_STATION, AT_BAR, WALK_TO_CUSTOMER, SERVING,
	STOCK_SHELF,
}
enum Job { NONE, PLANT, HARVEST }

const ASSIGNMENT_NAMES: Array[String] = ["Garden", "Brewer", "Fuser", "Server"]

const ARRIVE_DISTANCE := 1.0
## Seconds of (almost) no progress before hopping to the next waypoint.
const STUCK_TIME := 0.75
## Store-local waypoints either side of the passage below the bar's end,
## and the bar's centre line (x < it is behind the bar).
const STORE_PASSAGE_STAFF := Vector2(112, 230)
const STORE_PASSAGE_FLOOR := Vector2(164, 230)
const STORE_BAR_X := 136.0
## Store-local x where a Server stands behind the bar, and its home spot.
const BAR_SERVE_X := 118.0
const BAR_HOME := Vector2(BAR_SERVE_X, 120)
## Where a Brewer/Fuser stands, relative to its station's centre.
const STATION_STAND_OFFSET := Vector2(12, 10)
## Where a worker stands to tend a plot, relative to the plot's centre
## (just left of the tile, facing it, so the plant stays in view).
const PLOT_STAND_OFFSET := Vector2(-13, 5)
## Where a worker stands to stock the Display Shelf, relative to its origin.
const SHELF_STAND_OFFSET := Vector2(0, 14)
## Garden-local point on the path in front of the door to the store.
const GARDEN_DOOR_APPROACH := Vector2(420, 136)

## Plot -> Worker heading to / working it, and Customer -> Worker serving
## them, shared by all workers so they spread out.
static var _plot_claims: Dictionary = {}
static var _serve_claims: Dictionary = {}

## Parent node whose Crop children are the plots (found if unset).
@export var plots: Node
## Control (basket sprite) the worker deposits into (found if unset).
@export var basket: Control
## Trait id from worker.traits ("" = no trait, e.g. the starting worker).
@export var trait_id := ""
@export var assignment: Assignment = Assignment.GARDEN
## Character sprite set (CharacterLooks id).
@export var look: StringName = CharacterLooks.WIZARD

var state: State = State.IDLE
var trait_name := ""
## Station this body is running a job at (one station per body), or null.
var occupied_station: Station = null
var assignment_name: String:
	get:
		return ASSIGNMENT_NAMES[assignment]

var _speed: float
var _harvest_time: float
var _plant_time: float
var _idle_time: float
var _deposit_time: float
var _serve_time: float
var _station_retry_time: float
var _herbs_per_trip: int
var _stock_time: float
var _serve_after_wait: float

var _path: Array[Vector2] = []
var _next_room: Room  # entered when a TRAVEL path ends, if set
var _arrive_state: State = State.IDLE  # entered when a same-room TRAVEL ends
var _wait_left := 0.0
var _stuck_time := 0.0
var _plot: Crop
var _job: Job = Job.NONE
var _carrying := ""  # herb type picked at the last harvest
var _potions: Array[String] = []  # potion ids carried to the shelf
var _station: Station
var _customer: Customer
var _facing := "down"
var _garden: Room
var _store: Room

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _label: Label = $AssignmentLabel
@onready var _bubble: ItemBubble = $ItemBubble


func _ready() -> void:
	add_to_group("workers")
	_speed = Config.get_value("worker.move_speed", 60.0)
	_harvest_time = Config.get_value("worker.harvest_time", 3.0)
	_plant_time = Config.get_value("worker.plant_time", 2.0)
	_idle_time = Config.get_value("worker.idle_time", 2.0)
	_deposit_time = Config.get_value("worker.deposit_time", 1.0)
	_serve_time = Config.get_value("worker.serve_time", 1.0)
	_station_retry_time = Config.get_value("worker.station_retry_time", 1.0)
	_herbs_per_trip = int(Config.get_value("worker.herbs_per_trip", 1))
	_stock_time = Config.get_value("worker.stock_time", 0.6)
	_serve_after_wait = Config.get_value("worker.serve_after_wait", 3.0)
	CharacterLooks.apply(_sprite, look)
	_label.position.y -= CharacterLooks.head_raise(look)
	_bubble.position.y -= CharacterLooks.head_raise(look)
	_find_rooms()
	_apply_trait()
	_update_label()
	_resume.call_deferred()


static func find_trait(id: String) -> Dictionary:
	for t: Dictionary in Config.get_value("worker.traits", []):
		if t.get("id", "") == id:
			return t
	return {}


func cycle_assignment() -> void:
	set_assignment(((assignment + 1) % ASSIGNMENT_NAMES.size()) as Assignment)


func set_assignment(value: Assignment) -> void:
	if value == assignment:
		return
	assignment = value
	_update_label()
	print("Worker%s is now: %s" % [" (%s)" % trait_name if trait_name != "" else "", assignment_name])
	var task := _current_task()
	if task != "":
		# Each task ends by picking the next one (_resume / _choose_task /
		# AT_STATION), which follows the new assignment.
		print("  (finishing %s first)" % task)
		return
	_resume()


## Potions or other products from a finished station job: a worker carries
## the potions to the Display Shelf (showing them in its bubble) and
## returns the rest, which go to the Inventory.
func take_products(made: Dictionary) -> Dictionary:
	var rest := {}
	for id: String in made:
		if Inventory.is_potion(id):
			for i in int(made[id]):
				_potions.append(id)
		else:
			rest[id] = made[id]
	if not _potions.is_empty():
		_show_carried()
		_deliver()
	return rest


## What the worker is in the middle of and won't drop when reassigned, or
## "" if it can switch straight away.
func _current_task() -> String:
	if occupied_station != null:
		return "the current %s" % occupied_station.job_name.to_lower()
	if not _potions.is_empty():
		return "delivering potions to the shelf"
	match state:
		State.PLANT:
			return "planting"
		State.HARVEST, State.WALK_TO_BASKET, State.DEPOSIT:
			return "the harvest"
		State.SERVING:
			return "serving a customer"
		State.CHANGING_ROOM:
			return "going through the door"
	return ""


func _find_rooms() -> void:
	for node in get_tree().root.find_children("*", "Room", true, false):
		var room := node as Room
		if room.room_id == &"garden":
			_garden = room
		elif room.room_id == &"store":
			_store = room
	if plots == null and _garden:
		plots = _garden.get_node("Plots")
	if basket == null and _garden:
		basket = _garden.get_node("Basket") as Control


func _apply_trait() -> void:
	if trait_id == "":
		return
	var t := find_trait(trait_id)
	if t.is_empty():
		push_warning("Worker: unknown trait '%s'" % trait_id)
		return
	trait_name = t.get("name", trait_id)
	_speed *= float(t.get("speed_multiplier", 1.0))
	_herbs_per_trip = int(t.get("herbs_per_trip", _herbs_per_trip))


func _update_label() -> void:
	_label.text = ("%s %s" % [trait_name, assignment_name]).strip_edges()


func _exit_tree() -> void:
	_release_plot()
	_release_customer()
	for id in _potions:  # don't lose carried potions
		Inventory.add(id)
	_potions.clear()


# --- Planning ------------------------------------------------------------------

## Starts (or restarts) whatever the current assignment calls for, first
## walking to the right room if needed.
func _resume() -> void:
	_release_plot()
	_release_customer()
	_leave_station()
	velocity = Vector2.ZERO
	var room := _garden if assignment == Assignment.GARDEN else _store
	if room and get_parent() != room:
		_travel_to_room(room)
		return
	match assignment:
		Assignment.GARDEN:
			_choose_task()
		Assignment.BREWER, Assignment.FUSER:
			_station = _store.get_node("Cauldron" if assignment == Assignment.BREWER else "SeedForge")
			_walk(_store_route(global_position, _station.global_position + STATION_STAND_OFFSET),
				State.AT_STATION)
		Assignment.SERVER:
			_walk(_store_route(global_position, _store.to_global(BAR_HOME)), State.AT_BAR)


## Walks a path in this room, then enters arrive_state.
func _walk(path: Array[Vector2], arrive_state: State) -> void:
	_path = path
	_next_room = null
	_arrive_state = arrive_state
	_stuck_time = 0.0
	state = State.TRAVEL


## Walks to this room's door to room, then steps through it.
func _travel_to_room(room: Room) -> void:
	var here := get_parent() as Room
	if here == _garden:
		_path = _garden_route(_garden.to_global(GARDEN_DOOR_APPROACH))
		_path.append((_garden.get_node("DoorToStore") as Node2D).global_position)
	elif here == _store:
		_path = _store_route(global_position, (_store.get_node("DoorToGarden") as Node2D).global_position)
	else:
		_path = []
	_next_room = room
	_stuck_time = 0.0
	state = State.TRAVEL


func _change_room(room: Room) -> void:
	var from := (get_parent() as Room).room_id
	reparent(room)
	global_position = room.get_spawn_position(from)
	_next_room = null
	_resume()


## Waypoints from one store point to another (global positions), going
## round the bar through the passage below its end if they're on opposite
## sides of it.
func _store_route(from: Vector2, to: Vector2) -> Array[Vector2]:
	var path: Array[Vector2] = []
	var a_staff := _store.to_local(from).x < STORE_BAR_X
	var b_staff := _store.to_local(to).x < STORE_BAR_X
	if a_staff != b_staff:
		path.append(_store.to_global(STORE_PASSAGE_STAFF if a_staff else STORE_PASSAGE_FLOOR))
		path.append(_store.to_global(STORE_PASSAGE_FLOOR if a_staff else STORE_PASSAGE_STAFF))
	path.append(to)
	return path


# --- Per frame -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	match state:
		State.IDLE:
			_wait_left -= delta
			if _has_job():
				_choose_task()
			elif _wait_left <= 0.0:
				_enter_state(State.WANDER)
		State.WANDER:
			if _has_job():
				_choose_task()
			elif _follow_path():
				_enter_state(State.IDLE)
		State.WALK_TO_PLOT:
			if _follow_path():
				_enter_state(State.HARVEST if _job == Job.HARVEST else State.PLANT)
		State.PLANT:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_plant()
				_release_plot()
				_choose_task()
		State.HARVEST:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_carrying = _plot.harvest()
				print("Worker harvested %s from %s" % [_carrying, _plot.name])
				_enter_state(State.WALK_TO_BASKET)
		State.WALK_TO_BASKET:
			if _follow_path():
				_enter_state(State.DEPOSIT)
		State.DEPOSIT:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_choose_task()
		State.TRAVEL:
			if not _potions.is_empty() and _serve_on_the_way():
				pass
			elif _follow_path():
				if _next_room:
					state = State.CHANGING_ROOM
					_change_room.call_deferred(_next_room)
				else:
					_enter_state(_arrive_state)
		State.AT_STATION:
			_work_station(delta)
		State.AT_BAR:
			_look_for_customer()
		State.WALK_TO_CUSTOMER:
			if not _customer_waiting():
				_after_serving()
			elif _follow_path():
				_enter_state(State.SERVING)
		State.SERVING:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_sell_to_customer()
				_after_serving()
		State.STOCK_SHELF:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_stock_shelf()
				_resume()
	_update_animation()


func _enter_state(new_state: State) -> void:
	state = new_state
	velocity = Vector2.ZERO
	_stuck_time = 0.0
	match state:
		State.IDLE:
			_wait_left = _idle_time * randf_range(0.5, 1.5)
		State.WANDER:
			_path = _garden_route(_random_farm_point())
		State.WALK_TO_PLOT:
			_path = _garden_route(_rect_center(_plot) + PLOT_STAND_OFFSET)
		State.PLANT:
			_wait_left = _plant_time
			_facing = "right"  # towards the plot
		State.HARVEST:
			_wait_left = _harvest_time
			_facing = "right"
		State.WALK_TO_BASKET:
			_release_plot()
			_path = _garden_route(_rect_center(basket))
		State.DEPOSIT:
			Inventory.add(_carrying if _carrying != "" else Inventory.HERB, _herbs_per_trip)
			_wait_left = _deposit_time
		State.AT_STATION:
			_station.assigned_worker = self
			_wait_left = 0.0
		State.SERVING:
			_wait_left = _serve_time
		State.STOCK_SHELF:
			_wait_left = _stock_time


# --- Garden ------------------------------------------------------------------------

## Takes the best free job (harvest beats planting), or wanders.
func _choose_task() -> void:
	if assignment != Assignment.GARDEN:  # reassigned while busy
		_resume()
		return
	_job = Job.NONE
	_plot = _find_plot(Crop.Stage.READY)
	if _plot:
		_job = Job.HARVEST
	else:
		_plot = _find_plot(Crop.Stage.EMPTY)
		if _plot:
			_job = Job.PLANT
	if _job == Job.NONE:
		_enter_state(State.WANDER)
		return
	_plot_claims[_plot] = self
	_enter_state(State.WALK_TO_PLOT)


## Sows the claimed plot: a fused seed if any are in stock, else a random
## herb (conjured).
func _plant() -> void:
	var herb := ""
	var source := "conjured seed"
	for seed_type in Inventory.seed_types:
		if Inventory.count(seed_type.id) > 0 and seed_type.get("herb", "") != "":
			Inventory.remove_all({seed_type.id: 1})
			herb = seed_type.herb
			source = seed_type.get("name", seed_type.id)
			break
	if herb == "":
		herb = Inventory.random_type(Inventory.HERB)
	_plot.plant(herb)
	print("Worker planted %s in %s (%s)" % [herb, _plot.name, source])


func _has_job() -> bool:
	return _find_plot(Crop.Stage.READY) != null or _find_plot(Crop.Stage.EMPTY) != null


## A random crop at the given stage that no other worker has claimed, or
## null if none.
func _find_plot(stage: Crop.Stage) -> Crop:
	var found: Array[Crop] = []
	for child in plots.get_children():
		var crop := child as Crop
		if crop == null or crop.stage != stage:
			continue
		var holder: Variant = _plot_claims.get(crop)
		if holder == null or not is_instance_valid(holder) or holder == self:
			found.append(crop)
	return found.pick_random() if not found.is_empty() else null


## Somewhere among the farm beds (the plots' bounding box, plus a margin).
func _random_farm_point() -> Vector2:
	var area := Rect2()
	for child in plots.get_children():
		var rect := (child as Control).get_global_rect()
		area = rect if area.size == Vector2.ZERO else area.merge(rect)
	area = area.grow(12.0)
	if _garden is Garden:
		return (_garden as Garden).random_open_point(area)
	return Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))


## Waypoints from here to a garden point, round the terrace walls and up
## the stairs (a straight line if the garden has no walk grid).
func _garden_route(to: Vector2) -> Array[Vector2]:
	if _garden is Garden and get_parent() == _garden:
		return (_garden as Garden).route(global_position, to)
	return [to]


func _release_plot() -> void:
	if _plot and _plot_claims.get(_plot) == self:
		_plot_claims.erase(_plot)


# --- Brewer / Fuser -------------------------------------------------------------------

func _work_station(delta: float) -> void:
	var post_name := "Cauldron" if assignment == Assignment.BREWER else "SeedForge"
	var wanted := assignment == Assignment.BREWER or assignment == Assignment.FUSER
	if not wanted or _station == null or _station.name != post_name:
		if occupied_station == null:  # reassigned: leave once the job is done
			_leave_station()
			_resume()
		return
	if occupied_station != null or _station.is_busy():
		return
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_wait_left = _station_retry_time
	var recipe := _station.pick_auto_recipe()
	if not recipe.is_empty():
		_station.start_recipe(recipe, self)


## Walks from wherever it is in the store to the Display Shelf.
func _deliver() -> void:
	var display := _display()
	if display == null:
		_stock_shelf()
		return
	_walk(_store_route(global_position, display.global_position + SHELF_STAND_OFFSET), State.STOCK_SHELF)


## Puts the carried potions on the shelf (into the Inventory, which the
## shelf shows) and hides the bubble.
func _stock_shelf() -> void:
	var display := _display()
	var placed: PackedStringArray = []
	for id in _potions:
		if display:
			display.add_potion(id)
		else:
			Inventory.add(id)
		placed.append(Inventory.display_name(id))
	print("%s put %s on the shelf (%d on display)" % [
		_who(), ", ".join(placed), Inventory.count(Inventory.POTION)])
	_potions.clear()
	_bubble.hide_item()


func _show_carried() -> void:
	if _potions.is_empty():
		_bubble.hide_item()
		return
	var icon_path: String = Inventory.type_info(_potions[0]).get("icon", "")
	_bubble.show_item(load(icon_path) as Texture2D if icon_path != "" else null, _potions.size())


func _display() -> PotionDisplay:
	return get_tree().get_first_node_in_group("potion_display") as PotionDisplay


func _who() -> String:
	return "The %s%s" % ["%s " % trait_name if trait_name != "" else "", assignment_name]


func _leave_station() -> void:
	if _station and _station.assigned_worker == self:
		_station.assigned_worker = null
	_station = null


# --- Server ------------------------------------------------------------------------------

## At the bar: walk over to the nearest waiting customer no other server has
## taken, as long as there's something on the shelf to sell them.
func _look_for_customer() -> void:
	var service := get_tree().get_first_node_in_group("counter_service") as CounterService
	var display := get_tree().get_first_node_in_group("potion_display") as PotionDisplay
	if service == null or display == null or display.stock_count() == 0:
		return
	var best: Customer = null
	var best_dist := INF
	for customer in service.waiting_customers():
		var holder: Variant = _serve_claims.get(customer)
		if holder != null and is_instance_valid(holder) and holder != self:
			continue
		var dist := global_position.distance_to(customer.global_position)
		if dist < best_dist:
			best = customer
			best_dist = dist
	if best == null:
		return
	_customer = best
	_serve_claims[best] = self
	_enter_state(State.WALK_TO_CUSTOMER)
	_path = [_store.to_global(Vector2(BAR_SERVE_X, _store.to_local(best.global_position).y))]


## While carrying potions: if a customer has waited serve_after_wait seconds
## and nobody is serving them, break off the delivery and go sell them one
## from our hands. Returns true if it did.
func _serve_on_the_way() -> bool:
	if get_parent() != _store:
		return false
	var service := get_tree().get_first_node_in_group("counter_service") as CounterService
	if service == null:
		return false
	var best: Customer = null
	for customer in service.waiting_customers():
		var holder: Variant = _serve_claims.get(customer)
		if holder != null and is_instance_valid(holder) and holder != self:
			continue
		if customer.waited_time() < _serve_after_wait:
			continue
		if best == null or customer.waited_time() > best.waited_time():
			best = customer  # whoever has waited longest
	if best == null:
		return false
	_customer = best
	_serve_claims[best] = self
	print("%s stops on the way to the shelf to serve a customer (waited %.0fs)" % [
		_who(), best.waited_time()])
	_enter_state(State.WALK_TO_CUSTOMER)
	_path = _store_route(global_position,
		_store.to_global(Vector2(BAR_SERVE_X, _store.to_local(best.global_position).y)))
	return true


## Sells the customer a carried potion if we have one, else one off the shelf.
func _sell_to_customer() -> void:
	var service := get_tree().get_first_node_in_group("counter_service") as CounterService
	if service == null or not _customer_waiting():
		return
	var potion := "" if _potions.is_empty() else _potions[0]
	if service.sell(_customer, assignment_name, potion) and potion != "":
		_potions.remove_at(0)
		_show_carried()


## Back to what we were doing: the delivery if still carrying, else the
## bar (a Server) or our post.
func _after_serving() -> void:
	_release_customer()
	if not _potions.is_empty():
		_deliver()
	elif assignment == Assignment.SERVER and get_parent() == _store:
		_enter_state(State.AT_BAR)
	else:
		_resume()


func _customer_waiting() -> bool:
	return is_instance_valid(_customer) and _customer.is_waiting_at_counter()


func _release_customer() -> void:
	if _customer and _serve_claims.get(_customer) == self:
		_serve_claims.erase(_customer)
	_customer = null


# --- Movement ------------------------------------------------------------------------------

## Walks the waypoint list in order; returns true once it is empty.
func _follow_path() -> bool:
	var dt := get_physics_process_delta_time()
	while not _path.is_empty():
		var to_target := _path[0] - global_position
		var dist := to_target.length()
		if dist <= ARRIVE_DISTANCE:
			global_position = _path.pop_front()
			_stuck_time = 0.0
			continue
		# Don't overshoot on the last frame.
		var speed := minf(_speed, dist / dt)
		velocity = to_target / dist * speed
		var before := global_position
		move_and_slide()
		if before.distance_to(global_position) < speed * dt * 0.25:
			_stuck_time += dt
			if _stuck_time > STUCK_TIME:
				global_position = _path.pop_front()
				_stuck_time = 0.0
		else:
			_stuck_time = 0.0
		return false
	velocity = Vector2.ZERO
	return true


## Idle when not moving, Walk otherwise, facing the dominant axis of
## movement (like the player).
func _update_animation() -> void:
	if velocity.is_zero_approx():
		_sprite.play("idle_" + _facing)
		return
	if absf(velocity.x) >= absf(velocity.y):
		_facing = "right" if velocity.x > 0.0 else "left"
	else:
		_facing = "down" if velocity.y > 0.0 else "up"
	_sprite.play("walk_" + _facing)


func _rect_center(rect: Control) -> Vector2:
	return rect.global_position + rect.size * 0.5
