class_name BookUI
extends CanvasLayer
## The Book: every menu in one leather-bound book (assets/ui/RADL_Book.png,
## drawn at 2x) with four bookmark tabs along its top edge:
##   Recipes (Tab)  - a station's recipe book, or all recipes to read
##   Shop (B)       - buy stations / plots to place, or seeds
##   Seeds (I)      - the seeds and herbs you own
##   Workers (P)    - every worker's job, click to reassign
## Each tab fills the two pages (BookTab). The book opens with the sheet's
## opening frames and turns a page when you switch tabs. The game keeps
## running behind it (customers and workers carry on); only the player
## stands still while it's open. A tab's key switches to it (or closes the book if
## it's already showing); Esc, the X button (top right) or a click outside
## the book closes it. At a station, E or Tab opens that
## station's recipes (Station calls open()).

enum Tab { RECIPES, SHOP, SEEDS, WORKERS, SELL }

const SHEET := preload("res://assets/ui/RADL_Book.png")
## One frame of the sheet: closed, opening x2, open, page turn x3.
const FRAME_SIZE := Vector2(190, 160)
const OPEN_FRAME := 3
const OPENING := [0, 1, 2]
const CLOSING := [2, 1, 0]
const TURNING := [4, 5, 6]
const FRAME_TIME := 0.06
const SCALE := 2.0
## Screen position of the (scaled) frame's top-left: the open book spans
## x 83..397, y 16..268.
const ORIGIN := Vector2(59, -26)
## The open book's horizontal centre within a frame (for mirroring).
const BOOK_CENTRE_X := 90.5
## Writing area of each page (screen pixels).
const LEFT_PAGE := Rect2(104, 29, 116, 196)
const RIGHT_PAGE := Rect2(260, 29, 116, 196)
const PAGE_SIZE := Vector2(116, 196)
const TAB_SIZE := Vector2(52, 15)
## Space between tabs.
const TAB_GAP := 3.0
const TAB_LEFT := 104.0
const TAB_TOP := 3.0
## The open book on screen, bookmark tabs included: a click outside it
## closes the book.
const BOOK_RECT := Rect2(83, 2, 314, 266)
## The X (close) button, right of the bookmark tabs.
const CLOSE_RECT := Rect2(382, 3, 15, 15)
const TAB_KEYS: Array[StringName] = [&"open_book", &"build_menu", &"seed_inventory", &"worker_panel"]

var tab := Tab.RECIPES

var _tabs: Array[BookTab] = []
var _dim: ColorRect
var _art: TextureRect
var _atlas: AtlasTexture
var _left: VBoxContainer
var _right: VBoxContainer
var _tab_buttons: Array[Button] = []
var _close_button: Button
var _anim: Array = []
var _anim_left := 0.0
var _anim_done: Callable
var _closing := false
var _player: Player


func _ready() -> void:
	add_to_group("book_ui")
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tabs = [RecipesTab.new(), ShopTab.new(), SeedsTab.new(), WorkersTab.new(), SellTab.new()]
	for t in _tabs:
		t.book = self
	_build()
	visible = false
	Inventory.changed.connect(_on_inventory_changed)


func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.3)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(_on_dim_input)
	add_child(_dim)
	_atlas = AtlasTexture.new()
	_atlas.atlas = SHEET
	_art = TextureRect.new()
	_art.texture = _atlas
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.position = ORIGIN
	_art.size = FRAME_SIZE
	_art.scale = Vector2(SCALE, SCALE)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_art)
	_set_frame(OPEN_FRAME)
	for i in _tabs.size():
		var b := Button.new()
		b.text = _tabs[i].title()
		b.position = Vector2(TAB_LEFT + i * (TAB_SIZE.x + TAB_GAP), TAB_TOP)
		b.size = TAB_SIZE
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 10)
		var content := Vector4(4, 1, 4, 1)
		b.add_theme_stylebox_override("normal", UiKit.box("tab_inactive", Vector4i(4, 4, 4, 2), content))
		b.add_theme_stylebox_override("hover", UiKit.box("tab_hover", Vector4i(4, 4, 4, 2), content))
		b.add_theme_stylebox_override("pressed", UiKit.box("tab_active", Vector4i(4, 4, 4, 2), content))
		b.add_theme_stylebox_override("disabled", UiKit.box("tab_active", Vector4i(4, 4, 4, 2), content))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_theme_color_override("font_color", UiKit.BUTTON_TEXT)
		b.add_theme_color_override("font_hover_color", UiKit.INK)
		b.add_theme_color_override("font_pressed_color", UiKit.INK)
		b.add_theme_color_override("font_disabled_color", UiKit.INK)
		b.pressed.connect(switch_to.bind(i))
		add_child(b)
		_tab_buttons.append(b)
	_close_button = UiKit.button("x", CLOSE_RECT.size)
	_close_button.name = "CloseButton"
	_close_button.position = CLOSE_RECT.position
	_close_button.tooltip_text = "Close (Esc)"
	_close_button.pressed.connect(close)
	add_child(_close_button)
	_left = _page(LEFT_PAGE)
	_right = _page(RIGHT_PAGE)


func _page(rect: Rect2) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.position = rect.position
	page.size = rect.size
	page.add_theme_constant_override("separation", 1)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	return page


func is_open() -> bool:
	return visible


func player() -> Player:
	return _player if _player else get_tree().get_first_node_in_group("player") as Player


