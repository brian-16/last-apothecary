class_name PauseMenu
extends CanvasLayer
## The pause menu (Esc): a Framewright window with two tabs, Settings
## (master volume, fullscreen) and Controls (every key binding, from
## Controls). The game is paused while it's open; Esc or Resume closes it.
## Esc only opens it when nothing else wants Esc (the Book, placement, the
## seed popup handle theirs first). Settings are saved to
## user://settings.cfg and applied at startup. In game its buttons are
## Resume, Main Menu (back to the Title Screen) and Quit.
##
## The Title Screen uses the same window in title_mode: it opens at a tab
## (open_page), pauses nothing, and its only button is Back.

const SETTINGS_PATH := "user://settings.cfg"
const WINDOW := Rect2(90, 22, 300, 226)
const TAB_SIZE := Vector2(72, 16)

var _window: PanelContainer
var _pages: Array[Control] = []
var _tab_buttons: Array[Button] = []
var _volume: HSlider
var _volume_value: Label
var _fullscreen: CheckButton
var _title_label: Label

## Set before adding to the tree: the Title Screen's Settings / Controls.
var title_mode := false


func _ready() -> void:
	add_to_group("pause_menu")
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false
	_load_settings()


func is_open() -> bool:
	return visible


func open() -> void:
	open_page(0)


## Opens at a tab: 0 Settings, 1 Controls.
func open_page(page: int) -> void:
	if visible:
		_show_page(page)
		return
	visible = true
	if not title_mode:
		get_tree().paused = true
	_show_page(page)
	_sync_controls()


func close() -> void:
	if not visible:
		return
	visible = false
	if not title_mode:
		get_tree().paused = false
	_save_settings()


## Leaves the run for the Title Screen (settings are kept).
func _to_main_menu() -> void:
	_save_settings()
	GameState.to_title(get_tree())


# Unhandled, so the Book and the placement bar see Esc first.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if visible:
		get_viewport().set_input_as_handled()
		close()
		return
	if title_mode or get_tree().paused or _something_else_open():
		return
	get_viewport().set_input_as_handled()
	open()


func _something_else_open() -> bool:
	var book := get_tree().get_first_node_in_group("book_ui") as BookUI
	if book and book.is_open():
		return true
	var placement := get_tree().get_first_node_in_group("placement") as Placement
	if placement and (placement.is_active() or placement.is_dragging()):
		return true
	for popup in get_tree().get_nodes_in_group("seed_popup"):
		if popup.has_method("is_open") and popup.is_open():
			return true
	return false


# --- Building ---------------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_window = PanelContainer.new()
	_window.position = WINDOW.position
	_window.size = WINDOW.size
	_window.add_theme_stylebox_override("panel", UiKit.panel("panel_window", Vector4(10, 8, 10, 8)))
	add_child(_window)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_window.add_child(column)

	_title_label = UiKit.heading("Options" if title_mode else "Paused")
	column.add_child(_title_label)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 4)
	column.add_child(tabs)
	for i in 2:
		var b := Button.new()
		b.text = ["Settings", "Controls"][i]
		b.custom_minimum_size = TAB_SIZE
		b.focus_mode = Control.FOCUS_NONE
		var content := Vector4(4, 1, 4, 1)
		b.add_theme_stylebox_override("normal", UiKit.box("tab_inactive", Vector4i(4, 4, 4, 2), content))
		b.add_theme_stylebox_override("hover", UiKit.box("tab_hover", Vector4i(4, 4, 4, 2), content))
		b.add_theme_stylebox_override("pressed", UiKit.box("tab_active", Vector4i(4, 4, 4, 2), content))
		b.add_theme_stylebox_override("disabled", UiKit.box("tab_active", Vector4i(4, 4, 4, 2), content))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
			b.add_theme_color_override(state, UiKit.BUTTON_TEXT if state == "font_color" else UiKit.INK)
		b.pressed.connect(_show_page.bind(i))
		tabs.add_child(b)
		_tab_buttons.append(b)

	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UiKit.panel("panel_inset", Vector4(8, 6, 8, 6)))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_pages = [_settings_page(), _controls_page()]
	for page in _pages:
		body.add_child(page)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(bottom)
	bottom.add_theme_constant_override("separation", 4)
	var resume := UiKit.button("Back" if title_mode else "Resume", Vector2(64, 16))
	resume.name = "Resume"
	resume.pressed.connect(close)
	bottom.add_child(resume)
	if title_mode:
		return
	var menu := UiKit.button("Main Menu", Vector2(72, 16))
	menu.name = "MainMenu"
	menu.pressed.connect(_to_main_menu)
	bottom.add_child(menu)
	var quit := UiKit.button("Quit", Vector2(48, 16))
	quit.name = "Quit"
	quit.pressed.connect(func() -> void: get_tree().quit())
	bottom.add_child(quit)


