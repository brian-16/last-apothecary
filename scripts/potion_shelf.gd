extends HBoxContainer
## HUD row listing each potion type in stock order: its icon and count,
## e.g. [icon] 2 (names would not fit seven types). Built from
## Inventory.potion_types.

var _labels: Dictionary = {}  # potion id -> Label


func _ready() -> void:
	for type in Inventory.potion_types:
		var icon := TextureRect.new()
		icon.texture = load(type.get("icon", "")) as Texture2D
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		_labels[type.id] = label
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	for type in Inventory.potion_types:
		var label: Label = _labels[type.id]
		label.text = str(Inventory.count(type.id))
		# Dim the types that are out of stock.
		label.modulate.a = 1.0 if Inventory.count(type.id) > 0 else 0.6
