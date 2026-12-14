class_name Hiring
extends Node
## Hiring and staff management (design doc §10).
##  - Clicking a customer waiting inside (in a line, or for a place in
##    one), or a happy one who just paid and is walking out, pops a "Hire"
##    button over their head, wherever the player is; clicking it hires
##    them (Customer.can_be_hired). Clicking anywhere else hides it.
##  - "hire" (H) next to a customer waiting in a counter line (within
##    hiring.hire_range) hires them: they leave the queue, the player pays
##    hiring.cost gold, and they become a Worker on the spot, keeping their
##    look (a Knight customer becomes a Knight worker), with a weighted
##    random trait from worker.traits. New workers
##    start on a random job (Garden, Brewer, Fuser or Server) and head to it.
##  - Clicking a worker opens its WorkerMenu: change its job, or fire it.
##  - "assign_worker" (C) next to a worker (within hiring.assign_range)
##    cycles its assignment: Garden -> Brewer -> Fuser -> Server.
## Capped at hiring.max_workers (all workers counted). Wages
## (worker.daily_wage) are paid at dusk by DayCycle.

@export var worker_scene: PackedScene
@export var garden: Room

var _cost: int
var _max_workers: int
var _hire_range: float
var _assign_range: float
## The Hire button showing over a customer's head, if any.
var _popup: Node2D
var _popup_customer: Customer


func _ready() -> void:
	_cost = int(Config.get_value("hiring.cost", 50))
	_max_workers = int(Config.get_value("hiring.max_workers", 6))
	_hire_range = Config.get_value("hiring.hire_range", 44.0)
	_assign_range = Config.get_value("hiring.assign_range", 28.0)


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var point := get_viewport().get_canvas_transform().affine_inverse() * click.position
		var menu := get_tree().get_first_node_in_group("worker_menu") as WorkerMenu
		var clicked_worker := _worker_at(point)
		if clicked_worker:
			get_viewport().set_input_as_handled()
			hide_hire_button()
			if menu:
				menu.open(clicked_worker)
			return
		if menu and menu.visible:
			menu.close()
		var customer := _customer_at(point)
		if customer:
			get_viewport().set_input_as_handled()
			show_hire_button(customer)
		else:
			hide_hire_button()
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not player.input_enabled:
		return
	if event.is_action_pressed("hire"):
		get_viewport().set_input_as_handled()
		var customer := _nearest_waiting_customer(player.global_position)
		if customer == null:
			print("Nobody to hire - stand by a customer waiting at the counter")
		else:
			hire_customer(customer)
	elif event.is_action_pressed("assign_worker"):
		var worker := _nearest_worker(player.global_position)
		if worker:
			get_viewport().set_input_as_handled()
			worker.cycle_assignment()


## Turns a waiting customer into a Worker where they stand, with a random
## starting job (Garden, Brewer, Fuser or Server). Returns the worker, or
## null if hiring isn't possible.
func hire_customer(customer: Customer) -> Worker:
	if get_tree().get_nodes_in_group("workers").size() >= _max_workers:
		print("Can't hire: already at %d workers" % _max_workers)
		return null
	if not Inventory.remove_all({"gold": _cost}):
		print("Can't hire: need %d gold" % _cost)
		return null
	Ledger.record_hire(_cost)
	var t := _roll_trait()
	var room := customer.get_parent()
	while room and not room is Room:
		room = room.get_parent()
	var spot := customer.hire_spot()
	customer.leave_to_work()
	var worker: Worker = worker_scene.instantiate()
	worker.trait_id = t.get("id", "")
	worker.look = customer.look
	worker.assignment = (randi() % Worker.Assignment.size()) as Worker.Assignment
	room.add_child(worker)
	worker.global_position = spot
	var who := CharacterLooks.display_name(worker.look)
	print("Hired %s %s for %d gold - trait: %s - starting job: %s" % [
		"an" if who[0].to_lower() in "aeiou" else "a", who, _cost, _describe(t), worker.assignment_name])
	return worker


