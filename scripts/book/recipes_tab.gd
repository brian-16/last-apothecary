class_name RecipesTab
extends BookTab
## Recipes: the left page lists a book's recipes (product icon and name,
## green when the ingredients are in stock, red when not); the right page
## shows the selected one in full: what it needs (have / need), what it
## makes and its price. Opened at a station (E or Tab there) it's that
## station's book and E or a click brews the selected recipe; opened
## anywhere else it's for reading, with a toggle between the Cauldron and
## Seed Forge books. W/S or hovering selects.

const BOOKS := [["cauldron", "Cauldron"], ["seed_forge", "Seed Forge"]]

## Station the book was opened at (null: reading only).
var station: Station
var _book_index := 0
var _selected := 0
var _rows: Array[ColorRect] = []
var _detail: VBoxContainer
var _toggle: Array[Button] = []


func title() -> String:
	return "Recipes"


func _recipes() -> Array:
	if station:
		return station.recipes
	return Config.get_value("recipes.%s" % BOOKS[_book_index][0], [])


func _book_name() -> String:
	if station:
		return station.book_title
	return "%s Book" % BOOKS[_book_index][1]


func build(left: VBoxContainer, right: VBoxContainer) -> void:
	_rows.clear()
	_toggle.clear()
	left.add_child(UiKit.heading(_book_name()))
	left.add_child(UiKit.rule(BookUI.PAGE_SIZE.x))
	var recipes := _recipes()
	_selected = clampi(_selected, 0, maxi(recipes.size() - 1, 0))
	for i in recipes.size():
		var recipe: Dictionary = recipes[i]
		var r := row(left, _on_row_click.bind(i))
		r.mouse_entered.connect(_select.bind(i))
		var box := r.get_child(0) as HBoxContainer
		box.add_child(UiKit.icon(_product_icon(recipe)))
		box.add_child(fill_label(recipe.get("name", "?")))
		_rows.append(r)
	left.add_child(spacer())
	if station == null:
		var toggles := HBoxContainer.new()
		toggles.add_theme_constant_override("separation", 2)
		toggles.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in BOOKS.size():
			var b := UiKit.button(BOOKS[i][1], Vector2(56, 16))
			b.disabled = i == _book_index
			b.pressed.connect(_switch_book.bind(i))
			toggles.add_child(b)
			_toggle.append(b)
		left.add_child(toggles)
	_detail = right
	refresh()


func refresh() -> void:
	var recipes := _recipes()
	for i in _rows.size():
		var recipe: Dictionary = recipes[i]
		select_row(_rows[i], i == _selected)
		var label := _rows[i].get_child(0).get_child(1) as Label
		label.add_theme_color_override("font_color",
			UiKit.GOOD if Inventory.has_all(recipe.get("inputs", {})) else UiKit.BAD)
	_build_detail()


func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("move_up"):
		_select(_selected - 1)
	elif event.is_action_pressed("move_down"):
		_select(_selected + 1)
	elif event.is_action_pressed("interact") and station:
		_brew()
	else:
		return false
	return true


func _select(index: int) -> void:
	if _rows.is_empty():
		return
	var wrapped := wrapi(index, 0, _rows.size())
	if wrapped != _selected:
		_selected = wrapped
		refresh()


func _on_row_click(index: int) -> void:
	_selected = index
	if station:
		_brew()
	else:
		refresh()


func _switch_book(index: int) -> void:
	_book_index = index
	_selected = 0
	book.rebuild()


func _brew() -> void:
	var recipes := _recipes()
	if station == null or _selected >= recipes.size():
		return
	if station.start_recipe(recipes[_selected], station.book_occupant(book.player())):
		book.close()


## The right page: the selected recipe in full.
func _build_detail() -> void:
	if _detail == null:
		return
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	var recipes := _recipes()
	if recipes.is_empty():
		return
	var recipe: Dictionary = recipes[_selected]
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(UiKit.icon(_product_icon(recipe), 32))
	_detail.add_child(head)
	_detail.add_child(UiKit.heading(recipe.get("name", "?")))
	_detail.add_child(UiKit.rule(BookUI.PAGE_SIZE.x))
	_detail.add_child(UiKit.label("Needs:", UiKit.INK_LIGHT))
	var inputs: Dictionary = recipe.get("inputs", {})
	for item: String in inputs:
		var need := int(inputs[item])
		var have := Inventory.count(item)
		var r := row(_detail)
		var box := r.get_child(0) as HBoxContainer
		box.add_child(UiKit.icon(Inventory.type_info(item).get("icon", "")))
		box.add_child(fill_label("%d %s" % [need, Inventory.display_name(item)]))
		var count := UiKit.label("%d/%d" % [mini(have, need), need], UiKit.GOOD if have >= need else UiKit.BAD)
		box.add_child(count)
	_detail.add_child(UiKit.label("Makes:", UiKit.INK_LIGHT))
	var outputs: Dictionary = recipe.get("outputs", {})
	for item: String in outputs:
		var info := Inventory.type_info(item)
		var r := row(_detail)
		var box := r.get_child(0) as HBoxContainer
		box.add_child(UiKit.icon(info.get("icon", "")))
		box.add_child(fill_label("%d %s" % [int(outputs[item]), Inventory.display_name(item)]))
		if info.has("price") and Inventory.is_potion(item):
			box.add_child(UiKit.label("%dg" % int(info.price), UiKit.INK_LIGHT))
	_detail.add_child(UiKit.label("Takes %ds" % roundi(float(recipe.get("job_time", 5.0))), UiKit.INK_LIGHT))
	_detail.add_child(spacer())
	if station:
		var ready := Inventory.has_all(inputs)
		_detail.add_child(hint("E / click: brew" if ready else "Missing ingredients"))
	else:
		_detail.add_child(hint("Brew at a %s (E)" % BOOKS[_book_index][1]))


static func _product_icon(recipe: Dictionary) -> String:
	for item: String in recipe.get("outputs", {}):
		var icon: String = Inventory.type_info(item).get("icon", "")
		if icon != "":
			return icon
	return ""
