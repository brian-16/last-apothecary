class_name Worker
extends CharacterBody2D
## A hired helper (design doc §10: all staff are workers, each hire has one
## rolled trait). Wears a character look (CharacterLooks: a hired customer
## keeps theirs; the starting worker is a wizard like the player); a label over its
## head gives its trait and assignment ("Fast Garden"). The player cycles
## the assignment by walking up to it and pressing "assign_worker" (C, see
## Hiring):
##  - Garden: tends the garden's plots. Whenever it's free it takes the best
##    job no other worker has claimed:
##     1. a ripe (READY) crop: harvest it (the bed is left empty), carry
##        the herbs to the nearest harvest basket and deposit them (adds
##        that herb type, e.g. "Mint", to the Inventory); with no basket in
##        the garden (they're bought from the Shop) it holds the herbs and
##        waits until one is placed;
##     2. a plot the player reserved with a seed (Crop.reserve): plant it;
##     3. an empty plot, if there are seeds in the Inventory: grab one
##        (_seed_to_plant: a herb the stations' queued recipes need first,
##        else a balanced mix; it is taken from the Inventory and the plot
##        is reserved for it), walk over and plant it;
##     4. nothing to do: wander about the beds, dropping the stroll the
##        moment a job turns up.
##    Herbs are capped (Inventory.herb_cap): a ripe crop of a herb that's
##    at its cap (counting herbs on their way to a basket) is left in the
##    bed until stock drops, and seeds of a herb whose stock plus beds
##    growing it reach the cap aren't planted.
##    So a garden worker keeps the beds going on its own: plant, wait for
##    the crop to ripen, harvest, plant again, for as long as seeds last.
##  - Brewer / Fuser: stands at a Cauldron / Seed Forge (the nearest one no
##    other worker has taken). Recipes the player starts from the book are
##    run by the worker (the player can walk away), and whenever the station
##    is idle the worker starts what the station is set to make
##    (Station.next_recipe: the queued recipe, or on Auto the most valuable
##    one in stock), pulling the ingredients from the Inventory. The player
##    can post a worker at a particular station from its book (post_to). Fused seeds go to the
##    Inventory. A Brewer instead carries the potions it brews, shown in an
##    ItemBubble over its head, to the nearest Display Shelf, puts them on
##    it, and walks back to its Cauldron.
##  - Server: waits on call on the staff side of the customer counters
##    (strolling between them; there is no fixed cashier spot).
## Display tables hold two potion types each (PotionDisplay.MAX_TYPES): a
## Brewer with a potion no table has room for holds it at its Cauldron
## (WAIT_SHELF, no new brews) until a slot frees up or a table is built.
## Serving: a customer at the front of a line goes to a Server first; a
## free Server takes them at once. Only when no Server is free (all busy
## serving, or none hired) do others step in, once the customer has
## waited worker.serve_after_wait seconds unclaimed: a Brewer or Fuser
## idle at its station, holding potions, carrying potions to a table or
## walking by within HELP_RANGE of the counter. Gardeners never serve.
## Moving furniture (Placement) re-routes whoever was walking to it or
## working at it (on_furniture_moved); selling it sends them elsewhere
## (on_furniture_removed). fire() lets a worker go. The worker
## walks to the nearest Display Shelf with stock and takes a potion (shown
## in its bubble; one already in hand will do), walks to the counter's staff
## side and hands it over (CounterService.sell), then goes back to what it
## was doing. If the customer leaves first, the potion goes back on a shelf.
## Reassigning (C) mid-task lets the worker finish the task first: a brew or
## fuse, a delivery, a sale, or planting/harvesting/depositing herbs.
## Workers walk between the store and the garden through the door between
## them. In a room they follow Room.route() paths over its walk grid (round
## the furniture and the terrace walls, up the garden stairs) and collide
## with walls and furniture; if one ever gets stuck it hops to its next
## waypoint. Traits come from data/config.json "worker.traits": Fast walks
## faster and runs station jobs brew_speed_multiplier times as fast; Lucky
## carries more herbs per trip, may get a tip when it serves and may brew a
## double batch or a Lucky Potion (Lucky).
## Idle store workers stroll the store floor (ROAM) instead of standing
## still: a Brewer / Fuser whose station has nothing it can make for
## STATION_IDLE_ROAM seconds, or a Server with nobody to serve now and then.
## A roaming Brewer / Fuser heads back as soon as its station can start
## something; a roaming Server serves at once and drifts back on call.
## Strolls (garden WANDER, store ROAM) only head for roomy, reachable spots
## (Room.random_roam_point) a little way off, and a walker that snags on a
## corner glides past it rather than shoving into it; it faces the way it
## means to go (not the way the wall slid it), so it never flickers.
## Picking up: the player can hold the mouse on an idle or walking worker
## (Hiring) to lift it (HELD) and drop it elsewhere in its room; it then
## carries on with what it was doing from there (put_down).

enum Assignment { GARDEN, BREWER, FUSER, SERVER }
enum State {
	IDLE, WANDER, WALK_TO_PLOT, PLANT, HARVEST, WALK_TO_BASKET, DEPOSIT,
	TRAVEL, CHANGING_ROOM, AT_STATION, ON_CALL, TAKE_POTION, SERVING,
	STOCK_SHELF, WAIT_BASKET, WAIT_SHELF, HARVESTED, REPLANT, ROAM, HELD,
}
enum Job { NONE, PLANT, HARVEST }

const ASSIGNMENT_NAMES: Array[String] = ["Garden", "Brewer", "Fuser", "Server"]
## Station config_key each assignment works at ("" = none).
const STATION_KEYS: Array[String] = ["", "cauldron", "seed_forge", ""]

const ARRIVE_DISTANCE := 1.0
## Seconds of (almost) no progress before gliding past whatever it snagged
## on (no collision) to its next waypoint.
const STUCK_TIME := 0.3
## A stroll's next spot is at least this far away (px), so it never shuffles
## on the spot.
const MIN_STROLL := 28.0
## How much the new axis of movement must beat the old one before the
## worker turns (stops it flickering between two facings on a diagonal).
const TURN_BIAS := 1.35
## While carried, the worker hangs this far below the mouse (feet).
const HELD_OFFSET := Vector2(0, 18)
## States a worker can be picked up in: idle, strolling or walking
## somewhere (not mid-job at a station, a plot, a shelf or a counter).
const PICKUP_STATES: Array[State] = [
	State.IDLE, State.WANDER, State.ROAM, State.ON_CALL, State.TRAVEL, State.AT_STATION,
	State.WALK_TO_PLOT, State.WALK_TO_BASKET, State.WAIT_BASKET, State.WAIT_SHELF,
]
## Where a Brewer/Fuser stands, relative to its station's centre.
const STATION_STAND_OFFSET := Vector2(12, 10)
## Where a worker stands to tend a plot, relative to the plot's centre
## (just left of the tile, facing it, so the plant stays in view).
const PLOT_STAND_OFFSET := Vector2(-13, 5)
## Where a worker heads before stepping through the garden's door to the
## store: on the path this far in front of (left of) the door.
const GARDEN_DOOR_APPROACH := Vector2(-52, 0)
## A store worker walking within this distance of a counter's staff side
## helps a customer who has waited there.
const HELP_RANGE := 64.0
## Seconds a Gardener holds up the herb it just picked (its bubble) before
## pulling a seed to replant the bed.
const HARVESTED_SHOW_TIME := 0.6
## Seconds between tugs (a jiggle and a few leaf bits, HarvestEffect) while
## harvesting.
const TUG_EVERY := 0.45
## Seconds a Brewer / Fuser stands at a station with nothing to make before
## strolling about the store.
const STATION_IDLE_ROAM := 4.0
## Chance a Server with nobody to serve strolls the store instead of
## moving to another counter.
const SERVER_ROAM_CHANCE := 0.5

