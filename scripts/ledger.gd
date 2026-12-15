class_name Ledger
extends RefCounted
## Today's money, for the End of Day summary: what sales brought in, what
## was spent on building, seeds and hiring, what the merchant paid and
## selling furniture brought back, and the wages paid at dusk.
## Reset at the start of each day (DayCycle). Static, so anything that moves
## gold just calls Ledger.record_*().

static var sales := 0
static var sale_count := 0
static var build_spent := 0
static var seed_spent := 0
static var hire_spent := 0
static var wages := 0
static var wage_workers := 0
static var refunds := 0
static var merchant := 0
## Customers who left unserved today (gave up waiting, or at a door the
## player closed): with sale_count, the day's Customer Satisfaction.
static var walkouts := 0
## Tips Lucky workers got serving customers (gold, and how many).
static var tips := 0
static var tip_count := 0
## Lucky Potions sold today, and the extra gold their bonus price brought
## (already part of sales).
static var lucky_sales := 0
static var lucky_bonus := 0
## What each worker did today (End of Day, Workers page): worker instance
## id -> {name, look, role, served, gold, tips, crafted, lucky, fused,
## harvested, planted, order, id}. A worker fired during the day keeps its line.
static var workers := {}


static func reset() -> void:
	sales = 0
	sale_count = 0
	build_spent = 0
	seed_spent = 0
	hire_spent = 0
	wages = 0
	wage_workers = 0
	refunds = 0
	merchant = 0
	walkouts = 0
	tips = 0
	tip_count = 0
	lucky_sales = 0
	lucky_bonus = 0
	workers = {}


static func record_walkout() -> void:
	walkouts += 1


## Share of today's customers who were served (0..1), or -1 if none came.
static func satisfaction() -> float:
	var total := sale_count + walkouts
	return float(sale_count) / total if total > 0 else -1.0


## A sale of amount gold; lucky if it was a Lucky Potion, whose bonus is
## the part of amount above the regular price.
static func record_sale(amount: int, lucky := false, bonus := 0) -> void:
	sales += amount
	sale_count += 1
	if lucky:
		lucky_sales += 1
		lucky_bonus += bonus


static func regular_sales() -> int:
	return sale_count - lucky_sales


static func record_tip(amount: int) -> void:
	tips += amount
	tip_count += 1


static func record_build(amount: int) -> void:
	build_spent += amount


static func record_seeds(amount: int) -> void:
	seed_spent += amount


static func record_hire(amount: int) -> void:
	hire_spent += amount


static func record_wages(amount: int, workers: int) -> void:
	wages += amount
	wage_workers = workers


## Gold back from selling furniture.
static func record_refund(amount: int) -> void:
	refunds += amount


## Gold from selling herbs and potions to the merchant (Book: Sell).
static func record_merchant(amount: int) -> void:
	merchant += amount


static func spent() -> int:
	return build_spent + seed_spent + hire_spent


static func net() -> int:
	return sales + tips + merchant + refunds - spent() - wages


# --- Per worker -----------------------------------------------------------------

## A worker's line for today (made on first use; its name and job follow
## the worker until the day ends).
static func worker_line(worker: Node) -> Dictionary:
	var id := worker.get_instance_id()
	if not workers.has(id):
		workers[id] = {"name": "", "look": &"", "role": "", "served": 0, "gold": 0, "tips": 0,
			"crafted": 0, "lucky": 0, "fused": 0, "harvested": 0, "planted": 0, "order": workers.size(),
			"id": id}
	var line: Dictionary = workers[id]
	line.name = String(worker.call("display_name"))
	line.look = worker.get("look")
	line.role = String(worker.get("assignment_name"))
	return line


## A worker sold a potion for gold (tip on top, if any).
static func record_worker_sale(worker: Node, gold: int, tip: int) -> void:
	if worker == null or not is_instance_valid(worker):
		return
	var line := worker_line(worker)
	line.served += 1
	line.gold += gold + tip
	line.tips += tip


## A worker finished a station job making count items (potions at the
## Cauldron, seeds at the Seed Forge); lucky if the batch was doubled or a
## Lucky Potion came out.
static func record_worker_craft(worker: Node, count: int, potions: bool, lucky: bool) -> void:
	if worker == null or not is_instance_valid(worker):
		return
	var line := worker_line(worker)
	if potions:
		line.crafted += count
	else:
		line.fused += count
	if lucky:
		line.lucky += 1


static func record_worker_harvest(worker: Node) -> void:
	if worker and is_instance_valid(worker):
		worker_line(worker).harvested += 1


static func record_worker_plant(worker: Node) -> void:
	if worker and is_instance_valid(worker):
		worker_line(worker).planted += 1


## Today's worker lines, in the order they first did something, with every
## worker still on staff included (idle ones show zeros).
static func worker_lines(tree: SceneTree) -> Array[Dictionary]:
	for node in tree.get_nodes_in_group("workers"):
		if not node.is_queued_for_deletion():
			worker_line(node)
	var out: Array[Dictionary] = []
	for id: int in workers:
		out.append(workers[id])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.order < b.order)
	return out
