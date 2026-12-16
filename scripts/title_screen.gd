class_name TitleScreen
extends Control
## The Title Screen the game boots into (project.godot run/main_scene).
## A candle-lit shop backdrop - a bubbling cauldron, shelves, drifting
## embers - with the title on a wooden banner and an Oakhold menu:
##  - New Game: resets every bit of run state (GameState) and loads
##    Main.tscn at Day 1 Morning;
##  - Settings / Controls: the pause menu's window, opened at that tab
##    (title mode: it doesn't pause anything, and Back closes it);
##  - Quit: closes the game.
## Up / Down (or W / S) pick a button, Enter / Space / E press it.

const BASE := Vector2(480, 270)
const MENU_BUTTON := Vector2(112, 18)
const BG_TOP := Color(0.09, 0.06, 0.08)
const BG_BOTTOM := Color(0.2, 0.12, 0.09)
const TITLE_GOLD := Color(1.0, 0.84, 0.45)
const TITLE_OUTLINE := Color(0.2, 0.09, 0.04)

var _options: PauseMenu
var _buttons: Array[Button] = []
var _focus := 0
var _title: Label
var _cauldron: Sprite2D
var _glow: PointLight2D
var _time := 0.0


func _ready() -> void:
	UiKit.apply_global_theme()
	GameState.reset_window(get_window())
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_backdrop()
	_build_title()
	_build_menu()
	_options = PauseMenu.new()
	_options.name = "Options"
	_options.title_mode = true
	add_child(_options)
	_set_focus(0)


func _process(delta: float) -> void:
	_time += delta
	# The title bobs gently; the cauldron's glow flickers.
	if _title:
		_title.position.y = 30.0 + roundf(sin(_time * 1.6) * 1.0)
	if _glow:
		_glow.energy = 0.85 + sin(_time * 7.0) * 0.06 + sin(_time * 12.7) * 0.04


func _unhandled_input(event: InputEvent) -> void:
	if _options.is_open():
		return
	if event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
		_set_focus(_focus + 1)
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
		_set_focus(_focus - 1)
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_buttons[_focus].pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()


# --- Actions ----------------------------------------------------------------------

func _on_new_game() -> void:
	GameState.new_game(get_tree())


func _on_settings() -> void:
	_options.open_page(0)


func _on_controls() -> void:
	_options.open_page(1)


func _on_quit() -> void:
	get_tree().quit()


# --- Building ---------------------------------------------------------------------

## A dusky gradient, a shop floor, shelves and candles either side, and the
## cauldron at the bottom middle, lit warm.
func _build_backdrop() -> void:
	# Its own canvas layer under the menu, so the backdrop's darkening and
	# lights leave the title and buttons untouched.
	var back := CanvasLayer.new()
	back.name = "Backdrop"
	back.layer = -1
	add_child(back)
	var gradient := Gradient.new()
	gradient.set_color(0, BG_TOP)
	gradient.set_color(1, BG_BOTTOM)
	var fill := GradientTexture2D.new()
	fill.gradient = gradient
	fill.fill_from = Vector2(0, 0)
	fill.fill_to = Vector2(0, 1)
	fill.width = 8
	fill.height = 64
	var bg := TextureRect.new()
	bg.texture = fill
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(bg)

	# Sprites lit by the cauldron and the sconces.
	var world := Node2D.new()
	world.name = "Shop"
	back.add_child(world)
	var dark := CanvasModulate.new()
	dark.color = Color(0.62, 0.55, 0.6)
	world.add_child(dark)

	# A plank floor along the bottom.
	var floor_rect := ColorRect.new()
	floor_rect.color = Color(0.24, 0.15, 0.1)
	floor_rect.position = Vector2(0, 222)
	floor_rect.size = Vector2(BASE.x, 48)
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(floor_rect)
	var floor_edge := ColorRect.new()
	floor_edge.color = Color(0.36, 0.23, 0.14)
	floor_edge.position = Vector2(0, 222)
	floor_edge.size = Vector2(BASE.x, 2)
	floor_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(floor_edge)

	_prop(world, "shelf", Vector2(48, 222))
	_prop(world, "wine_rack", Vector2(88, 222))
	_prop(world, "barrels", Vector2(22, 224))
	_prop(world, "cabinet", Vector2(432, 222))
	_prop(world, "shelf", Vector2(394, 222))
	_prop(world, "crates", Vector2(458, 224))
	_prop(world, "plant_tall", Vector2(128, 224))
	_prop(world, "plant", Vector2(352, 224))
	_prop(world, "window", Vector2(70, 120))
	_prop(world, "window", Vector2(410, 120))
	_prop(world, "banner_green", Vector2(150, 96))
	_prop(world, "banner_red", Vector2(330, 96))
	for x in [118.0, 362.0]:
		_prop(world, "sconce", Vector2(x, 150))
		_light(world, Vector2(x, 140), Color(1.0, 0.72, 0.4), 0.7, 0.9)

	_cauldron = _prop(world, "cauldron", Vector2(240, 238))
	_glow = _light(world, Vector2(240, 220), Color(0.55, 1.0, 0.55), 0.85, 1.6)
	_light(world, Vector2(240, 90), Color(1.0, 0.85, 0.6), 0.35, 3.0)

	var embers := CPUParticles2D.new()
	embers.position = Vector2(240, 226)
	embers.amount = 18
	embers.lifetime = 3.0
	embers.preprocess = 3.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(10, 2)
	embers.direction = Vector2(0, -1)
	embers.spread = 18.0
	embers.gravity = Vector2(0, -6)
	embers.initial_velocity_min = 8.0
	embers.initial_velocity_max = 18.0
	embers.scale_amount_min = 1.0
	embers.scale_amount_max = 2.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.7, 1.0, 0.6, 0.9))
	ramp.set_color(1, Color(0.4, 0.9, 0.5, 0.0))
	embers.color_ramp = ramp
	world.add_child(embers)


