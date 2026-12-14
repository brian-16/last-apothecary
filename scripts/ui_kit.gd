class_name UiKit
extends RefCounted
## Helpers for the Framewright "Oakhold" pixel UI parts
## (assets/ui/Framewright-Lite/.../oakhold/1x): nine-slice style boxes and
## wooden buttons, plus small label/icon builders shared by the Book UI and
## the placement bar. Margins come from the pack's NINE-SLICE-MARGINS.txt.

const DIR := "res://assets/ui/Framewright-Lite/Godot4/framewright/textures/oakhold/1x/"
const BUTTON_TEXT := Color(0.99, 0.93, 0.8)
const BUTTON_TEXT_DISABLED := Color(0.85, 0.82, 0.76)
const INK := Color(0.24, 0.15, 0.08)
const INK_LIGHT := Color(0.45, 0.33, 0.2)
const GOOD := Color(0.1, 0.45, 0.12)
const BAD := Color(0.68, 0.12, 0.1)

static var _boxes: Dictionary = {}


static func texture(part: String) -> Texture2D:
	return load(DIR + part + ".png") as Texture2D


## A nine-slice style box from a part; margins are left, top, right, bottom.
static func box(part: String, margins := Vector4i(4, 4, 4, 4), content := Vector4(-1, -1, -1, -1)) -> StyleBoxTexture:
	var key := "%s %s %s" % [part, margins, content]
	if _boxes.has(key):
		return _boxes[key]
	var style := StyleBoxTexture.new()
	style.texture = texture(part)
	style.texture_margin_left = margins.x
	style.texture_margin_top = margins.y
	style.texture_margin_right = margins.z
	style.texture_margin_bottom = margins.w
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	if content.x >= 0:
		style.content_margin_left = content.x
		style.content_margin_top = content.y
		style.content_margin_right = content.z
		style.content_margin_bottom = content.w
	_boxes[key] = style
	return style


## A wooden Oakhold button (normal / hover / pressed / disabled).
static func button(text: String, size := Vector2(48, 16), font_size := 10) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.focus_mode = Control.FOCUS_NONE
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	var content := Vector4(3, 1, 3, 3)
	b.add_theme_stylebox_override("normal", box("button_normal", Vector4i(4, 4, 4, 4), content))
	b.add_theme_stylebox_override("hover", box("button_hover", Vector4i(4, 4, 4, 4), content))
	b.add_theme_stylebox_override("pressed", box("button_pressed", Vector4i(4, 4, 4, 4), content))
	b.add_theme_stylebox_override("disabled", box("button_disabled", Vector4i(4, 4, 4, 4), content))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, BUTTON_TEXT)
	b.add_theme_color_override("font_disabled_color", BUTTON_TEXT_DISABLED)
	b.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.04))
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_font_size_override("font_size", font_size)
	return b


