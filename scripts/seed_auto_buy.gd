class_name SeedAutoBuy
extends Node
## Auto-buy for seeds (set per seed in the Book's Shop). When a seed with
## auto-buy on runs out, this buys it back up to its target amount (the
## amount chosen in the Shop, at most seed_shop.max_buy), as many as the
## gold allows. Purchases count as seed spending in
## the Ledger. Added to the tree by Main.

## seed id -> target stock to buy back up to.
static var targets: Dictionary = {}

var _pending := {}


static func is_on(seed_id: String) -> bool:
	return targets.has(seed_id)


static func set_auto(seed_id: String, target: int) -> void:
	if target <= 0:
		targets.erase(seed_id)
	else:
		targets[seed_id] = target


func _ready() -> void:
	Inventory.changed.connect(_on_changed)


func _on_changed(item: String, count: int) -> void:
	if count > 0 or not targets.has(item) or _pending.has(item):
		return
	_pending[item] = true
	_restock.call_deferred(item)


func _restock(seed_id: String) -> void:
	_pending.erase(seed_id)
	if not targets.has(seed_id) or Inventory.count(seed_id) > 0:
		return
	var bought := SeedAutoBuy.buy(seed_id, int(targets[seed_id]))
	var seed_name := Inventory.display_name(seed_id)
	if bought > 0:
		print("Auto-buy: restocked %d %s" % [bought, seed_name])
	else:
		print("Auto-buy: out of %s and not enough gold to restock" % seed_name)


## Buys up to amount of a seed (fewer if the gold runs short); returns how
## many were bought.
static func buy(seed_id: String, amount: int) -> int:
	var price := int(Inventory.type_info(seed_id).get("price", 10))
	var n := mini(amount, floori(Inventory.count("gold") / float(maxi(price, 1))))
	if n <= 0 or not Inventory.remove_all({"gold": price * n}):
		return 0
	Inventory.add(seed_id, n)
	Ledger.record_seeds(price * n)
	return n
