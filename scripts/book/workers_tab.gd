class_name WorkersTab
extends BookTab
## Workers (P): every hired worker, four to a page: portrait, name ("Fast
## Knight"), what it's doing, and Garden / Brewer / Fuser / Server buttons
## with its current job pressed in. Clicking another job reassigns it
## (Worker.set_assignment): it finishes the task in hand and then heads to
## the new job. Fire lets the worker go (Worker.fire). Arrows turn the
## pages when there are more than eight workers, with a page counter
## between them (there's no cap on workers, so the list can run long). (Clicking a worker in the
## world opens the same controls: WorkerMenu.)

const PER_PAGE := 4
const JOB_BUTTON := Vector2(28, 15)
const CURRENT_JOB_TEXT := Color(1.0, 0.88, 0.35)
const JOBS_GUIDE := "Garden: plants and harvests\nBrewer: brews at a Cauldron\nFuser: makes seeds at a Seed Forge\nServer: serves customers"

var _spread := 0
var _workers: Array[Worker] = []
var _status: Dictionary = {}  # Worker -> Label
var _jobs: Dictionary = {}  # Worker -> Array[Button]
var _refresh_left := 0.0

static var _portraits: Dictionary = {}  # look -> Texture2D


func title() -> String:
	return "Workers"


func _all_workers() -> Array[Worker]:
	var out: Array[Worker] = []
	for node in book.get_tree().get_nodes_in_group("workers"):
		if not node.is_queued_for_deletion():
			out.append(node as Worker)
	return out


func build(left: VBoxContainer, right: VBoxContainer) -> void:
	_workers = _all_workers()
	_status.clear()
	_jobs.clear()
	var spreads := maxi(1, ceili(_workers.size() / float(PER_PAGE * 2)))
	_spread = clampi(_spread, 0, spreads - 1)
	left.add_child(UiKit.heading("Workers (%d)" % _workers.size()))
	left.add_child(UiKit.rule(BookUI.PAGE_SIZE.x))
	# The right page continues the list, or explains the jobs if it's free.
	var first := _spread * PER_PAGE * 2
	var right_free := _workers.size() - first <= PER_PAGE
	right.add_child(UiKit.heading("Jobs" if right_free else "Workers"))
	right.add_child(UiKit.rule(BookUI.PAGE_SIZE.x))
	if right_free:
		right.add_child(hint(JOBS_GUIDE))
		right.add_child(hint("\nClick a job to reassign a worker: it finishes its task, then goes. Fire lets them go"))
	if _workers.is_empty():
		left.add_child(hint("No workers yet - stand by a customer in line and press H to hire them (50g)"))
		return
	for i in range(first, mini(first + PER_PAGE * 2, _workers.size())):
		_add_entry(left if i < first + PER_PAGE else right, _workers[i])
	if spreads > 1:
		left.add_child(spacer())
		right.add_child(spacer())
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_page_button("icon_button_left", _turn.bind(-1), _spread > 0))
		var counter := UiKit.label("%d / %d" % [_spread + 1, spreads], UiKit.INK_LIGHT)
		counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(counter)
		left.add_child(row)
		var next := _page_button("icon_button_right", _turn.bind(1), _spread < spreads - 1)
		next.size_flags_horizontal = Control.SIZE_SHRINK_END
		right.add_child(next)
	refresh()


func _add_entry(page: VBoxContainer, worker: Worker) -> void:
	var entry := VBoxContainer.new()
	entry.add_theme_constant_override("separation", 0)
	entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 3)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(UiKit.icon(portrait_of(worker), 22))
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_child(fill_label(("%s %s" % [worker.trait_name, CharacterLooks.display_name(worker.look)]).strip_edges()))
	var status := fill_label("", UiKit.INK_LIGHT)
	names.add_child(status)
	top.add_child(names)
	var fire := UiKit.button("Fire", Vector2(26, 14))
	fire.add_theme_stylebox_override("normal", UiKit.box("button_normal", Vector4i(4, 4, 4, 4), Vector4(1, 0, 1, 2)))
	fire.add_theme_stylebox_override("hover", UiKit.box("button_hover", Vector4i(4, 4, 4, 4), Vector4(1, 0, 1, 2)))
	fire.add_theme_stylebox_override("pressed", UiKit.box("button_pressed", Vector4i(4, 4, 4, 4), Vector4(1, 1, 1, 1)))
	fire.add_theme_color_override("font_color", Color(1.0, 0.7, 0.6))
	fire.add_theme_color_override("font_hover_color", Color(1.0, 0.6, 0.5))
	fire.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fire.pressed.connect(_fire.bind(worker))
	top.add_child(fire)
	entry.add_child(top)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 1)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jobs: Array[Button] = []
	for job in Worker.ASSIGNMENT_NAMES.size():
		var b := UiKit.button(Worker.ASSIGNMENT_NAMES[job], JOB_BUTTON)
		b.add_theme_stylebox_override("normal", UiKit.box("button_normal", Vector4i(4, 4, 4, 4), Vector4(1, 0, 1, 2)))
		b.add_theme_stylebox_override("hover", UiKit.box("button_hover", Vector4i(4, 4, 4, 4), Vector4(1, 0, 1, 2)))
		b.add_theme_stylebox_override("pressed", UiKit.box("button_pressed", Vector4i(4, 4, 4, 4), Vector4(1, 1, 1, 1)))
		b.toggle_mode = true
		b.add_theme_color_override("font_pressed_color", CURRENT_JOB_TEXT)
		b.add_theme_color_override("font_hover_pressed_color", CURRENT_JOB_TEXT)
		b.pressed.connect(_reassign.bind(worker, job))
		buttons.add_child(b)
		jobs.append(b)
	entry.add_child(buttons)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.add_child(gap)
	page.add_child(entry)
	_status[worker] = status
	_jobs[worker] = jobs


func _page_button(part: String, on_press: Callable, enabled: bool) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = UiKit.texture(part + "_normal")
	b.texture_hover = UiKit.texture(part + "_hover")
	b.texture_pressed = UiKit.texture(part + "_pressed")
	b.disabled = not enabled
	b.modulate = Color.WHITE if enabled else Color(1, 1, 1, 0.35)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b


func _turn(step: int) -> void:
	_spread += step
	book.turn_page(step < 0)


func refresh() -> void:
	for worker: Worker in _status:
		if not is_instance_valid(worker):
			continue
		(_status[worker] as Label).text = worker.status()
		var jobs: Array = _jobs[worker]
		for job in jobs.size():
			(jobs[job] as Button).set_pressed_no_signal(job == worker.assignment)


func tick(delta: float) -> void:
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = 0.25
	if _all_workers() != _workers:
		book.rebuild()  # someone was hired or let go
	else:
		refresh()


func _fire(worker: Worker) -> void:
	if is_instance_valid(worker):
		worker.fire()
	book.rebuild()


func _reassign(worker: Worker, job: int) -> void:
	if is_instance_valid(worker):
		worker.set_assignment(job as Worker.Assignment)
	refresh()


## The worker's idle-down frame cropped to the character (cached per look).
static func portrait_of(worker: Worker) -> Texture2D:
	return portrait_for(worker.look)


static func portrait_for(look: StringName) -> Texture2D:
	if _portraits.has(look):
		return _portraits[look]
	var frames := CharacterLooks.frames_for(look)
	var frame := frames.get_frame_texture(&"idle_down", 0)
	var texture: Texture2D = frame
	if frame:
		var image := frame.get_image()
		var used := image.get_used_rect()
		if used.has_area():
			texture = ImageTexture.create_from_image(image.get_region(used))
	_portraits[look] = texture
	return texture
