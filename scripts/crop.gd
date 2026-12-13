class_name Crop
extends TextureRect
## A garden plot: a tilled soil bed planted with a 3x3 grid of one crop.
## Grows SEED -> GROWING -> READY, crops.stage_time seconds per stage
## (data/config.json). Ready plants rustle until a worker harvests them,
## which replants the plot at SEED. Each plot starts at a random point in
## its cycle so they don't all ripen at once.

signal ripened(crop: Crop)

enum Stage { SEED, GROWING, READY }

const SWAY_ANGLE := 0.18  # radians either side
const SWAY_PERIOD := 1.2  # seconds per full rustle

@export var sprout_texture: Texture2D
@export var growing_texture: Texture2D
## The mature crop (cabbage, corn...).
@export var ready_texture: Texture2D

var stage: Stage = Stage.SEED

var _stage_time: float
var _elapsed := 0.0
var _plants: Array[Sprite2D] = []
var _sway: Tween


func _ready() -> void:
	_stage_time = Config.get_value("crops.stage_time", 10.0)
	for child in $Plants.get_children():
		_plants.append(child as Sprite2D)
	var start := randf() * _stage_time * Stage.READY
	_set_stage(int(start / _stage_time) as Stage)
	_elapsed = fmod(start, _stage_time)


func is_ready() -> bool:
	return stage == Stage.READY


## Picks the crop (a worker finished harvesting): replant at SEED.
func harvest() -> void:
	_elapsed = 0.0
	_set_stage(Stage.SEED)


func _process(delta: float) -> void:
	if stage == Stage.READY:
		return
	_elapsed += delta
	if _elapsed >= _stage_time:
		_elapsed -= _stage_time
		_set_stage((stage + 1) as Stage)
		if stage == Stage.READY:
			ripened.emit(self)


func _set_stage(value: Stage) -> void:
	stage = value
	var plant_texture: Texture2D = [sprout_texture, growing_texture, ready_texture][stage]
	for plant in _plants:
		plant.texture = plant_texture
	_set_rustling(stage == Stage.READY)


## Ready crops sway back and forth around their base, each plant slightly
## out of phase with its neighbours.
func _set_rustling(on: bool) -> void:
	if _sway:
		_sway.kill()
		_sway = null
	if not on:
		for plant in _plants:
			plant.rotation = 0.0
		return
	_sway = create_tween().set_loops()
	_sway.tween_method(_apply_sway, 0.0, TAU, SWAY_PERIOD)


func _apply_sway(phase: float) -> void:
	for i in _plants.size():
		_plants[i].rotation = sin(phase + i * 0.9) * SWAY_ANGLE
