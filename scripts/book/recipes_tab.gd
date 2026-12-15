class_name RecipesTab
extends BookTab
## Recipes: the left page lists a book's recipes (product icon and name,
## green when the ingredients are in stock, red when not); the right page
## shows the selected one in full: what it needs (have / need), what it
## makes and its price. Opened at a station (clicking it, or E or Tab
## standing there) it's that station's book: clicking a recipe queues it
## for the station's worker (Auto off: the worker makes only that), and
## the foot of the left page has the Auto toggle, which worker is posted
## there (< >) and a Sell button. E brews the selected recipe yourself
## when you're standing at the station. Opened anywhere else it's for
## reading, with a toggle between the Cauldron and Seed Forge books. W/S
## or hovering selects.

const BOOKS := [["cauldron", "Cauldron"], ["seed_forge", "Seed Forge"]]

## Station the book was opened at (null: reading only).
var station: Station
var _book_index := 0
var _selected := 0
var _rows: Array[ColorRect] = []
var _detail: VBoxContainer
var _toggle: Array[Button] = []
var _making: Label
var _worker_name: Label
var _auto_button: Button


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
	var list := scroll_list(left)
	for i in recipes.size():
		var recipe: Dictionary = recipes[i]
		var r := row(list, _on_row_click.bind(i))
		r.mouse_entered.connect(_select.bind(i))
		var box := r.get_child(0) as HBoxContainer
		box.add_child(UiKit.icon(_product_icon(recipe)))
		box.add_child(fill_label(recipe.get("name", "?")))
		var mark := UiKit.label("<", UiKit.GOOD)
		mark.visible = false
		box.add_child(mark)
		_rows.append(r)
	if station:
		_build_station_controls(left)
	else:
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
		var mark := _rows[i].get_child(0).get_child(2) as Label
		mark.visible = station != null and not station.auto and station.queued_recipe == recipe.get("id", "")
	_refresh_station_controls()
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
		_queue()
	else:
		refresh()


## Queues the selected recipe at the station (Auto off).
func _queue() -> void:
	var recipes := _recipes()
	if station == null or _selected >= recipes.size():
		return
	station.queue_recipe(recipes[_selected].get("id", ""))
	refresh()


# --- Station controls (foot of the left page) ----------------------------------

func _build_station_controls(left: VBoxContainer) -> void:
	_making = UiKit.label("")
	_making.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_making.clip_text = true
	_making.custom_minimum_size = Vector2(BookUI.PAGE_SIZE.x - 4, 0)
	left.add_child(_making)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 2)
	var prev := UiKit.button("<", Vector2(14, 15))
	prev.pressed.connect(_cycle_worker.bind(-1))
	who.add_child(prev)
	_worker_name = fill_label("")
	_worker_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.add_child(_worker_name)
	var next := UiKit.button(">", Vector2(14, 15))
	next.pressed.connect(_cycle_worker.bind(1))
	who.add_child(next)
	left.add_child(who)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_auto_button = UiKit.button("", Vector2(54, 15))
	_auto_button.pressed.connect(_toggle_auto)
	buttons.add_child(_auto_button)
	var placement := book.get_tree().get_first_node_in_group("placement") as Placement
	if placement:
		var sell := UiKit.button("Sell +%dg" % placement.refund_for(station), Vector2(54, 15))
		sell.pressed.connect(_sell_station)
		buttons.add_child(sell)
	left.add_child(buttons)


func _refresh_station_controls() -> void:
	if station == null or _making == null or not is_instance_valid(_making):
		return
	if station.auto:
		_making.text = "Making: best value"
	else:
		_making.text = "Making: %s" % station.recipe_by_id(station.queued_recipe).get("name", "nothing")
	_auto_button.text = "Auto: %s" % ("ON" if station.auto else "OFF")
	var w := station.assigned_worker
	_worker_name.text = _worker_label(w) if is_instance_valid(w) else "No worker"
	_worker_name.tooltip_text = _worker_name.text


static func _worker_label(w: Worker) -> String:
	return ("%s %s" % [w.trait_name, CharacterLooks.display_name(w.look)]).strip_edges()


func _toggle_auto() -> void:
	if station:
		station.set_auto(not station.auto)
		refresh()


## Posts the next / previous worker at this station (it becomes its
## Brewer or Fuser).
func _cycle_worker(step: int) -> void:
	if station == null:
		return
	var workers: Array[Worker] = []
	for node in book.get_tree().get_nodes_in_group("workers"):
		if not node.is_queued_for_deletion():
			workers.append(node as Worker)
	if workers.is_empty():
		return
	var at := workers.find(station.assigned_worker)
	var pick := workers[wrapi(at + step if at >= 0 else (0 if step > 0 else -1), 0, workers.size())]
	pick.post_to(station)
	refresh()


func _sell_station() -> void:
	var placement := book.get_tree().get_first_node_in_group("placement") as Placement
	var target := station
	book.close()
	if placement and is_instance_valid(target):
		placement.sell(target)


func _switch_book(index: int) -> void:
	_book_index = index
	_selected = 0
	book.rebuild()


func _brew() -> void:
	var recipes := _recipes()
	if station == null or _selected >= recipes.size():
		return
	var occupant := station.book_occupant(book.player())
	if occupant is Player and not station.has_player():
		Config.log_event("Stand at the %s to brew it yourself" % station.name)
		return
	if station.start_recipe(recipes[_selected], occupant):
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
		var queued: bool = not station.auto and station.queued_recipe == recipe.get("id", "")
		var ready := Inventory.has_all(inputs)
		_detail.add_child(hint("Queued here" if queued else "Click: queue it"))
		if station.has_player():
			_detail.add_child(hint("E: brew it yourself" if ready else "Missing ingredients"))
		elif not ready:
			_detail.add_child(hint("Missing ingredients"))
	else:
		_detail.add_child(hint("Brew at a %s (E)" % BOOKS[_book_index][1]))


static func _product_icon(recipe: Dictionary) -> String:
	for item: String in recipe.get("outputs", {}):
		var icon: String = Inventory.type_info(item).get("icon", "")
		if icon != "":
			return icon
	return ""
