class_name EndOfDayPanel
extends CanvasLayer
## The End of Day summary, shown when Evening starts (DayCycle): money made
## from sales (split into regular and Lucky Potions, with the Lucky
## Potions' bonus) and tips Lucky workers got, money spent on building and seeds (and hiring), wages paid
## and the net profit, from the Ledger; then Customer Satisfaction: the
## share of today's customers who were served (served vs walked out) and
## the shop's star rating out of 5. The game keeps running; Close (or
## the next morning) hides it. Updates live while open, so late sales in the
## evening still count.
##
## A second page (the Workers tab, or the < > arrows) breaks the day down
## per worker from Ledger.worker_lines: Servers (customers served, gold
## brought in with tips), Brewers & Fusers (potions brewed / seeds fused,
## lucky batches) and Gardeners (herbs harvested, beds planted), grouped
## by each worker's job, scrolling when the staff is long. Each worker
## still on staff has a Fire button (Worker.fire) right on its row.

const WINDOW := Rect2(130, 24, 220, 0)  # height fits the content

var _day_label: Label
var _rows: Dictionary = {}  # key -> value Label
var _hire_row: Control
var _refund_row: Control
var _merchant_row: Control
var _net: Label
var _satisfaction_detail: Label
var _day := 0
var _page := 0
var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _worker_list: VBoxContainer
var _window: PanelContainer
## Something changed (gold, stock): refresh at the next REFRESH_TIME tick,
## not once per change - a busy shop changes stock many times a second.
var _dirty := false
var _refresh_left := 0.0
## What the Workers page was built for (worker ids and jobs, in order); its
## rows are rebuilt only when that changes, else their numbers update.
var _workers_key := "?"
var _stats_labels: Dictionary = {}  # worker id -> stats Label

const PAGE_NAMES: Array[String] = ["Summary", "Workers"]
## Height of the Workers page's scroll area.
const WORKERS_HEIGHT := 170.0
## Job -> group heading, in the order the groups are listed.
## Least time (s) between refreshes while the panel is open.
const REFRESH_TIME := 0.5
const GROUPS := [[["Server"], "Servers"], [["Brewer", "Fuser"], "Brewers & Fusers"], [["Garden"], "Gardeners"]]
## A worker's day stats: a deep green that reads on the tan page.
const STATS_INK := Color(0.04, 0.28, 0.08)


func _ready() -> void:
	add_to_group("end_of_day_panel")
	layer = 8
	_build()
	visible = false
	Inventory.changed.connect(func(_i: String, _c: int) -> void: _dirty = true)


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = REFRESH_TIME
	if _dirty or _page == 1:  # worker numbers move without a stock change too
		refresh()


func show_for(day: int) -> void:
	_day = day
	visible = true
	_workers_key = "?"
	refresh()


func close() -> void:
	visible = false


## Shows page 0 (Summary) or 1 (Workers).
func show_page(index: int) -> void:
	_page = wrapi(index, 0, _pages.size())
	for i in _pages.size():
		_pages[i].visible = i == _page
		_tabs[i].disabled = i == _page  # the open tab reads as pressed in
	if visible:
		refresh()
	if _window:
		_window.reset_size.call_deferred()


func _build() -> void:
	var window := PanelContainer.new()
	_window = window
	window.position = WINDOW.position
	window.size = WINDOW.size
	window.add_theme_stylebox_override("panel", UiKit.panel("panel_window", Vector4(12, 8, 12, 8)))
	add_child(window)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	window.add_child(column)
	_day_label = UiKit.heading("End of Day")
	column.add_child(_day_label)
	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 3)
	column.add_child(tab_row)
	var back := UiKit.button("<", Vector2(16, 16))
	back.pressed.connect(func() -> void: show_page(_page - 1))
	tab_row.add_child(back)
	for i in PAGE_NAMES.size():
		var tab := UiKit.button(PAGE_NAMES[i], Vector2(60, 16))
		tab.pressed.connect(show_page.bind(i))
		tab_row.add_child(tab)
		_tabs.append(tab)
	var forward := UiKit.button(">", Vector2(16, 16))
	forward.pressed.connect(func() -> void: show_page(_page + 1))
	tab_row.add_child(forward)
	column.add_child(UiKit.rule(196))
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UiKit.panel("panel_inset", Vector4(8, 4, 8, 4)))
	column.add_child(body)
	_pages.append(body)
	column.add_child(_build_workers_page())
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	body.add_child(list)
	_add_row(list, "sales", "Money Made (Sales)")
	_add_row(list, "sold", "  Regular / Lucky Sold")
	_add_row(list, "lucky_bonus", "  Lucky Potion Bonus")
	_add_row(list, "tips", "Tips (Lucky Servers)")
	_add_row(list, "spent", "Money Spent (Build/Seeds)")
	_hire_row = _add_row(list, "hire", "Money Spent (Hiring)")
	_merchant_row = _add_row(list, "merchant", "Sold to Merchant")
	_refund_row = _add_row(list, "refund", "Furniture Sold")
	_add_row(list, "wages", "Wages Paid")
	list.add_child(UiKit.rule(180))
	var net_row := HBoxContainer.new()
	var net_name := UiKit.label("Net Profit")
	net_name.add_theme_font_override("font", load("res://assets/fonts/PixelFonts/Fonts/PattyPixel-Bold.ttf"))
	net_name.add_theme_font_size_override("font_size", 12)
	net_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	net_row.add_child(net_name)
	_net = UiKit.label("0g")
	_net.add_theme_font_override("font", load("res://assets/fonts/PixelFonts/Fonts/PattyPixel-Bold.ttf"))
	_net.add_theme_font_size_override("font_size", 12)
	net_row.add_child(_net)
	list.add_child(net_row)
	list.add_child(UiKit.rule(180))
	_add_row(list, "satisfaction", "Customer Satisfaction")
	_satisfaction_detail = UiKit.label("", UiKit.INK_LIGHT)
	list.add_child(_satisfaction_detail)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(bottom)
	var close_button := UiKit.button("Close", Vector2(56, 16))
	close_button.pressed.connect(close)
	bottom.add_child(close_button)
	show_page(0)


