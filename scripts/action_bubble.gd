class_name ActionBubble
extends ItemBubble
## A speech bubble above a worker's head showing what it is doing (Worker):
## an item it carries (show_item: a potion, the herb a Gardener is taking
## to the basket) or an action in progress (show_action: the seed being
## planted, a sickle while harvesting), which bobs gently while it lasts.
## clear() hides it once the action is over.

const SICKLE := preload("res://assets/art/icon_sickle.png")
const BOB := 1.0
const BOB_TIME := 0.35

## What it shows now ("" when hidden): lets callers skip redundant updates.
var action := ""

var _base_y := 0.0
var _bob: Tween


func _ready() -> void:
	super()
	_base_y = position.y


## Shows an action icon that bobs until clear() or another show_*.
func show_action(name_: String, texture: Texture2D) -> void:
	if action == name_ and visible:
		return
	action = name_
	show_item(texture)
	_stop_bob()
	_bob = create_tween().set_loops()
	_bob.tween_property(self, "position:y", _base_y - BOB, BOB_TIME).set_trans(Tween.TRANS_SINE)
	_bob.tween_property(self, "position:y", _base_y, BOB_TIME).set_trans(Tween.TRANS_SINE)


## Shows a carried item (still, with a count tag when more than one).
func show_carried(name_: String, texture: Texture2D, count := 1) -> void:
	action = name_
	_stop_bob()
	show_item(texture, count)


func clear() -> void:
	action = ""
	_stop_bob()
	hide_item()


## Moves the bubble's resting height (e.g. for a taller character).
func set_base_y(y: float) -> void:
	_base_y = y
	position.y = y


func _stop_bob() -> void:
	if _bob:
		_bob.kill()
		_bob = null
	position.y = _base_y
