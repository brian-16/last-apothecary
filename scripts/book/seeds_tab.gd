class_name SeedsTab
extends BookTab
## Seeds (I): the seeds you own on the left page ("Mint Seed x2" with its
## seed-bag icon), your harvested herbs on the right. Both update as seeds
## are bought, fused or planted and herbs harvested or brewed.

var _left: VBoxContainer
var _right: VBoxContainer


func title() -> String:
	return "Seeds"


func build(left: VBoxContainer, right: VBoxContainer) -> void:
	_left = left
	_right = right
	refresh()


func refresh() -> void:
	if _left == null:
		return
	_fill(_left, "Seeds", Inventory.seed_types, "No seeds - buy some in the Shop (B)",
		"Garden workers plant these in empty plots")
	_fill(_right, "Herbs", Inventory.herb_types, "No herbs yet - plant seeds and harvest",
		"Brew herbs into potions at a Cauldron")


func _fill(page: VBoxContainer, heading: String, types: Array[Dictionary], empty: String, footer: String) -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	page.add_child(UiKit.heading(heading))
	page.add_child(UiKit.rule(BookUI.PAGE_SIZE.x))
	var list := scroll_list(page)
	var shown := 0
	for type in types:
		var n := Inventory.count(type.id)
		if n <= 0:
			continue
		var r := row(list)
		var box := r.get_child(0) as HBoxContainer
		box.add_child(UiKit.icon(type.get("icon", "")))
		box.add_child(fill_label(type.name))
		box.add_child(UiKit.label("x%d" % n))
		shown += 1
	if shown == 0:
		list.add_child(hint(empty))
	page.add_child(hint(footer))
