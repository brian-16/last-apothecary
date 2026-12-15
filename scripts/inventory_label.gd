extends Label
## Top-right HUD text: gold and seeds, e.g. "Gold: 10 | Seeds: 3". Herbs
## are in the Book (Seeds tab); potions in stock are shown per type by
## PotionShelf.


const FLASH_COLOR := Color(1.0, 0.85, 0.3)

var _flash: Tween


func _ready() -> void:
	add_to_group("gold_label")
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	var shown := "Gold: %d | Seeds: %d" % [Inventory.count("gold"), Inventory.count("seed")]
	if text != shown:
		text = shown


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
