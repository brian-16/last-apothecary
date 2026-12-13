extends Label
## Top-right HUD text: gold, each herb type, seeds, e.g.
## "Gold: 10 | Mint: 2 Root: 1 Bloom: 0 | Seeds: 0". Potions are shown per
## type by PotionShelf.


func _ready() -> void:
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	var herbs: PackedStringArray = []
	for type in Inventory.herb_types:
		herbs.append("%s: %d" % [type.name, Inventory.count(type.id)])
	text = "Gold: %d | %s | Seeds: %d" % [
		Inventory.count("gold"), " ".join(herbs), Inventory.count("seed")]
