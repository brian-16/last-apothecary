class_name CustomerSpawner
extends Node2D
## Spawns walk-in customers at the top of the sidewalk, each wearing a
## random character look (Wizard, Knight, Rogue or Monster). Interval follows
## design doc §5: spawn_base_interval x (6 - stars) / 2 (8s base: 4s at
## 5 stars, 12s at 3 stars, 20s at 1 star). Applies walkout penalties:
## always for impatient customers; for a closed door only if it was closed
## manually (the scheduled day-end close carries no penalty, §4).
## Child markers give the customers' route: DoorFront (on the sidewalk,
## facing the door), Inside (just inside the door), Exit (off the bottom of
## the sidewalk; foot traffic is one-way).

@export var customer_scene: PackedScene
@export var door: OutsideDoor
## Parent of Marker2D spots on the customer side of the counter.
@export var counter_spots: Node
## Where spawned customers are added.
@export var customers_parent: Node

## When false no customers spawn (outside the Day phase).
var spawning_enabled := true:
	set(value):
		spawning_enabled = value
		_elapsed = 0.0

var _base_interval: float
var _elapsed := 0.0
var _claims: Dictionary = {}  # Marker2D -> Customer

@onready var _door_front: Marker2D = $DoorFront
@onready var _inside: Marker2D = $Inside
@onready var _exit: Marker2D = $Exit


func _ready() -> void:
	_base_interval = Config.get_value("customers.spawn_base_interval", 8.0)


func _process(delta: float) -> void:
	if not spawning_enabled:
		return
	_elapsed += delta
	var interval := current_interval()
	if _elapsed >= interval:
		_elapsed -= interval
		spawn_customer()


func current_interval() -> float:
	return _base_interval * (6.0 - Rating.stars) / 2.0


func spawn_customer() -> Customer:
	var customer: Customer = customer_scene.instantiate()
	customer.spawner = self
	customer.look = CharacterLooks.random_look()
	customer.walked_out.connect(_on_walked_out)
	customers_parent.add_child(customer)
	customer.global_position = global_position
	return customer


func door_front_position() -> Vector2:
	return _door_front.global_position


func inside_position() -> Vector2:
	return _inside.global_position


func exit_position() -> Vector2:
	return _exit.global_position


## Reserves a free spot at the counter. Spots free up automatically when
## their customer is freed. Falls back to just inside the door if full.
func claim_counter_spot(customer: Customer) -> Vector2:
	for spot in counter_spots.get_children():
		var holder: Variant = _claims.get(spot)
		if holder == null or not is_instance_valid(holder):
			_claims[spot] = customer
			return (spot as Marker2D).global_position
	return inside_position()


func release_counter_spot(customer: Customer) -> void:
	for spot: Node in _claims.keys():
		if _claims[spot] == customer:
			_claims.erase(spot)


func _on_walked_out(_customer: Customer, reason: String) -> void:
	if reason == "door_closed" and not door.closed_manually:
		print("(No penalty: door closed on schedule)")
		return
	Rating.record_walkout()