## Plot -> Worker heading to / working it, and Customer -> Worker serving
## them, shared by all workers so they spread out.
static var _plot_claims: Dictionary = {}
static var _serve_claims: Dictionary = {}
## How often (s) a worker re-checks for work it could break off to do (a
## ripe plot, a customer to help) - not every frame, so a big staff stays
## cheap. Each worker starts at a random point in the cycle.
const THINK_TIME := 0.25
## Shared per-physics-frame answers every worker would otherwise work out
## for itself (each scans the whole staff): herb id -> herbs gardeners are
## bringing in, and whether a Server is free.
static var _incoming_frame := -1
static var _incoming: Dictionary = {}
static var _server_free_frame := -1
static var _server_free := false
## Seed choice inputs (stations' herb demand, beds per herb), shared by all
## gardeners for SEED_INFO_TIME seconds.
const SEED_INFO_TIME := 0.5
static var _seed_info_at := -1000.0
static var _seed_demand: Dictionary = {}
static var _seed_planted: Dictionary = {}


## Clears the caches all workers share (a New Game).
static func reset_shared() -> void:
	_plot_claims.clear()
	_serve_claims.clear()
	_incoming_frame = -1
	_incoming.clear()
	_server_free_frame = -1
	_server_free = false
	_seed_info_at = -1000.0
	_seed_demand.clear()
	_seed_planted.clear()

## Parent node whose Crop children are the plots (found if unset).
@export var plots: Node
## Trait id from worker.traits ("" = no trait, e.g. the starting worker).
@export var trait_id := ""
@export var assignment: Assignment = Assignment.GARDEN
## Character sprite set (CharacterLooks id).
@export var look: StringName = CharacterLooks.WIZARD

var state: State = State.IDLE
var trait_name := ""
## Station this body is running a job at (one station per body), or null.
var occupied_station: Station = null
## Station jobs run this many times as fast (Fast trait).
var brew_speed := 1.0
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
var _via_door: Door  # the doorway that TRAVEL path leads through
var _arrive_state: State = State.IDLE  # entered when a same-room TRAVEL ends
var _wait_left := 0.0
var _think_left := randf() * THINK_TIME
var _stuck_time := 0.0
var _plot: Crop
var _job: Job = Job.NONE
var _tug_left := 0.0
var _carrying := ""  # herb type picked at the last harvest
var _basket: HarvestBasket  # basket being walked to with the harvest
var _basket_target := Vector2.ZERO  # its drop point when the walk began
var _potions: Array[String] = []  # potion ids in hand (for a shelf or a customer)
var _station: Station
## Station the player posted this worker at (post_to), or null: it goes
## there instead of the nearest free one.
var preferred_station: Station
var _shelf: PotionDisplay  # shelf being walked to (to take from or stock)
var _customer: Customer
var _facing := "down"
var _call_facing := "right"  # towards the counter it waits on call by
var _garden: Room
var _store: Room
var _idle_for := 0.0  # seconds its station has had nothing to make
var _roam_stops := 0  # stops left before a roaming Server goes back on call
var _roam_check := 0.0
var _gliding := false  # passing a snag without colliding, to the next waypoint
var _move_dir := Vector2.ZERO  # where it walked this frame (for facing)
var _held_state: State = State.IDLE  # what it was doing when picked up
var _held_target := Vector2.INF  # where it was walking to then
var _sway: Tween  # the dangle while held

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _label: Label = $AssignmentLabel
@onready var _bubble: ActionBubble = $ItemBubble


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
	_bubble.set_base_y(_bubble.position.y - CharacterLooks.head_raise(look))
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
	Config.log_event("Worker%s is now: %s" % [" (%s)" % trait_name if trait_name != "" else "", assignment_name])
	var task := _current_task()
	if task != "":
		# Each task ends by picking the next one (_resume / _choose_task /
		# AT_STATION), which follows the new assignment.
		Config.log_event("  (finishing %s first)" % task)
		return
	_resume()


## The player posted this worker at a station (from its book): it becomes
## a Brewer / Fuser for that station, and whoever worked there moves on.
func post_to(station: Station) -> void:
	var job := STATION_KEYS.find(station.config_key)
	if job < 0:
		return
	for other: Worker in get_tree().get_nodes_in_group("workers"):
		if other != self and other.preferred_station == station:
			other.preferred_station = null
	preferred_station = station
	var old := station.assigned_worker
	if old != self:
		station.assigned_worker = self
		if is_instance_valid(old):
			old.refresh_station()
	Config.log_event("%s is posted at %s" % [_who(), station.name])
	if assignment != job:
		set_assignment(job as Assignment)
	else:
		refresh_station()


## Goes to the station it should work at now (after a posting changed),
## unless it's busy with a job, which it finishes first.
func refresh_station() -> void:
	if _current_task() == "" and (assignment == Assignment.BREWER or assignment == Assignment.FUSER):
		_resume()


## Potions or other products from a finished station job: a worker carries
## the potions to a Display Shelf (showing them in its bubble) and returns
## the rest, which go to the Inventory.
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


## A piece of furniture was moved (Placement): if this worker works at it
## or is walking to it, head to its new spot.
func on_furniture_moved(node: Node2D) -> void:
	if get_parent() != _store and get_parent() != _garden:
		return
	var walking := state == State.TRAVEL and _next_room == null
	if node == _station or node == occupied_station:
		if state == State.AT_STATION or (walking and _arrive_state == State.AT_STATION):
			Config.log_event("%s follows %s to its new spot" % [_who(), node.name])
			_walk(_route(_station.global_position + STATION_STAND_OFFSET), State.AT_STATION)
	elif node == _shelf and walking:
		_walk(_route(_shelf.stand_position()), _arrive_state)
	elif node is CustomerCounter and _customer and _customer.counter == node and walking:
		_walk(_route(_customer.counter.staff_spot_for(look)), _arrive_state)


