class_name CharacterLooks
extends RefCounted
## The character sprite sets customers and workers can wear. Every set has
## the same animations (idle_/walk_ + down/up/left/right), so any of them
## drops into the same AnimatedSprite2D; OFFSETS puts each one's feet where
## the wizard's are, and HEAD_RAISE says how much taller than the wizard it
## is (to lift name labels and bubbles). tools/build_characters.py builds
## the frames and prints both numbers. The Archer is a side-view sheet the
## tool halves and mirrors into assets/characters/generated/. Only fully
## animated sets (a walk cycle as well as an idle) belong here.
##
## Every character (player, workers, customers) is drawn at CHARACTER_SCALE
## so they stand a little taller against the garden and shop art; apply()
## keeps their feet on the node's origin and head_raise() accounts for it. A customer gets a random look when it
## spawns and keeps it when hired as a worker.

const WIZARD := &"wizard"
## Drawn size of every character relative to its sheet.
const CHARACTER_SCALE := 1.25
## Height (px, unscaled) of the wizard, the reference character.
const BASE_HEIGHT := 20.0
## Where the sprite node sits above the feet at scale 1 (see Customer.tscn).
const SPRITE_LIFT := 8.0

const FRAMES := {
	&"wizard": preload("res://assets/characters/wizard_frames.tres"),
	&"knight": preload("res://assets/characters/knight_frames.tres"),
	&"rogue": preload("res://assets/characters/rogue_frames.tres"),
	&"monster": preload("res://assets/characters/monster_frames.tres"),
	&"slime": preload("res://assets/characters/slime_frames.tres"),
	&"sporeling": preload("res://assets/characters/sporeling_frames.tres"),
	&"king_slime": preload("res://assets/characters/king_slime_frames.tres"),
	&"elemental": preload("res://assets/characters/elemental_frames.tres"),
	&"orc": preload("res://assets/characters/orc_frames.tres"),
	&"archer": preload("res://assets/characters/archer_frames.tres"),
}

const OFFSETS := {
	&"wizard": Vector2.ZERO,
	&"knight": Vector2(0, -5),
	&"rogue": Vector2(0, -5),
	&"monster": Vector2(0, -5),
	&"slime": Vector2(0, -5),
	&"sporeling": Vector2(0, -5),
	# Drawn at KING_SLIME_SCALE: feet (64 px frame, y 61) land on the origin.
	&"king_slime": Vector2(0, -18),
	&"elemental": Vector2(0, -12),
	&"orc": Vector2(0, -12),
	&"archer": Vector2(0, -8),
}

const HEAD_RAISE := {
	&"king_slime": 2.0,
	&"elemental": 12.0,
	&"orc": 6.0,
	&"archer": 2.0,
}

const NAMES := {
	&"wizard": "Wizard",
	&"knight": "Knight",
	&"rogue": "Rogue",
	&"monster": "Monster",
	&"slime": "Slime",
	&"sporeling": "Sporeling",
	&"king_slime": "King Slime",
	&"elemental": "Elemental Spirit",
	&"orc": "Orc Warlord",
	&"archer": "Archer",
}


## Looks drawn smaller than their sheet: the King Slime's 64 px frames are
## scaled so its body is about as wide as a doorway-sized character and it
## doesn't spill over walls and counters.
const SCALES := {
	&"king_slime": Vector2(0.75, 0.75),
}

## Collision box shared by every character (Room.BODY_SIZE): its feet are
## the node's origin, which is also its Y-sort origin, so a character
## sorts by where it stands: behind furniture whose base is lower on the
## screen, in front of furniture whose base is higher.

static var _half_widths: Dictionary = {}  # look -> float


## How far a look's art reaches either side of its feet (px, as drawn).
static func half_width(look: StringName) -> float:
	if _half_widths.has(look):
		return _half_widths[look]
	var width := 16.0
	var frame := frames_for(look).get_frame_texture(&"idle_down", 0)
	if frame:
		width = frame.get_image().get_used_rect().size.x
	var half := width * (SCALES.get(look, Vector2.ONE) as Vector2).x * CHARACTER_SCALE / 2.0
	_half_widths[look] = half
	return half


## Extra distance a look must keep from something beside it, beyond the
## `room` a stand spot already leaves, so its art doesn't overlap it.
static func side_clearance(look: StringName, room: float) -> float:
	return maxf(0.0, ceilf(half_width(look)) + 1.0 - room)


static func random_look() -> StringName:
	return FRAMES.keys().pick_random()


static func frames_for(look: StringName) -> SpriteFrames:
	return FRAMES.get(look, FRAMES[WIZARD])


## How many pixels taller than an unscaled wizard this look is drawn (to
## lift labels and bubbles over its head).
static func head_raise(look: StringName) -> float:
	return (BASE_HEIGHT + HEAD_RAISE.get(look, 0.0)) * CHARACTER_SCALE - BASE_HEIGHT


static func display_name(look: StringName) -> String:
	return NAMES.get(look, String(look).capitalize())


## Puts a look on an AnimatedSprite2D, keeping it playing.
static func apply(sprite: AnimatedSprite2D, look: StringName) -> void:
	var animation := sprite.animation
	sprite.sprite_frames = frames_for(look)
	sprite.offset = OFFSETS.get(look, Vector2.ZERO)
	sprite.scale = SCALES.get(look, Vector2.ONE) * CHARACTER_SCALE
	# Every look's feet sit SPRITE_LIFT px below the sprite's centre line
	# (OFFSETS line them up); keep them on the node's origin when scaled.
	sprite.position = Vector2(0, -SPRITE_LIFT * CHARACTER_SCALE)
	sprite.play(animation if sprite.sprite_frames.has_animation(animation) else &"idle_down")
