extends Label
## HUD rating: a row of five stars filled to the shop's Stars, then
## "X.XX | Rep: Y". Past five, the prestige stars (up to two more, see
## Rating.star_cap) are drawn in glowing violet stacked over the end of the
## row, each overlapping the one before, so a 6.5-star shop shows five gold
## stars with one and a half violet ones on top. While Reputation is under
## the prestige bar the Rep readout shows how far it is ("Rep: 320/500").
## The stars are drawn as whole pixels (a pixel is lit if its centre falls in
## the shape), so they look the same however the screen is scaled: zoomed
## out the game renders at the window's resolution, where smooth polygons
## would come out finer than the rest of the HUD.

const STAR_COUNT := 5
const STAR_STEP := 8.0
const OUTER := 3.6
const INNER := 1.5
## Where the first star's centre sits in the label.
const FIRST := Vector2(5, 8)
## Each prestige star's offset from the one before it (the first is from
## the fifth gold star): overlapping, a little higher.
const PRESTIGE_STEP := Vector2(5, 0)
const PRESTIGE_LIFT := Vector2(5, -2)
const GOLD := Color(1.0, 0.82, 0.25)
const EMPTY := Color(0.25, 0.18, 0.12)
const PRESTIGE := Color(0.78, 0.45, 1.0)
const GLOW := Color(0.85, 0.55, 1.0, 0.22)
const OUTLINE := Color(0.12, 0.08, 0.05)

var _time := 0.0


func _ready() -> void:
	Rating.stars_changed.connect(func(_s: float) -> void: _refresh())
	Rating.reputation_changed.connect(func(_r: int) -> void: _refresh())
	var margin := StyleBoxEmpty.new()
	margin.content_margin_left = FIRST.x + STAR_STEP * (STAR_COUNT - 1) + PRESTIGE_LIFT.x \
			+ PRESTIGE_STEP.x * 2.0 + 8.0
	add_theme_stylebox_override("normal", margin)
	_refresh()


func _process(delta: float) -> void:
	if Rating.stars > STAR_COUNT:
		_time += delta
		queue_redraw()  # the prestige glow pulses


func _refresh() -> void:
	var rep := "Rep: %d" % Rating.reputation
	if not Rating.prestige_unlocked():
		rep += "/%d" % Rating.prestige_rep()
	text = "%.2f | %s" % [Rating.stars, rep]
	tooltip_text = "Stars %.2f of %.0f%s" % [Rating.stars, Rating.star_cap(),
		"" if Rating.prestige_unlocked() else
		"  (%d Reputation unlocks prestige stars past 5)" % Rating.prestige_rep()]
	queue_redraw()


## How full each prestige star is (0..1), for the current Stars.
static func prestige_fill(stars: float) -> Array[float]:
	var out: Array[float] = []
	for i in 2:
		out.append(clampf(stars - STAR_COUNT - i, 0.0, 1.0))
	return out


func _draw() -> void:
	var stars := Rating.stars
	for i in STAR_COUNT:
		var centre := FIRST + Vector2(STAR_STEP * i, 0)
		_draw_star(centre, clampf(stars - i, 0.0, 1.0), GOLD, EMPTY)
	var centre := FIRST + Vector2(STAR_STEP * (STAR_COUNT - 1), 0) + PRESTIGE_LIFT
	var pulse := 0.75 + 0.25 * sin(_time * 4.0)
	for fill in prestige_fill(stars):
		if fill <= 0.0:
			break
		_fill_circle(centre, OUTER + 1.0, Color(GLOW, GLOW.a * pulse))
		_draw_star(centre, fill, PRESTIGE.lerp(Color.WHITE, 0.3 * pulse), Color(0.22, 0.12, 0.3))
		centre += PRESTIGE_STEP


## A five-pointed star filled from the left to `fill` (0..1).
func _draw_star(centre: Vector2, fill: float, color: Color, empty: Color) -> void:
	var points := PackedVector2Array()
	for k in 10:
		var radius := OUTER if k % 2 == 0 else INNER
		var angle := -PI / 2.0 + k * PI / 5.0
		points.append(centre + Vector2(cos(angle), sin(angle)) * radius)
	var outline := PackedVector2Array()
	for k in 10:
		var radius := (OUTER if k % 2 == 0 else INNER) + 0.9
		var angle := -PI / 2.0 + k * PI / 5.0
		outline.append(centre + Vector2(cos(angle), sin(angle)) * radius)
	_fill_pixels(outline, OUTLINE)
	_fill_pixels(points, empty)
	if fill <= 0.0:
		return
	var right := INF if fill >= 1.0 else centre.x - OUTER + OUTER * 2.0 * fill
	_fill_pixels(points, color, right)


## Lights each whole pixel whose centre is inside the polygon (and left of
## max_x), the way the GPU fills a polygon at the HUD's own resolution.
func _fill_pixels(polygon: PackedVector2Array, color: Color, max_x := INF) -> void:
	var box := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		box = box.expand(point)
	for y in range(floori(box.position.y), ceili(box.end.y)):
		for x in range(floori(box.position.x), ceili(box.end.x)):
			var c := Vector2(x + 0.5, y + 0.5)
			if c.x < max_x and Geometry2D.is_point_in_polygon(c, polygon):
				draw_rect(Rect2(x, y, 1, 1), color)


func _fill_circle(centre: Vector2, radius: float, color: Color) -> void:
	for y in range(floori(centre.y - radius), ceili(centre.y + radius)):
		for x in range(floori(centre.x - radius), ceili(centre.x + radius)):
			if Vector2(x + 0.5, y + 0.5).distance_to(centre) <= radius:
				draw_rect(Rect2(x, y, 1, 1), color)
