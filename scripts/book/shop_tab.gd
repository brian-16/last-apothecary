class_name ShopTab
extends BookTab
## Shop (B): stations on the left page, seeds on the right, each with its
## icon and price (green: affordable, red: not). Clicking a station closes
## the book and starts Placement for it: you place as many as you like and
## pay when you confirm. Clicking a seed buys one at once.

## Placement kind, label, icon.
const STATIONS := [
	["cauldron", "Cauldron", "res://assets/art/cauldron.png"],
	["seed_forge", "Seed Forge", "res://assets/art/seed_forge.png"],
	["display_shelf", "Display Shelf", "res://assets/art/display_table.png"],
	["customer_counter", "Counter", "res://assets/art/counter_end.png"],
	["garden_plot", "Garden Plot", "res://assets/art/plot_soil.png"],
]

var _station_rows: Array[ColorRect] = []
var _seed_rows: Array[ColorRect] = []
var _gold: Label
var _message: Label


func title() -> String:
	return "Shop"


static func station_price(kind: String) -> int:
	return int(Config.get_value("build.%s" % kind, 50))


func build(left: VBoxContainer, right: VBoxContainer) -> void:
	_station_rows.clear()
	_seed_rows.clear()
	left.add_child(UiKit.heading("Stations"))
	left.add_child(UiKit.rule(BookUI.PAGE_SIZE.x))
	for i in STATIONS.size():
		var r := row(left, _buy_station.bind(i), 20)
		var box := r.get_child(0) as HBoxContainer
		box.add_child(UiKit.icon(STATIONS[i][2], 18))
		box.add_child(fill_label(STATIONS[i][1]))
		box.add_child(UiKit.label("%dg" % station_price(STATIONS[i][0])))
		_station_rows.append(r)
	left.add_child(spacer())
	left.add_child(hint("Place as many as you like, then confirm to pay"))
	right.add_child(UiKit.heading("Seeds"))
	right.add_child(UiKit.rule(BookUI.PAGE_SIZE.x))
	for i in Inventory.seed_types.size():
		var type: Dictionary = Inventory.seed_types[i]
		var r := row(right, _buy_seed.bind(i))
		var box := r.get_child(0) as HBoxContainer
		box.add_child(UiKit.icon(type.get("icon", "")))
		box.add_child(fill_label(type.name))
		box.add_child(UiKit.label("%dg" % int(type.get("price", 10))))
		_seed_rows.append(r)
	right.add_child(spacer())
	_message = hint("")
	right.add_child(_message)
	_gold = UiKit.label("")
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(_gold)
	refresh()


func refresh() -> void:
	if _gold == null:
		return
	var gold := Inventory.count("gold")
	_gold.text = "Gold: %d" % gold
	for i in _station_rows.size():
		_tint(_station_rows[i], gold >= station_price(STATIONS[i][0]))
	for i in _seed_rows.size():
		var type: Dictionary = Inventory.seed_types[i]
		_tint(_seed_rows[i], gold >= int(type.get("price", 10)))
		(_seed_rows[i].get_child(0).get_child(1) as Label).text = \
			"%s (%d)" % [type.name, Inventory.count(type.id)] if Inventory.count(type.id) > 0 else type.name


func _tint(r: ColorRect, affordable: bool) -> void:
	var color := UiKit.GOOD if affordable else UiKit.BAD
	for child in r.get_child(0).get_children():
		if child is Label:
			(child as Label).add_theme_color_override("font_color", color)


func _say(text: String) -> void:
	_message.text = text
	print(text)


func _buy_station(index: int) -> void:
	var kind: String = STATIONS[index][0]
	var price := station_price(kind)
	if Inventory.count("gold") < price:
		_say("Not enough gold for a %s (%dg)" % [STATIONS[index][1], price])
		return
	print("Placing: %s (%dg each) - click where they go, then confirm" % [STATIONS[index][1], price])
	book.close()
	var placement := book.get_tree().get_first_node_in_group("placement") as Placement
	placement.begin(kind, price)


func _buy_seed(index: int) -> void:
	var type: Dictionary = Inventory.seed_types[index]
	var price := int(type.get("price", 10))
	if not Inventory.remove_all({"gold": price}):
		_say("Not enough gold for a %s (%dg)" % [type.name, price])
		return
	Inventory.add(type.id)
	_say("Bought a %s - you have %d" % [type.name, Inventory.count(type.id)])