func _settings_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 6)
	page.add_child(volume_row)
	var volume_label := UiKit.label("Master Volume")
	volume_label.custom_minimum_size = Vector2(90, 14)
	volume_row.add_child(volume_label)
	_volume = HSlider.new()
	_volume.min_value = 0
	_volume.max_value = 100
	_volume.step = 1
	_volume.custom_minimum_size = Vector2(110, 14)
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume.focus_mode = Control.FOCUS_NONE
	_volume.value_changed.connect(_on_volume_changed)
	volume_row.add_child(_volume)
	_volume_value = UiKit.label("100%")
	_volume_value.custom_minimum_size = Vector2(30, 14)
	volume_row.add_child(_volume_value)

	var screen_row := HBoxContainer.new()
	screen_row.add_theme_constant_override("separation", 6)
	page.add_child(screen_row)
	var screen_label := UiKit.label("Fullscreen")
	screen_label.custom_minimum_size = Vector2(90, 14)
	screen_row.add_child(screen_label)
	_fullscreen = CheckButton.new()
	_fullscreen.focus_mode = Control.FOCUS_NONE
	_fullscreen.toggled.connect(_on_fullscreen_toggled)
	screen_row.add_child(_fullscreen)
	page.add_child(UiKit.label("Settings are saved when you close this window.", UiKit.INK_LIGHT))
	return page


func _controls_page() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 128)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for entry in Controls.entries():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var key := UiKit.label(entry[0], UiKit.GOOD)
		key.custom_minimum_size = Vector2(78, 12)
		key.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(key)
		var what := UiKit.label(entry[1])
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		what.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		what.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(what)
		list.add_child(row)
	return scroll


func _show_page(which: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == which
		_tab_buttons[i].disabled = i == which


# --- Settings ---------------------------------------------------------------------

func _sync_controls() -> void:
	var bus := AudioServer.get_bus_index("Master")
	_volume.set_value_no_signal(roundf(db_to_linear(AudioServer.get_bus_volume_db(bus)) * 100.0))
	_volume_value.text = "%d%%" % int(_volume.value)
	var mode := DisplayServer.window_get_mode()
	_fullscreen.set_pressed_no_signal(mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)


func _on_volume_changed(value: float) -> void:
	set_master_volume(value / 100.0)
	_volume_value.text = "%d%%" % int(value)


func _on_fullscreen_toggled(on: bool) -> void:
	set_fullscreen(on)


static func set_master_volume(linear: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(bus, linear <= 0.0)


static func set_fullscreen(on: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	set_master_volume(float(config.get_value("audio", "master_volume", 1.0)))
	if bool(config.get_value("display", "fullscreen", false)):
		set_fullscreen(true)


func _save_settings() -> void:
	var config := ConfigFile.new()
	var bus := AudioServer.get_bus_index("Master")
	config.set_value("audio", "master_volume", 0.0 if AudioServer.is_bus_mute(bus) else db_to_linear(AudioServer.get_bus_volume_db(bus)))
	config.set_value("display", "fullscreen", _fullscreen.button_pressed)
	config.save(SETTINGS_PATH)
