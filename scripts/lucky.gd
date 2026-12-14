class_name Lucky
extends RefCounted
## The Lucky trait's perks (numbers from data/config.json "lucky"):
##  - a Lucky worker who serves a customer may get a tip (tip_chance, from
##    tip_min to tip_max gold), shown as a floating "+7 Tip";
##  - a Lucky worker who finishes a brew or fuse may get lucky (brew_chance):
##    either the batch comes out doubled, or (lucky_potion_share of the time,
##    potions only) one bottle is a Lucky Potion (Inventory.lucky_of), which
##    sells for potion_price_multiplier x its price and sparkles on the
##    display table and in the bubble of whoever carries it.
## Also the shared effects: sparkle() (a twinkling gold star) and
## float_text() (a word that rises and fades over something).

const TRAIT := "lucky"
const STAR_SHEET := preload("res://assets/ui/PixelUIPickupFX/01_Collectibles/star_pickup_loop_16_16x16_8f.png")
const GOLD := Color(1.0, 0.86, 0.3)
const OUTLINE := Color(0.25, 0.13, 0.02)
## Tint of a Lucky Potion's bottle on a table.
const BOTTLE_TINT := Color(1.25, 1.15, 0.7)

static var _star_frames: SpriteFrames


static func _cfg(key: String, default: Variant) -> Variant:
	return Config.get_value("lucky." + key, default)


static func is_lucky_worker(node: Node) -> bool:
	return node is Worker and (node as Worker).trait_id == TRAIT


## A tip for a sale by this seller (0 = none this time).
static func roll_tip(seller: Node) -> int:
	if not is_lucky_worker(seller) or randf() >= float(_cfg("tip_chance", 0.5)):
		return 0
	return randi_range(int(_cfg("tip_min", 5)), int(_cfg("tip_max", 10)))


static func price_multiplier() -> float:
	return float(_cfg("potion_price_multiplier", 1.75))


## A Lucky occupant's finished job: maybe doubles the products or turns one
## potion Lucky. Returns the (possibly changed) products and, in "luck",
## what happened: "" (nothing), "double" or "lucky_potion".
static func roll_brew(occupant: Node, made: Dictionary) -> Dictionary:
	var result := {"made": made, "luck": ""}
	if not is_lucky_worker(occupant) or made.is_empty() or randf() >= float(_cfg("brew_chance", 0.35)):
		return result
	var potion := ""
	for id: String in made:
		if Inventory.is_potion(id) and not Inventory.is_lucky(id):
			potion = id
	var out := made.duplicate()
	if potion != "" and randf() < float(_cfg("lucky_potion_share", 0.5)):
		out[potion] = int(out[potion]) - 1
		if int(out[potion]) <= 0:
			out.erase(potion)
		var lucky := Inventory.lucky_of(potion)
		out[lucky] = int(out.get(lucky, 0)) + 1
		result.luck = "lucky_potion"
	else:
		for id: String in out:
			out[id] = int(out[id]) * 2
		result.luck = "double"
	result.made = out
	return result


## A twinkling gold star (looping), centred on its origin.
static func sparkle(scale := 0.5) -> AnimatedSprite2D:
	var star := AnimatedSprite2D.new()
	star.name = "Sparkle"
	star.sprite_frames = _stars()
	star.scale = Vector2(scale, scale)
	star.play(&"default")
	star.frame = randi() % 8
	return star


static func _stars() -> SpriteFrames:
	if _star_frames:
		return _star_frames
	_star_frames = SpriteFrames.new()
	_star_frames.set_animation_speed(&"default", 10.0)
	for i in 8:
		var atlas := AtlasTexture.new()
		atlas.atlas = STAR_SHEET
		atlas.region = Rect2(i * 16, 0, 16, 16)
		_star_frames.add_frame(&"default", atlas)
	return _star_frames


## Text (e.g. "+7 Tip") that pops up at a global point under parent, rises
## and fades. delay holds it back (so it doesn't cover the coin pop).
static func float_text(parent: Node, at: Vector2, text: String, color := GOLD, delay := 0.0) -> Label:
	var label := Label.new()
	label.text = text
	label.z_index = 31
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(60, 12)
	parent.add_child(label)
	label.global_position = at - Vector2(30, 6)
	label.modulate.a = 0.0
	var tween := label.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(label, "modulate:a", 1.0, 0.1)
	tween.parallel().tween_property(label, "position:y", label.position.y - 16, 1.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.35)
	tween.tween_callback(label.queue_free)
	return label
