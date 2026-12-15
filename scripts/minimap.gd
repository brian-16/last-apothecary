extends CanvasLayer
## The minimap in the top right corner: the Garden (left) and the Store
## (right) side by side as they join, one pixel per 16 px cell, with both
## doorways between them bridged across the gap. Each cell takes the
## average colour of its floor tile (grass, cobbles, wood, walls), cells the
## walk grid marks solid (furniture, stones) are shaded darker, and live
## markers sit on top: doorways (amber), the Cauldron and Seed Forge
## (violet), display tables (cyan), counters (orange), harvest baskets
## (yellow), workers (blue), customers (pink) and the player (a blinking
## white dot). The room the player is in gets a bright frame. It never
## takes the mouse, so it can't get in the way of play.

## Gap (px) between the two rooms on the map, where the doorways bridge.
const GAP := 5
## Padding inside the frame.
const PAD := 3
## Garden rows sit this far below the Store's on the map (cells), so both
## doorway bridges stay short.
const GARDEN_DROP := -2
## Where the map's frame sits: right edge MARGIN.x in from the screen's,
## top MARGIN.y down (under the HUD plank and the potion strip).
const MARGIN := Vector2(4, 30)
const REBUILD_TIME := 1.5
const REDRAW_TIME := 0.1

const FRAME_DIM := Color(0.18, 0.12, 0.07, 0.85)
const FRAME_LIT := Color(1.0, 0.86, 0.45, 1.0)
const DOOR := Color(1.0, 0.72, 0.2)
const STATION := Color(0.78, 0.45, 1.0)
const SHELF := Color(0.35, 0.9, 1.0)
const COUNTER := Color(1.0, 0.55, 0.2)
const BASKET := Color(1.0, 0.92, 0.3)
const WORKER := Color(0.45, 0.7, 1.0)
const CUSTOMER := Color(1.0, 0.5, 0.75)
const PLAYER := Color(1, 1, 1)
const PLAYER_EDGE := Color(0.1, 0.05, 0.02)

var _main: Node
var _store: Room
var _garden: Room
var _view: Control
var _map: TextureRect
var _texture: ImageTexture
var _origins: Dictionary = {}  # Room -> map pixel of its cell (0, 0)
var _tile_colors: Dictionary = {}  # [texture rid, region] -> Color
var _atlas_images: Dictionary = {}  # texture rid -> Image
var _rebuild_left := 0.0
var _redraw_left := 0.0
var _time := 0.0


func _ready() -> void:
	layer = 5
	_main = get_parent()
	var rooms := _main.get_node_or_null("Rooms")
	if rooms == null:
		return
	for room: Room in rooms.get_children():
		if room.room_id == &"store":
			_store = room
		elif room.room_id == &"garden":
			_garden = room
	if _store == null or _garden == null:
		return
	var top := mini(0, GARDEN_DROP)
	_origins[_garden] = Vector2i(PAD, PAD + GARDEN_DROP - top)
	_origins[_store] = Vector2i(PAD + _garden.cols + GAP, PAD - top)
	var size := Vector2i(PAD * 2 + _garden.cols + GAP + _store.cols,
		PAD * 2 + maxi(_garden.rows + GARDEN_DROP, _store.rows) - top)

	var frame := Panel.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", UiKit.box("panel_flat", Vector4i(4, 4, 4, 4)))
	frame.self_modulate = Color(0.42, 0.3, 0.2, 0.92)
	frame.size = Vector2(size + Vector2i(4, 4))
	frame.anchor_left = 1.0
	frame.anchor_right = 1.0
	frame.offset_left = -MARGIN.x - frame.size.x
	frame.offset_right = -MARGIN.x
	frame.offset_top = MARGIN.y
	frame.offset_bottom = MARGIN.y + frame.size.y
	add_child(frame)
	_map = TextureRect.new()
	_map.name = "Map"
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.position = Vector2(2, 2)
	_map.size = Vector2(size)
	_map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(_map)
	_view = Control.new()
	_view.name = "Markers"
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.position = _map.position
	_view.size = _map.size
	_view.draw.connect(_draw_markers)
	frame.add_child(_view)
	_rebuild.call_deferred()


func _process(delta: float) -> void:
	if _view == null:
		return
	_time += delta
	_rebuild_left -= delta
	if _rebuild_left <= 0.0:
		_rebuild()
	_redraw_left -= delta
	if _redraw_left <= 0.0:
		_redraw_left = REDRAW_TIME
		_view.queue_redraw()


## Where a global point lands on the map (pixel), or null outside both rooms.
func map_point(global_point: Vector2) -> Variant:
	for room: Room in _origins:
		if room.contains(global_point):
			var local := room.to_local(global_point) / Room.CELL
			return Vector2(_origins[room]) + local
	return null


# --- The base picture -------------------------------------------------------------

## Repaints the rooms' floors (furniture comes and goes, so this repeats).
func _rebuild() -> void:
	_rebuild_left = REBUILD_TIME
	var image := Image.create_empty(int(_map.size.x), int(_map.size.y), false, Image.FORMAT_RGBA8)
	for room: Room in _origins:
		_paint_room(image, room, _origins[room])
	_paint_bridges(image)
	if _texture == null or _texture.get_size() != Vector2(image.get_size()):
		_texture = ImageTexture.create_from_image(image)
		_map.texture = _texture
	else:
		_texture.update(image)


