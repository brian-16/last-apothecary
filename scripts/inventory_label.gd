extends Label
## Top-right HUD text: "Gold: G | Herbs: X | Potions: Y | Seeds: Z".


func _ready() -> void:
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	text = "Gold: %d | Herbs: %d | Potions: %d | Seeds: %d" % [
		Inventory.count("gold"), Inventory.count("herb"),
		Inventory.count("potion"), Inventory.count("seed")]
