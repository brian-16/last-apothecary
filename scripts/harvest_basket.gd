class_name HarvestBasket
extends Node2D
## Where garden workers drop harvested herbs (Worker: WALK_TO_BASKET ->
## DEPOSIT). Bought from the Book's Shop and placed in the garden (2x2
## cells); it can be dragged to a new spot like the stations. With no
## basket in the garden a worker holds its harvest and waits for one.
##
## Origin: the bottom centre of its 32x32 footprint (its Y-sort origin).

const FOOTPRINT := Vector2(32, 32)
const TEXTURE := preload("res://assets/art/basket.png")


func _ready() -> void:
	add_to_group("harvest_baskets")
	var sprite := Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.centered = false
	sprite.position = Vector2(-TEXTURE.get_width() / 2.0, -TEXTURE.get_height() - 2.0).round()
	add_child(sprite)


static func all(tree: SceneTree) -> Array[HarvestBasket]:
	var out: Array[HarvestBasket] = []
	for node in tree.get_nodes_in_group("harvest_baskets"):
		if not node.is_queued_for_deletion():
			out.append(node as HarvestBasket)
	return out


static func nearest(tree: SceneTree, from: Vector2) -> HarvestBasket:
	var best: HarvestBasket = null
	for basket in all(tree):
		if best == null or from.distance_to(basket.global_position) < from.distance_to(best.global_position):
			best = basket
	return best


## Where a worker stands to drop herbs in (global): just in front.
func drop_point() -> Vector2:
	return global_position + Vector2(0, 6)