## A sprite from assets/art standing with its feet at `feet`.
func _prop(parent: Node, art: String, feet: Vector2) -> Sprite2D:
	var tex := load("res://assets/art/%s.png" % art) as Texture2D
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = (feet - Vector2(tex.get_width() / 2.0, tex.get_height())).round()
	parent.add_child(s)
	return s


func _light(parent: Node, at: Vector2, color: Color, energy: float, scale_by: float) -> PointLight2D:
	var light := PointLight2D.new()
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 96
	tex.height = 96
	light.texture = tex
	light.texture_scale = scale_by
	light.color = color
	light.energy = energy
	light.position = at
	parent.add_child(light)
	return light


func _build_title() -> void:
	var bold := load("res://assets/fonts/PixelFonts/Fonts/PattyPixel-Bold.ttf") as Font
	var small := UiKit.label("THE LAST", Color(0.93, 0.83, 0.65), 10)
	small.add_theme_font_override("font", bold)
	small.add_theme_color_override("font_outline_color", TITLE_OUTLINE)
	small.add_theme_constant_override("outline_size", 3)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	small.position = Vector2(0, 20)
	small.size = Vector2(BASE.x, 12)
	add_child(small)

	_title = UiKit.label("APOTHECARY", TITLE_GOLD, 32)
	_title.add_theme_font_override("font", bold)
	_title.add_theme_color_override("font_outline_color", TITLE_OUTLINE)
	_title.add_theme_constant_override("outline_size", 6)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 3)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0, 30)
	_title.size = Vector2(BASE.x, 36)
	add_child(_title)

	var rule := UiKit.rule(140)
	rule.position = Vector2((BASE.x - 140) / 2.0, 70)
	add_child(rule)
	var tagline := UiKit.label("a potion shop at the end of the road", Color(0.8, 0.72, 0.6), 10)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.position = Vector2(0, 75)
	tagline.size = Vector2(BASE.x, 12)
	add_child(tagline)

	var version := UiKit.label("v%s  -  made in Godot" % ProjectSettings.get_setting("application/config/version", "0.1"),
		Color(0.6, 0.52, 0.46), 10)
	version.position = Vector2(6, BASE.y - 14)
	version.size = Vector2(200, 12)
	add_child(version)


func _build_menu() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel("panel_window", Vector4(10, 9, 10, 9)))
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var entries := [
		["New Game", _on_new_game],
		["Settings", _on_settings],
		["Controls", _on_controls],
		["Quit", _on_quit],
	]
	for i in entries.size():
		var b := UiKit.button(entries[i][0], MENU_BUTTON)
		b.name = String(entries[i][0]).replace(" ", "")
		b.pressed.connect(entries[i][1])
		b.mouse_entered.connect(_set_focus.bind(i))
		column.add_child(b)
		_buttons.append(b)
	panel.reset_size()
	var panel_size := panel.get_combined_minimum_size()
	panel.position = (Vector2((BASE.x - panel_size.x) / 2.0, 98)).round()


## Highlights one menu button (keyboard choice, or the one under the mouse).
func _set_focus(index: int) -> void:
	_focus = wrapi(index, 0, _buttons.size())
	var content := Vector4(3, 1, 3, 3)
	for i in _buttons.size():
		var part := "button_hover" if i == _focus else "button_normal"
		_buttons[i].add_theme_stylebox_override("normal", UiKit.box(part, Vector4i(4, 4, 4, 4), content))
