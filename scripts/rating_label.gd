extends Label
## HUD text: "Stars: X.XX | Rep: Y".


func _ready() -> void:
	Rating.stars_changed.connect(func(_s: float) -> void: _refresh())
	Rating.reputation_changed.connect(func(_r: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	text = "Stars: %.2f | Rep: %d" % [Rating.stars, Rating.reputation]
