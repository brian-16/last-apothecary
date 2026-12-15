class_name Critters
extends RefCounted
## Puts the ambient wildlife in the rooms (Main calls populate once): a few
## pigeons on the sidewalk and in the yard outside the store and along the
## garden's edges, and bees buzzing round the garden plots. Patches are in
## each room's own coordinates.

## room_id -> list of [patch rect, pigeon count]
const PIGEON_PATCHES := {
	&"store": [
		[Rect2(860, 24, 14, 470), 3],  # sidewalk, beside the foot traffic
		[Rect2(572, 352, 248, 140), 3],  # the yard round the barrels
	],
	&"garden": [
		[Rect2(24, 308, 240, 20), 2],  # the path along the foot of the hill, left of the stairs
		[Rect2(300, 308, 260, 20), 2],  # and right of them
		[Rect2(600, 212, 220, 36), 1],  # on the way out to the store
		[Rect2(40, 448, 500, 14), 2],  # along the bottom hedge, below the meadow
		[Rect2(600, 250, 220, 50), 1],  # the ruined field
	],
}
const BEE_COUNT := 8
## Where the garden's bees may roam when not at a plot (garden coords):
## the lowest terrace and the meadow.
const BEE_AREA := Rect2(40, 190, 520, 260)


static func populate(rooms: Dictionary) -> void:
	for id: StringName in PIGEON_PATCHES:
		var room: Room = rooms.get(id)
		if room == null:
			continue
		for patch: Array in PIGEON_PATCHES[id]:
			var local: Rect2 = patch[0]
			var area := Rect2(room.to_global(local.position), local.size)
			for i in int(patch[1]):
				var pigeon := Pigeon.new()
				pigeon.name = "Pigeon%d" % (room.get_tree().get_nodes_in_group("pigeons").size() + 1)
				pigeon.area = area
				room.add_child(pigeon)
				pigeon.global_position = Vector2(randf_range(area.position.x, area.end.x),
						randf_range(area.position.y, area.end.y))
	var garden := rooms.get(&"garden") as Garden
	if garden:
		for i in BEE_COUNT:
			var bee := Bee.new()
			bee.name = "Bee%d" % (i + 1)
			bee.garden = garden
			bee.area = Rect2(garden.to_global(BEE_AREA.position), BEE_AREA.size)
			garden.add_child(bee)
			bee.global_position = Vector2(randf_range(bee.area.position.x, bee.area.end.x),
					randf_range(bee.area.position.y, bee.area.end.y))