## Opens the book at a station's recipes (Station: E or Tab there).
func open(station: Station, by: Player) -> void:
	(_tabs[Tab.RECIPES] as RecipesTab).station = station
	_player = by
	open_tab(Tab.RECIPES)


## Opens the book at a tab (with the opening animation).
func open_tab(which: int) -> void:
	if visible:
		switch_to(which)
		return
	tab = which as Tab
	visible = true
	_closing = false
	_hold_player(true)
	_show_pages(false)
	_show_tabs(false)
	_play(OPENING, false, _show_tab)


func close() -> void:
	if not visible or _closing:
		return
	_closing = true
	_show_pages(false)
	_show_tabs(false)
	_play(CLOSING, false, _finish_close)


func _finish_close() -> void:
	visible = false
	_closing = false
	(_tabs[Tab.RECIPES] as RecipesTab).station = null
	_hold_player(false)
	_player = null


## Keeps the player from walking while the book is open.
func _hold_player(held: bool) -> void:
	var p := player()
	if p:
		p.ui_blocked = held


## Shows another tab, turning a page (backwards if it's to the left).
func switch_to(which: int) -> void:
	if which == tab or _closing or not _anim.is_empty():
		_update_tab_buttons()
		return
	var back := which < tab
	tab = which as Tab
	turn_page(back)


## Turns a page and rebuilds the current tab on the new spread.
func turn_page(backwards := false) -> void:
	_show_pages(false)
	_update_tab_buttons()
	_play(TURNING, backwards, _show_tab)


## Rebuilds the current tab's pages in place (no animation).
func rebuild() -> void:
	_clear(_left)
	_clear(_right)
	_tabs[tab].build(_left, _right)


func _show_tab() -> void:
	rebuild()
	_show_pages(true)
	_show_tabs(true)


func _show_pages(shown: bool) -> void:
	_left.visible = shown
	_right.visible = shown
	_update_tab_buttons()


## The bookmark tabs show once the book is open (and through page turns).
func _show_tabs(shown: bool) -> void:
	for b in _tab_buttons:
		b.visible = shown
	_close_button.visible = shown


## A click on the dimmed screen outside the book closes it.
func _on_dim_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
			and not BOOK_RECT.has_point(click.position):
		_dim.accept_event()
		close()


func _update_tab_buttons() -> void:
	for i in _tab_buttons.size():
		_tab_buttons[i].disabled = i == tab
		_tab_buttons[i].size = Vector2(TAB_SIZE.x, TAB_SIZE.y + (2.0 if i == tab else 0.0))
		_tab_buttons[i].position.y = TAB_TOP - (2.0 if i == tab else 0.0)


static func _clear(page: Control) -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()


# --- Animation --------------------------------------------------------------------

func _play(frames: Array, mirrored: bool, then: Callable) -> void:
	_anim = frames.duplicate()
	_anim_done = then
	_anim_left = FRAME_TIME
	_set_frame(_anim[0], mirrored)


func _set_frame(index: int, mirrored := false) -> void:
	_atlas.region = Rect2(Vector2(index * FRAME_SIZE.x, 0), FRAME_SIZE)
	_art.flip_h = mirrored
	# Mirroring flips about the frame's centre; shift so the book stays put.
	var shift := (FRAME_SIZE.x - 2.0 * BOOK_CENTRE_X) * SCALE if mirrored else 0.0
	_art.position = ORIGIN - Vector2(shift, 0)


func _process(delta: float) -> void:
	if not visible:
		return
	if _anim.is_empty():
		_tabs[tab].tick(delta)
		return
	_anim_left -= delta
	if _anim_left > 0.0:
		return
	_anim_left = FRAME_TIME
	var mirrored := _art.flip_h
	_anim.pop_front()
	if _anim.is_empty():
		if not _closing:
			_set_frame(OPEN_FRAME)
		var done := _anim_done
		_anim_done = Callable()
		done.call()
	else:
		_set_frame(_anim[0], mirrored)


# --- Input ------------------------------------------------------------------------

# _input (not _unhandled_input) so Tab reaches us before GUI focus
# navigation. The book sits after the rooms in the tree, so it sees key
# presses before the stations do.
func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	if not visible:
		_try_open(event)
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		return
	for i in TAB_KEYS.size():
		if event.is_action_pressed(TAB_KEYS[i]):
			if i == tab:
				close()
			else:
				switch_to(i)
			return
	if _anim.is_empty():
		_tabs[tab].handle_input(event)


## A tab's key opens the book at that tab, unless another panel is open,
## something is being placed, the player is busy, or (for Tab) the player
## is at a station, which opens its own recipes instead.
func _try_open(event: InputEvent) -> void:
	var which := -1
	for i in TAB_KEYS.size():
		if event.is_action_pressed(TAB_KEYS[i]):
			which = i
	if which < 0 or get_tree().paused:
		return
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or not p.input_enabled or p.occupied_station != null:
		return
	var placement := get_tree().get_first_node_in_group("placement") as Placement
	if placement and placement.is_active():
		return
	if which == Tab.RECIPES and _station_at_player() != null:
		return  # the station opens its own book
	get_viewport().set_input_as_handled()
	(_tabs[Tab.RECIPES] as RecipesTab).station = null
	_player = p
	open_tab(which)


func _station_at_player() -> Station:
	for node in get_tree().get_nodes_in_group("stations"):
		if (node as Station).has_player():
			return node as Station
	return null


func _on_inventory_changed(_item: String, _count: int) -> void:
	if visible and _anim.is_empty() and _left.visible:
		_tabs[tab].refresh()
