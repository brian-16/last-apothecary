extends Label
## Top-right HUD text: "Gold: G | Herbs: X | Seeds: Z". Potions are shown
## per type by PotionShelf.


func _ready() -> void:
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	text = "Gold: %d | Herbs: %d | Seeds: %d" % [
		Inventory.count("gold"), Inventory.count("herb"), Inventory.count("seed")]