## A piece of furniture was sold: drop anything that depended on it.
func on_furniture_removed(node: Node2D) -> void:
	if node == _station or node == occupied_station:
		if occupied_station == node:
			occupied_station = null
		_station = null
		_resume()
	elif node == _shelf:
		_shelf = null
		if state == State.TAKE_POTION or (state == State.TRAVEL and _arrive_state == State.TAKE_POTION):
			_shelf = PotionDisplay.nearest_stocked(get_tree(), _serve_point())
			if _shelf:
				_walk(_route(_shelf.stand_position()), State.TAKE_POTION)
			else:
				_after_serving()
		elif not _potions.is_empty():
			_deliver()


## Lets the worker go: whatever it holds goes back (potions to a table,
## claims released) and it leaves the game.
func fire() -> void:
	Config.log_event("Fired %s (%s)" % [_who(), CharacterLooks.display_name(look)])
	if occupied_station:
		occupied_station.cancel_job()
	_leave_station()
	_release_plot()
	_release_customer()
	_drop_potions()
	queue_free()


## What the worker is in the middle of and won't drop when reassigned, or
## "" if it can switch straight away.
func _current_task() -> String:
	if occupied_station != null:
		return "the current %s" % occupied_station.job_name.to_lower()
	if _customer != null:
		return "serving a customer"
	if not _potions.is_empty():
		return "delivering potions to the shelf"
	match state:
		State.PLANT:
			return "planting"
		State.HARVEST, State.HARVESTED, State.REPLANT, State.WALK_TO_BASKET, State.DEPOSIT, State.WAIT_BASKET:
			return "the harvest"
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
	brew_speed = float(t.get("brew_speed_multiplier", 1.0))


func _update_label() -> void:
	_label.text = ("%s %s" % [trait_name, assignment_name]).strip_edges()


# Also runs when the worker changes rooms (reparent): claims are dropped
# then, but carried potions are only put away if it is really going.
func _exit_tree() -> void:
	_release_plot()
	if is_queued_for_deletion():
		_release_customer()
		for id in _potions:
			PotionDisplay.stock_anywhere(get_tree(), id)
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
			_station = _pick_station(STATION_KEYS[assignment])
			if _station == null:  # none built: help out front meanwhile
				_go_on_call()
				return
			if not _held_by_other(_station):
				_station.assigned_worker = self
			_walk(_route(_station.global_position + STATION_STAND_OFFSET), State.AT_STATION)
		Assignment.SERVER:
			_go_on_call()


## Walks a path in this room, then enters arrive_state.
func _walk(path: Array[Vector2], arrive_state: State) -> void:
	_path = path
	_next_room = null
	_arrive_state = arrive_state
	_stuck_time = 0.0
	velocity = Vector2.ZERO
	state = State.TRAVEL
	_update_action_bubble()


## Walks to this room's nearest door to room (the Store and Garden are
## joined twice: by the hall and by the workshop wing / lower path), then
## steps through it.
func _travel_to_room(room: Room) -> void:
	var here := get_parent() as Room
	_via_door = null
	_path = []
	var best_length := INF
	var doors: Array[Door] = here.get_doors() if here else ([] as Array[Door])
	for door: Door in doors:
		if door.target_room != room.room_id:
			continue
		var at := door.global_position
		var path: Array[Vector2]
		if here == _garden:
			path = _route(at + GARDEN_DOOR_APPROACH)
			path.append(at)
		else:
			path = _route(at)
		var length := _path_length(path)
		if length < best_length:
			best_length = length
			_path = path
			_via_door = door
	_next_room = room
	_stuck_time = 0.0
	state = State.TRAVEL
	_update_action_bubble()


func _path_length(path: Array[Vector2]) -> float:
	var length := 0.0
	var at := global_position
	for point in path:
		length += at.distance_to(point)
		at = point
	return length


func _change_room(room: Room) -> void:
	var from := (get_parent() as Room).room_id
	var arrive := _via_door.arrival_position(room) if is_instance_valid(_via_door) else room.get_spawn_position(from)
	reparent(room)
	global_position = arrive
	_via_door = null
	_next_room = null
	_resume()


## Waypoints from here to a point in the same room, round whatever is in
## the way (Room.route).
func _route(to: Vector2) -> Array[Vector2]:
	var room := get_parent() as Room
	return room.route(global_position, to) if room else [to]


# --- Per frame -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_think_left -= delta
	var think := _think_left <= 0.0
	if think:
		_think_left += THINK_TIME
		if _think_left <= 0.0:
			_think_left = THINK_TIME
	match state:
		State.IDLE:
			_wait_left -= delta
			if think and _has_job():
				_choose_task()
			elif _wait_left <= 0.0:
				_enter_state(State.WANDER)
		State.WANDER:
			if think and _has_job():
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
			_tug_left -= delta
			if _tug_left <= 0.0 and _wait_left > 0.2:
				_tug_left = TUG_EVERY
				_plot.tug()
				HarvestEffect.leaves(get_parent(), _rect_center(_plot) + Vector2(0, 5))
			if _wait_left <= 0.0:
				HarvestEffect.burst(get_parent(), _rect_center(_plot), _icon_of(_plot.herb), _plot.plant_texture())
				_carrying = _plot.harvest()
				Ledger.record_worker_harvest(self)
				Config.log_event("Worker harvested %s from %s" % [_carrying, _plot.name])
				_enter_state(State.HARVESTED)
		State.HARVESTED:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_start_replant()
		State.REPLANT:
			_wait_left -= delta
			if _wait_left <= 0.0:
				if is_instance_valid(_plot):
					_plant()
				_enter_state(State.WALK_TO_BASKET)  # releases the plot
		State.WALK_TO_BASKET:
			if not is_instance_valid(_basket) or _basket.is_queued_for_deletion():
				_enter_state(State.WALK_TO_BASKET)  # it went; find another
			elif _follow_path():
				if _basket.drop_point().distance_to(_basket_target) > 4.0:
					_enter_state(State.WALK_TO_BASKET)  # it was moved; follow it
				else:
					_enter_state(State.DEPOSIT)
		State.WAIT_BASKET:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_wait_left = 0.5
				if HarvestBasket.nearest(get_tree(), global_position):
					_enter_state(State.WALK_TO_BASKET)
		State.DEPOSIT:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_choose_task()
		State.TRAVEL:
			_travel(think)
		State.AT_STATION:
			if not (think and _try_help_serve()):
				_work_station(delta)
		State.ON_CALL:
			_on_call(delta, think)
		State.ROAM:
			_roam(delta, think)
		State.TAKE_POTION:
			_wait_left -= delta
			if not _customer_in_line():
				_after_serving()
			elif _wait_left <= 0.0:
				_take_potion()
		State.SERVING:
			_wait_left -= delta
			if not _customer_in_line():
				_after_serving()
			elif _wait_left <= 0.0 and _customer.is_waiting_at_counter():
				_hand_over()
		State.STOCK_SHELF:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_stock_shelf()
				if _potions.is_empty():
					_resume()
				else:
					_deliver()  # that table filled up meanwhile: find another
		State.HELD:
			velocity = Vector2.ZERO
		State.WAIT_SHELF:
			if think and _try_help_serve():
				return
			_wait_left -= delta
			if _wait_left <= 0.0:
				_wait_left = 0.5
				if _potions.is_empty():
					_resume()
				elif PotionDisplay.nearest_accepting(get_tree(), global_position, _potions[0]):
					_deliver()
	_update_animation()


