class_name SeedInventory
extends CanvasLayer
## Seed Inventory panel (I): a small parchment list, under the HUD on the
## left, of the seeds the player owns, each with its seed-bag icon
## ("Mint Seed x2"). It stays open while you play (the game isn't paused)
## and updates as seeds are bought, fused, picked for a plot or grabbed by
## a garden worker. I toggles it.

const WIDTH := 132.0
const ROW_HEIGHT := 16.0

var _panel: Panel
var _rows: VBoxContainer


func _ready() -> void:
	add_to_group("seed_inventory")
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Panel.new()
	_panel.theme_type_variation = &"BookPanel"
	_panel.position = Vector2(4, 30)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var title := Label.new()
	title.text = "Seeds"
	title.theme_type_variation = &"BookTitle"
	title.position = Vector2(6, 3)
	title.size = Vector2(WIDTH - 12, 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(title)
	_rows = VBoxContainer.new()
	_rows.position = Vector2(6, 20)
	_rows.add_theme_constant_override("separation", 1)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_rows)
	visible = false
	Inventory.changed.connect(_on_inventory_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("seed_inventory"):
		get_viewport().set_input_as_handled()
		visible = not visible
		if visible:
			_rebuild()


func _on_inventory_changed(item: String, _count: int) -> void:
	if visible and item in _seed_ids():
		_rebuild()


func _seed_ids() -> Array[String]:
	var ids: Array[String] = []
	for type in Inventory.seed_types:
		ids.append(type.id)
	return ids


## One row per seed type owned; "No seeds" if there are none.
func _rebuild() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var shown := 0
	for type in Inventory.seed_types:
		var n := Inventory.count(type.id)
		if n <= 0:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.texture = load(type.get("icon", "")) as Texture2D
		icon.custom_minimum_size = Vector2(16, 16)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var label := Label.new()
		label.text = "%s x%d" % [type.name, n]
		label.theme_type_variation = &"BookLabel"
		label.custom_minimum_size = Vector2(0, ROW_HEIGHT)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
		_rows.add_child(row)
		shown += 1
	if shown == 0:
		var none := Label.new()
		none.text = "No seeds - buy some (B)"
		none.theme_type_variation = &"BookHint"
		none.custom_minimum_size = Vector2(WIDTH - 12, ROW_HEIGHT)
		_rows.add_child(none)
	_panel.size = Vector2(WIDTH, 24 + maxi(shown, 1) * (ROW_HEIGHT + 1))