## A dark ink label for a book page (no shadow, mouse-transparent).
static func label(text: String, color := INK, font_size := 10) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	l.add_theme_font_size_override("font_size", font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## A heading in the book's bold font.
static func heading(text: String) -> Label:
	var l := label(text, Color(0.3, 0.17, 0.07), 12)
	l.add_theme_font_override("font", load("res://assets/fonts/PixelFonts/Fonts/PattyPixel-Bold.ttf"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A 16x16 icon (blank if the path is empty).
static func icon(path_or_texture: Variant, size := 16.0) -> TextureRect:
	var rect := TextureRect.new()
	if path_or_texture is Texture2D:
		rect.texture = path_or_texture
	elif path_or_texture is String and path_or_texture != "":
		rect.texture = load(path_or_texture) as Texture2D
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A thin ink rule across a page.
static func rule(width: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture("divider")
	r.custom_minimum_size = Vector2(width, 3)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_TILE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A panel box: "panel_window" (framed window), "panel_flat", "panel_inset".
static func panel(part := "panel_window", content := Vector4(8, 6, 8, 6)) -> StyleBoxTexture:
	var margins := Vector4i(8, 8, 8, 8) if part == "panel_window" else Vector4i(4, 4, 4, 4)
	return box(part, margins, content)


## A plain (fixed-size) texture as a theme icon.
static func _icon(part: String) -> Texture2D:
	return texture(part)


static var _themed := false

## Puts the Oakhold look on the project theme, so every Button, panel,
## slider, toggle, checkbox, progress bar and tooltip in the game uses it
## (pieces built with button() / label() keep their own overrides). Called
## once at startup (Main).
static func apply_global_theme() -> void:
	if _themed:
		return
	_themed = true
	var theme := ThemeDB.get_project_theme()
	if theme == null:
		return
	var content := Vector4(3, 1, 3, 3)
	for kind in ["Button", "OptionButton", "MenuButton"]:
		theme.set_stylebox("normal", kind, box("button_normal", Vector4i(4, 4, 4, 4), content))
		theme.set_stylebox("hover", kind, box("button_hover", Vector4i(4, 4, 4, 4), content))
		theme.set_stylebox("pressed", kind, box("button_pressed", Vector4i(4, 4, 4, 4), content))
		theme.set_stylebox("hover_pressed", kind, box("button_pressed", Vector4i(4, 4, 4, 4), content))
		theme.set_stylebox("disabled", kind, box("button_disabled", Vector4i(4, 4, 4, 4), content))
		theme.set_stylebox("focus", kind, StyleBoxEmpty.new())
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			theme.set_color(state, kind, BUTTON_TEXT)
		theme.set_color("font_disabled_color", kind, BUTTON_TEXT_DISABLED)
	theme.set_stylebox("panel", "PanelContainer", panel("panel_window"))
	theme.set_stylebox("panel", "Panel", panel("panel_window"))
	theme.set_stylebox("panel", "PopupPanel", panel("panel_window"))
	# Tooltips: dark wood with cream text, roomy padding, so they read
	# clearly over the parchment book.
	var tip := StyleBoxFlat.new()
	tip.bg_color = Color(0.17, 0.11, 0.07, 0.96)
	tip.border_color = Color(0.78, 0.6, 0.32)
	tip.set_border_width_all(1)
	tip.set_content_margin_all(5)
	tip.content_margin_top = 3
	tip.content_margin_bottom = 4
	theme.set_stylebox("panel", "TooltipPanel", tip)
	theme.set_color("font_color", "TooltipLabel", BUTTON_TEXT)
	theme.set_color("font_shadow_color", "TooltipLabel", Color.TRANSPARENT)
	theme.set_font_size("font_size", "TooltipLabel", 10)
	theme.set_constant("line_spacing", "TooltipLabel", 2)
	# Sliders: wooden track, filled groove, knob.
	theme.set_stylebox("slider", "HSlider", box("slider_track", Vector4i(4, 2, 4, 2), Vector4(0, 3, 0, 3)))
	theme.set_stylebox("grabber_area", "HSlider", box("slider_fill", Vector4i(4, 2, 4, 2), Vector4(0, 3, 0, 3)))
	theme.set_stylebox("grabber_area_highlight", "HSlider", box("slider_fill", Vector4i(4, 2, 4, 2), Vector4(0, 3, 0, 3)))
	theme.set_icon("grabber", "HSlider", _icon("slider_knob"))
	theme.set_icon("grabber_highlight", "HSlider", _icon("slider_knob_hover"))
	theme.set_icon("grabber_disabled", "HSlider", _icon("slider_knob"))
	# Toggles and checkboxes.
	for kind in ["CheckButton", "CheckBox"]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			theme.set_stylebox(state, kind, StyleBoxEmpty.new())
		theme.set_color("font_color", kind, INK)
		theme.set_color("font_hover_color", kind, INK)
		theme.set_color("font_pressed_color", kind, INK)
		theme.set_color("font_hover_pressed_color", kind, INK)
		theme.set_color("font_focus_color", kind, INK)
	theme.set_icon("checked", "CheckButton", _icon("toggle_on"))
	theme.set_icon("unchecked", "CheckButton", _icon("toggle_off"))
	theme.set_icon("checked_disabled", "CheckButton", _icon("toggle_on_disabled"))
	theme.set_icon("unchecked_disabled", "CheckButton", _icon("toggle_off_disabled"))
	theme.set_icon("checked", "CheckBox", _icon("checkbox_on"))
	theme.set_icon("unchecked", "CheckBox", _icon("checkbox_off"))
	theme.set_icon("checked_disabled", "CheckBox", _icon("checkbox_on_disabled"))
	theme.set_icon("unchecked_disabled", "CheckBox", _icon("checkbox_off_disabled"))
	# Bars, text fields, scrollbars.
	theme.set_stylebox("background", "ProgressBar", box("bar_empty", Vector4i(1, 0, 1, 0)))
	theme.set_stylebox("fill", "ProgressBar", box("bar_fill_green", Vector4i(1, 0, 1, 0)))
	for kind in ["LineEdit", "SpinBox"]:
		theme.set_stylebox("normal", kind, box("input", Vector4i(4, 4, 4, 4), Vector4(4, 1, 4, 1)))
		theme.set_stylebox("focus", kind, box("input_focus", Vector4i(4, 4, 4, 4), Vector4(4, 1, 4, 1)))
		theme.set_color("font_color", kind, INK)
	theme.set_stylebox("scroll", "VScrollBar", box("scroll_track_v", Vector4i(1, 4, 1, 4)))
	theme.set_stylebox("grabber", "VScrollBar", box("scroll_thumb_v", Vector4i(1, 4, 1, 4)))
	theme.set_stylebox("grabber_highlight", "VScrollBar", box("scroll_thumb_v_hover", Vector4i(1, 4, 1, 4)))
	theme.set_stylebox("grabber_pressed", "VScrollBar", box("scroll_thumb_v_hover", Vector4i(1, 4, 1, 4)))