func _travel(think := true) -> void:
	if _customer != null and not _customer_in_line():
		_after_serving()  # they left before we got there
		return
	if think and _try_help_serve():
		return
	if _follow_path():
		if _next_room:
			state = State.CHANGING_ROOM
			_change_room.call_deferred(_next_room)
		else:
			_enter_state(_arrive_state)


func _enter_state(new_state: State) -> void:
	state = new_state
	velocity = Vector2.ZERO
	_stuck_time = 0.0
	match state:
		State.IDLE:
			_wait_left = _idle_time * randf_range(0.5, 1.5)
		State.WANDER:
			_path = _route(_random_farm_point())
			_gliding = false
		State.WALK_TO_PLOT:
			_path = _route(_rect_center(_plot) + PLOT_STAND_OFFSET)
		State.PLANT:
			_wait_left = _plant_time
			_facing = "right"  # towards the plot
		State.HARVEST:
			_wait_left = _harvest_time
			_tug_left = TUG_EVERY / 2.0
			_facing = "right"
		State.HARVESTED:
			_wait_left = HARVESTED_SHOW_TIME
		State.REPLANT:
			_wait_left = _plant_time
		State.WALK_TO_BASKET:
			_release_plot()
			_basket = HarvestBasket.nearest(get_tree(), global_position)
			if _basket == null:
				Config.log_event("Worker has no basket for its %s - waiting with it" % _carrying)
				state = State.WAIT_BASKET
				_wait_left = 0.5
			else:
				_basket_target = _basket.drop_point()
				_path = _route(_basket_target)
		State.WAIT_BASKET:
			_wait_left = 0.5
		State.DEPOSIT:
			Inventory.add(_carrying if _carrying != "" else Inventory.HERB, _herbs_per_trip)
			_wait_left = _deposit_time
		State.AT_STATION:
			_wait_left = 0.0
		State.ON_CALL:
			_wait_left = _idle_time * randf_range(1.0, 2.0)
			_facing = _call_facing  # towards the counters
		State.TAKE_POTION:
			_wait_left = _stock_time
			_facing = "up"  # towards the shelf
		State.SERVING:
			_wait_left = _serve_time
			_facing = _customer.counter.staff_facing() if _customer and is_instance_valid(_customer.counter) else "right"  # across the counter
		State.STOCK_SHELF:
			_wait_left = _stock_time
			_facing = "up"
	_update_action_bubble()


# --- Garden ------------------------------------------------------------------------

## Takes the best free job (harvest beats planting), or wanders.


func _choose_task() -> void:
	if assignment != Assignment.GARDEN:  # reassigned while busy
		_resume()
		return
	_job = Job.NONE
	_plot = _find_plot(Job.HARVEST)
	if _plot:
		_job = Job.HARVEST
	else:
		_plot = _find_plot(Job.PLANT)
		if _plot:
			_job = Job.PLANT
			if _plot.can_reserve():  # an empty bed: grab a seed for it
				var seed_id := _seed_to_plant()
				_plot.reserve(seed_id, false)  # carried over in hand (bubble)
				Config.log_event("%s grabs a %s for %s" % [_who(), Inventory.display_name(seed_id), _plot.name])
	if _job == Job.NONE:
		_enter_state(State.WANDER)
		return
	_plot_claims[_plot] = self
	_enter_state(State.WALK_TO_PLOT)


## Right after a harvest, before taking the herb to the basket: pulls a
## seed from the Inventory (the usual pick, _seed_to_plant) and replants the
## bed it stands at, so it isn't left empty for another trip. With no seed
## to spare it goes straight to the basket.
func _start_replant() -> void:
	if not is_instance_valid(_plot) or not _plot.can_reserve():
		_enter_state(State.WALK_TO_BASKET)
		return
	var seed_id := _seed_to_plant()
	if seed_id == "" or not _plot.reserve(seed_id, false):
		Config.log_event("%s has no seed to replant %s - off to the basket" % [_who(), _plot.name])
		_enter_state(State.WALK_TO_BASKET)
		return
	Config.log_event("%s pulls a %s to replant %s" % [_who(), Inventory.display_name(seed_id), _plot.name])
	_enter_state(State.REPLANT)


## Sows the claimed plot with its seed (dropped from the worker's hand
## into the dirt): the crop starts growing only now.
func _plant() -> void:
	if not _plot.is_reserved():
		return  # nothing to plant any more
	var seed_name := Inventory.display_name(_plot.reserved_seed)
	_drop_seed(_plot.reserved_seed)
	var herb := _plot.reserved_herb()
	if herb == "":
		herb = Inventory.random_type(Inventory.HERB)
	_plot.plant(herb)
	Ledger.record_worker_plant(self)
	Config.log_event("Worker planted %s in %s (%s)" % [herb, _plot.name, seed_name])


