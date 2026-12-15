class_name CounterService
extends Node
## Selling to walk-ins. A customer is served at the front of a counter's
## line (CustomerCounter). Workers do the serving (Worker: a Server, or any
## store worker free when a customer has waited a while): they fetch a
## potion from a Display Shelf, carry it to the counter and hand it over
## through sell(). The player can also sell directly: "interact" within
## customers.serve_range of a customer at the front of a line sells them a
## potion from the nearest stocked shelf.
## A sale earns the potion's "price" from data/recipes.json (or
## customers.potion_price) x the customer's price multiplier; a Lucky
## Potion sells for lucky.potion_price_multiplier times that. A Lucky
## worker who makes the sale may also get a tip (Lucky.roll_tip), floating
## up as "+7 Tip" over the customer. Both are tracked in the Ledger.

## Parent node holding the Customer instances.
@export var customers_parent: Node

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
	var shelf := PotionDisplay.nearest_stocked(get_tree(), player.global_position)
	if shelf == null:
		Config.log_event("The display shelves are empty - brew some potions first")
		return
	sell(customer, "", shelf.take_potion())


## Sells a customer the given potion (taken from a shelf by whoever is
## serving); returns false (and sells nothing) if the customer isn't
## waiting at the front of a line or there's no potion.
## worker is the Worker making the sale (null: the player), for its tip.
func sell(customer: Customer, seller: String, potion: String, worker: Node = null) -> bool:
	if customer == null or not customer.is_waiting_at_counter() or potion == "":
		return false
	var base := int(Inventory.type_info(potion).get("price", _potion_price))
	var price := roundi(base * customer.price_multiplier)
	var bonus := 0
	if Inventory.is_lucky(potion):
		var lucky_price := roundi(base * customer.price_multiplier * Lucky.price_multiplier())
		bonus = lucky_price - price
		price = lucky_price
	Inventory.add("gold", price)
	Config.log_event("%s sold%s! +%d gold%s" % [Inventory.display_name(potion),
		" by the %s" % seller if seller != "" else "", price,
		" (+%d lucky bonus)" % bonus if bonus > 0 else ""])
	Rating.record_sale()
	Ledger.record_sale(price, Inventory.is_lucky(potion), bonus)
	customer.serve()
	CoinPop.spawn(customer, price)
	var tip := Lucky.roll_tip(worker)
	if tip > 0:
		Inventory.add("gold", tip)
		Ledger.record_tip(tip)
		Config.log_event("The Lucky %s got a tip! +%d gold" % [seller, tip])
		Lucky.float_text(customer.get_parent(), customer.head_position() + Vector2(0, -22), "+%d Tip" % tip,
			Color(0.55, 1.0, 0.6), 0.35)
	if worker is Worker:
		Ledger.record_worker_sale(worker, price, tip)
	return true


## Customers at the front of a line, ready to be served.
func waiting_customers() -> Array[Customer]:
	var out: Array[Customer] = []
	for node in customers_parent.get_children():
		var customer := node as Customer
		if customer and customer.is_waiting_at_counter():
			out.append(customer)
	return out


## Customers inside waiting, in a line or for a place in one (hireable).
func customers_in_line() -> Array[Customer]:
	var out: Array[Customer] = []
	for node in customers_parent.get_children():
		var customer := node as Customer
		if customer and customer.is_in_line():
			out.append(customer)
	return out


func _nearest_waiting_customer(from: Vector2) -> Customer:
	var best: Customer = null
	var best_dist := _serve_range
	for customer in waiting_customers():
		var dist := from.distance_to(customer.global_position)
		if dist <= best_dist:
			best = customer
			best_dist = dist
	return best
