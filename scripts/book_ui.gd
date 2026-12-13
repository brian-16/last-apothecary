class_name BookUI
extends CanvasLayer
## Recipe book panel shared by the stations (Book 1: Seed Forge, Book 2:
## Cauldron), drawn as a parchment page. A recipe's text is green when its
## ingredients are in stock, red when not. While open the player can't move: W/S or arrows select, E or a
## click brews the selected recipe, Tab/Esc closes.

const ROW_HEIGHT := 14.0
const ROW_WIDTH := 192.0
const AFFORDABLE_COLOR := Color(0.1, 0.45, 0.12)
const MISSING_COLOR := Color(0.68, 0.12, 0.1)
const SELECTED_BG := Color(0.42, 0.27, 0.13, 0.18)

var _station: Station
var _player: Player
var _selected := 0
var _rows: Array[ColorRect] = []

@onready var _title: Label = $Panel/Title
@onready var _list: Control = $Panel/List


func _ready() -> void:
	add_to_group("book_ui")
	visible = false
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())


func is_open() -> bool:
	return visible


func open(station: Station, player: Player) -> void:
	_station = station
	_player = player
	_player.input_enabled = false
	_selected = 0
	_title.text = station.book_title
	_build_rows()
	visible = true
	_refresh()


func close() -> void:
	visible = false
	if _player:
		_player.input_enabled = true
	_station = null
	_player = null


# _input (not _unhandled_input) so Tab reaches us before GUI focus
# navigation; BookUI sits after the stations in the tree, so it sees
# events first and its set_input_as_handled() stops them there.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("open_book") or event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("move_up"):
		_select(_selected - 1)
	elif event.is_action_pressed("move_down"):
		_select(_selected + 1)
	elif event.is_action_pressed("interact"):
		_brew_selected()
	else:
		return
	get_viewport().set_input_as_handled()


func _select(index: int) -> void:
	if _rows.is_empty():
		return
	_selected = wrapi(index, 0, _rows.size())
	_refresh()


func _brew_selected() -> void:
	if _station == null or _selected >= _station.recipes.size():
		return
	var recipe: Dictionary = _station.recipes[_selected]
	if _station.start_recipe(recipe, _station.book_occupant(_player)):
		close()


func _build_rows() -> void:
	for row in _rows:
		row.queue_free()
	_rows.clear()
	for i in _station.recipes.size():
		var row := ColorRect.new()
		row.position = Vector2(0, i * (ROW_HEIGHT + 2))
		row.size = Vector2(ROW_WIDTH, ROW_HEIGHT)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var label := Label.new()
		label.position = Vector2(4, 0)
		label.size = Vector2(ROW_WIDTH - 8, ROW_HEIGHT)
		label.theme_type_variation = &"BookLabel"
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label)
		row.gui_input.connect(_on_row_input.bind(i))
		_list.add_child(row)
		_rows.append(row)


func _on_row_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_selected = index
		_brew_selected()


func _refresh() -> void:
	if not visible or _station == null:
		return
	for i in _rows.size():
		var recipe: Dictionary = _station.recipes[i]
		var inputs: Dictionary = recipe.get("inputs", {})
		_rows[i].color = SELECTED_BG if i == _selected else Color.TRANSPARENT
		var label := _rows[i].get_child(0) as Label
		label.add_theme_color_override("font_color",
			AFFORDABLE_COLOR if Inventory.has_all(inputs) else MISSING_COLOR)
		label.text = "%s %s: %s" % [
			">" if i == _selected else " ", recipe.get("name", "?"), _describe(inputs)]


static func _describe(items: Dictionary) -> String:
	var parts: PackedStringArray = []
	for item: String in items:
		var n := int(items[item])
		parts.append("%d %s%s" % [n, Inventory.display_name(item), "s" if n != 1 else ""])
	return ", ".join(parts)
