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
##    Holding the mouse on an idle or walking worker (Worker.can_pick_up)
##    for HOLD seconds picks it up instead: it dangles from the mouse and
##    is set down where the button is let go (Worker.put_down).
##  - "assign_worker" (C) next to a worker (within hiring.assign_range)
##    cycles its assignment: Garden -> Brewer -> Fuser -> Server.
## There's no cap on how many workers you can have: only the hiring cost.
## Wages (worker.daily_wage) are paid at dusk by DayCycle.

@export var worker_scene: PackedScene
@export var garden: Room

var _cost: int
var _hire_range: float
var _assign_range: float
## The Hire button showing over a customer's head, if any.
var _popup: Node2D
var _popup_customer: Customer
## Seconds the mouse must be held on a worker to pick it up.
const HOLD := 0.18
var _press_worker: Worker  # worker under a press not yet released
var _press_time := 0.0
var _held: Worker  # worker being carried


func _ready() -> void:
	_cost = int(Config.get_value("hiring.cost", 50))
	_hire_range = Config.get_value("hiring.hire_range", 44.0)
	_assign_range = Config.get_value("hiring.assign_range", 28.0)


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _press_worker:
		get_viewport().set_input_as_handled()
		var point := get_viewport().get_canvas_transform().affine_inverse() * click.position
		_release(point)
		return
	if event is InputEventMouseMotion and _held:
		_held.carry_to(_mouse_world())
		return
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var point := get_viewport().get_canvas_transform().affine_inverse() * click.position
		var menu := get_tree().get_first_node_in_group("worker_menu") as WorkerMenu
		var clicked_worker := _worker_at(point)
		if clicked_worker:
			get_viewport().set_input_as_handled()
			hide_hire_button()
			_press_worker = clicked_worker
			_press_time = 0.0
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
			Config.log_event("Nobody to hire - stand by a customer waiting at the counter")
		else:
			hire_customer(customer)
	elif event.is_action_pressed("assign_worker"):
		var worker := _nearest_worker(player.global_position)
		if worker:
			get_viewport().set_input_as_handled()
			worker.cycle_assignment()


## Counts the hold on a pressed worker; past HOLD it is picked up.
func _update_hold(delta: float) -> void:
	if _press_worker == null or _held:
		return
	if not is_instance_valid(_press_worker):
		_press_worker = null
		return
	_press_time += delta
	if _press_time >= HOLD and _press_worker.can_pick_up():
		_held = _press_worker
		var menu := get_tree().get_first_node_in_group("worker_menu") as WorkerMenu
		if menu and menu.visible:
			menu.close()
		_held.pick_up()
		_held.carry_to(_mouse_world())


## The press ends: a quick click opens the worker's menu; a carried worker
## is set down at the point.
func _release(point: Vector2) -> void:
	var worker := _press_worker
	_press_worker = null
	if _held:
		if is_instance_valid(_held):
			_held.put_down(point)
		_held = null
		return
	if is_instance_valid(worker):
		var menu := get_tree().get_first_node_in_group("worker_menu") as WorkerMenu
		if menu:
			menu.open(worker)


## The mouse's position in the world.
func _mouse_world() -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_mouse_position()


## Turns a waiting customer into a Worker where they stand, with a random
## starting job (Garden, Brewer, Fuser or Server). Returns the worker, or
## null if hiring isn't possible.
func hire_customer(customer: Customer) -> Worker:
	if not Inventory.remove_all({"gold": _cost}):
		Config.log_event("Can't hire: need %d gold" % _cost)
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
	Config.log_event("Hired %s %s for %d gold - trait: %s - starting job: %s" % [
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
	Config.log_event("Hire button over the %s (%dg)" % [CharacterLooks.display_name(customer.look), _cost])


func hide_hire_button() -> void:
	if is_instance_valid(_popup):
		_popup.queue_free()
	_popup = null
	_popup_customer = null


func _on_hire_pressed(customer: Customer) -> void:
	hide_hire_button()
	if is_instance_valid(customer) and customer.can_be_hired():
		hire_customer(customer)


func _process(delta: float) -> void:
	_update_hold(delta)
	if _held and is_instance_valid(_held):
		_held.carry_to(_mouse_world())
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
