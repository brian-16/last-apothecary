class_name WorkerMenu
extends CanvasLayer
## The little panel that pops up when you click a worker (Hiring): its name
## and what it's doing, its job as four buttons (Garden / Brewer / Fuser /
## Server, the current one lit) to reassign it, and Fire to let it go. It
## follows the worker on screen; clicking elsewhere, x, or Esc closes it.

const JOB_BUTTON := Vector2(34, 15)
const CURRENT_JOB_TEXT := Color(1.0, 0.88, 0.35)

var worker: Worker

var _panel: PanelContainer
var _name: Label
var _status: Label
var _jobs: Array[Button] = []


func _ready() -> void:
	add_to_group("worker_menu")
	layer = 6
	_build()
	visible = false


func open(for_worker: Worker) -> void:
	worker = for_worker
	_name.text = ("%s %s" % [worker.trait_name, CharacterLooks.display_name(worker.look)]).strip_edges()
	visible = true
	_refresh()
	_follow()
	Config.log_event("Worker menu: %s" % _name.text)


func close() -> void:
	visible = false
	worker = null


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel("panel_window", Vector4(7, 5, 7, 6)))
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	_panel.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	_name = UiKit.label("")
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	var x := TextureButton.new()
	x.texture_normal = UiKit.texture("icon_button_close_normal")
	x.texture_hover = UiKit.texture("icon_button_close_hover")
	x.texture_pressed = UiKit.texture("icon_button_close_pressed")
	x.focus_mode = Control.FOCUS_NONE
	x.pressed.connect(close)
	top.add_child(x)
	_status = UiKit.label("", UiKit.INK_LIGHT)
	column.add_child(_status)
	var jobs := HBoxContainer.new()
	jobs.add_theme_constant_override("separation", 1)
	column.add_child(jobs)
	for job in Worker.ASSIGNMENT_NAMES.size():
		var b := UiKit.button(Worker.ASSIGNMENT_NAMES[job], JOB_BUTTON)
		b.toggle_mode = true
		b.add_theme_stylebox_override("normal", UiKit.box("button_normal", Vector4i(4, 4, 4, 4), Vector4(1, 0, 1, 2)))
		b.add_theme_stylebox_override("hover", UiKit.box("button_hover", Vector4i(4, 4, 4, 4), Vector4(1, 0, 1, 2)))
		b.add_theme_stylebox_override("pressed", UiKit.box("button_pressed", Vector4i(4, 4, 4, 4), Vector4(1, 1, 1, 1)))
		b.add_theme_color_override("font_pressed_color", CURRENT_JOB_TEXT)
		b.add_theme_color_override("font_hover_pressed_color", CURRENT_JOB_TEXT)
		b.pressed.connect(_reassign.bind(job))
		jobs.add_child(b)
		_jobs.append(b)
	var fire := UiKit.button("Fire", Vector2(40, 15))
	fire.add_theme_color_override("font_color", Color(1.0, 0.7, 0.6))
	fire.add_theme_color_override("font_hover_color", Color(1.0, 0.6, 0.5))
	fire.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fire.pressed.connect(_fire)
	column.add_child(fire)


func _reassign(job: int) -> void:
	if is_instance_valid(worker):
		worker.set_assignment(job as Worker.Assignment)
	_refresh()


func _fire() -> void:
	if is_instance_valid(worker):
		worker.fire()
	close()


func _refresh() -> void:
	if not is_instance_valid(worker):
		return
	_status.text = worker.status()
	for job in _jobs.size():
		_jobs[job].set_pressed_no_signal(job == worker.assignment)


func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(worker) or worker.is_queued_for_deletion():
		close()
		return
	_refresh()
	_follow()


## Keeps the panel just above the worker's head, inside the screen.
func _follow() -> void:
	var view := get_viewport().get_visible_rect().size
	var head := get_viewport().get_canvas_transform() * (worker.global_position
			+ Vector2(0, -24 - CharacterLooks.head_raise(worker.look)))
	_panel.reset_size()
	var size := _panel.get_combined_minimum_size()
	var pos := (head - Vector2(size.x / 2.0, size.y + 2)).round()
	pos.x = clampf(pos.x, 2, view.x - size.x - 2)
	pos.y = clampf(pos.y, 18, view.y - size.y - 2)
	_panel.position = pos


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
