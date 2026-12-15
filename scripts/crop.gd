class_name Crop
extends TextureRect
## A garden plot: one tile of tilled soil holding a single plant of one herb
## type (Inventory.herb_types: Mint, Lavender...). A herb's "stages" (three
## textures: sprout, growing, ripe) draw its growth; herbs with only a
## "crop" texture use the shared sprout/growing art and that as the ripe
## plant. The garden starts with a few plots and the player places more
## (Build menu). A plot starts EMPTY. Nothing is sown until the player picks
## one of their seeds for it (E at the plot, SeedPopup): the seed is taken
## from the Inventory and the plot is RESERVED for it (a seed bag marks the
## tile) until a garden worker comes and plants it. Then it grows
## SEED -> GROWING -> READY,
## crops.stage_time seconds per stage (data/config.json). Ready plants
## rustle until a worker harvests them, which leaves the bed EMPTY again.

signal ripened(crop: Crop)

enum Stage { EMPTY, SEED, GROWING, READY }

const SWAY_ANGLE := 0.18  # radians either side
const SWAY_PERIOD := 1.2  # seconds per full rustle

@export var sprout_texture: Texture2D
@export var growing_texture: Texture2D
## The mature crop when the planted herb type has no "crop" texture.
@export var ready_texture: Texture2D

var stage: Stage = Stage.EMPTY
## Herb type id growing here ("" while empty).
var herb := ""
## Seed type id the player picked for this empty plot ("" if none).
var reserved_seed := ""

var _stage_time: float
var _elapsed := 0.0
var _plants: Array[Sprite2D] = []
var _sway: Tween
var _stage_textures: Array = []  # [sprout, growing, ripe] for this herb
var _marker: Sprite2D  # seed bag shown while reserved


func _ready() -> void:
	add_to_group("plots")
	_stage_time = Config.get_value("crops.stage_time", 30.0)
	for child in $Plants.get_children():
		_plants.append(child as Sprite2D)
	_set_stage(Stage.EMPTY)


func is_empty() -> bool:
	return stage == Stage.EMPTY


func is_ready() -> bool:
	return stage == Stage.READY


## Empty, with a seed picked and waiting for a worker to plant it.
func is_reserved() -> bool:
	return stage == Stage.EMPTY and reserved_seed != ""


## Empty and free for the player to pick a seed for.
func can_reserve() -> bool:
	return stage == Stage.EMPTY and reserved_seed == ""


## A seed is taken from the Inventory for this plot and it's held for a
## worker to plant. The player picking one leaves a seed-bag marker on the
## bed (show_marker); a Gardener grabbing one carries it over in its hand
## instead (no marker). Returns false if there's none left.
func reserve(seed_id: String, show_marker := true) -> bool:
	if not can_reserve() or not Inventory.remove_all({seed_id: 1}):
		return false
	reserved_seed = seed_id
	if not show_marker:
		return true
	if _marker == null:
		_marker = Sprite2D.new()
		_marker.name = "SeedMarker"
		_marker.position = Vector2(8, 8)
		_marker.scale = Vector2(0.75, 0.75)
		add_child(_marker)
	var icon: String = Inventory.type_info(seed_id).get("icon", "")
	_marker.texture = load(icon) as Texture2D if icon != "" else null
	_marker.visible = true
	return true


## The herb the reserved seed grows ("" if not reserved).
func reserved_herb() -> String:
	return Inventory.type_info(reserved_seed).get("herb", "") if reserved_seed != "" else ""


## Sows the bed with a herb type (a worker finished planting); clears the
## reservation.
func plant(herb_id: String) -> void:
	herb = herb_id
	reserved_seed = ""
	if _marker:
		_marker.visible = false
	var info := Inventory.type_info(herb_id)
	_stage_textures = []
	for path: String in info.get("stages", []):
		_stage_textures.append(load(path))
	var crop_path: String = info.get("crop", "")
	if crop_path != "":
		ready_texture = load(crop_path)
	_elapsed = 0.0
	_set_stage(Stage.SEED)


## A worker tugging at the plant: a quick squash-and-stretch jiggle.
func tug() -> void:
	var plants := $Plants as Node2D
	var jiggle := create_tween()
	jiggle.tween_property(plants, "scale", Vector2(1.15, 0.8), 0.06)
	jiggle.tween_property(plants, "scale", Vector2(0.9, 1.12), 0.08)
	jiggle.tween_property(plants, "scale", Vector2.ONE, 0.1)


## The ripe plant's texture (for the harvest pop), or null.
func plant_texture() -> Texture2D:
	return _plants[0].texture if not _plants.is_empty() else null


## Picks the crop (a worker finished harvesting), leaving the bed empty;
## returns the herb type that was growing.
func harvest() -> String:
	var picked := herb
	($Plants as Node2D).scale = Vector2.ONE
	if picked != "":
		get_tree().call_group("harvest_feed", "on_harvested", picked)
	herb = ""
	_elapsed = 0.0
	_set_stage(Stage.EMPTY)
	return picked


func _process(delta: float) -> void:
	if stage == Stage.EMPTY or stage == Stage.READY:
		return
	_elapsed += delta
	if _elapsed >= _stage_time:
		_elapsed -= _stage_time
		_set_stage((stage + 1) as Stage)
		if stage == Stage.READY:
			ripened.emit(self)


func _set_stage(value: Stage) -> void:
	stage = value
	var plant_texture: Texture2D = [null, sprout_texture, growing_texture, ready_texture][stage]
	if stage != Stage.EMPTY and _stage_textures.size() == 3:
		plant_texture = _stage_textures[stage - 1]
	for plant_sprite in _plants:
		plant_sprite.texture = plant_texture
	_set_rustling(stage == Stage.READY)


## Ready crops sway back and forth around their base, each plant slightly
## out of phase with its neighbours.
func _set_rustling(on: bool) -> void:
	if _sway:
		_sway.kill()
		_sway = null
	if not on:
		for plant_sprite in _plants:
			plant_sprite.rotation = 0.0
		return
	_sway = create_tween().set_loops()
	_sway.tween_method(_apply_sway, 0.0, TAU, SWAY_PERIOD)


func _apply_sway(phase: float) -> void:
	for i in _plants.size():
		_plants[i].rotation = sin(phase + i * 0.9) * SWAY_ANGLE
