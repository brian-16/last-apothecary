extends Label
## Top-right HUD text: gold, the herb types in stock, seeds, e.g.
## "Gold: 10 | Mint 2 Root 1 | Seeds: 3" (with seven herb types only the
## ones you have are listed). Potions are shown per type by PotionShelf.


func _ready() -> void:
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	var herbs: PackedStringArray = []
	for type in Inventory.herb_types:
		if Inventory.count(type.id) > 0:
			herbs.append("%s %d" % [type.name, Inventory.count(type.id)])
	if herbs.is_empty():
		herbs.append("No herbs")
	text = "Gold: %d | %s | Seeds: %d" % [
		Inventory.count("gold"), " ".join(herbs), Inventory.count("seed")]
