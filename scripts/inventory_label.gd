extends Label
## Top-right HUD text: gold, the herb types in stock, seeds, e.g.
## "Gold: 10 | Mint 2 Root 1 | Seeds: 3" (with seven herb types only the
## ones you have are listed). Potions are shown per type by PotionShelf.


const FLASH_COLOR := Color(1.0, 0.85, 0.3)

var _flash: Tween


func _ready() -> void:
	add_to_group("gold_label")
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	var herbs: PackedStringArray = []
	for type in Inventory.herb_types:
		if Inventory.count(type.id) > 0:
			herbs.append("%s %d" % [type.name, Inventory.count(type.id)])
	if herbs.is_empty():
		herbs.append("No herbs")
	text = "Gold: %d | %s | Seeds: %d" % [
		Inventory.count("gold"), " ".join(herbs), Inventory.count("seed")]


## Where the "Gold: N" part of the text is on screen (coins fly there).
func gold_screen_position() -> Vector2:
	var font := get_theme_font("font")
	var size_px := get_theme_font_size("font_size")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var gold_width := font.get_string_size(text.get_slice("|", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var left := global_position.x + size.x - width  # right-aligned text
	return Vector2(left + gold_width * 0.5, global_position.y + size.y * 0.5)


## A quick gold flash as a coin lands.
func flash() -> void:
	if _flash:
		_flash.kill()
	modulate = FLASH_COLOR * 1.3
	_flash = create_tween()
	_flash.tween_property(self, "modulate", Color.WHITE, 0.25)
