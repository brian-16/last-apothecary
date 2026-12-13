class_name Hiring
extends Node
## Hiring (design doc §10): press "hire" (H) to spend hiring.cost gold and
## roll a weighted trait from worker.traits; the new worker appears in the
## garden by the basket. Capped at hiring.max_workers (all workers counted).
## Wages (10g/day) are not simulated yet.

@export var worker_scene: PackedScene
@export var garden: Room

var _cost: int
var _max_workers: int


func _ready() -> void:
	_cost = int(Config.get_value("hiring.cost", 50))
	_max_workers = int(Config.get_value("hiring.max_workers", 6))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("hire"):
		hire()
		get_viewport().set_input_as_handled()


func hire() -> Worker:
	if get_tree().get_nodes_in_group("workers").size() >= _max_workers:
		print("Can't hire: already at %d workers" % _max_workers)
		return null
	if not Inventory.remove_all({"gold": _cost}):
		print("Can't hire: need %d gold" % _cost)
		return null
	var t := _roll_trait()
	var worker: Worker = worker_scene.instantiate()
	worker.trait_id = t.get("id", "")
	worker.plots = garden.get_node("Plots")
	worker.basket = garden.get_node("Basket")
	garden.add_child(worker)
	worker.global_position = worker.basket.global_position + worker.basket.size * 0.5
	print("Hired a worker - trait: %s" % _describe(t))
	return worker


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
