class_name BuildMenu
extends CanvasLayer
## The Build & Seed Shop (B). Opening it pauses the game. Two columns on a
## parchment page:
##  - Stations: a Cauldron, a Seed Forge, a Display Shelf, a Customer
##    Counter (placed in the store) or a Garden Plot (placed in the garden).
##    Clicking one takes its price (data/config.json "build") and closes the
##    menu; the player then clicks where it goes (Placement; cancelling
##    refunds it).
##  - Seeds: one row per seed type with its "price" from data/recipes.json
##    and how many you own; bought seeds go to the Inventory.
## Rows are green when affordable, red when not. B / Esc closes.

## Station rows: Placement kind, label.
const STATIONS := [
	["cauldron", "Add Cauldron"],
	["seed_forge", "Add Seed Forge"],
	["display_shelf", "Add Display Shelf"],
	["customer_counter", "Add Customer Counter"],
	["garden_plot", "Add Garden Plot"],
]
const ROW_HEIGHT := 14.0
const COLUMN_WIDTH := 150.0
const PANEL_SIZE := Vector2(332, 196)
const AFFORDABLE_COLOR := Color(0.1, 0.45, 0.12)
const MISSING_COLOR := Color(0.68, 0.12, 0.1)
const HOVER_BG := Color(0.42, 0.27, 0.13, 0.18)

var _panel: Panel
var _gold: Label
var _message: Label
var _station_rows: Array[ColorRect] = []
var _seed_rows: Array[ColorRect] = []
var _message_time := 0.0


func _ready() -> void:
	add_to_group("build_menu")
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	get_tree().paused = true
	_message.text = ""
	_refresh()


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("build_menu"):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		elif _can_open():
			open()
	elif visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			_message.text = ""


## Not while another panel (a station book, the seed popup) is open, while
## placing something, or during door travel.
func _can_open() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	var placement := get_tree().get_first_node_in_group("placement") as Placement
	return player != null and player.input_enabled and not get_tree().paused \
			and (placement == null or not placement.is_active())


func _build() -> void:
	_panel = Panel.new()
	_panel.theme_type_variation = &"BookPanel"
	_panel.size = PANEL_SIZE
	_panel.position = ((Vector2(480, 270) - PANEL_SIZE) / 2.0).round()
	add_child(_panel)
	_add_label("Build & Seed Shop", Vector2(8, 5), PANEL_SIZE.x - 16, &"BookTitle", true)
	_gold = _add_label("", Vector2(PANEL_SIZE.x - 98, 5), 90, &"BookLabel", false)
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var rule := ColorRect.new()
	rule.color = Color(0.42, 0.27, 0.13)
	rule.position = Vector2(8, 21)
	rule.size = Vector2(PANEL_SIZE.x - 16, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(rule)

	var left := Vector2(10, 26)
	var right := Vector2(PANEL_SIZE.x - COLUMN_WIDTH - 10, 26)
	_add_label("Stations", left, COLUMN_WIDTH, &"BookTitle", false)
	_add_label("Seeds", right, COLUMN_WIDTH, &"BookTitle", false)
	for i in STATIONS.size():
		var row := _add_row(left + Vector2(0, 16 + i * (ROW_HEIGHT + 2)))
		row.gui_input.connect(_on_station_input.bind(i))
		_station_rows.append(row)
	for i in Inventory.seed_types.size():
		var row := _add_row(right + Vector2(0, 16 + i * (ROW_HEIGHT + 2)))
		row.gui_input.connect(_on_seed_input.bind(i))
		_seed_rows.append(row)

	_message = _add_label("", Vector2(8, PANEL_SIZE.y - 30), PANEL_SIZE.x - 16, &"BookLabel", true)
	_add_label("Click to buy   B / Esc: close", Vector2(8, PANEL_SIZE.y - 16),
		PANEL_SIZE.x - 16, &"BookHint", true)


func _add_label(text: String, pos: Vector2, width: float, variation: StringName, centred: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = Vector2(width, ROW_HEIGHT)
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centred:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(label)
	return label


## A clickable row (highlighted under the mouse) holding one label.
func _add_row(pos: Vector2) -> ColorRect:
	var row := ColorRect.new()
	row.position = pos
	row.size = Vector2(COLUMN_WIDTH, ROW_HEIGHT)
	row.color = Color.TRANSPARENT
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_entered.connect(func() -> void: row.color = HOVER_BG)
	row.mouse_exited.connect(func() -> void: row.color = Color.TRANSPARENT)
	var label := Label.new()
	label.position = Vector2(3, 0)
	label.size = Vector2(COLUMN_WIDTH - 6, ROW_HEIGHT)
	label.theme_type_variation = &"BookLabel"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	_panel.add_child(row)
	return row


static func station_price(kind: String) -> int:
	return int(Config.get_value("build.%s" % kind, 50))


func _refresh() -> void:
	if not visible:
		return
	var gold := Inventory.count("gold")
	_gold.text = "Gold: %d" % gold
	for i in STATIONS.size():
		var price := station_price(STATIONS[i][0])
		_set_row(_station_rows[i], "%s  %dg" % [STATIONS[i][1], price], gold >= price)
	for i in Inventory.seed_types.size():
		var type: Dictionary = Inventory.seed_types[i]
		var price := int(type.get("price", 10))
		_set_row(_seed_rows[i], "%s  %dg  (have %d)" % [type.name, price, Inventory.count(type.id)],
			gold >= price)


func _set_row(row: ColorRect, text: String, affordable: bool) -> void:
	var label := row.get_child(0) as Label
	label.text = text
	label.add_theme_color_override("font_color", AFFORDABLE_COLOR if affordable else MISSING_COLOR)


func _say(text: String) -> void:
	_message.text = text
	_message_time = 2.5
	print(text)


func _clicked(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT


func _on_station_input(event: InputEvent, index: int) -> void:
	if not _clicked(event):
		return
	var kind: String = STATIONS[index][0]
	var price := station_price(kind)
	if not Inventory.remove_all({"gold": price}):
		_say("Not enough gold for that (%dg)" % price)
		return
	print("Bought: %s for %d gold - click where it goes" % [STATIONS[index][1].trim_prefix("Add "), price])
	close()
	var placement := get_tree().get_first_node_in_group("placement") as Placement
	placement.begin(kind, price)


func _on_seed_input(event: InputEvent, index: int) -> void:
	if not _clicked(event):
		return
	var type: Dictionary = Inventory.seed_types[index]
	var price := int(type.get("price", 10))
	if not Inventory.remove_all({"gold": price}):
		_say("Not enough gold for a %s (%dg)" % [type.name, price])
		return
	Inventory.add(type.id)
	_say("Bought a %s - you have %d" % [type.name, Inventory.count(type.id)])