## The worker whose body is under a (global) point, or null.
func _worker_at(point: Vector2) -> Worker:
	for node in get_tree().get_nodes_in_group("workers"):
		var worker := node as Worker
		var raise := CharacterLooks.head_raise(worker.look)
		if not worker.is_queued_for_deletion() and worker.is_visible_in_tree() and \
				Rect2(worker.global_position + Vector2(-8, -24 - raise), Vector2(16, 28 + raise)).has_point(point):
			return worker
	return null


## The hireable customer (Customer.can_be_hired) whose body is under a
## (global) point, or null.
func _customer_at(point: Vector2) -> Customer:
	for node in get_tree().get_nodes_in_group("customers"):
		var customer := node as Customer
		if customer and customer.can_be_hired() and customer.is_visible_in_tree():
			var feet := customer.global_position
			var raise := CharacterLooks.head_raise(customer.look)
			if Rect2(feet + Vector2(-8, -24 - raise), Vector2(16, 28 + raise)).has_point(point):
				return customer
	return null


## Pops a "Hire (50g)" button over a waiting customer's head.
func show_hire_button(customer: Customer) -> void:
	hide_hire_button()
	_popup_customer = customer
	_popup = Node2D.new()
	_popup.name = "HirePopup"
	_popup.z_index = 40
	_popup.position = customer.to_local(customer.head_position()) + Vector2(0, -10)
	customer.add_child(_popup)
	var button := UiKit.button("Hire %dg" % _cost, Vector2(46, 15))
	button.position = Vector2(-23, -15)
	button.disabled = Inventory.count("gold") < _cost
	button.pressed.connect(_on_hire_pressed.bind(customer))
	_popup.add_child(button)
	_popup.scale = Vector2(0.4, 0.4)
	_popup.create_tween().tween_property(_popup, "scale", Vector2.ONE, 0.1)
	print("Hire button over the %s (%dg)" % [CharacterLooks.display_name(customer.look), _cost])


func hide_hire_button() -> void:
	if is_instance_valid(_popup):
		_popup.queue_free()
	_popup = null
	_popup_customer = null


func _on_hire_pressed(customer: Customer) -> void:
	hide_hire_button()
	if is_instance_valid(customer) and customer.can_be_hired():
		hire_customer(customer)


func _process(_delta: float) -> void:
	# The customer can't be hired any more (gave up, gone): drop their button.
	if _popup_customer and (not is_instance_valid(_popup_customer) or not _popup_customer.can_be_hired()):
		hide_hire_button()


func _nearest_waiting_customer(from: Vector2) -> Customer:
	var best: Customer = null
	var best_dist := _hire_range
	for node in get_tree().get_nodes_in_group("counter_service"):
		for customer in (node as CounterService).customers_in_line():
			var dist := from.distance_to(customer.global_position)
			if dist <= best_dist:
				best = customer
				best_dist = dist
	return best


func _nearest_worker(from: Vector2) -> Worker:
	var best: Worker = null
	var best_dist := _assign_range
	for node in get_tree().get_nodes_in_group("workers"):
		var worker := node as Worker
		var dist := from.distance_to(worker.global_position)
		if dist <= best_dist:
			best = worker
			best_dist = dist
	return best


func _roll_trait() -> Dictionary:
	var traits: Array = Config.get_value("worker.traits", [])
	if traits.is_empty():
		return {}
	var total := 0.0
	for t: Dictionary in traits:
		total += float(t.get("weight", 1.0))
	var roll := randf() * total
	for t: Dictionary in traits:
		roll -= float(t.get("weight", 1.0))
		if roll <= 0.0:
			return t
	return traits.back()


func _describe(t: Dictionary) -> String:
	if t.is_empty():
		return "none"
	return "%s (speed x%.1f, %d herb(s) per trip)" % [
		t.get("name", "?"), float(t.get("speed_multiplier", 1.0)), int(t.get("herbs_per_trip", 1))]
