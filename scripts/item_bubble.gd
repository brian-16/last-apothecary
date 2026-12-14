class_name ItemBubble
extends Node2D
## A little speech bubble showing an item icon (e.g. the potion a Brewer is
## carrying to the Display Shelf). Hidden until show_item(). The node's
## origin is the tip of the bubble's tail, so place it just above a head.

const OUTLINE := Color(0.16, 0.11, 0.08)
const FILL := Color(0.98, 0.95, 0.86)
const TAIL := 3.0
## Space between the icon and the bubble's edge.
const PAD := Vector2(3, 2)

@onready var _icon: Sprite2D = $Icon

## Gold star by the icon while the item is a Lucky Potion (set_sparkle).
var _sparkle: AnimatedSprite2D


func _ready() -> void:
	visible = false


## Shows or hides a twinkling gold star at the bubble's corner (a Lucky
## Potion in hand).
func set_sparkle(on: bool) -> void:
	if on and _sparkle == null:
		_sparkle = Lucky.sparkle(0.5)
		_sparkle.z_index = 1
		add_child(_sparkle)
	if _sparkle:
		_sparkle.visible = on
		_sparkle.position = Vector2(-_body_size().x / 2.0, -TAIL - _body_size().y).round()


## Shows the bubble with this icon (count > 1 adds a "x2"-style tag).
func show_item(texture: Texture2D, count := 1) -> void:
	_icon.texture = texture
	_icon.position = Vector2(0, -TAIL - _body_size().y / 2.0).round()
	$Count.text = "x%d" % count if count > 1 else ""
	visible = true
	queue_redraw()


func hide_item() -> void:
	visible = false
	set_sparkle(false)


func _body_size() -> Vector2:
	var icon_size := _icon.texture.get_size() if _icon.texture else Vector2(8, 8)
	return icon_size + PAD * 2.0


func _draw() -> void:
	var size := _body_size()
	var body := Rect2(Vector2(-size.x / 2.0, -TAIL - size.y).round(), size)
	draw_rect(body.grow(1.0), OUTLINE)
	draw_rect(body, FILL)
	draw_colored_polygon(PackedVector2Array([Vector2(-3, -TAIL), Vector2(3, -TAIL), Vector2(0, 1)]), OUTLINE)
	draw_colored_polygon(PackedVector2Array([Vector2(-2, -TAIL - 1), Vector2(2, -TAIL - 1), Vector2(0, -1)]), FILL)
