class_name Crop
extends TextureRect
## A garden plot: one tile of tilled soil holding a single plant of one herb
## type (Inventory.herb_types: Mint, Root...; its "crop" texture is the
## mature plant). The garden has a row of them on each terrace. Starts EMPTY; once
## planted it grows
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

var _stage_time: float
var _elapsed := 0.0
var _plants: Array[Sprite2D] = []
var _sway: Tween


func _ready() -> void:
	_stage_time = Config.get_value("crops.stage_time", 30.0)
	for child in $Plants.get_children():
		_plants.append(child as Sprite2D)
	_set_stage(Stage.EMPTY)


func is_empty() -> bool:
	return stage == Stage.EMPTY


func is_ready() -> bool:
	return stage == Stage.READY


## Sows the bed with a herb type (a worker finished planting).
func plant(herb_id: String) -> void:
	herb = herb_id
	var crop_path: String = Inventory.type_info(herb_id).get("crop", "")
	if crop_path != "":
		ready_texture = load(crop_path)
	_elapsed = 0.0
	_set_stage(Stage.SEED)


## Picks the crop (a worker finished harvesting), leaving the bed empty;
## returns the herb type that was growing.
func harvest() -> String:
	var picked := herb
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
