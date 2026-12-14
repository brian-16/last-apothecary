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

const WINDOW := Rect2(130, 24, 220, 0)  # height fits the content

var _day_label: Label
var _rows: Dictionary = {}  # key -> value Label
var _hire_row: Control
var _refund_row: Control
var _merchant_row: Control
var _net: Label
var _satisfaction_detail: Label
var _day := 0


func _ready() -> void:
	add_to_group("end_of_day_panel")
	layer = 8
	_build()
	visible = false
	Inventory.changed.connect(func(_i: String, _c: int) -> void: if visible: refresh())


func show_for(day: int) -> void:
	_day = day
	visible = true
	refresh()


func close() -> void:
	visible = false


func _build() -> void:
	var window := PanelContainer.new()
	window.position = WINDOW.position
	window.size = WINDOW.size
	window.add_theme_stylebox_override("panel", UiKit.panel("panel_window", Vector4(12, 8, 12, 8)))
	add_child(window)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	window.add_child(column)
	_day_label = UiKit.heading("End of Day")
	column.add_child(_day_label)
	column.add_child(UiKit.rule(196))
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UiKit.panel("panel_inset", Vector4(8, 4, 8, 4)))
	column.add_child(body)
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
	_day_label.text = "End of Day %d" % _day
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
