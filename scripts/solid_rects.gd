class_name SolidRects
extends StaticBody2D
## Gives every ColorRect child a matching rectangle collider at runtime,
## so the placeholder layout rects double as walls. Hidden ColorRects
## still collide (useful for invisible screen bounds).


func _ready() -> void:
	for child in get_children():
		if child is ColorRect:
			var rect := child as ColorRect
			var shape := RectangleShape2D.new()
			shape.size = rect.size
			var collider := CollisionShape2D.new()
			collider.shape = shape
			collider.position = rect.position + rect.size * 0.5
			add_child(collider)
