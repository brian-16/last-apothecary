extends CanvasLayer
## Harvest notifications: while the player is in the Garden, every crop
## picked (Crop.harvest calls on_harvested through the "harvest_feed"
## group) pops a small "Harvested: Mint" note in the bottom right corner.
## Up to MAX_SHOWN stack there, the newest at the bottom: each new one
## pushes the older ones up and fades them a little; the oldest fades out
## when a fourth arrives, and each fades out on its own after LIFETIME.
## Added to the tree by Main.

const MAX_SHOWN := 3
const LIFETIME := 3.5
const NOTE_SIZE := Vector2(104, 18)
const MARGIN := Vector2(6, 6)
const GAP := 2.0
const SLIDE_TIME := 0.15
## Opacity by age: newest, next, oldest.
const ALPHAS := [1.0, 0.8, 0.55]

var _notes: Array[Control] = []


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
	if _notes.size() > MAX_SHOWN:
		_dismiss(_notes[0])
	_layout()
	get_tree().create_timer(LIFETIME).timeout.connect(_dismiss.bind(note))


## How many notes are showing (for tests).
func shown_count() -> int:
	return _notes.size()


func _make_note(herb: String) -> Control:
	var note := PanelContainer.new()
	note.custom_minimum_size = NOTE_SIZE
	note.size = NOTE_SIZE
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_theme_stylebox_override("panel", UiKit.panel("panel_window", Vector4(5, 1, 5, 1)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(row)
	var icon_path: String = Inventory.type_info(herb).get("icon", "")
	if icon_path != "":
		var icon := UiKit.icon(icon_path, 12)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
	var text := UiKit.label("Harvested: %s" % Inventory.display_name(herb))
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
func _dismiss(freed_or_note) -> void:
	if not is_instance_valid(freed_or_note) or not freed_or_note in _notes:
		return
	var note := freed_or_note as Control
	_notes.erase(note)
	var fade := note.create_tween().set_parallel()
	fade.tween_property(note, "modulate:a", 0.0, 0.25)
	fade.tween_property(note, "position:y", note.position.y - 6.0, 0.25)
	fade.chain().tween_callback(note.queue_free)
	_layout()
