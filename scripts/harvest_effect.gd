class_name HarvestEffect
extends RefCounted
## Juice for a harvest, like the Cauldron's hex puffs (HexEffect). While a
## worker harvests, leaves() flicks a few leaf bits off the tugged plant;
## when the crop comes up, burst() pops the uprooted plant out of the soil,
## throws the herb's icon up in a hop, and sprays leaf confetti and a puff
## tinted with the herb's own colour. Everything frees itself.

const LEAF_GREENS: Array[Color] = [Color(0.36, 0.66, 0.24), Color(0.52, 0.78, 0.3), Color(0.27, 0.5, 0.2)]
const Z := 3

static var _pixel: ImageTexture
static var _tints := {}  # Texture2D -> Color (an icon's average colour)


## A 1x1 white texture; bits are drawn as 1-2 px squares of it.
static func _pixel_texture() -> ImageTexture:
	if _pixel == null:
		var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_pixel = ImageTexture.create_from_image(image)
	return _pixel


## The average colour of an icon's opaque pixels (cached), for tinting.
static func tint_of(icon: Texture2D) -> Color:
	if icon == null:
		return LEAF_GREENS[0]
	if _tints.has(icon):
		return _tints[icon]
	var image := icon.get_image()
	var sum := Color(0, 0, 0, 0)
	var n := 0
	if image:
		if image.is_compressed():
			image.decompress()
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a > 0.5 and c.get_luminance() > 0.12:  # skip the dark outline
					sum += c
					n += 1
	var tint := Color(sum.r / n, sum.g / n, sum.b / n) if n > 0 else LEAF_GREENS[0]
	_tints[icon] = tint
	return tint


## A few leaf bits flicked off a plant being pulled (at = the plant's base).
static func leaves(parent: Node, at: Vector2, count := 3, tint := Color(0, 0, 0, 0)) -> void:
	for i in count:
		var color: Color = tint if tint.a > 0.0 and i == 0 else LEAF_GREENS[randi() % LEAF_GREENS.size()]
		_bit(parent, at + Vector2(randf_range(-3, 3), randf_range(-8, -3)), color,
				Vector2(randf_range(-14, 14), randf_range(-14, -6)), randf_range(0.35, 0.55))


## The crop comes up: the plant (plant_texture) pops out of the soil and
## fades, the herb icon hops up over the plot, and confetti and a tinted
## puff burst round it. at = the plot's centre.
static func burst(parent: Node, at: Vector2, icon: Texture2D, plant_texture: Texture2D = null) -> void:
	var tint := tint_of(icon)
	var base := at + Vector2(0, 5)
	if plant_texture:
		var plant := _sprite(parent, plant_texture, base)
		plant.offset = Vector2(0, -plant_texture.get_height() / 2.0)
		var pull := plant.create_tween().set_parallel()
		pull.tween_property(plant, "position:y", base.y - 7.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pull.tween_property(plant, "rotation", randf_range(-0.5, 0.5), 0.35)
		pull.tween_property(plant, "modulate:a", 0.0, 0.25).set_delay(0.12)
		pull.chain().tween_callback(plant.queue_free)
	if icon:
		var herb := _sprite(parent, icon, base)
		herb.scale = Vector2(0.3, 0.3)
		var hop := herb.create_tween()
		hop.set_parallel()
		hop.tween_property(herb, "position:y", base.y - 18.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(herb, "scale", Vector2(1.25, 1.25), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		hop.chain().tween_property(herb, "scale", Vector2.ONE, 0.12)
		hop.chain().tween_property(herb, "rotation", 0.25, 0.08)
		hop.chain().tween_property(herb, "rotation", -0.25, 0.12)
		hop.chain().tween_property(herb, "rotation", 0.0, 0.08)
		hop.chain().set_parallel()
		hop.tween_property(herb, "position:y", base.y - 24.0, 0.3)
		hop.tween_property(herb, "modulate:a", 0.0, 0.3)
		hop.tween_property(herb, "scale", Vector2(0.6, 0.6), 0.3)
		hop.chain().tween_callback(herb.queue_free)
	for i in 10:
		var angle := -PI * (0.08 + 0.84 * i / 9.0) + randf_range(-0.15, 0.15)
		var color: Color = tint if i % 2 == 0 else LEAF_GREENS[i % LEAF_GREENS.size()]
		_bit(parent, base + Vector2(0, -3), color, Vector2.from_angle(angle) * randf_range(18, 32),
				randf_range(0.45, 0.7), 2.0 if i % 3 == 0 else 1.0)
	var puff_tint := tint.lerp(Color.WHITE, 0.35)
	HexEffect.spawn(parent, base + Vector2(0, -6), puff_tint, 0.7, 8.0)
	HexEffect.spawn(parent, base + Vector2(-7, -2), puff_tint, 0.45, 6.0)
	HexEffect.spawn(parent, base + Vector2(7, -2), puff_tint, 0.45, 6.0)


static func _sprite(parent: Node, texture: Texture2D, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.z_index = Z
	parent.add_child(s)
	s.global_position = at
	return s


## One bit flung along an arc (velocity px/s, a little gravity), fading out.
static func _bit(parent: Node, at: Vector2, color: Color, velocity: Vector2, life: float, size := 1.0) -> void:
	var s := _sprite(parent, _pixel_texture(), at)
	s.modulate = color
	s.scale = Vector2(size, size)
	var start := s.position
	var gravity := 70.0
	var fly := s.create_tween().set_parallel()
	fly.tween_method(func(t: float) -> void:
		s.position = (start + velocity * t + Vector2(0, gravity * t * t / 2.0)).round(),
		0.0, life, life)
	fly.tween_property(s, "modulate:a", 0.0, life * 0.4).set_delay(life * 0.6)
	fly.chain().tween_callback(s.queue_free)
