class_name ShopTab
extends BookTab
## Shop (B): stations on the left page, seeds on the right, each with its
## icon and price (green: affordable, red: not). Clicking a station closes
## the book and starts Placement for it: you place as many as you like and
## pay when you confirm. Clicking a seed selects it; under the list, - / +
## set how many to buy (1..seed_shop.max_buy), Buy pays for them all, and
## the Auto-buy box keeps that seed topped up (SeedAutoBuy: below 10 it
## buys back up to 20, while its herb is under the cap and 50g stay
## spare). Seeds on auto-buy are marked with a star.

## Placement kind, label, icon.
const STATIONS := [
	["cauldron", "Cauldron", "res://assets/art/cauldron.png"],
	["seed_forge", "Seed Forge", "res://assets/art/seed_forge.png"],
	["display_shelf", "Display Shelf", "res://assets/art/display_table.png"],
	["customer_counter", "Counter", "res://assets/art/counter_end.png"],
	["garden_plot", "Garden Plot", "res://assets/art/plot_soil.png"],
	["harvest_basket", "Basket", "res://assets/art/basket.png"],
]

var _station_rows: Array[ColorRect] = []
var _seed_rows: Array[ColorRect] = []
var _gold: Label
var _message: Label
var _selected := 0
var _amount := 0
var _amount_label: Label
var _buy_button: Button
var _auto: CheckBox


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
	if _amount <= 0:
		_amount = int(Config.get_value("seed_shop.auto_buy_limit", 5))
	for i in Inventory.seed_types.size():
		var type: Dictionary = Inventory.seed_types[i]
		var r := row(right, _select_seed.bind(i))
		var box := r.get_child(0) as HBoxContainer
		box.add_child(UiKit.icon(type.get("icon", "")))
		box.add_child(fill_label(type.name))
		box.add_child(UiKit.label("%dg" % int(type.get("price", 10))))
		_seed_rows.append(r)
	right.add_child(spacer())
	right.add_child(_quantity_row())
	_auto = CheckBox.new()
	_auto.text = "Auto-buy"
	_auto.focus_mode = Control.FOCUS_NONE
	_auto.add_theme_font_size_override("font_size", 10)
	_auto.add_theme_constant_override("h_separation", 3)
	_auto.toggled.connect(_on_auto_toggled)
	right.add_child(_auto)
	_message = hint("")
	_message.autowrap_mode = TextServer.AUTOWRAP_OFF
	_message.clip_text = true
	_message.custom_minimum_size = Vector2(BookUI.PAGE_SIZE.x - 4, 12)
	right.add_child(_message)
	_gold = UiKit.label("")
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(_gold)
	refresh()


## [-] x5 [+] [Buy 50g]
func _quantity_row() -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var minus := UiKit.button("-", Vector2(16, 16))
	minus.pressed.connect(_change_amount.bind(-1))
	box.add_child(minus)
	_amount_label = UiKit.label("x1")
	_amount_label.custom_minimum_size = Vector2(22, 16)
	_amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_amount_label)
	var plus := UiKit.button("+", Vector2(16, 16))
	plus.pressed.connect(_change_amount.bind(1))
	box.add_child(plus)
	_buy_button = UiKit.button("Buy", Vector2(54, 16))
	_buy_button.pressed.connect(_buy_selected)
	box.add_child(_buy_button)
	return box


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
		var text: String = type.name
		if Inventory.count(type.id) > 0:
			text += " (%d)" % Inventory.count(type.id)
		if SeedAutoBuy.is_on(type.id):
			text = "*" + text
		(_seed_rows[i].get_child(0).get_child(1) as Label).text = text
		select_row(_seed_rows[i], i == _selected)
	if _buy_button == null or Inventory.seed_types.is_empty():
		return
	var selected: Dictionary = Inventory.seed_types[_selected]
	var cost := int(selected.get("price", 10)) * _amount
	_amount_label.text = "x%d" % _amount
	_buy_button.text = "Buy %dg" % cost
	_buy_button.disabled = gold < cost
	_auto.set_pressed_no_signal(SeedAutoBuy.is_on(selected.id))
	_auto.text = "Auto-buy below %d (to %d)" % [SeedAutoBuy.threshold(), SeedAutoBuy.restock_to()]
	_auto.tooltip_text = "Tops this seed up to %d when you have fewer than %d,\nwhile its herb is under %d and you keep %dg spare" % [
		SeedAutoBuy.restock_to(), SeedAutoBuy.threshold(), Inventory.herb_cap(), SeedAutoBuy.gold_reserve()]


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


func _select_seed(index: int) -> void:
	_selected = index
	var type: Dictionary = Inventory.seed_types[index]
	refresh()


func _change_amount(step: int) -> void:
	var most := int(Config.get_value("seed_shop.max_buy", 20))
	_amount = clampi(_amount + step, 1, most)
	refresh()


func _buy_selected() -> void:
	var type: Dictionary = Inventory.seed_types[_selected]
	var price := int(type.get("price", 10))
	if Inventory.count("gold") < price * _amount:
		_say("Need %dg for %d" % [price * _amount, _amount])
		return
	SeedAutoBuy.buy(type.id, _amount)
	_say("Bought %d %s (have %d)" % [_amount, type.name, Inventory.count(type.id)])


func _on_auto_toggled(on: bool) -> void:
	var type: Dictionary = Inventory.seed_types[_selected]
	SeedAutoBuy.set_auto(type.id, on)
	if on:
		_say("Auto-buy on: %s (below %d, to %d)" % [type.name, SeedAutoBuy.threshold(), SeedAutoBuy.restock_to()])
		SeedAutoBuy.restock(type.id)  # low already: top up now
	else:
		_say("Auto-buy off for %s" % type.name)
	refresh()
