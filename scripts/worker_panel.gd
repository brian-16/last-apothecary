class_name WorkerPanel
extends CanvasLayer
## Worker Management panel (P): every hired worker in a scrolling list,
## each row showing the worker's portrait (its look's idle frame), name
## ("Fast Knight"), what it's doing right now, and four job buttons
## (Garden / Brewer / Fuser / Server) with the current one highlighted.
## Clicking a job reassigns the worker (Worker.set_assignment): it finishes
## the task in hand (a brew, a harvest, a sale...) and then walks to its
## new post. The game keeps running while the panel is open; P or Esc
## closes it.

const PANEL_SIZE := Vector2(336, 196)
const ROW_HEIGHT := 26.0
const JOB_WIDTH := 44.0
const PORTRAIT := 22.0
const CURRENT_BG := Color(0.42, 0.27, 0.13, 0.35)
const HOVER_BG := Color(0.42, 0.27, 0.13, 0.15)
const CURRENT_COLOR := Color(0.1, 0.45, 0.12)
const OTHER_COLOR := Color(0.45, 0.33, 0.2)
## Seconds between refreshes of the statuses while open.
const REFRESH_TIME := 0.25

var _panel: Panel
var _title: Label
var _list: VBoxContainer
var _workers: Array[Worker] = []  # in row order
var _status_labels: Array[Label] = []
var _job_cells: Array = []  # per row: [ColorRect x4]
var _refresh_left := 0.0

static var _portraits: Dictionary = {}  # look -> Texture2D


func _ready() -> void:
	add_to_group("worker_panel")
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Panel.new()
	_panel.theme_type_variation = &"BookPanel"
	_panel.size = PANEL_SIZE
	_panel.position = ((Vector2(480, 270) - PANEL_SIZE) / 2.0).round()
	add_child(_panel)
	_title = _label("", Vector2(8, 5), PANEL_SIZE.x - 16, &"BookTitle")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rule := ColorRect.new()
	rule.color = Color(0.42, 0.27, 0.13)
	rule.position = Vector2(8, 21)
	rule.size = Vector2(PANEL_SIZE.x - 16, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(8, 25)
	scroll.size = Vector2(PANEL_SIZE.x - 16, PANEL_SIZE.y - 45)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	_list.custom_minimum_size = Vector2(PANEL_SIZE.x - 28, 0)
	scroll.add_child(_list)
	var hint := _label("Click a job to reassign   P / Esc: close", Vector2(8, PANEL_SIZE.y - 16),
		PANEL_SIZE.x - 16, &"BookHint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	visible = false


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("worker_panel"):
		get_viewport().set_input_as_handled()
		visible = not visible
		if visible:
			_rebuild()
	elif visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = REFRESH_TIME
	if _current_workers() != _workers:
		_rebuild()  # hired (or lost) someone
	else:
		_refresh()


func _current_workers() -> Array[Worker]:
	var out: Array[Worker] = []
	for node in get_tree().get_nodes_in_group("workers"):
		if not node.is_queued_for_deletion():
			out.append(node as Worker)
	return out


func _label(text: String, pos: Vector2, width: float, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = Vector2(width, 14)
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(label)
	return label


func _rebuild() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_workers = _current_workers()
	_status_labels.clear()
	_job_cells.clear()
	for worker in _workers:
		_add_row(worker)
	if _workers.is_empty():
		var none := Label.new()
		none.text = "No workers yet - hire a waiting customer (H)"
		none.theme_type_variation = &"BookHint"
		_list.add_child(none)
	_refresh()


func _add_row(worker: Worker) -> void:
	var row := Control.new()
	row.custom_minimum_size = Vector2(PANEL_SIZE.x - 28, ROW_HEIGHT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(row)
	var portrait := TextureRect.new()
	portrait.texture = portrait_of(worker)
	portrait.position = Vector2(0, 2)
	portrait.size = Vector2(PORTRAIT, PORTRAIT)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	var name_label := Label.new()
	name_label.text = ("%s %s" % [worker.trait_name, CharacterLooks.display_name(worker.look)]).strip_edges()
	name_label.theme_type_variation = &"BookLabel"
	name_label.position = Vector2(PORTRAIT + 4, 0)
	name_label.size = Vector2(104, 13)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	var status := Label.new()
	status.theme_type_variation = &"BookHint"
	status.position = Vector2(PORTRAIT + 4, 12)
	status.size = Vector2(104, 13)
	status.clip_text = true
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(status)
	_status_labels.append(status)
	var cells: Array[ColorRect] = []
	var x0 := row.custom_minimum_size.x - JOB_WIDTH * Worker.ASSIGNMENT_NAMES.size()
	for i in Worker.ASSIGNMENT_NAMES.size():
		var cell := ColorRect.new()
		cell.position = Vector2(x0 + i * JOB_WIDTH, 4)
		cell.size = Vector2(JOB_WIDTH - 2, ROW_HEIGHT - 8)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.mouse_entered.connect(_on_hover.bind(cell, true))
		cell.mouse_exited.connect(_on_hover.bind(cell, false))
		cell.gui_input.connect(_on_job_input.bind(worker, i))
		var label := Label.new()
		label.text = Worker.ASSIGNMENT_NAMES[i]
		label.theme_type_variation = &"BookLabel"
		label.size = cell.size
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(label)
		row.add_child(cell)
		cells.append(cell)
	_job_cells.append(cells)


## Statuses and the highlighted job of each row.
func _refresh() -> void:
	_title.text = "Workers (%d)" % _workers.size()
	for r in _workers.size():
		var worker := _workers[r]
		if not is_instance_valid(worker):
			continue
		_status_labels[r].text = worker.status()
		for i in _job_cells[r].size():
			var cell: ColorRect = _job_cells[r][i]
			var current: bool = i == worker.assignment
			cell.set_meta("current", current)
			cell.color = CURRENT_BG if current else Color.TRANSPARENT
			(cell.get_child(0) as Label).add_theme_color_override(
				"font_color", CURRENT_COLOR if current else OTHER_COLOR)


func _on_hover(cell: ColorRect, inside: bool) -> void:
	if not cell.get_meta("current", false):
		cell.color = HOVER_BG if inside else Color.TRANSPARENT


func _on_job_input(event: InputEvent, worker: Worker, job: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if is_instance_valid(worker):
		worker.set_assignment(job as Worker.Assignment)
		_refresh()


## The worker's idle-down frame cropped to the character (cached per look).
static func portrait_of(worker: Worker) -> Texture2D:
	if _portraits.has(worker.look):
		return _portraits[worker.look]
	var frames := CharacterLooks.frames_for(worker.look)
	var frame := frames.get_frame_texture(&"idle_down", 0)
	var texture: Texture2D = frame
	if frame:
		var image := frame.get_image()
		var used := image.get_used_rect()
		if used.has_area():
			texture = ImageTexture.create_from_image(image.get_region(used))
	_portraits[worker.look] = texture
	return texture
