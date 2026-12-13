class_name CharacterLooks
extends RefCounted
## The character sprite sets customers and workers can wear. Every set has
## the same animations (idle_/walk_ + down/up/left/right) and its frames are
## aligned to the wizard's (feet at the same spot, see
## tools/build_characters.py), so any of them drops into the same
## AnimatedSprite2D. A customer gets a random look when it spawns and keeps
## it when hired as a worker.

const WIZARD := &"wizard"

const FRAMES := {
	&"wizard": preload("res://assets/characters/wizard_frames.tres"),
	&"knight": preload("res://assets/characters/knight_frames.tres"),
	&"rogue": preload("res://assets/characters/rogue_frames.tres"),
	&"monster": preload("res://assets/characters/monster_frames.tres"),
}

const NAMES := {
	&"wizard": "Wizard",
	&"knight": "Knight",
	&"rogue": "Rogue",
	&"monster": "Monster",
}


static func random_look() -> StringName:
	return FRAMES.keys().pick_random()


static func frames_for(look: StringName) -> SpriteFrames:
	return FRAMES.get(look, FRAMES[WIZARD])


static func display_name(look: StringName) -> String:
	return NAMES.get(look, String(look).capitalize())


## Puts a look on an AnimatedSprite2D, keeping it playing.
static func apply(sprite: AnimatedSprite2D, look: StringName) -> void:
	var animation := sprite.animation
	sprite.sprite_frames = frames_for(look)
	sprite.play(animation if sprite.sprite_frames.has_animation(animation) else &"idle_down")