## The seed in hand falls from over the worker's head into the bed.
func _drop_seed(seed_id: String) -> void:
	var icon := _icon_of(seed_id)
	if icon == null or not is_instance_valid(_plot):
		return
	var seed := Sprite2D.new()
	seed.texture = icon
	seed.scale = Vector2(0.75, 0.75)
	seed.z_index = 6
	get_parent().add_child(seed)
	seed.global_position = _bubble.global_position + Vector2(0, -13)
	var target := _plot.get_global_rect().get_center()
	var fall := seed.create_tween().set_parallel()
	fall.tween_property(seed, "global_position", target, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(seed, "scale", Vector2(0.4, 0.4), 0.3)
	fall.chain().tween_property(seed, "modulate:a", 0.0, 0.15)
	fall.chain().tween_callback(seed.queue_free)


func _has_job() -> bool:
	return _find_plot(Job.HARVEST) != null or _find_plot(Job.PLANT) != null


## A random plot needing this job that no other worker has claimed, or
## null if none: ripe for HARVEST; for PLANT a reserved plot, else an empty
## one as long as there's a seed to plant in it.
func _find_plot(job: Job) -> Crop:
	if job == Job.HARVEST:
		return _free_plot(func(crop: Crop) -> bool: return crop.is_ready() and not _herb_full(crop.herb))
	var reserved := _free_plot(func(crop: Crop) -> bool:
		return crop.is_reserved() and not _herb_full(crop.reserved_herb()))
	if reserved or _seed_to_plant() == "":
		return reserved
	return _free_plot(func(crop: Crop) -> bool: return crop.can_reserve())


func _free_plot(wanted: Callable) -> Crop:
	var found: Array[Crop] = []
	for child in plots.get_children():
		var crop := child as Crop
		if crop == null or crop.is_queued_for_deletion() or not wanted.call(crop):
			continue
		var holder: Variant = _plot_claims.get(crop)
		if holder == null or not is_instance_valid(holder) or holder == self:
			found.append(crop)
	return found.pick_random() if not found.is_empty() else null


## True if a herb is at its cap (Inventory.herb_cap), counting what
## gardeners are already bringing in: harvests claimed or under way and
## herbs on their way to a basket.
func _herb_full(herb: String) -> bool:
	return herb != "" and Inventory.count(herb) + _herbs_incoming(herb) >= Inventory.herb_cap()


## Herbs of a type other gardeners are harvesting or carrying to a basket.
## The whole staff's totals are worked out once per physics frame.
func _herbs_incoming(herb: String) -> int:
	var frame := Engine.get_physics_frames()
	if _incoming_frame != frame:
		_incoming_frame = frame
		_incoming = {}
		for node in get_tree().get_nodes_in_group("workers"):
			var w := node as Worker
			if not w.is_queued_for_deletion():
				var carried := w._incoming_herb()
				if carried != "":
					_incoming[carried] = int(_incoming.get(carried, 0)) + w._herbs_per_trip
	var n := int(_incoming.get(herb, 0))
	if _incoming_herb() == herb:
		n -= _herbs_per_trip  # not counting itself
	return n


## The herb this worker is harvesting or carrying to a basket, or "".
func _incoming_herb() -> String:
	if state in [State.HARVESTED, State.REPLANT, State.WALK_TO_BASKET, State.WAIT_BASKET]:
		return _carrying
	if _job == Job.HARVEST and is_instance_valid(_plot) and state in [State.WALK_TO_PLOT, State.HARVEST]:
		return _plot.herb
	return ""


## A demanded herb stops jumping the line once this many per unit the
## queued recipes need are growing or in stock.
const DEMAND_CAP := 12


## The seed to plant next (one in stock), or "" if none:
##  1. a seed for a herb the stations' queued recipes need (Station.
##     herb_demand), the one with the least growing + in stock per unit
##     needed (so Healing Draught's Mint and Bloom go in turn);
##  2. otherwise a balanced mix: the herb with the fewest beds growing it
##     (then the fewest in stock), so no single seed takes every bed.
func _seed_to_plant() -> String:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _seed_info_at > SEED_INFO_TIME:
		_seed_info_at = now
		_seed_demand = Station.herb_demand(get_tree())
		_seed_planted = _planted_counts()
	var demand := _seed_demand
	var planted := _seed_planted
	var best := ""
	var best_wanted := false
	var best_score := INF
	for type in Inventory.seed_types:
		var seed_id: String = type.id
		if Inventory.count(seed_id) <= 0:
			continue
		var herb: String = type.get("herb", "")
		var growing := int(planted.get(herb, 0))
		if Inventory.count(herb) + _herbs_incoming(herb) + growing >= Inventory.herb_cap():
			continue  # enough of it in stock and in the beds already
		if Inventory.count(herb) >= plant_stop_level():
			continue  # 3/4 full: let stock drop before sowing more
		var supply := growing + Inventory.count(herb)
		var need := int(demand.get(herb, 0))
		var wanted := need > 0 and supply < DEMAND_CAP * need
		var score := (float(supply) / need) if wanted else growing + Inventory.count(herb) * 0.01
		score += randf() * 0.001  # random on a tie
		if best == "" or (wanted and not best_wanted) or (wanted == best_wanted and score < best_score):
			best = seed_id
			best_wanted = wanted
			best_score = score
	return best


## Gardeners sow no more of a herb while its stock is at least this much
## (inventory.plant_stop_fraction of the cap: 38 of 50).
static func plant_stop_level() -> int:
	var fraction := float(Config.get_value("inventory.plant_stop_fraction", 0.75))
	return ceili(Inventory.herb_cap() * fraction)


## Herb id -> beds growing it or reserved for it.
func _planted_counts() -> Dictionary:
	var out := {}
	if plots == null:
		return out
	for child in plots.get_children():
		var crop := child as Crop
		if crop == null:
			continue
		var herb := crop.reserved_herb() if crop.is_empty() else crop.herb
		if herb != "":
			out[herb] = int(out.get(herb, 0)) + 1
	return out


## Somewhere among the farm beds (the plots' bounding box, plus a margin).
func _random_farm_point() -> Vector2:
	var area := Rect2()
	for child in plots.get_children():
		var rect := (child as Control).get_global_rect()
		area = rect if area.size == Vector2.ZERO else area.merge(rect)
	if area.size == Vector2.ZERO:  # no plots yet: the lowest terrace
		area = Rect2(_garden.to_global(Vector2(48, 208)), Vector2(480, 64))
	return _garden.random_roam_point(area.grow(12.0), global_position, MIN_STROLL)


func _release_plot() -> void:
	if _plot and _plot_claims.get(_plot) == self:
		_plot_claims.erase(_plot)


# --- Brewer / Fuser -------------------------------------------------------------------

## The station the player posted it at, else the nearest station of this
## kind no other worker works at (else the nearest of any not posted to
## someone else), or null if the store has none.
func _pick_station(key: String) -> Station:
	if is_instance_valid(preferred_station) and not preferred_station.is_queued_for_deletion():
		if preferred_station.config_key == key:
			return preferred_station
	else:
		preferred_station = null
	var best: Station = null
	var best_free := false
	for station in Station.all(get_tree(), key):
		var holder := station.assigned_worker
		if holder != self and is_instance_valid(holder) and holder.preferred_station == station:
			continue  # posted to someone else
		var free := not _held_by_other(station)
		var closer := best == null or global_position.distance_to(station.global_position) \
				< global_position.distance_to(best.global_position)
		if (free and not best_free) or (free == best_free and closer):
			best = station
			best_free = free
	return best


## Another worker of the same job is working this station.
func _held_by_other(station: Station) -> bool:
	var holder := station.assigned_worker
	return holder != null and is_instance_valid(holder) and holder != self \
			and holder.assignment == assignment


func _work_station(delta: float) -> void:
	var wanted := STATION_KEYS[assignment]
	var posted_elsewhere := is_instance_valid(preferred_station) and preferred_station != _station \
			and preferred_station.config_key == wanted
	var displaced := _station != null and _station.assigned_worker != self \
			and is_instance_valid(_station.assigned_worker) \
			and _station.assigned_worker.preferred_station == _station
	if wanted == "" or _station == null or _station.config_key != wanted or posted_elsewhere or displaced:
		if occupied_station == null:  # reassigned: leave once the job is done
			_leave_station()
			_resume()
		return
	if occupied_station != null or _station.is_busy():
		_idle_for = 0.0
		return
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_wait_left = _station_retry_time
	var recipe := _station.next_recipe()
	if not recipe.is_empty() and _station.start_recipe(recipe, self):
		_idle_for = 0.0
		return
	_idle_for += _station_retry_time
	if _idle_for >= STATION_IDLE_ROAM and get_parent() == _store:
		Config.log_event("%s has nothing to make - strolling about" % _who())
		_start_roam()


func _leave_station() -> void:
	if _station and _station.assigned_worker == self:
		_station.assigned_worker = null
	_station = null


# --- Shelves ---------------------------------------------------------------------------

## Walks from wherever it is in the store to the nearest Display Shelf to
## put down the potions in hand.
func _deliver() -> void:
	if _potions.is_empty():
		_resume()
		return
	if get_parent() != _store:
		_drop_potions()
		_resume()
		return
	_shelf = PotionDisplay.nearest_accepting(get_tree(), global_position, _potions[0])
	if _shelf == null:
		if state != State.WAIT_SHELF:
			Config.log_event("%s holds its %s - every display table already shows two kinds" % [
				_who(), Inventory.display_name(_potions[0])])
		_path.clear()
		velocity = Vector2.ZERO
		state = State.WAIT_SHELF
		_wait_left = 0.5
		_show_carried()
		return
	_walk(_route(_shelf.stand_position()), State.STOCK_SHELF)


## Puts every potion in hand on any table with room (the rest queue for a
## free slot: PotionDisplay.waiting).
func _drop_potions() -> void:
	for id in _potions:
		PotionDisplay.stock_anywhere(get_tree(), id)
	_potions.clear()
	_bubble.clear()


## Puts the potions in hand on the shelf (a shelf's potions are counted in
## the Inventory) and hides the bubble.
func _stock_shelf() -> void:
	var placed: PackedStringArray = []
	var left: Array[String] = []
	for id in _potions:
		if is_instance_valid(_shelf) and _shelf.can_accept(id):
			_shelf.add_potion(id)
			placed.append(Inventory.display_name(id))
		else:
			left.append(id)
	if not placed.is_empty():
		Config.log_event("%s put %s on the shelf (%d on display)" % [
			_who(), ", ".join(placed), Inventory.count(Inventory.POTION)])
	_potions = left
	_shelf = null
	_show_carried()


func _show_carried() -> void:
	if _potions.is_empty():
		_bubble.clear()
		return
	_potions.sort_custom(func(a: String, b: String) -> bool: return Inventory.is_lucky(a) and not Inventory.is_lucky(b))
	_bubble.show_carried("potion", _icon_of(_potions[0]), _potions.size())
	_bubble.set_sparkle(Inventory.is_lucky(_potions[0]))


## Gardener action bubbles (ActionBubble): the seed while planting, a
## sickle while harvesting, then the picked herb, then the seed while
## replanting that bed, then the herb again while carrying it to the
## basket; gone once the herb is in the basket or the worker moves on.
func _update_action_bubble() -> void:
	if state == State.WALK_TO_PLOT and _job == Job.PLANT and is_instance_valid(_plot) and _plot.is_reserved():
		_bubble.show_carried("seed", _icon_of(_plot.reserved_seed))  # in hand on the way
		return
	match state:
		State.PLANT, State.REPLANT:
			var seed_id: String = _plot.reserved_seed if is_instance_valid(_plot) else ""
			_bubble.show_action("plant", _icon_of(seed_id) if seed_id != "" else null)
		State.HARVEST:
			_bubble.show_action("harvest", ActionBubble.SICKLE)
		State.HARVESTED, State.WALK_TO_BASKET, State.WAIT_BASKET:
			_bubble.show_carried("herb", _icon_of(_carrying), _herbs_per_trip)
		_:
			if _bubble.action in ["seed", "plant", "harvest", "herb"]:
				_bubble.clear()


## An item's icon (data/recipes.json), or null.
static func _icon_of(id: String) -> Texture2D:
	var path: String = Inventory.type_info(id).get("icon", "")
	return load(path) as Texture2D if path != "" else null


## Short description of what the worker is doing (Worker panel).
func status() -> String:
	match state:
		State.IDLE, State.WANDER:
			return "Idle"
		State.ROAM:
			return "Idle - strolling"
		State.HELD:
			return "Being carried"
		State.WALK_TO_PLOT:
			return "Going to %s" % ("harvest" if _job == Job.HARVEST else "plant")
		State.PLANT:
			return "Planting"
		State.HARVEST, State.HARVESTED:
			return "Harvesting"
		State.REPLANT:
			return "Replanting"
		State.WALK_TO_BASKET, State.DEPOSIT:
			return "Carrying herbs"
		State.WAIT_BASKET:
			return "Holding herbs - needs a basket"
		State.CHANGING_ROOM:
			return "Going through the door"
		State.AT_STATION:
			if occupied_station:
				return "%sing" % occupied_station.job_name.trim_suffix("e")
			if _station and not _station.auto:
				var recipe := _station.manual_recipe()
				if recipe.is_empty():
					return "Nothing queued"
				var missing := Inventory.first_missing(recipe.get("inputs", {}))
				if missing != "":
					return "Needs %s" % Inventory.display_name(missing)
			return "At its station"
		State.ON_CALL:
			return "Waiting for customers"
		State.TAKE_POTION:
			return "Fetching a potion"
		State.SERVING:
			return "Serving"
		State.STOCK_SHELF:
			return "Stocking a shelf"
		State.WAIT_SHELF:
			return "Holding potions - tables full"
	if _next_room:
		return "Walking to the %s" % _next_room.room_id
	if _customer:
		return "Serving"
	if not _potions.is_empty():
		return "Carrying potions"
	return "Walking"


## "Fast Imp": trait and look, as the Workers book names it.
func display_name() -> String:
	return ("%s %s" % [trait_name, CharacterLooks.display_name(look)]).strip_edges()


func _who() -> String:
	return "The %s%s" % ["%s " % trait_name if trait_name != "" else "", assignment_name]


# --- Serving ------------------------------------------------------------------------------

## Waits on call on the staff side of a random counter.
func _go_on_call() -> void:
	var counters := CustomerCounter.all(get_tree())
	if counters.is_empty() or get_parent() != _store:
		_enter_state(State.ON_CALL)
		return
	var counter: CustomerCounter = counters.pick_random()
	_call_facing = counter.staff_facing()
	var area := Rect2(counter.staff_position() + Vector2(-36 if not counter.flipped else 6, -20), Vector2(30, 36))
	_walk(_route(_store.random_open_point(area)), State.ON_CALL)


## On call: serve anyone at the front of a line at once; now and then
## stroll over to another counter.
func _on_call(delta: float, think := true) -> void:
	if think and _try_serve(0.0):
		return
	_wait_left -= delta
	if _wait_left <= 0.0:
		if assignment == Assignment.SERVER:
			if get_parent() == _store and randf() < SERVER_ROAM_CHANCE:
				_start_roam()
			else:
				_go_on_call()
		else:
			_resume()  # a Brewer/Fuser with no station: look again


## Strolls to a random spot on the store floor (nothing to do).
func _start_roam() -> void:
	_idle_for = 0.0
	_roam_stops = randi_range(1, 3)
	_roam_check = 0.0
	_path = _route(_store_point())
	_wait_left = _idle_time * randf_range(0.5, 1.5)
	_stuck_time = 0.0
	velocity = Vector2.ZERO
	state = State.ROAM
	_update_action_bubble()


## Roaming: walk to a spot, linger, pick another. Ends when there's work: a
## customer to serve (help-serve rules), the station can start a recipe
## (Brewer / Fuser), or after a few stops (Server: back on call).
func _roam(delta: float, think := true) -> void:
	if think and _try_help_serve():
		return
	_roam_check -= delta
	if _roam_check <= 0.0:
		_roam_check = 0.5
		if _station_has_work():
			Config.log_event("%s heads back to its %s" % [_who(), _station.name])
			_resume()
			return
	if not _follow_path():
		return
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_roam_stops -= 1
	if assignment == Assignment.SERVER and _roam_stops <= 0:
		_go_on_call()
		return
	if assignment == Assignment.BREWER or assignment == Assignment.FUSER:
		if not is_instance_valid(_station) or _station.is_queued_for_deletion():
			_resume()
			return
	_path = _route(_store_point())
	_wait_left = _idle_time * randf_range(0.5, 1.5)


## A roaming Brewer / Fuser's station could start a recipe now.
func _station_has_work() -> bool:
	if assignment != Assignment.BREWER and assignment != Assignment.FUSER:
		return false
	if not is_instance_valid(_station) or _station.is_queued_for_deletion() or _station.is_busy():
		return false
	return not _station.next_recipe().is_empty()


## A random open spot on the store floor (Room.build_rects).
func _store_point() -> Vector2:
	if _store == null or _store.build_rects.is_empty():
		return global_position
	var cells: Rect2i = _store.build_rects.pick_random()
	var area := Rect2(_store.cell_position(cells.position), Vector2(cells.size) * Room.CELL)
	return _store.random_roam_point(area, global_position, MIN_STROLL)


## Whether to break off and serve someone (see the class doc): a Server
## heading to its post serves at once; a Brewer/Fuser idle at its station,
## a worker carrying potions, or one walking past a counter helps a
## customer who has waited serve_after_wait seconds.
func _try_help_serve() -> bool:
	if get_parent() != _store or occupied_station != null or _customer != null:
		return false
	if assignment == Assignment.GARDEN:
		return false  # Gardeners stick to the garden
	if assignment != Assignment.SERVER and Worker.server_free(get_tree()):
		return false  # a Server will take them
	match state:
		State.WAIT_SHELF:
			return _try_serve(_serve_after_wait)
		State.AT_STATION:
			return _station != null and not _station.is_busy() and _try_serve(_serve_after_wait)
		State.ROAM:
			return _try_serve(0.0 if assignment == Assignment.SERVER else _serve_after_wait)
		State.TRAVEL:
			if _next_room != null:
				return false
			if _arrive_state == State.ON_CALL:
				return _try_serve(0.0)
			if not _potions.is_empty():
				return _try_serve(_serve_after_wait)
			return _try_serve(_serve_after_wait, HELP_RANGE)
	return false


## True if some Server is in the store and free to take a customer now
## (on call, or on its way there, not serving or carrying anything).
static func server_free(tree: SceneTree) -> bool:
	var frame := Engine.get_physics_frames()
	if _server_free_frame != frame:
		_server_free_frame = frame
		_server_free = _find_free_server(tree)
	return _server_free


static func _find_free_server(tree: SceneTree) -> bool:
	for node in tree.get_nodes_in_group("workers"):
		var w := node as Worker
		if w.assignment != Assignment.SERVER or w.is_queued_for_deletion() or w._customer != null:
			continue
		if not w._potions.is_empty() or w.get_parent() != w._store:
			continue
		if w.state == State.ON_CALL or w.state == State.ROAM or (w.state == State.TRAVEL and w._next_room == null
				and w._arrive_state == State.ON_CALL):
			return true
	return false


## Takes the unclaimed customer at the front of a line who has waited
## longest (at least min_wait seconds; with near > 0, only at a counter
## that close) and sets off to serve them. Returns true if it did.
func _try_serve(min_wait: float, near := 0.0) -> bool:
	var service := get_tree().get_first_node_in_group("counter_service") as CounterService
	if service == null:
		return false
	if _potions.is_empty() and PotionDisplay.nearest_stocked(get_tree(), global_position) == null:
		return false  # nothing to sell
	var best: Customer = null
	for customer in service.waiting_customers():
		var holder: Variant = _serve_claims.get(customer)
		if holder != null and is_instance_valid(holder) and holder != self:
			continue
		if customer.waited_time() < min_wait:
			continue
		if near > 0.0 and global_position.distance_to(customer.counter.staff_spot_for(look)) > near:
			continue
		if best == null or customer.waited_time() > best.waited_time():
			best = customer
	if best == null:
		return false
	_start_serving(best)
	return true


## Claims the customer and sets off: straight to their counter with a
## potion already in hand, else first to the stocked shelf nearest that
## customer's counter.
func _start_serving(customer: Customer) -> void:
	if state == State.AT_STATION:
		_leave_station()
	_customer = customer
	_serve_claims[customer] = self
	if not _potions.is_empty():
		Config.log_event("%s takes a potion in hand to a customer at %s" % [_who(), customer.counter.name])
		_walk(_route(customer.counter.staff_spot_for(look)), State.SERVING)
		return
	_shelf = PotionDisplay.nearest_stocked(get_tree(), _serve_point())
	Config.log_event("%s fetches a potion from %s for a customer at %s" % [_who(), _shelf.name, customer.counter.name])
	_walk(_route(_shelf.stand_position()), State.TAKE_POTION)


## Where the potion is going: the counter spot of the customer being
## served (so the stocked table nearest that counter is picked), else the
## worker itself.
func _serve_point() -> Vector2:
	if is_instance_valid(_customer) and is_instance_valid(_customer.counter):
		return _customer.counter.staff_spot_for(look)
	return global_position


## At the shelf: take a potion and carry it to the customer's counter. If
## this shelf ran out meanwhile, try the next stocked one; if all are
## empty, give up.
func _take_potion() -> void:
	var id := _shelf.take_potion() if is_instance_valid(_shelf) else ""
	if id == "":
		_shelf = PotionDisplay.nearest_stocked(get_tree(), _serve_point())
		if _shelf == null:
			Config.log_event("%s found the shelves empty" % _who())
			_after_serving()
		else:
			_walk(_route(_shelf.stand_position()), State.TAKE_POTION)
		return
	_shelf = null
	_potions.append(id)
	_show_carried()
	Config.log_event("%s took a %s from the shelf" % [_who(), Inventory.display_name(id)])
	_walk(_route(_customer.counter.staff_spot_for(look)), State.SERVING)


## Hands the customer the potion in hand (CounterService.sell).
func _hand_over() -> void:
	var service := get_tree().get_first_node_in_group("counter_service") as CounterService
	if service and not _potions.is_empty() and service.sell(_customer, assignment_name, _potions[0], self):
		_potions.remove_at(0)
		_show_carried()
	_after_serving()


## Back to what it was doing; a potion still in hand (the customer left, or
## the rest of a brew) goes to a shelf first.
func _after_serving() -> void:
	_release_customer()
	if not _potions.is_empty():
		_deliver()
	else:
		_resume()


func _customer_in_line() -> bool:
	return is_instance_valid(_customer) and _customer.is_in_line()


func _release_customer() -> void:
	if _customer and _serve_claims.get(_customer) == self:
		_serve_claims.erase(_customer)
	_customer = null


# --- Movement ------------------------------------------------------------------------------

## Walks the waypoint list in order; returns true once it is empty. If the
## body makes (almost) no headway for STUCK_TIME (snagged on a corner the
## grid thought clear) it glides on to the waypoint without colliding,
## instead of shoving at the corner.
func _follow_path() -> bool:
	var dt := get_physics_process_delta_time()
	_move_dir = Vector2.ZERO
	while not _path.is_empty():
		var to_target := _path[0] - global_position
		var dist := to_target.length()
		if dist <= ARRIVE_DISTANCE:
			global_position = _path.pop_front()
			_stuck_time = 0.0
			_gliding = false
			continue
		# Don't overshoot on the last frame.
		var speed := minf(_speed, dist / dt)
		_move_dir = to_target / dist
		velocity = _move_dir * speed
		if _gliding:
			global_position += velocity * dt
			return false
		var before := global_position
		move_and_slide()
		velocity = _move_dir * speed  # face/animate the way it means to go
		if before.distance_to(global_position) < speed * dt * 0.5:
			_stuck_time += dt
			if _stuck_time > STUCK_TIME:
				_gliding = true
				_stuck_time = 0.0
		else:
			_stuck_time = 0.0
		return false
	velocity = Vector2.ZERO
	_gliding = false
	return true


## Idle when not moving, Walk otherwise, facing the dominant axis of the
## way it is heading; it only turns to the other axis once that clearly
## dominates (TURN_BIAS), so it doesn't flicker on diagonals.
func _update_animation() -> void:
	if state == State.HELD:
		_sprite.play("idle_down")
		return
	if velocity.is_zero_approx():
		_sprite.play("idle_" + _facing)
		return
	var dir := velocity
	var horizontal := _facing == "left" or _facing == "right"
	var x := absf(dir.x) * (TURN_BIAS if horizontal else 1.0)
	var y := absf(dir.y) * (1.0 if horizontal else TURN_BIAS)
	if x >= y:
		_facing = "right" if dir.x > 0.0 else "left"
	else:
		_facing = "down" if dir.y > 0.0 else "up"
	_sprite.play("walk_" + _facing)


# --- Picked up by the player ---------------------------------------------------------

## True if the player may lift this worker now (idle or walking, not in the
## middle of a job; see PICKUP_STATES).
func can_pick_up() -> bool:
	if state == State.HELD or is_queued_for_deletion() or occupied_station != null:
		return false
	if not (get_parent() is Room):
		return false
	return state in PICKUP_STATES


## Lifts the worker off the floor (Hiring drags it with the mouse).
func pick_up() -> void:
	_held_state = state
	_held_target = _path.back() if not _path.is_empty() else Vector2.INF
	_path.clear()
	_gliding = false
	velocity = Vector2.ZERO
	state = State.HELD
	z_index = 10
	collision_layer = 0
	_sprite.rotation = 0.0
	_sway = _sprite.create_tween().set_loops()
	_sway.tween_property(_sprite, "rotation", 0.12, 0.35).set_trans(Tween.TRANS_SINE)
	_sway.tween_property(_sprite, "rotation", -0.12, 0.35).set_trans(Tween.TRANS_SINE)
	Config.log_event("Picked up %s" % _who())


## While held: hangs under the mouse (global point), kept inside its room.
func carry_to(mouse: Vector2) -> void:
	if state != State.HELD:
		return
	var room := get_parent() as Room
	var at := mouse + HELD_OFFSET
	if room:
		var rect := room.global_rect()
		at = at.clamp(rect.position, rect.end)
	global_position = at


## Sets the worker down on the open floor nearest a global point in its
## room and lets it carry on: a walk is re-routed from here to where it was
## going, a stroll picks a new spot, waiting stays waiting.
func put_down(point: Vector2) -> void:
	if state != State.HELD:
		return
	if _sway:
		_sway.kill()
		_sway = null
	_sprite.rotation = 0.0
	z_index = 0
	collision_layer = 4
	var room := get_parent() as Room
	if room:
		global_position = room.nearest_open_point(point)
	reset_physics_interpolation()
	_stuck_time = 0.0
	Config.log_event("Put %s down" % _who())
	match _held_state:
		State.TRAVEL:
			if _next_room:
				_travel_to_room(_next_room)
			elif _held_target != Vector2.INF:
				_walk(_route(_held_target), _arrive_state)
			else:
				_enter_state(_arrive_state)
		State.WANDER, State.IDLE, State.WALK_TO_PLOT, State.WALK_TO_BASKET:
			_enter_state(_held_state)
		State.ROAM:
			_path = _route(_store_point())
			_wait_left = _idle_time * randf_range(0.5, 1.5)
			state = State.ROAM
		State.ON_CALL:
			_go_on_call()
		State.AT_STATION:
			if is_instance_valid(_station):
				_walk(_route(_station.global_position + STATION_STAND_OFFSET), State.AT_STATION)
			else:
				_resume()
		_:
			state = _held_state
			_wait_left = 0.5
	_update_action_bubble()


func _rect_center(rect: Control) -> Vector2:
	return rect.global_position + rect.size * 0.5
