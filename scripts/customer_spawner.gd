class_name CustomerSpawner
extends Node2D
## Spawns walk-in customers at either end of the sidewalk (the top or the
## bottom, at random), each wearing a
## random character look (CharacterLooks). The time between walk-ins falls
## steeply as the shop's Stars rise (current_interval): from
## customers.spawn_interval_one_star (20s) at 1 star along a curve to
## customers.spawn_interval_five_stars (1.5s) at 5: about 13s at 3 stars,
## 7.6s at 4. From 4 stars up some walk-ins also bring a friend (up to
## customers.rush_chance at 5 stars), so a 5-star shop gets real rushes.
## Past five (prestige stars, Rating.star_cap) the gap keeps shrinking to
## customers.spawn_interval_seven_stars (0.6s) at 7 and friends come along
## more often (customers.rush_chance_seven_stars), so a 6-7 star shop is
## packed. Which looks walk in depends on the Stars too
## (CharacterLooks.random_look). Applies walkout penalties:
## always for impatient customers; for a closed door only if it was closed
## manually (the scheduled day-end close carries no penalty, §4).
## Child markers give the customers' route: DoorFront (on the sidewalk,
## facing the door), Inside (just inside the door), Exit (off the bottom of
## the sidewalk); the spawner itself sits off the top. A customer leaves by
## the end opposite the one it came from, so foot traffic runs both ways
## along the street (Customer.exit_point). Most walk-ins from the bottom
## (customers.yard_entry_chance) cut across the back yard instead and come
## in by the hall's yard doorway (YardFront outside it, YardInside within;
## Customer.via_yard), going back out the same way. Inside, customers line up at the
## store's CustomerCounters (claim_counter_spot).

@export var customer_scene: PackedScene
@export var door: OutsideDoor
## Where spawned customers are added.
@export var customers_parent: Node

## When false no customers spawn (outside the Day phase).
var spawning_enabled := true:
	set(value):
		spawning_enabled = value
		_elapsed = 0.0

var _slowest: float
var _fastest: float
var _curve: float
var _rush_chance: float
var _fastest_prestige: float
var _rush_chance_prestige: float
var _elapsed := 0.0

@onready var _door_front: Marker2D = $DoorFront
@onready var _inside: Marker2D = $Inside
@onready var _exit: Marker2D = $Exit
@onready var _yard_front: Marker2D = $YardFront
@onready var _yard_inside: Marker2D = $YardInside
var _yard_chance: float


func _ready() -> void:
	_slowest = Config.get_value("customers.spawn_interval_one_star", 20.0)
	_fastest = Config.get_value("customers.spawn_interval_five_stars", 1.5)
	_curve = Config.get_value("customers.spawn_curve", 1.4)
	_rush_chance = Config.get_value("customers.rush_chance", 0.35)
	_fastest_prestige = Config.get_value("customers.spawn_interval_seven_stars", 0.6)
	_rush_chance_prestige = Config.get_value("customers.rush_chance_seven_stars", 0.75)
	_yard_chance = Config.get_value("customers.yard_entry_chance", 0.7)


func _process(delta: float) -> void:
	if not spawning_enabled:
		return
	_elapsed += delta
	var interval := current_interval()
	if _elapsed >= interval:
		_elapsed -= interval
		spawn_customer()
		if randf() < rush_chance():
			_spawn_friend.call_deferred()


## Seconds between walk-ins at the current Stars (1..7).
func current_interval() -> float:
	return interval_at(Rating.stars)


func interval_at(stars: float) -> float:
	if stars > 5.0:
		return lerpf(_fastest, _fastest_prestige, clampf((stars - 5.0) / 2.0, 0.0, 1.0))
	var t := clampf((stars - 1.0) / 4.0, 0.0, 1.0)
	return lerpf(_slowest, _fastest, pow(t, _curve))


## Chance a walk-in brings a friend: none below 4 stars, rush_chance at 5,
## rising to rush_chance_seven_stars at 7.
func rush_chance() -> float:
	if Rating.stars > 5.0:
		return lerpf(_rush_chance, _rush_chance_prestige, clampf((Rating.stars - 5.0) / 2.0, 0.0, 1.0))
	return clampf(Rating.stars - 4.0, 0.0, 1.0) * _rush_chance


func _spawn_friend() -> void:
	await get_tree().create_timer(0.6, false).timeout
	if spawning_enabled:
		spawn_customer()


func spawn_customer() -> Customer:
	var customer: Customer = customer_scene.instantiate()
	customer.spawner = self
	customer.look = CharacterLooks.random_look(Rating.stars)
	customer.walked_out.connect(_on_walked_out)
	var from_top := randf() < 0.5
	customer.exit_point = exit_position() if from_top else global_position
	customer.via_yard = not from_top and randf() < _yard_chance
	# Placed before it joins the tree, so its _ready can route from there.
	customer.position = customers_parent.to_local(global_position if from_top else exit_position())
	customers_parent.add_child(customer)
	return customer


## Where a customer stands outside its way in (the street door, or the
## yard doorway if via_yard) to see whether the shop is open.
func door_front_position(via_yard := false) -> Vector2:
	return (_yard_front if via_yard else _door_front).global_position


## Just inside the street door (or the yard doorway).
func inside_position(via_yard := false) -> Vector2:
	return (_yard_inside if via_yard else _inside).global_position


## The sidewalk beside the back yard, where yard customers join the street.
func yard_sidewalk_position() -> Vector2:
	return Vector2(_door_front.global_position.x, _yard_front.global_position.y)


func exit_position() -> Vector2:
	return _exit.global_position


## Puts the customer at the back of the shortest line with room (nearest
## the door on ties) and returns that counter, or null if every line is full.
func claim_counter_spot(customer: Customer) -> CustomerCounter:
	if is_instance_valid(customer.counter) and customer.counter.place_of(customer) >= 0:
		return customer.counter
	var best: CustomerCounter = null
	for counter in CustomerCounter.all(get_tree()):
		if not counter.has_room():
			continue
		if best == null or counter.queue_size() < best.queue_size() or (
				counter.queue_size() == best.queue_size()
				and counter.global_position.distance_to(inside_position())
				< best.global_position.distance_to(inside_position())):
			best = counter
	if best:
		best.join(customer)
	return best


func release_counter_spot(customer: Customer) -> void:
	if is_instance_valid(customer.counter):
		customer.counter.leave(customer)


func _on_walked_out(_customer: Customer, reason: String) -> void:
	if reason == "door_closed" and not door.closed_manually:
		Config.log_event("(No penalty: door closed on schedule)")
		return
	Rating.record_walkout()
	Ledger.record_walkout()
