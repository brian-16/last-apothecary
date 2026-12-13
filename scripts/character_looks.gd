class_name CharacterLooks
extends RefCounted
## The character sprite sets customers and workers can wear. Every set has
## the same animations (idle_/walk_ + down/up/left/right), so any of them
## drops into the same AnimatedSprite2D; OFFSETS puts each one's feet where
## the wizard's are, and HEAD_RAISE says how much taller than the wizard it
## is (to lift name labels and bubbles). tools/build_characters.py builds
## the frames and prints both numbers. A customer gets a random look when it
## spawns and keeps it when hired as a worker.

const WIZARD := &"wizard"

const FRAMES := {
	&"wizard": preload("res://assets/characters/wizard_frames.tres"),
	&"knight": preload("res://assets/characters/knight_frames.tres"),
	&"rogue": preload("res://assets/characters/rogue_frames.tres"),
	&"monster": preload("res://assets/characters/monster_frames.tres"),
	&"king_slime": preload("res://assets/characters/king_slime_frames.tres"),
	&"elemental": preload("res://assets/characters/elemental_frames.tres"),
	&"orc": preload("res://assets/characters/orc_frames.tres"),
}

const OFFSETS := {
	&"wizard": Vector2.ZERO,
	&"knight": Vector2(0, -5),
	&"rogue": Vector2(0, -5),
	&"monster": Vector2(0, -5),
	&"king_slime": Vector2(0, -20),
	&"elemental": Vector2(0, -12),
	&"orc": Vector2(0, -12),
}

const HEAD_RAISE := {
	&"king_slime": 6.0,
	&"elemental": 12.0,
	&"orc": 6.0,
}

const NAMES := {
	&"wizard": "Wizard",
	&"knight": "Knight",
	&"rogue": "Rogue",
	&"monster": "Monster",
	&"king_slime": "King Slime",
	&"elemental": "Elemental Spirit",
	&"orc": "Orc Warlord",
}


static func random_look() -> StringName:
	return FRAMES.keys().pick_random()


static func frames_for(look: StringName) -> SpriteFrames:
	return FRAMES.get(look, FRAMES[WIZARD])


## How many pixels taller than the wizard this look is drawn.
static func head_raise(look: StringName) -> float:
	return HEAD_RAISE.get(look, 0.0)


static func display_name(look: StringName) -> String:
	return NAMES.get(look, String(look).capitalize())


## Puts a look on an AnimatedSprite2D, keeping it playing.
static func apply(sprite: AnimatedSprite2D, look: StringName) -> void:
	var animation := sprite.animation
	sprite.sprite_frames = frames_for(look)
	sprite.offset = OFFSETS.get(look, Vector2.ZERO)
	sprite.play(animation if sprite.sprite_frames.has_animation(animation) else &"idle_down")
