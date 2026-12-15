class_name BookTab
extends RefCounted
## One tab of the Book UI (BookUI): it fills the book's two pages with its
## own controls. build() is called each time the tab is shown (after the
## page turn); refresh() when the Inventory changes; tick() every frame
## while shown; handle_input() gets key presses the book doesn't use itself.

const ROW_HEIGHT := 16.0
const HOVER_BG := Color(0.42, 0.27, 0.13, 0.15)
const SELECTED_BG := Color(0.42, 0.27, 0.13, 0.3)

var book: BookUI


func title() -> String:
	return ""


func build(_left: VBoxContainer, _right: VBoxContainer) -> void:
	pass


func refresh() -> void:
	pass


func tick(_delta: float) -> void:
	pass


func handle_input(_event: InputEvent) -> bool:
	return false


# --- Helpers for building pages -----------------------------------------------

## A clickable full-width row holding an HBox: highlighted under the mouse.
## Returns the row; its HBox is row.get_child(0).
func row(parent: Control, on_click: Callable = Callable(), height := ROW_HEIGHT) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.TRANSPARENT
	r.custom_minimum_size = Vector2(0, height)
	r.mouse_filter = Control.MOUSE_FILTER_STOP if on_click.is_valid() else Control.MOUSE_FILTER_IGNORE
	var box := HBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 1
	box.offset_right = -1
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(box)
	if on_click.is_valid():
		r.mouse_entered.connect(_on_row_hover.bind(r, true))
		r.mouse_exited.connect(_on_row_hover.bind(r, false))
		r.gui_input.connect(_on_row_input.bind(on_click))
	parent.add_child(r)
	return r


func _on_row_hover(r: ColorRect, inside: bool) -> void:
	if not r.get_meta("selected", false):
		r.color = HOVER_BG if inside else Color.TRANSPARENT


func _on_row_input(event: InputEvent, on_click: Callable) -> void:
	if clicked(event):
		on_click.call()


## Marks a row selected (darker background) or not.
static func select_row(r: ColorRect, selected: bool) -> void:
	r.set_meta("selected", selected)
	r.color = SELECTED_BG if selected else Color.TRANSPARENT


## A label that takes the free width of an HBox row.
static func fill_label(text: String, color := UiKit.INK) -> Label:
	var l := UiKit.label(text, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	return l


## A small hint line (lighter ink), centred.
static func hint(text: String) -> Label:
	var l := UiKit.label(text, UiKit.INK_LIGHT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(BookUI.PAGE_SIZE.x - 10, 0)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


## A list that scrolls when it outgrows the page: it takes the page's free
## height (like spacer() would) and rows go in the returned VBox. Long
## lists (recipes, seeds, herbs, potions) stay on the page this way.
static func scroll_list(page: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", page.get_theme_constant("separation"))
	scroll.add_child(list)
	return list


## Empty space that pushes what follows to the bottom of the page.
static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func clicked(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
