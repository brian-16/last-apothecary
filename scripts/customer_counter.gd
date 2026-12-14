class_name CustomerCounter
extends StaticBody2D
## A customer counter: a two-tile stretch of bar. Customers line up on its
## right (customer) side, up to QUEUE_LENGTH of them in a row stretching
## away from it; the one at the front (slot 0) is the one served. Staff
## serve from the left side, standing at staff_position(). The store starts
## with a few; more are bought from the Build menu.
##
## Origin: the bottom centre of its 16x32 footprint (its Y-sort origin).
## Solid on layers 1 (walls: player, workers) and 5 (furniture: customers).

## Customers that can line up at one counter (front one included).
const QUEUE_LENGTH := 3
## Where the front customer stands, relative to the origin, and the step
## back to each next place in line.
const FRONT_SPOT := Vector2(22, -6)
const QUEUE_STEP := Vector2(19, 0)
## Where a worker stands to serve, relative to the origin.
const STAFF_SPOT := Vector2(-22, -6)
## Half the counter's width: stand spots leave (spot x - this) clear.
const HALF_WIDTH := 8.0
## Footprint used for placement (one cell wide, two deep).
const FOOTPRINT := Vector2(16, 32)

var _queue: Array[Customer] = []


func _ready() -> void:
	add_to_group("customer_counters")


static func all(tree: SceneTree) -> Array[CustomerCounter]:
	var out: Array[CustomerCounter] = []
	for node in tree.get_nodes_in_group("customer_counters"):
		if not node.is_queued_for_deletion():
			out.append(node as CustomerCounter)
	return out


## Customers in line here, front first.
func queue() -> Array[Customer]:
	_prune()
	return _queue.duplicate()


func has_room() -> bool:
	_prune()
	return _queue.size() < QUEUE_LENGTH


func queue_size() -> int:
	_prune()
	return _queue.size()


## Adds a customer to the back of the line; returns their place (0 = front)
## or -1 if the line is full.
func join(customer: Customer) -> int:
	if not has_room():
		return -1
	_queue.append(customer)
	return _queue.size() - 1


func leave(customer: Customer) -> void:
	_queue.erase(customer)


## A customer's place in line (0 = front), or -1 if not in it.
func place_of(customer: Customer) -> int:
	_prune()
	return _queue.find(customer)


## Where the customer at a place in line stands (global).
func spot_position(place: int) -> Vector2:
	return global_position + FRONT_SPOT + QUEUE_STEP * place


## Where a worker stands to serve (global).
func staff_position() -> Vector2:
	return global_position + STAFF_SPOT


## spot_position() for a customer of this look: wide characters (an Orc,
## an Elemental) stand a little further out so they don't overlap the bar.
func spot_for(place: int, look: StringName) -> Vector2:
	return spot_position(place) + Vector2(CharacterLooks.side_clearance(look, FRONT_SPOT.x - HALF_WIDTH), 0)


## staff_position() for a worker of this look (see spot_for).
func staff_spot_for(look: StringName) -> Vector2:
	return staff_position() - Vector2(CharacterLooks.side_clearance(look, -STAFF_SPOT.x - HALF_WIDTH), 0)


func _prune() -> void:
	for i in range(_queue.size() - 1, -1, -1):
		if not is_instance_valid(_queue[i]) or _queue[i].is_queued_for_deletion():
			_queue.remove_at(i)
