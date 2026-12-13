class_name CounterService
extends Node
## Serving walk-ins at the counter. When the player presses "interact"
## within customers.serve_range of a customer waiting at the counter,
## sell them a potion off the Display Shelf (one physical potion of any
## stocked type): +gold (the potion's "price" from data/recipes.json, or
## customers.potion_price, x the customer's price multiplier). A Worker
## assigned as Server sells through sell() too.
## The shelf shows the Inventory's potions, so a sale takes one from the
## Inventory (shelf and HUD drop together); with none in stock the customer
## keeps waiting.

## Parent node holding the Customer instances.
@export var customers_parent: Node
## Where sold potions come from.
@export var display: PotionDisplay

var _serve_range: float
var _potion_price: int


func _ready() -> void:
	add_to_group("counter_service")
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
	sell(customer)


## Sells a customer one potion off the Display Shelf, or the given potion
## (one a worker is carrying) if potion is set; returns false (and sells
## nothing) if there's nothing to sell.
func sell(customer: Customer, seller := "", potion := "") -> bool:
	if customer == null or not customer.is_waiting_at_counter():
		return false
	if potion == "":
		potion = display.take_potion() if display else ""
	if potion == "":
		print("The display shelf is empty - brew some potions first")
		return false
	var base := int(Inventory.type_info(potion).get("price", _potion_price))
	var price := roundi(base * customer.price_multiplier)
	Inventory.add("gold", price)
	print("%s sold%s! +%d gold" % [Inventory.display_name(potion),
		" by the %s" % seller if seller != "" else "", price])
	Rating.record_sale()
	customer.serve()
	return true


## Customers standing at the counter waiting to be served.
func waiting_customers() -> Array[Customer]:
	var out: Array[Customer] = []
	for node in customers_parent.get_children():
		var customer := node as Customer
		if customer and customer.is_waiting_at_counter():
			out.append(customer)
	return out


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
