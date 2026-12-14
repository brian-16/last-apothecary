class_name Bee
extends Node2D
## A bumble bee buzzing round the garden: pure scenery for now (a hook for
## pollination later). It flies from plot to plot (any Crop in its garden,
## or a random spot in `area` if there are none), hovers a moment over
## each with a little bob, then picks another. Drawn above the crops.
##
## Art: assets/characters/Bumble Bee Sprite Sheet.png, 32x32 frames, a row
## per facing: right, left, up, down.

const SHEET := preload("res://assets/characters/Bumble Bee Sprite Sheet.png")
const SCALE := 0.6
const SPEED := 34.0

## Where the bee may fly (global).
var area := Rect2()
var garden: Garden
## The plot it's heading to / hovering over (null: a random spot).
var visiting: Node

static var _frames: SpriteFrames

var _sprite: AnimatedSprite2D
var _target := Vector2.ZERO
var _hover := 0.0
var _time := 0.0


func _ready() -> void:
	add_to_group("bees")
	z_index = 6
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames()
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.play(&"right")
	add_child(_sprite)
	_time = randf() * TAU
	_pick_target()


static func frames() -> SpriteFrames:
	if _frames:
		return _frames
	_frames = SpriteFrames.new()
	_frames.remove_animation(&"default")
	for row in 4:
		var anim: StringName = [&"right", &"left", &"up", &"down"][row]
		_frames.add_animation(anim)
		_frames.set_animation_speed(anim, 16.0)
		for i in 4:
			var atlas := AtlasTexture.new()
			atlas.atlas = SHEET
			atlas.region = Rect2(i * 32, row * 32, 32, 32)
			_frames.add_frame(anim, atlas)
	return _frames


func _process(delta: float) -> void:
	_time += delta
	# The bob is on the sprite, so the bee's own position is its flight path.
	_sprite.position = Vector2(sin(_time * 3.1) * 1.5, sin(_time * 7.0) * 1.5)
	if _hover > 0.0:
		_hover -= delta
		if _hover <= 0.0:
			_pick_target()
		return
	var to := _target - global_position
	var step := SPEED * delta
	if to.length() <= step:
		global_position = _target
		_hover = randf_range(0.6, 2.2)
		_sprite.play(&"down")
		return
	global_position += to.normalized() * step
	_face(to)


func _face(dir: Vector2) -> void:
	var anim: StringName
	if absf(dir.x) >= absf(dir.y):
		anim = &"right" if dir.x > 0.0 else &"left"
	else:
		anim = &"down" if dir.y > 0.0 else &"up"
	if _sprite.animation != anim:
		_sprite.play(anim)


func _pick_target() -> void:
	var plots: Array = garden.plots() if is_instance_valid(garden) else []
	if not plots.is_empty() and randf() < 0.8:
		visiting = plots.pick_random()
		var centre: Vector2 = (visiting as Control).global_position + Vector2(8, 4)
		_target = centre + Vector2(randf_range(-6, 6), randf_range(-6, 2))
	else:
		visiting = null
		_target = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
