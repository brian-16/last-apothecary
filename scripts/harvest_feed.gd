extends CanvasLayer
## Harvest notifications: while the player is in the Garden, every crop
## picked (Crop.harvest calls on_harvested through the "harvest_feed"
## group) pops a small "Harvested: Mint" note in the bottom right corner.
## Up to MAX_SHOWN stack there, GAP apart, the newest at the bottom: each
## new one pushes the older ones up and dims them a little; the oldest
## fades out quickly when a fourth arrives, and each fades out smoothly
## (over FADE_TIME) on its own after LIFETIME. Cream text on a dark
## wood-brown box, with the herb's icon inset on the left.
## Added to the tree by Main.

const MAX_SHOWN := 3
const LIFETIME := 3.0
## Seconds a note takes to fade out once its time is up.
const FADE_TIME := 2.5
## Seconds the oldest note takes to fade when a new one pushes it out.
const PUSHED_FADE_TIME := 0.4
const NOTE_SIZE := Vector2(124, 20)
const MARGIN := Vector2(6, 6)
const GAP := 4.0
const ICON_SIZE := 12.0
const FONT_SIZE := 12
const BACK_COLOR := Color(0.16, 0.1, 0.06, 0.92)
const BORDER_COLOR := Color(0.62, 0.45, 0.24)
const TEXT_COLOR := Color(0.99, 0.93, 0.8)
const SLIDE_TIME := 0.15
## Opacity by age: newest, next, oldest.
const ALPHAS := [1.0, 0.8, 0.55]

var _notes: Array[Control] = []
## Notes fading out (no longer in the stack): they still move up with it.
var _fading: Array[Control] = []


func _ready() -> void:
	add_to_group("harvest_feed")
	layer = 6


## A crop was harvested (herb id). Shown only while the player is in the
## Garden.
func on_harvested(herb: String) -> void:
	var main := get_tree().current_scene
	if main == null or not main.has_method("current_room") or main.current_room().room_id != &"garden":
		return
	var note := _make_note(herb)
	add_child(note)
	_notes.append(note)
	var view := get_viewport().get_visible_rect().size
	note.position = Vector2(view.x, _slot_y(0))  # slides in from the right
	for old in _fading:  # make room: fading notes move up a slot too
		old.create_tween().tween_property(old, "position:y", old.position.y - NOTE_SIZE.y - GAP, SLIDE_TIME)
	if _notes.size() > MAX_SHOWN:
		_dismiss(_notes[0], PUSHED_FADE_TIME)
	_layout()
	get_tree().create_timer(LIFETIME).timeout.connect(_dismiss.bind(note, FADE_TIME))


## How many notes are showing (for tests).
func shown_count() -> int:
	return _notes.size()


func _make_note(herb: String) -> Control:
	var note := PanelContainer.new()
	note.custom_minimum_size = NOTE_SIZE
	note.size = NOTE_SIZE
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = BACK_COLOR
	box.border_color = BORDER_COLOR
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	# Content inset so the icon sits inside the border.
	box.content_margin_left = 4
	box.content_margin_right = 4
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	note.add_theme_stylebox_override("panel", box)
	note.clip_contents = true
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(row)
	var icon_path: String = Inventory.type_info(herb).get("icon", "")
	if icon_path != "":
		var icon := UiKit.icon(icon_path, ICON_SIZE)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
	var text := UiKit.label("Harvested: %s" % Inventory.display_name(herb), TEXT_COLOR, FONT_SIZE)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.clip_text = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	return note


## Top edge of the note slot counted from the bottom (0 = newest).
func _slot_y(from_bottom: int) -> float:
	var view := get_viewport().get_visible_rect().size
	return view.y - MARGIN.y - NOTE_SIZE.y - from_bottom * (NOTE_SIZE.y + GAP)


## Slides every note to its slot, newest at the bottom, older ones dimmer.
func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var x := view.x - MARGIN.x - NOTE_SIZE.x
	for i in _notes.size():
		var age := _notes.size() - 1 - i
		var note := _notes[i]
		var tween := note.create_tween().set_parallel()
		tween.tween_property(note, "position", Vector2(x, _slot_y(age)), SLIDE_TIME) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(note, "modulate:a", ALPHAS[mini(age, ALPHAS.size() - 1)], SLIDE_TIME)


# Untyped: a note's own timeout can fire after it was pushed out and freed.
func _dismiss(freed_or_note, fade_time: float) -> void:
	if not is_instance_valid(freed_or_note) or not freed_or_note in _notes:
		return
	var note := freed_or_note as Control
	_notes.erase(note)
	_fading.append(note)
	_layout()
	note.create_tween().tween_property(note, "modulate:a", 0.0, fade_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished.connect(_drop.bind(note))


func _drop(note: Control) -> void:
	_fading.erase(note)
	note.queue_free()
