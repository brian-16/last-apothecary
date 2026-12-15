extends HBoxContainer
## HUD row listing each potion type in stock: its icon and count, e.g.
## [icon] 2 (names would not fit seven types). Types with none in stock are
## hidden. Built from Inventory.potion_types.

var _labels: Dictionary = {}  # potion id -> Label
var _icons: Dictionary = {}  # potion id -> TextureRect


func _ready() -> void:
	for type in Inventory.potion_types:
		var icon := TextureRect.new()
		icon.texture = load(type.get("icon", "")) as Texture2D
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
		_icons[type.id] = icon
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		_labels[type.id] = label
	Inventory.changed.connect(func(_item: String, _count: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	for type in Inventory.potion_types:
		var label: Label = _labels[type.id]
		var n := Inventory.count(type.id)
		var shown := str(n)
		if label.text != shown:  # untouched labels don't relayout the row
			label.text = shown
		if label.visible != (n > 0):
			label.visible = n > 0
			(_icons[type.id] as Control).visible = n > 0
