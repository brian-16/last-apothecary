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
## The bigger roster (CharacterRoster, written by the same tool) adds
## side-view looks that unlock as the shop's Stars rise: shoppers from 2 to
## 5 stars, monsters past five (6), and the two war machines only at the
## full seven. The looks above walk in from the start.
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
	# The widest reach either side of the frame's centre line (the feet)
	# over every idle and walk frame, so a swinging arm or tail clears too.
	# Roster looks have it precomputed (tools/build_characters.py); for the
	# rest each atlas strip is read back from the GPU once, not every frame.
	var reach := 8.0
	if CharacterRoster.REACH.has(look):
		reach = float(CharacterRoster.REACH[look])
	else:
		var frames := frames_for(look)
		var strips := {}  # atlas texture -> Image
		for anim: StringName in [&"idle_left", &"idle_right", &"walk_left", &"walk_right"]:
			if not frames.has_animation(anim):
				continue
			for i in frames.get_frame_count(anim):
				var frame := frames.get_frame_texture(anim, i)
				if frame == null:
					continue
				var used := _used_rect(frame, strips)
				if used.has_area():
					var centre := frame.get_width() / 2.0
					reach = maxf(reach, maxf(centre - used.position.x, used.end.x - centre))
	var half := reach * _scale(look).x * CHARACTER_SCALE
	_half_widths[look] = half
	return half


## The opaque part of a frame (in the frame's own pixels), reading an
## AtlasTexture's strip only once per call of half_width.
static func _used_rect(frame: Texture2D, strips: Dictionary) -> Rect2i:
	var atlas := frame as AtlasTexture
	if atlas == null or atlas.atlas == null:
		return frame.get_image().get_used_rect()
	if not strips.has(atlas.atlas):
		strips[atlas.atlas] = atlas.atlas.get_image()
	var image: Image = strips[atlas.atlas]
	if image == null:
		return Rect2i()
	if image.is_compressed():
		image.decompress()
	return image.get_region(Rect2i(atlas.region)).get_used_rect()


## Extra distance a look must keep from something beside it, beyond the
## `room` a stand spot already leaves, so its art doesn't overlap it.
static func side_clearance(look: StringName, room: float) -> float:
	return maxf(0.0, ceilf(half_width(look)) + 1.0 - room)


## Every look there is (the starting set and the roster).
static func all_looks() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(FRAMES.keys() + CharacterRoster.FRAMES.keys())
	return out


## Stars the shop needs before a look walks in (1 for the starting set).
static func min_stars(look: StringName) -> float:
	return float(CharacterRoster.MIN_STARS.get(look, 1.0))


## True if a look can walk in at these Stars. Stars are compared rounded
## to a tenth, as the HUD shows them, so a 7-star shop keeps its top tier
## through the odd 0.05 wobble.
static func is_unlocked(look: StringName, stars: float) -> bool:
	return snappedf(stars, 0.1) + 0.001 >= min_stars(look)


## A random look for a walk-in at the given Stars. The highest tier
## unlocked gets at least NEWEST_SHARE of the walk-ins (more if it's a big
## tier), so a new tier shows up soon after the shop reaches it.
const NEWEST_SHARE := 0.3
## Looks that only turn up now and then once unlocked (the war machines
## clash with the tavern): RARE_CHANCE of walk-ins, shared between them.
const RARE_LOOKS: Array[StringName] = [&"military_bot", &"goblin_mech_rider"]
const RARE_CHANCE := 0.03

static func random_look(stars := 1.0) -> StringName:
	var rare: Array[StringName] = []
	for look in RARE_LOOKS:
		if is_unlocked(look, stars):
			rare.append(look)
	if not rare.is_empty() and randf() < RARE_CHANCE:
		return rare.pick_random()
	var top := 1.0
	var pool: Array[StringName] = []
	for look in all_looks():
		if is_unlocked(look, stars) and look not in RARE_LOOKS:
			pool.append(look)
			top = maxf(top, min_stars(look))
	var newest: Array[StringName] = []
	var rest: Array[StringName] = []
	for look in pool:
		if min_stars(look) == top and top > 1.0:
			newest.append(look)
		else:
			rest.append(look)
	if newest.is_empty() or rest.is_empty():
		return pool.pick_random()
	var share := maxf(NEWEST_SHARE, float(newest.size()) / pool.size())
	return newest.pick_random() if randf() < share else rest.pick_random()


static func frames_for(look: StringName) -> SpriteFrames:
	if CharacterRoster.FRAMES.has(look):
		return CharacterRoster.FRAMES[look]
	return FRAMES.get(look, FRAMES[WIZARD])


static func _offset(look: StringName) -> Vector2:
	return CharacterRoster.OFFSETS.get(look, OFFSETS.get(look, Vector2.ZERO))


static func _scale(look: StringName) -> Vector2:
	return CharacterRoster.SCALES.get(look, SCALES.get(look, Vector2.ONE))


## How many pixels taller than an unscaled wizard this look is drawn (to
## lift labels and bubbles over its head).
static func head_raise(look: StringName) -> float:
	var raise: float = CharacterRoster.HEAD_RAISE.get(look, HEAD_RAISE.get(look, 0.0))
	return (BASE_HEIGHT + raise) * CHARACTER_SCALE - BASE_HEIGHT


static func display_name(look: StringName) -> String:
	return CharacterRoster.NAMES.get(look, NAMES.get(look, String(look).capitalize()))


## Puts a look on an AnimatedSprite2D, keeping it playing.
static func apply(sprite: AnimatedSprite2D, look: StringName) -> void:
	var animation := sprite.animation
	sprite.sprite_frames = frames_for(look)
	sprite.offset = _offset(look)
	sprite.scale = _scale(look) * CHARACTER_SCALE
	# Every look's feet sit SPRITE_LIFT px below the sprite's centre line
	# (OFFSETS line them up); keep them on the node's origin when scaled.
	sprite.position = Vector2(0, -SPRITE_LIFT * CHARACTER_SCALE)
	sprite.play(animation if sprite.sprite_frames.has_animation(animation) else &"idle_down")
