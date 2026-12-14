class_name CoinPop
extends Node2D
## The coins a customer pays with: spinning gold coins (PixelUIPickupFX
## coin_gold_spin_loop_16) pop out of the customer's head, fan out and
## bounce, then fly to the gold counter in the HUD and fade, while a
## "+26g" floats up and fades. One coin per 10 gold (1 to 4). The gold
## label flashes as each coin lands.

const SHEET := preload("res://assets/ui/PixelUIPickupFX/01_Collectibles/coin_gold_spin_loop_16_16x16_8f.png")
const FRAMES := 8
const FPS := 14.0
const POP_HEIGHT := 18.0
const SPREAD := 9.0
const POP_TIME := 0.22
const BOUNCE_TIME := 0.32
const HOLD_TIME := 0.12
const FLY_TIME := 0.5
const STAGGER := 0.07
const AMOUNT_COLOR := Color(1.0, 0.86, 0.3)

static var _frames: SpriteFrames

var _left := 0


## Spawns the effect at a customer's head for a sale of `amount` gold.
static func spawn(customer: Customer, amount: int) -> void:
	var pop := CoinPop.new()
	pop.z_index = 30
	customer.get_parent().add_child(pop)
	pop.global_position = customer.head_position()
	pop._start(amount)


func _start(amount: int) -> void:
	var count := clampi(ceili(amount / 10.0), 1, 4)
	_left = count
	for i in count:
		var side := (i - (count - 1) / 2.0)
		_launch_coin(Vector2(side * SPREAD, -POP_HEIGHT + absf(side) * 2.0), i * STAGGER)
	_float_amount(amount)


func _launch_coin(peak: Vector2, delay: float) -> void:
	var coin := AnimatedSprite2D.new()
	coin.sprite_frames = _coin_frames()
	coin.play(&"spin")
	coin.frame = randi() % FRAMES
	coin.modulate.a = 0.0
	add_child(coin)
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(coin, "modulate:a", 1.0, 0.05)
	# Pop up and out of the head...
	tween.tween_property(coin, "position", peak, POP_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# ...drop back a little with a bounce...
	tween.tween_property(coin, "position", peak + Vector2(0, 7), BOUNCE_TIME) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_interval(HOLD_TIME)
	# ...then fly to the gold counter, shrinking and fading as it arrives.
	tween.tween_method(_fly.bind(coin, global_position + peak + Vector2(0, 7)), 0.0, 1.0, FLY_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(_landed.bind(coin))


## t from 0 to 1: from where the coin hovered to the gold label's spot on
## screen (recomputed each frame, as the camera may move).
func _fly(t: float, coin: AnimatedSprite2D, from: Vector2) -> void:
	var to := _gold_world_position()
	coin.global_position = from.lerp(to, t)
	coin.scale = Vector2.ONE * lerpf(1.0, 0.6, t)
	coin.modulate.a = 1.0 if t < 0.75 else lerpf(1.0, 0.0, (t - 0.75) / 0.25)


func _landed(coin: AnimatedSprite2D) -> void:
	coin.queue_free()
	var label := get_tree().get_first_node_in_group("gold_label")
	if label and label.has_method("flash"):
		label.flash()
	_left -= 1
	if _left <= 0:
		# Leave time for the amount text to finish.
		var t := create_tween()
		t.tween_interval(0.3)
		t.tween_callback(queue_free)


func _float_amount(amount: int) -> void:
	var text := Label.new()
	text.text = "+%dg" % amount
	text.add_theme_color_override("font_color", AMOUNT_COLOR)
	text.add_theme_color_override("font_outline_color", Color(0.25, 0.13, 0.02))
	text.add_theme_constant_override("outline_size", 2)
	text.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.size = Vector2(40, 12)
	text.position = Vector2(-20, -POP_HEIGHT - 20)
	text.modulate.a = 0.0
	add_child(text)
	var tween := create_tween()
	tween.tween_property(text, "modulate:a", 1.0, 0.1)
	tween.parallel().tween_property(text, "position:y", text.position.y - 14, 1.0) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(text, "modulate:a", 0.0, 0.3)


## The gold counter's position on screen, converted to world coordinates.
func _gold_world_position() -> Vector2:
	var label := get_tree().get_first_node_in_group("gold_label")
	var screen := Vector2(420, 8)
	if label and label.has_method("gold_screen_position"):
		screen = label.gold_screen_position()
	return get_viewport().get_canvas_transform().affine_inverse() * screen


static func _coin_frames() -> SpriteFrames:
	if _frames:
		return _frames
	_frames = SpriteFrames.new()
	_frames.add_animation(&"spin")
	_frames.set_animation_speed(&"spin", FPS)
	_frames.set_animation_loop(&"spin", true)
	for i in FRAMES:
		var region := AtlasTexture.new()
		region.atlas = SHEET
		region.region = Rect2(i * 16, 0, 16, 16)
		_frames.add_frame(&"spin", region)
	if _frames.has_animation(&"default"):
		_frames.remove_animation(&"default")
	return _frames
