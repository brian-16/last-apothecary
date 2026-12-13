class_name CounterService
extends Node
## Serving walk-ins at the counter. When the player presses "interact"
## within customers.serve_range of a customer waiting at the counter,
## sell them a potion off the Display Shelf (one physical potion of any
## stocked type): +gold (potion_price x the customer's price multiplier).
## Potions still in the Inventory can't be sold until they're stocked; with
## an empty shelf the customer keeps waiting.

## Parent node holding the Customer instances.
@export var customers_parent: Node
## Where sold potions come from.
@export var display: PotionDisplay

var _serve_range: float
var _potion_price: int


func _ready() -> void:
	_serve_range = Config.get_value("customers.serve_range", 44.0)
	_potion_price = int(Config.get_value("customers.potion_price", 10))


# Event-driven (not polled) so a press+release inside one frame still
# counts. Stations handle "interact" in _input and mark it handled, so a
# player standing at a station never also triggers a sale.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.occupied_station != null or not player.input_enabled:
		return
	var customer := _nearest_waiting_customer(player.global_position)
	if customer == null:
		return
	get_viewport().set_input_as_handled()
	var potion := display.take_potion() if display else ""
	if potion == "":
		print("The display shelf is empty - stock it first (F at the shelf)")
		return
	var price := roundi(_potion_price * customer.price_multiplier)
	Inventory.add("gold", price)
	print("%s sold! +%d gold" % [Inventory.display_name(potion), price])
	Rating.record_sale()
	customer.serve()


func _nearest_waiting_customer(from: Vector2) -> Customer:
	var best: Customer = null
	var best_dist := _serve_range
	for node in customers_parent.get_children():
		var customer := node as Customer
		if customer == null or not customer.is_waiting_at_counter():
			continue
		var dist := from.distance_to(customer.global_position)
		if dist <= best_dist:
			best = customer
			best_dist = dist
	return best
