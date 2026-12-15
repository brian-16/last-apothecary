extends CanvasLayer
## The minimap on the left, under the HUD plank: the room the player is in
## (the Store or the Garden), one pixel per 16 px cell, under the room's
## name. It switches when the player goes through a door. Each cell takes
## the average colour of its floor tile (grass, cobbles, wood, walls), cells
## the walk grid marks solid (furniture, stones) are shaded darker, and live
## markers sit on top: doorways (amber), the Cauldron and Seed Forge
## (violet), display tables (cyan), counters (orange), harvest baskets
## (yellow), workers (blue), customers (pink) and the player (a blinking
## white dot). It never takes the mouse, so it can't get in the way of play.

## Padding round the map inside the frame.
const PAD := 3
## Height of the room-name strip above the map.
const TITLE_HEIGHT := 11
## Where the frame's top-left corner sits (under the HUD plank, left side).
const MARGIN := Vector2(4, 20)
const REBUILD_TIME := 1.5
const REDRAW_TIME := 0.1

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
var _room: Room  # the room shown
var _frame: Panel
var _title: Label
var _map: TextureRect
var _view: Control
var _texture: ImageTexture
var _tile_colors: Dictionary = {}  # [texture rid, region] -> Color
var _atlas_images: Dictionary = {}  # texture rid -> Image
var _rebuild_left := 0.0
var _redraw_left := 0.0
var _time := 0.0


func _ready() -> void:
	layer = 5
	_main = get_parent()
	_frame = Panel.new()
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", UiKit.box("panel_flat", Vector4i(4, 4, 4, 4)))
	_frame.self_modulate = Color(0.42, 0.3, 0.2, 0.92)
	_frame.position = MARGIN
	_frame.visible = false
	add_child(_frame)
	_title = UiKit.label("", UiKit.BUTTON_TEXT)
	_title.name = "Title"
	_title.position = Vector2(PAD, 0)
	_title.size = Vector2(0, TITLE_HEIGHT)
	_frame.add_child(_title)
	_map = TextureRect.new()
	_map.name = "Map"
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.position = Vector2(PAD, TITLE_HEIGHT)
	_map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame.add_child(_map)
	_view = Control.new()
	_view.name = "Markers"
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.position = _map.position
	_view.draw.connect(_draw_markers)
	_frame.add_child(_view)


func _process(delta: float) -> void:
	_time += delta
	var here := _current_room()
	if here != _room:
		_show_room(here)
	if _room == null:
		return
	_rebuild_left -= delta
	if _rebuild_left <= 0.0:
		_rebuild()
	_redraw_left -= delta
	if _redraw_left <= 0.0:
		_redraw_left = REDRAW_TIME
		_view.queue_redraw()


## The room shown now (the player's), or null before the rooms are up.
func shown_room() -> Room:
	return _room


func _current_room() -> Room:
	if _main and _main.has_method("current_room"):
		return _main.call("current_room") as Room
	return null


func _show_room(room: Room) -> void:
	_room = room
	_frame.visible = room != null
	if room == null:
		return
	_title.text = String(room.room_id).capitalize()
	var map_size := Vector2(room.cols, room.rows)
	_map.size = map_size
	_view.size = map_size
	_frame.size = Vector2(map_size.x + PAD * 2, map_size.y + TITLE_HEIGHT + PAD)
	_rebuild()
	_view.queue_redraw()


## Where a global point lands on the map (pixel), or null outside the room.
func map_point(global_point: Vector2) -> Variant:
	if _room == null or not _room.contains(global_point):
		return null
	return _room.to_local(global_point) / Room.CELL


# --- The base picture -------------------------------------------------------------

## Repaints the room's floor (furniture comes and goes, so this repeats).
func _rebuild() -> void:
	_rebuild_left = REBUILD_TIME
	var image := Image.create_empty(_room.cols, _room.rows, false, Image.FORMAT_RGBA8)
	var layers: Array[TileMapLayer] = []
	for child in _room.get_children():
		if child is TileMapLayer:
			layers.append(child)
	for y in _room.rows:
		for x in _room.cols:
			var cell := Vector2i(x, y)
			var color := Color(0.3, 0.3, 0.3)
			for tiles in layers:  # later layers (terrace walls) paint over
				var tile_color: Variant = _tile_color(tiles, cell)
				if tile_color != null:
					color = tile_color
			if not _room.is_cell_open(cell):
				color = color.darkened(0.45)
			image.set_pixelv(cell, color)
	if _texture == null or _texture.get_size() != Vector2(image.get_size()):
		_texture = ImageTexture.create_from_image(image)
		_map.texture = _texture
	else:
		_texture.update(image)


## Average colour of the tile drawn in a cell (cached per tile), or null
## if the layer has nothing there.
func _tile_color(tiles: TileMapLayer, cell: Vector2i) -> Variant:
	var source_id := tiles.get_cell_source_id(cell)
	if source_id < 0 or tiles.tile_set == null:
		return null
	var source := tiles.tile_set.get_source(source_id) as TileSetAtlasSource
	if source == null or source.texture == null:
		return null
	var region := source.get_tile_texture_region(tiles.get_cell_atlas_coords(cell))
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
	if _room == null:
		return
	var tree := get_tree()
	for door in _room.get_doors():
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


## A marker (size in map pixels) centred on a global point, if it's in the
## room shown.
func _mark(global_point: Vector2, color: Color, size: Vector2) -> void:
	var p: Variant = map_point(global_point)
	if p == null:
		return
	var at := ((p as Vector2) - size / 2.0).round()
	_view.draw_rect(Rect2(at, size), color)
