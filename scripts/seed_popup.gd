class_name SeedPopup
extends CanvasLayer
## The little "plant what?" popup: interact (E) next to an empty garden plot
## opens it (Garden), pausing the game. It lists the seeds the player owns
## ("Mint Seed x2") with their seed-bag icons; clicking one reserves the
## plot for it (Crop.reserve takes the seed) and a garden worker comes to
## plant it. With no seeds it says to buy some (Build menu, B). Esc or E
## closes it.

const ROW_HEIGHT := 16.0
const WIDTH := 150.0
const HOVER_BG := Color(0.42, 0.27, 0.13, 0.18)

var _crop: Crop
var _panel: Panel


func _ready() -> void:
	add_to_group("seed_popup")
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func is_open() -> bool:
	return visible


func open(crop: Crop) -> void:
	_crop = crop
	_build()
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	_crop = null
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()


func _build() -> void:
	if _panel:
		_panel.queue_free()
	var owned: Array[Dictionary] = []
	for type in Inventory.seed_types:
		if Inventory.count(type.id) > 0:
			owned.append(type)
	var rows := maxi(owned.size(), 1)
	_panel = Panel.new()
	_panel.theme_type_variation = &"BookPanel"
	_panel.size = Vector2(WIDTH, 44 + rows * (ROW_HEIGHT + 2))
	_panel.position = ((Vector2(480, 270) - _panel.size) / 2.0).round()
	add_child(_panel)
	_label("Plant a seed in %s" % _crop.name, Vector2(6, 4), &"BookTitle")
	if owned.is_empty():
		_label("No seeds - buy some (B)", Vector2(6, 22), &"BookLabel")
	for i in owned.size():
		_add_seed_row(owned[i], Vector2(6, 22 + i * (ROW_HEIGHT + 2)))
	_label("Click a seed   Esc: close", Vector2(6, _panel.size.y - 16), &"BookHint")


func _label(text: String, pos: Vector2, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = Vector2(WIDTH - 12, 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(label)
	return label


func _add_seed_row(type: Dictionary, pos: Vector2) -> void:
	var row := ColorRect.new()
	row.position = pos
	row.size = Vector2(WIDTH - 12, ROW_HEIGHT)
	row.color = Color.TRANSPARENT
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_entered.connect(func() -> void: row.color = HOVER_BG)
	row.mouse_exited.connect(func() -> void: row.color = Color.TRANSPARENT)
	row.gui_input.connect(_on_row_input.bind(type.id))
	var icon := TextureRect.new()
	icon.texture = load(type.get("icon", "")) as Texture2D
	icon.position = Vector2(2, 0)
	icon.size = Vector2(16, 16)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.text = "%s x%d" % [type.name, Inventory.count(type.id)]
	label.position = Vector2(22, 0)
	label.size = Vector2(WIDTH - 40, ROW_HEIGHT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.theme_type_variation = &"BookLabel"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	_panel.add_child(row)


func _on_row_input(event: InputEvent, seed_id: String) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var crop := _crop
	if crop and crop.reserve(seed_id):
		Config.log_event("%s reserved for a %s - a garden worker will plant it" % [
			crop.name, Inventory.display_name(seed_id)])
	close()