func _paint_room(image: Image, room: Room, origin: Vector2i) -> void:
	var layers: Array[TileMapLayer] = []
	for child in room.get_children():
		if child is TileMapLayer:
			layers.append(child)
	for y in room.rows:
		for x in room.cols:
			var cell := Vector2i(x, y)
			var color := Color(0.3, 0.3, 0.3)
			for tiles in layers:  # later layers (terrace walls) paint over
				var tile_color: Variant = _tile_color(tiles, cell)
				if tile_color != null:
					color = tile_color
			if not room.is_cell_open(cell):
				color = color.darkened(0.45)
			image.set_pixelv(origin + cell, color)


## The two doorways bridged across the gap: a one-pixel walkway from each
## Garden door, stepping to the matching Store door.
func _paint_bridges(image: Image) -> void:
	for door in _garden.get_doors():
		var target := _store.get_node_or_null("Spawns/" + String(door.arrive_at if door.arrive_at != &"" else &"garden")) as Node2D
		var a: Variant = map_point(door.global_position)
		var b: Variant = map_point(target.global_position) if target else null
		if a == null or b == null:
			continue
		var from := Vector2i(a as Vector2)
		var to := Vector2i(b as Vector2)
		var mid := from.x + 1 + int(GAP / 2.0)
		for x in range(from.x, mid + 1):
			image.set_pixel(x, from.y, DOOR.darkened(0.35))
		for y in range(mini(from.y, to.y), maxi(from.y, to.y) + 1):
			image.set_pixel(mid, y, DOOR.darkened(0.35))
		for x in range(mid, _origins[_store].x + 1):
			image.set_pixel(x, to.y, DOOR.darkened(0.35))


## Average colour of the tile drawn in a cell (cached per tile), or null
## if the layer has nothing there.
func _tile_color(tiles: TileMapLayer, cell: Vector2i) -> Variant:
	var source_id := tiles.get_cell_source_id(cell)
	if source_id < 0 or tiles.tile_set == null:
		return null
	var source := tiles.tile_set.get_source(source_id) as TileSetAtlasSource
	if source == null or source.texture == null:
		return null
	var coords := tiles.get_cell_atlas_coords(cell)
	var region := source.get_tile_texture_region(coords)
	var key := [source.texture.get_rid(), region]
	if _tile_colors.has(key):
		return _tile_colors[key]
	var picture: Image = _atlas_images.get(source.texture.get_rid())
	if picture == null:
		picture = source.texture.get_image()
		if picture == null:
			return null
		if picture.is_compressed():
			picture.decompress()
		_atlas_images[source.texture.get_rid()] = picture
	var sum := Color(0, 0, 0, 0)
	var count := 0
	for py in range(region.position.y, region.end.y):
		for px in range(region.position.x, region.end.x):
			var c := picture.get_pixel(px, py)
			if c.a > 0.5:
				sum += c
				count += 1
	var average: Variant = null
	if count > 0:
		average = Color(sum.r / count, sum.g / count, sum.b / count, 1.0)
	_tile_colors[key] = average
	return average


# --- Live markers -----------------------------------------------------------------

func _draw_markers() -> void:
	var tree := get_tree()
	# A bright frame round the room the player is in.
	var here: Room = _main.call("current_room") if _main.has_method("current_room") else null
	for room: Room in _origins:
		var rect := Rect2(Vector2(_origins[room]) - Vector2.ONE, Vector2(room.cols, room.rows) + Vector2(2, 2))
		_view.draw_rect(rect, FRAME_LIT if room == here else FRAME_DIM, false, 1.0)
	for room: Room in _origins:
		for door in room.get_doors():
			_mark(door.global_position, DOOR, Vector2(1, 3))
	for node in tree.get_nodes_in_group("stations"):
		_mark((node as Node2D).global_position + Vector2(0, -6), STATION, Vector2(2, 2))
	for shelf in PotionDisplay.all(tree):
		_mark(shelf.global_position + Vector2(0, -4), SHELF, Vector2(2, 2))
	for counter in CustomerCounter.all(tree):
		_mark(counter.global_position + Vector2(0, -6), COUNTER, Vector2(2, 1))
	for basket in HarvestBasket.all(tree):
		_mark(basket.global_position + Vector2(0, -6), BASKET, Vector2(2, 2))
	for node in tree.get_nodes_in_group("customers"):
		_mark((node as Node2D).global_position, CUSTOMER, Vector2.ONE)
	for node in tree.get_nodes_in_group("workers"):
		_mark((node as Node2D).global_position, WORKER, Vector2(2, 2))
	var player := tree.get_first_node_in_group("player") as Node2D
	if player:
		var p: Variant = map_point(player.global_position)
		if p != null:
			var at := (p as Vector2).floor()
			_view.draw_rect(Rect2(at - Vector2(2, 2), Vector2(5, 5)), PLAYER_EDGE)
			var lit := fmod(_time, 1.0) < 0.7
			_view.draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), PLAYER if lit else PLAYER.darkened(0.3))


## A marker (size in map pixels) centred on a global point, if it's on the map.
func _mark(global_point: Vector2, color: Color, size: Vector2) -> void:
	var p: Variant = map_point(global_point)
	if p == null:
		return
	var at := ((p as Vector2) - size / 2.0).round()
	_view.draw_rect(Rect2(at, size), color)
