class_name SellTab
extends BookTab
## Sell: a travelling merchant buys anything you have, at once and for less
## than a customer would pay. Herbs on the left page, potions on the right,
## each with "Sell" (one) and "All" buttons. Herbs fetch Merchant.herb_price
## each; a potion fetches Merchant.potion_share of its customer price.
## Potions come off the display tables (or the queue of potions waiting
## for a table), so this also frees a table slot for another kind.

const BUTTON := Vector2(20, 14)

var _left: VBoxContainer
var _right: VBoxContainer
var _message := ""


func title() -> String:
	return "Sell"


func build(left: VBoxContainer, right: VBoxContainer) -> void:
	_left = left
	_right = right
	refresh()


func refresh() -> void:
	if _left == null:
		return
	_fill(_left, "Herbs", Inventory.herb_types, "No herbs to sell")
	_fill(_right, "Potions", Inventory.potion_types, "No potions to sell")
	_left.add_child(spacer())
	_left.add_child(hint("A merchant buys at once, for less than a customer pays"))
	if _message != "":
		var msg := UiKit.label(_message, UiKit.INK_LIGHT)
		msg.clip_text = true
		_right.add_child(spacer())
		_right.add_child(msg)


func _fill(page: VBoxContainer, heading: String, types: Array[Dictionary], empty: String) -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	page.add_child(UiKit.heading(heading))
	page.add_child(UiKit.rule(BookUI.PAGE_SIZE.x))
	var shown := 0
	for type in types:
		var id: String = type.id
		var n := Merchant.sellable(book.get_tree(), id)
		if n <= 0:
			continue
		var r := row(page)
		var box := r.get_child(0) as HBoxContainer
		box.add_child(UiKit.icon(type.get("icon", "")))
		# Short name ("Healing" for Healing Draught) so the row fits; the
		# full name is in the tooltip.
		var short_name: String = (type.name as String).get_slice(" ", 0)
		var name := fill_label("%s x%d" % [short_name, n])
		name.tooltip_text = "%s: %dg each" % [type.name, Merchant.price_of(id)]
		name.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(name)
		box.add_child(_button("%dg" % Merchant.price_of(id), _sell.bind(id, 1)))
		box.add_child(_button("All", _sell.bind(id, n)))
		shown += 1
	if shown == 0:
		page.add_child(hint(empty))


func _button(text: String, on_press: Callable) -> Button:
	var b := UiKit.button(text, BUTTON)
	b.add_theme_stylebox_override("normal", UiKit.box("button_normal", Vector4i(4, 4, 4, 4), Vector4(1, 0, 1, 2)))
	b.add_theme_stylebox_override("hover", UiKit.box("button_hover", Vector4i(4, 4, 4, 4), Vector4(1, 0, 1, 2)))
	b.add_theme_stylebox_override("pressed", UiKit.box("button_pressed", Vector4i(4, 4, 4, 4), Vector4(1, 1, 1, 1)))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(on_press)
	return b


func _sell(id: String, amount: int) -> void:
	var sold := 0
	var gold := 0
	for i in amount:
		var got := Merchant.sell_one(book.get_tree(), id)
		if got <= 0:
			break
		sold += 1
		gold += got
	if sold > 0:
		_message = "Sold %d %s +%dg" % [sold, Inventory.display_name(id), gold]
	refresh()
