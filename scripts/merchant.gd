class_name Merchant
extends RefCounted
## The merchant behind the Book's Sell tab (SellTab): buys herbs and potions
## on the spot, below customer prices. Prices come from data/config.json
## "merchant": herb_price (gold per herb) and potion_share (the part of a
## potion's customer price paid for it, at least 1g).
## A potion sold here comes off a display table (the one holding most of
## that kind), else from the queue of potions waiting for a table
## (PotionDisplay.waiting), else straight from the Inventory.


static func price_of(id: String) -> int:
	if Inventory.is_potion(id):
		var price: int = Inventory.type_info(id).get("price", 0)
		return maxi(1, floori(price * float(Config.get_value("merchant.potion_share", 0.6))))
	return int(Config.get_value("merchant.herb_price", 5))


## How many of an item there are to sell.
static func sellable(tree: SceneTree, id: String) -> int:
	if Inventory.is_potion(id):
		return Inventory.count(id) + PotionDisplay.waiting.count(id)
	return Inventory.count(id)


## Sells one; returns the gold paid (0 if there was none to sell).
static func sell_one(tree: SceneTree, id: String) -> int:
	if not _take(tree, id):
		return 0
	var gold := price_of(id)
	Inventory.add("gold", gold)
	Ledger.record_merchant(gold)
	print("Sold a %s to the merchant for %dg" % [Inventory.display_name(id), gold])
	return gold


static func _take(tree: SceneTree, id: String) -> bool:
	if not Inventory.is_potion(id):
		return Inventory.remove_all({id: 1})
	var waiting := PotionDisplay.waiting.find(id)
	if waiting >= 0:
		PotionDisplay.waiting.remove_at(waiting)
		return true
	var best: PotionDisplay = null
	for shelf in PotionDisplay.all(tree):
		if shelf.count_of(id) > 0 and (best == null or shelf.count_of(id) > best.count_of(id)):
			best = shelf
	if best:
		return best.take(id)
	return Inventory.remove_all({id: 1})
