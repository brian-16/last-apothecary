class_name HexEffect
extends AnimatedSprite2D
## A puff of magic (the Hex sheet: 4 frames, 32x32) that plays once, drifts
## up a little and frees itself. The Cauldron puffs these over its pot while
## a brew runs, and a ring of them when the brew is done (Station).

const SHEET := preload("res://assets/characters/Hex Sprite Sheet.png")
const FRAME := 32
const FRAME_COUNT := 4
const FPS := 10.0

static var _frames: SpriteFrames


static func frames() -> SpriteFrames:
	if _frames == null:
		_frames = SpriteFrames.new()
		_frames.remove_animation(&"default")
		_frames.add_animation(&"puff")
		_frames.set_animation_loop(&"puff", false)
		_frames.set_animation_speed(&"puff", FPS)
		for i in FRAME_COUNT:
			var atlas := AtlasTexture.new()
			atlas.atlas = SHEET
			atlas.region = Rect2(i * FRAME, 0, FRAME, FRAME)
			_frames.add_frame(&"puff", atlas)
	return _frames


## Plays one puff at a global point under parent; tint colours it, size
## scales it, rise is how far (px) it drifts up while playing.
static func spawn(parent: Node, at: Vector2, tint := Color(1, 1, 1), size := 0.6, rise := 6.0) -> HexEffect:
	var puff := HexEffect.new()
	puff.sprite_frames = frames()
	puff.animation = &"puff"
	puff.modulate = tint
	puff.scale = Vector2(size, size)
	puff.z_index = 3
	parent.add_child(puff)
	puff.global_position = at
	puff.play(&"puff")
	puff.animation_finished.connect(puff.queue_free)
	var drift := puff.create_tween()
	drift.tween_property(puff, "position:y", puff.position.y - rise, FRAME_COUNT / FPS)
	return puff
