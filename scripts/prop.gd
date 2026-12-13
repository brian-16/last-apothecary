@tool
class_name Prop
extends StaticBody2D
## Furniture, clutter or wall decoration. The node's origin is the bottom
## centre of its floor footprint, which is its Y-sort origin: characters
## whose feet are above that line draw behind it, those below draw in front.
## When solid, it collides over its footprint (a box rising from the origin)
## on layer 1 (walls: player, workers) and layer 5 (furniture: customers,
## who otherwise ignore walls so they can walk the sidewalk).

@export var texture: Texture2D:
	set(value):
		texture = value
		_refresh()
## Floor area that blocks movement, measured up from the origin.
@export var footprint := Vector2(16, 8):
	set(value):
		footprint = value
		_refresh()
@export var solid := true:
	set(value):
		solid = value
		_refresh()
## Draws the sprite this many px above the origin (things resting on a
## counter, or hung on a wall above its base line).
@export var lift := 0.0:
	set(value):
		lift = value
		_refresh()

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	_sprite.texture = texture
	if texture:
		var size := texture.get_size()
		_sprite.position = Vector2(-floorf(size.x / 2.0), -size.y - lift)
	var rect := _shape.shape as RectangleShape2D
	rect.size = footprint
	_shape.position = Vector2(0, -footprint.y / 2.0)
	_shape.disabled = not solid
