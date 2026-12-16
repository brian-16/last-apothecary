extends Node
## Stars (daily mood, 1.0-7.0) and Reputation (long-term, 0-1000) from
## design doc §5. Values and deltas come from data/config.json "rating".
## Five stars is the normal top: past it are two prestige stars, which the
## shop can only earn once Reputation reaches rating.prestige_rep (500).
## Below that Stars stop at 5.0 (and drop back to 5.0 if Reputation falls
## under the bar while above it).
## Reputation tier floor guard: a loss never takes reputation below
## (bottom of the current tier - 1).

signal stars_changed(stars: float)
signal reputation_changed(reputation: int)

var stars: float
var reputation := 0

var _min_stars: float
var _max_stars: float
var _normal_max: float
var _prestige_rep: int
var _max_rep: int
var _tiers: Array = []


func _ready() -> void:
	stars = Config.get_value("rating.starting_stars", 3.0)
	_min_stars = Config.get_value("rating.min_stars", 1.0)
	_max_stars = Config.get_value("rating.max_stars", 7.0)
	_normal_max = Config.get_value("rating.normal_max_stars", 5.0)
	_prestige_rep = int(Config.get_value("rating.prestige_rep", 500))
	_max_rep = int(Config.get_value("rating.max_rep", 1000))
	_tiers = Config.get_value("rating.tiers", [])


## Back to the starting Stars and no Reputation (a New Game).
func reset() -> void:
	reputation = 0
	stars = Config.get_value("rating.starting_stars", 3.0)
	reputation_changed.emit(reputation)
	stars_changed.emit(stars)


func add_stars(delta: float) -> void:
	set_stars(stars + delta)


## Sets Stars, clamped to what the shop's Reputation allows.
func set_stars(value: float) -> void:
	stars = clampf(value, _min_stars, star_cap())
	stars_changed.emit(stars)


func add_reputation(delta: int) -> void:
	var new_rep := reputation + delta
	if delta < 0:
		new_rep = maxi(new_rep, tier_floor(reputation) - 1)
	set_reputation(new_rep)


func set_reputation(value: int) -> void:
	reputation = clampi(value, 0, _max_rep)
	reputation_changed.emit(reputation)
	if stars > star_cap():
		set_stars(stars)


## The most Stars the shop can have now: 5.0, or 7.0 with enough Reputation.
func star_cap() -> float:
	return _max_stars if prestige_unlocked() else _normal_max


## True once Reputation lets Stars climb past five.
func prestige_unlocked() -> bool:
	return reputation >= _prestige_rep


## The normal top of the star scale (5).
func normal_max_stars() -> float:
	return _normal_max


func max_stars() -> float:
	return _max_stars


func prestige_rep() -> int:
	return _prestige_rep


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
