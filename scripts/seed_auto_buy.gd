class_name SeedAutoBuy
extends Node
## Auto-buy for seeds (switched on per seed in the Book's Shop). About once
## a second it tops up each seed with auto-buy on, but only when all of
## these hold:
##  - the herb the seed grows is below its cap (Inventory.herb_cap), so a
##    full herb's seeds aren't bought;
##  - the seed count is below seed_shop.auto_buy_threshold (1: it has run
##    out);
##  - there's gold to spare above seed_shop.auto_buy_gold_reserve (50g).
## It then buys up to seed_shop.auto_buy_restock_to (20) of that seed, as
## many as the gold above the reserve allows. Purchases count as seed
## spending in the Ledger. Added to the tree by Main.

## Seconds between checks.
const CHECK_TIME := 1.0

## seed id -> stock to restock up to.
static var targets: Dictionary = {}

var _check_left := 0.0


static func is_on(seed_id: String) -> bool:
	return targets.has(seed_id)


## Turns auto-buy on (to the configured restock level) or off for a seed.
static func set_auto(seed_id: String, on: bool) -> void:
	if on:
		targets[seed_id] = restock_to()
	else:
		targets.erase(seed_id)


static func threshold() -> int:
	return int(Config.get_value("seed_shop.auto_buy_threshold", 1))


## The rules in short lines, for tooltips.
static func describe() -> String:
	var when := "When you run out" if threshold() <= 1 else "Below %d" % threshold()
	return "%s, buys up to %d\nSkips it while its herb is full\nAlways keeps %dg spare" % [
		when, restock_to(), gold_reserve()]


static func restock_to() -> int:
	return int(Config.get_value("seed_shop.auto_buy_restock_to", 20))


static func gold_reserve() -> int:
	return int(Config.get_value("seed_shop.auto_buy_gold_reserve", 50))


func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_TIME
	for seed_id: String in targets.keys():
		restock(seed_id)


## Tops up one seed if the auto-buy rules allow it; returns how many were
## bought.
static func restock(seed_id: String) -> int:
	if not targets.has(seed_id):
		return 0
	var herb: String = Inventory.type_info(seed_id).get("herb", "")
	if herb != "" and Inventory.herb_room(herb) <= 0:
		return 0  # that herb is at its cap: no more seeds for it
	var have := Inventory.count(seed_id)
	if have >= threshold():
		return 0
	var price := maxi(int(Inventory.type_info(seed_id).get("price", 10)), 1)
	var spare := Inventory.count("gold") - gold_reserve()
	var n := mini(int(targets[seed_id]) - have, floori(spare / float(price)))
	if n <= 0:
		return 0
	var bought := buy(seed_id, n)
	if bought > 0:
		Config.log_event("Auto-buy: %d %s (now %d, %dg left)" % [
			bought, Inventory.display_name(seed_id), Inventory.count(seed_id), Inventory.count("gold")])
	return bought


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