func _build_workers_page() -> Control:
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UiKit.panel("panel_inset", Vector4(6, 4, 4, 4)))
	_pages.append(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, WORKERS_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_worker_list = VBoxContainer.new()
	_worker_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_worker_list.add_theme_constant_override("separation", 1)
	scroll.add_child(_worker_list)
	return body


## Fills the Workers page from today's Ledger lines: rebuilt when the staff
## or their jobs changed, otherwise just its numbers updated.
func _refresh_workers() -> void:
	var lines := Ledger.worker_lines(get_tree())
	var key := ""
	for line: Dictionary in lines:
		var worker := instance_from_id(line.get("id", 0)) as Worker
		var on_staff := worker != null and is_instance_valid(worker) and not worker.is_queued_for_deletion()
		key += "%d:%s:%s;" % [line.get("id", 0), line.role, on_staff]
	if key == _workers_key:
		for line: Dictionary in lines:
			var stats := _stats_labels.get(line.get("id", 0)) as Label
			if stats:
				stats.text = _worker_stats(line)
				stats.add_theme_color_override("font_color", STATS_INK if _did_something(line) else UiKit.INK_LIGHT)
		return
	_workers_key = key
	_stats_labels.clear()
	for child in _worker_list.get_children():
		_worker_list.remove_child(child)
		child.queue_free()
	if lines.is_empty():
		_worker_list.add_child(UiKit.label("No workers yet - hire one from the Book.", UiKit.INK_LIGHT))
		return
	for group: Array in GROUPS:
		var roles: Array = group[0]
		var members := lines.filter(func(line: Dictionary) -> bool: return line.role in roles)
		if members.is_empty():
			continue
		if _worker_list.get_child_count() > 0:
			_worker_list.add_child(UiKit.rule(180))
		_worker_list.add_child(UiKit.label("%s (%d)" % [group[1], members.size()], Color(0.3, 0.17, 0.07), 10))
		for line: Dictionary in members:
			_worker_list.add_child(_worker_row(line))


## One worker: portrait, name and job, and what it did today.
func _worker_row(line: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(UiKit.icon(WorkersTab.portrait_for(line.look), 16))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", -3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_child(UiKit.label("%s (%s)" % [line.name, line.role]))
	var stats := UiKit.label(_worker_stats(line), STATS_INK if _did_something(line) else UiKit.INK_LIGHT)
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(stats)
	_stats_labels[line.get("id", 0)] = stats
	var worker := instance_from_id(line.get("id", 0)) as Worker
	if worker and is_instance_valid(worker) and not worker.is_queued_for_deletion():
		var fire := UiKit.button("Fire", Vector2(30, 14))
		fire.add_theme_color_override("font_color", Color(1.0, 0.7, 0.6))
		fire.add_theme_color_override("font_hover_color", Color(1.0, 0.6, 0.5))
		fire.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fire.tooltip_text = "Let %s go" % line.name
		fire.pressed.connect(_fire.bind(worker))
		row.add_child(fire)
	else:
		var gone := UiKit.label("Fired", UiKit.BAD)
		gone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(gone)
	return row


## Fire from the Workers page: the worker leaves now; its line stays for
## today (marked Fired).
func _fire(worker: Worker) -> void:
	if is_instance_valid(worker) and not worker.is_queued_for_deletion():
		worker.fire()
	_workers_key = "?"  # rebuild: its row now says Fired
	_refresh_workers.call_deferred()


static func _did_something(line: Dictionary) -> bool:
	return line.served + line.crafted + line.fused + line.harvested + line.planted > 0


## "Served 4 - 52g (6g tips)", "Brewed 5 potions (1 lucky)", ... Its own
## job's numbers first, then anything else it pitched in with.
static func _worker_stats(line: Dictionary) -> String:
	var parts: Dictionary = {}
	if line.served > 0 or line.role == "Server":
		parts["Server"] = "Served %d - %dg%s" % [line.served, line.gold,
			" (%dg tips)" % line.tips if line.tips > 0 else ""]
	if line.crafted > 0 or line.role == "Brewer":
		parts["Brewer"] = "Brewed %d potion%s" % [line.crafted, "" if line.crafted == 1 else "s"]
	if line.fused > 0 or line.role == "Fuser":
		parts["Fuser"] = "Fused %d seed%s" % [line.fused, "" if line.fused == 1 else "s"]
	if line.lucky > 0:
		var key := "Fuser" if parts.has("Fuser") and not parts.has("Brewer") else "Brewer"
		if parts.has(key):
			parts[key] += " (%d lucky)" % line.lucky
	if line.harvested + line.planted > 0 or line.role == "Garden":
		parts["Garden"] = "Harvested %d, planted %d" % [line.harvested, line.planted]
	var out: PackedStringArray = []
	if parts.has(line.role):
		out.append(parts[line.role])
	for key: String in parts:
		if key != line.role:
			out.append(parts[key])
	return ", ".join(out) if not out.is_empty() else "Nothing yet"


func _add_row(list: VBoxContainer, key: String, text: String) -> Control:
	var row := HBoxContainer.new()
	var name_label := UiKit.label(text)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value := UiKit.label("0g")
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	list.add_child(row)
	_rows[key] = value
	_rows[key + "_name"] = name_label
	return row


func refresh() -> void:
	_dirty = false
	_day_label.text = "End of Day %d" % _day
	if _page == 1:
		_refresh_workers()
	(_rows.sales as Label).text = "+%dg (%d sold)" % [Ledger.sales, Ledger.sale_count]
	(_rows.sales as Label).add_theme_color_override("font_color", UiKit.GOOD)
	(_rows.sold as Label).text = "%d / %d" % [Ledger.regular_sales(), Ledger.lucky_sales]
	(_rows.lucky_bonus as Label).text = "+%dg" % Ledger.lucky_bonus
	(_rows.lucky_bonus as Label).add_theme_color_override("font_color", UiKit.GOOD)
	(_rows.tips as Label).text = "+%dg (%d)" % [Ledger.tips, Ledger.tip_count]
	(_rows.tips as Label).add_theme_color_override("font_color", UiKit.GOOD)
	(_rows.spent as Label).text = "-%dg" % (Ledger.build_spent + Ledger.seed_spent)
	(_rows.spent as Label).add_theme_color_override("font_color", UiKit.BAD)
	_hire_row.visible = Ledger.hire_spent > 0
	(_rows.hire as Label).text = "-%dg" % Ledger.hire_spent
	(_rows.hire as Label).add_theme_color_override("font_color", UiKit.BAD)
	_merchant_row.visible = Ledger.merchant > 0
	(_rows.merchant as Label).text = "+%dg" % Ledger.merchant
	(_rows.merchant as Label).add_theme_color_override("font_color", UiKit.GOOD)
	_refund_row.visible = Ledger.refunds > 0
	(_rows.refund as Label).text = "+%dg" % Ledger.refunds
	(_rows.refund as Label).add_theme_color_override("font_color", UiKit.GOOD)
	(_rows.wages_name as Label).text = "Wages Paid (%d worker%s)" % [Ledger.wage_workers, "" if Ledger.wage_workers == 1 else "s"]
	(_rows.wages as Label).text = "-%dg" % Ledger.wages
	(_rows.wages as Label).add_theme_color_override("font_color", UiKit.BAD)
	var happy := Ledger.satisfaction()
	var sat := _rows.satisfaction as Label
	sat.text = "%d%%" % roundi(happy * 100.0) if happy >= 0.0 else "-"
	sat.add_theme_color_override("font_color", UiKit.GOOD if happy >= 0.7 or happy < 0.0 else UiKit.BAD)
	_satisfaction_detail.text = "%d served, %d walked out   Rating %.1f / %.1f" % [
		Ledger.sale_count, Ledger.walkouts, Rating.stars, Rating.star_cap()]
	var net := Ledger.net()
	_net.text = ("+%dg" if net >= 0 else "-%dg") % absi(net)
	_net.add_theme_color_override("font_color", UiKit.GOOD if net >= 0 else UiKit.BAD)
