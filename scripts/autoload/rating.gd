extends Node
## Stars (daily mood, 1.0-5.0) and Reputation (long-term, 0-1000) from
## design doc §5. Values and deltas come from data/config.json "rating".
## Reputation tier floor guard: a loss never takes reputation below
## (bottom of the current tier - 1).

signal stars_changed(stars: float)
signal reputation_changed(reputation: int)

var stars: float
var reputation := 0

var _min_stars: float
var _max_stars: float
var _max_rep: int
var _tiers: Array = []


func _ready() -> void:
	stars = Config.get_value("rating.starting_stars", 3.0)
	_min_stars = Config.get_value("rating.min_stars", 1.0)
	_max_stars = Config.get_value("rating.max_stars", 5.0)
	_max_rep = int(Config.get_value("rating.max_rep", 1000))
	_tiers = Config.get_value("rating.tiers", [])


func add_stars(delta: float) -> void:
	stars = clampf(stars + delta, _min_stars, _max_stars)
	stars_changed.emit(stars)


func add_reputation(delta: int) -> void:
	var new_rep := reputation + delta
	if delta < 0:
		new_rep = maxi(new_rep, tier_floor(reputation) - 1)
	reputation = clampi(new_rep, 0, _max_rep)
	reputation_changed.emit(reputation)


## A satisfied sale (design doc §5: +0.05 stars, walk-in +1 rep).
func record_sale() -> void:
	add_stars(Config.get_value("rating.sale_stars", 0.05))
	add_reputation(int(Config.get_value("rating.sale_rep", 1)))


## A walkout (design doc §5: -0.10 stars, -2 rep).
func record_walkout() -> void:
	add_stars(Config.get_value("rating.walkout_stars", -0.10))
	add_reputation(int(Config.get_value("rating.walkout_rep", -2)))


func tier_name(rep := reputation) -> String:
	var result := ""
	for t: Dictionary in _tiers:
		if rep >= int(t.get("min", 0)):
			result = t.get("name", "")
	return result


func tier_floor(rep := reputation) -> int:
	var floor_value := 0
	for t: Dictionary in _tiers:
		if rep >= int(t.get("min", 0)):
			floor_value = int(t.get("min", 0))
	return floor_value
