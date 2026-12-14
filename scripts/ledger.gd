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
