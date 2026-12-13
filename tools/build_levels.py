"""Generates scenes/Store.tscn and scenes/Garden.tscn: tile ground, decorated
props and the gameplay nodes (doors, stations, spawns, spawner...).

Layout conventions:
- The garden is 30x17 cells of 16 px (480x272; the screen shows 270); the
  store is bigger (40x24) and the camera follows the player round it.
- Room roots, Decor and Counter are Y-sorted; every prop's origin is the
  bottom of its floor footprint (see scripts/prop.gd).
- Flat things draw under everything via z_index: tiles -2, rugs/plots/
  station bases/door -1.

Run after tools/build_art.py:  python tools/build_levels.py
"""
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_art as art  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
COLS, ROWS = 30, 17
DOOR_ROWS = (7, 8, 9)  # y 112..160: the gap in the side walls


class Scene:
    def __init__(self) -> None:
        self.ext: dict[tuple[str, str], str] = {}
        self.nodes: list[str] = []

    def res(self, kind: str, path: str) -> str:
        key = (kind, path)
        if key not in self.ext:
            self.ext[key] = f"{len(self.ext) + 1}_{Path(path).stem}"
        return f'ExtResource("{self.ext[key]}")'

    def tex(self, name: str) -> str:
        return self.res("Texture2D", f"res://assets/art/{name}.png")

    def node(self, header: str, *props: str) -> None:
        self.nodes.append("\n".join((header,) + props))

    def prop(self, parent: str, name: str, tex: str, x: float, y: float,
             footprint: tuple[float, float] | None = None, lift: float = 0.0) -> None:
        props = [f"position = Vector2({x:g}, {y:g})", f"texture = {self.tex(tex)}"]
        if footprint:
            props.append(f"footprint = Vector2({footprint[0]:g}, {footprint[1]:g})")
        else:
            props += ["collision_layer = 0", "solid = false"]
        if lift:
            props.append(f"lift = {lift:g}")
        scene = self.res("PackedScene", "res://scenes/Prop.tscn")
        self.node(f'[node name="{name}" parent="{parent}" instance={scene}]', *props)

    def text(self, subresources: str = "") -> str:
        out = ["[gd_scene format=3]", ""]
        for (kind, path), rid in self.ext.items():
            out.append(f'[ext_resource type="{kind}" path="{path}" id="{rid}"]')
        out.append("")
        if subresources:
            out += [subresources.strip(), ""]
        out.append("\n\n".join(self.nodes))
        return "\n".join(out) + "\n"


def tile_data(cells: dict[tuple[int, int], int]) -> str:
    b = bytearray(struct.pack("<H", 0))
    for (x, y), t in sorted(cells.items(), key=lambda kv: (kv[0][1], kv[0][0])):
        b += struct.pack("<hhHHHH", x, y, 0, t, 0, 0)
    return "PackedByteArray(" + ", ".join(map(str, b)) + ")"


def write_tileset(name: str, count: int, solid: set[int]) -> None:
    lines = ['[gd_resource type="TileSet" format=3]', "",
             f'[ext_resource type="Texture2D" path="res://assets/art/{name}_tiles.png" id="1_atlas"]', "",
             f'[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_{name}"]',
             'texture = ExtResource("1_atlas")', "texture_region_size = Vector2i(16, 16)"]
    for i in range(count):
        lines.append(f"{i}:0/0 = 0")
        if i in solid:
            lines.append(f"{i}:0/0/physics_layer_0/polygon_0/points = "
                         "PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)")
    lines += ["", "[resource]", "tile_size = Vector2i(16, 16)",
              "physics_layer_0/collision_layer = 1", "physics_layer_0/collision_mask = 0",
              f'sources/0 = SubResource("TileSetAtlasSource_{name}")', ""]
    (ROOT / "assets" / "art" / f"{name}_tileset.tres").write_text("\n".join(lines), newline="\n")


DOOR_SHAPE = '[sub_resource type="RectangleShape2D" id="RectangleShape2D_door"]\nsize = Vector2(16, 48)'


# --- Store ---------------------------------------------------------------------

# Store layout (40x24 cells, 640x384; the camera follows the player): an
# L-shaped shop. The top of the L is the main hall, the full width from the
# garden door (left wall) to the street door (right wall, onto the
# sidewalk); its bottom-right corner is cut away (a cobbled back yard), and
# the foot of the L below the hall's left part is the workshop wing.
#  - Customers come in on the right and line up at a column of customer
#    counters in the middle of the hall (each counter: two bar tiles, a
#    line of up to three on its right, staff serve from its left).
#  - Staff side, left of the counters: two Display Shelves, the Seed Forge
#    and the garden door; the Cauldron is in the workshop wing below.
#  - Customer side: small tables with stools, clear of the lines.
# Workers and customers route round everything on the room's walk grid
# (scripts/room.gd probes the colliders), so furniture the player adds from
# the Build menu just becomes something to walk round.
STORE_COLS, STORE_ROWS = 40, 24
STORE_RIGHT_WALL = 36      # col of the street wall (sidewalk to its right)
STORE_HALL_BOTTOM = 15     # row of the wall under the hall's right part
STORE_WING_RIGHT = 25      # col of the wing's right wall
COUNTER_X = 264            # centre of the counter column (col 16)
COUNTER_BOTTOMS = (80, 144, 208)
SHELVES = ((200, 64), (200, 176))


def store_cells() -> dict:
    c = {}
    for y in range(STORE_ROWS):
        for x in range(STORE_COLS):
            yard = x > STORE_WING_RIGHT and y > STORE_HALL_BOTTOM
            if x > STORE_RIGHT_WALL or yard:
                t = art.STORE_COBBLE
            elif x in (0, STORE_RIGHT_WALL) and y in DOOR_ROWS:
                t = art.STORE_THRESHOLD
            elif (y == 0 or x in (0, STORE_RIGHT_WALL) or y == STORE_ROWS - 1
                  or (y == STORE_HALL_BOTTOM and x >= STORE_WING_RIGHT)
                  or (x == STORE_WING_RIGHT and y >= STORE_HALL_BOTTOM)):
                t = art.STORE_WALL_TOP
            elif y == 1:
                t = art.STORE_WALL_FACE
            elif 17 <= x <= 20 and 2 <= y <= 14:
                t = art.STORE_FLOOR_STONE   # where the lines form
            elif y > STORE_HALL_BOTTOM or (y == STORE_HALL_BOTTOM and x < STORE_WING_RIGHT):
                t = art.STORE_FLOOR_DARK    # workshop wing
            else:
                t = art.STORE_FLOOR
            c[(x, y)] = t
    return c


def build_store() -> None:
    s = Scene()
    room = s.res("Script", "res://scripts/room.gd")
    s.node('[node name="Store" type="Node2D"]', "y_sort_enabled = true", f"script = {room}",
           'room_id = &"store"', f"cols = {STORE_COLS}", f"rows = {STORE_ROWS}",
           "probe_physics = true",
           # Hall floor below the wall face, and the workshop wing.
           "build_rects = Array[Rect2i]([Rect2i(1, 2, 35, 13), Rect2i(1, 15, 24, 8)])")
    s.node('[node name="Tiles" type="TileMapLayer" parent="."]', "z_index = -2",
           f"tile_map_data = {tile_data(store_cells())}",
           f'tile_set = {s.res("TileSet", "res://assets/art/store_tileset.tres")}')

    # Warm, dim tavern: a dark amber tint over the room (Room only enables
    # it while the store is on screen) with pools of firelight.
    s.node('[node name="Ambience" type="CanvasModulate" parent="."]',
           "color = Color(0.56, 0.42, 0.34, 1)")
    s.node('[node name="Lights" type="Node2D" parent="."]')
    for name, x, y, scale, energy in (
            ("CauldronFire", 88, 300, 1.6, 0.75),
            ("ForgeFire", 56, 92, 1.3, 0.55),
            ("ShelfGlowTop", 200, 44, 1.0, 0.5),
            ("ShelfGlowBottom", 200, 156, 1.0, 0.5),
            ("CounterCandleTop", COUNTER_X, 56, 1.1, 0.5),
            ("CounterCandleMid", COUNTER_X, 120, 1.1, 0.5),
            ("CounterCandleBottom", COUNTER_X, 184, 1.1, 0.5),
            ("DoorLantern", 560, 136, 1.2, 0.5),
            ("HangingLampLeft", 424, 48, 1.1, 0.5),
            ("HangingLampRight", 504, 48, 1.1, 0.45),
            ("HallFloor", 448, 160, 1.3, 0.4),
            ("WingLamp", 240, 300, 1.4, 0.45),
            ("SconceTop", 14, 64, 0.8, 0.45),
            ("SconceBottom", 14, 208, 0.8, 0.45),
            ("SconceWing", 14, 320, 0.8, 0.45)):
        s.node(f'[node name="{name}" type="PointLight2D" parent="Lights"]',
               f"position = Vector2({x}, {y})", "color = Color(1, 0.72, 0.42, 1)",
               f"energy = {energy}", 'texture = SubResource("GradientTexture2D_light")',
               f"texture_scale = {scale}")

    # Rug along the customer lines.
    s.node('[node name="Rug" type="Sprite2D" parent="."]', "z_index = -1",
           "position = Vector2(286, 40)", f'texture = {s.tex("rug")}', "centered = false")

    # Customer counters (scenes/CustomerCounter.tscn); more can be bought.
    counter = s.res("PackedScene", "res://scenes/CustomerCounter.tscn")
    s.node('[node name="Counters" type="Node2D" parent="."]', "y_sort_enabled = true")
    for i, b in enumerate(COUNTER_BOTTOMS, start=1):
        s.node(f'[node name="Counter{i}" parent="Counters" instance={counter}]',
               f"position = Vector2({COUNTER_X}, {b})")
    light = (
        '[sub_resource type="Gradient" id="Gradient_light"]\n'
        'offsets = PackedFloat32Array(0, 0.35, 1)\n'
        'colors = PackedColorArray(1, 1, 1, 1, 0.7, 0.7, 0.7, 0.6, 0, 0, 0, 0)\n\n'
        '[sub_resource type="GradientTexture2D" id="GradientTexture2D_light"]\n'
        'gradient = SubResource("Gradient_light")\nwidth = 128\nheight = 128\n'
        'fill = 1\nfill_from = Vector2(0.5, 0.5)\nfill_to = Vector2(0.5, 0)')

    s.node('[node name="Decor" type="Node2D" parent="."]', "y_sort_enabled = true")
    d = "Decor"
    # Wall decor (non-solid; origin = base of the wall face it hangs on).
    for name, tex, x, y in (
            ("WindowHallLeft", "window", 312, 32),
            ("BannerHallLeft", "banner_red", 344, 32),
            ("Board", "board", 376, 32),
            ("LampHallLeft", "hanging_lamp", 424, 32),
            ("WindowHallMid", "window", 456, 32),
            ("LampHallRight", "hanging_lamp", 504, 32),
            ("BannerHallRight", "banner_green", 536, 32),
            ("SconceLeft1", "sconce", 8, 72),
            ("SconceLeft2", "sconce", 8, 216),
            ("SconceLeft3", "sconce", 8, 328)):
        s.prop(d, name, tex, x, y)

    # Furniture: (name, texture, x, base y, footprint). Footprints cover only
    # the bottom of each piece, so characters walk behind its upper part.
    for name, tex, x, y, fp in (
            # Staff side of the hall.
            ("BottleShelf", "shelf", 40, 40, (30, 8)),
            ("Hutch", "hutch", 112, 40, (30, 8)),
            ("PlantDoorTop", "plant", 24, 108, (10, 6)),
            ("PlantDoorBottom", "plant_tall", 24, 176, (10, 6)),
            # Workshop wing, along its walls.
            ("WineRack", "wine_rack", 40, 364, (30, 8)),
            ("BarrelRack", "barrel_rack", 152, 364, (30, 8)),
            ("BigCrate", "big_crate", 200, 364, (30, 10)),
            ("BarrelStack", "barrels", 368, 364, (30, 12)),
            ("Crate", "crate", 336, 364, (14, 8)),
            ("Cabinet", "cabinet", 372, 276, (30, 8)),
            ("SwordRack", "sword_rack", 312, 276, (30, 8)),
            # Customer side: tables with stools, clutter by the walls.
            ("TableTopLeft", "table_round", 400, 76, (26, 8)),
            ("StoolTopLeftA", "stool", 378, 78, (8, 4)),
            ("StoolTopLeftB", "stool", 422, 78, (8, 4)),
            ("TableTopRight", "table_round", 496, 76, (26, 8)),
            ("StoolTopRightA", "stool", 474, 78, (8, 4)),
            ("StoolTopRightB", "stool", 518, 78, (8, 4)),
            ("TableBottomLeft", "table_round", 400, 204, (26, 8)),
            ("StoolBottomLeftA", "stool", 378, 206, (8, 4)),
            ("StoolBottomLeftB", "stool", 422, 206, (8, 4)),
            ("TableBottomRight", "table_round", 496, 204, (26, 8)),
            ("StoolBottomRightA", "stool", 474, 206, (8, 4)),
            ("StoolBottomRightB", "stool", 518, 206, (8, 4)),
            ("PlantByDoorTop", "plant", 562, 106, (10, 6)),
            ("PlantByDoorBottom", "plant_tall", 562, 184, (10, 6)),
            ("CheeseShelf", "cheese_shelf", 552, 40, (30, 8)),
            ("CratesHall", "crates", 548, 238, (30, 12)),
            # The back yard outside (cobbles beyond the hall's lower wall).
            ("YardBarrels", "barrels", 456, 312, (30, 12)),
            ("YardCrates", "crates", 520, 344, (30, 12)),
            ("YardBarrel", "barrel", 560, 300, (14, 8))):
        s.prop(d, name, tex, x, y, fp)
    # A drink on each table.
    for name, x, b in (("MugTopLeft", 400, 76), ("MugTopRight", 496, 76),
                       ("MugBottomLeft", 400, 204), ("MugBottomRight", 496, 204)):
        s.prop(d, name, "mug", x, b + 0.5, lift=14)

    # Display Shelves: brewed potions are stocked here and served from them.
    display = s.res("PackedScene", "res://scenes/PotionDisplay.tscn")
    for i, (x, y) in enumerate(SHELVES, start=1):
        s.node(f'[node name="PotionDisplay{i}" parent="." instance={display}]',
               f"position = Vector2({x}, {y})")
    station = s.res("PackedScene", "res://scenes/Station.tscn")
    s.node(f'[node name="SeedForge" parent="." instance={station}]', "position = Vector2(56, 88)",
           'job_name = "Fuse"', 'config_key = "seed_forge"', 'book_title = "Seed Forge Book"',
           f'texture = {s.tex("seed_forge")}')
    s.node(f'[node name="Cauldron" parent="." instance={station}]', "position = Vector2(88, 296)",
           'job_name = "Brew"', 'config_key = "cauldron"', 'book_title = "Cauldron Book"',
           f'texture = {s.tex("cauldron")}')

    w, h = STORE_COLS * 16, STORE_ROWS * 16
    side = STORE_RIGHT_WALL * 16 + 16  # sidewalk's left edge
    solid = s.res("Script", "res://scripts/solid_rects.gd")
    s.node('[node name="ScreenBounds" type="StaticBody2D" parent="."]', f"script = {solid}")
    for name, l, t, r, b in (("Left", -16, 0, 0, h), ("Right", w, 0, w + 16, h),
                             ("SidewalkTop", side, -16, w, 0), ("SidewalkBottom", side, h, w, h + 16)):
        s.node(f'[node name="{name}" type="ColorRect" parent="ScreenBounds"]', "visible = false",
               f"offset_left = {l}.0", f"offset_top = {t}.0", f"offset_right = {r}.0",
               f"offset_bottom = {b}.0", "mouse_filter = 2")

    door = s.res("Script", "res://scripts/door.gd")
    s.node('[node name="DoorToGarden" type="Area2D" parent="."]', "collision_layer = 0",
           "collision_mask = 2", "position = Vector2(8, 136)", f"script = {door}",
           'target_room = &"garden"')
    s.node('[node name="CollisionShape2D" type="CollisionShape2D" parent="DoorToGarden"]',
           'shape = SubResource("RectangleShape2D_door")')
    dx = STORE_RIGHT_WALL * 16
    s.node('[node name="DoorToOutside" type="TextureRect" parent="."]', "z_index = -1",
           f"offset_left = {dx}.0", "offset_top = 112.0", f"offset_right = {dx + 16}.0",
           "offset_bottom = 160.0", "mouse_filter = 2", f'texture = {s.tex("door")}',
           f'script = {s.res("Script", "res://scripts/outside_door.gd")}')

    s.node('[node name="Spawns" type="Node2D" parent="."]')
    s.node('[node name="garden" type="Marker2D" parent="Spawns"]', "position = Vector2(36, 135)")
    s.node('[node name="Customers" type="Node2D" parent="."]', "y_sort_enabled = true")
    s.node('[node name="CustomerSpawner" type="Node2D" parent="." '
           'node_paths=PackedStringArray("door", "customers_parent")]',
           f"position = Vector2({side + 16}, -16)",
           f'script = {s.res("Script", "res://scripts/customer_spawner.gd")}',
           f'customer_scene = {s.res("PackedScene", "res://scenes/Customer.tscn")}',
           'door = NodePath("../DoorToOutside")', 'customers_parent = NodePath("../Customers")')
    for name, x, y in (("DoorFront", 0, 151), ("Inside", -56, 151), ("Exit", 0, h + 32)):
        s.node(f'[node name="{name}" type="Marker2D" parent="CustomerSpawner"]', f"position = Vector2({x}, {y})")
    s.node('[node name="CounterService" type="Node" parent="." '
           'node_paths=PackedStringArray("customers_parent")]',
           f'script = {s.res("Script", "res://scripts/counter_service.gd")}',
           'customers_parent = NodePath("../Customers")')

    (ROOT / "scenes" / "Store.tscn").write_text(s.text(DOOR_SHAPE + "\n\n" + light), newline="\n")


# --- Garden --------------------------------------------------------------------

# A hillside of three stepped terraces against the top treeline, climbed by
# one flight of stone stairs up the middle. Each terrace is a rect of cells
# (level, first col, last col, wall row): its surface runs from row 1 down to
# just above its front wall, the higher terraces sit inside the lower ones,
# and a raised terrace's sides are edged with a stone curb. Below the hill
# is a cobbled path along the foot of the wall, up the right side and out to
# the store door; the basket stands on the cobbles by the door.
TERRACES = (
    (1, 1, 22, 12),
    (2, 3, 19, 8),
    (3, 6, 16, 4),
)
STAIRS_COL = 11
# The garden starts with a row of plots on the lowest terrace (tile
# coordinates); the player places more from the Build menu on any
# plantable cell (see plantable_cells). A worker tends a plot from the tile
# to its left.
GARDEN_PLOTS = [(x, 10) for x in (5, 7, 9, 13, 15, 17)]  # starter plots, lowest terrace


def terrace_at(x: int, y: int):
    """The highest terrace whose block (surface and front wall) holds the
    cell, or None for the ground."""
    for t in reversed(TERRACES):
        _, x0, x1, wall = t
        if x0 <= x <= x1 and 1 <= y <= wall:
            return t
    return None


def curb_side(x: int, y: int):
    """'left'/'right' if the cell is a raised terrace's edge, else None. The
    lowest terrace's left side backs onto the hedge, so it has no curb."""
    t = terrace_at(x, y)
    if t is None or y == t[3]:
        return None
    level, x0, x1, _ = t
    if x == x0 and level > 1:
        return "left"
    if x == x1:
        return "right"
    return None


def garden_path() -> set:
    path = set()
    path |= {(x, y) for x in range(23, 30) for y in DOOR_ROWS}      # out to the store door
    path |= {(x, y) for x in range(25, 29) for y in range(4, 10)}   # the basket's corner
    path |= {(x, y) for x in (23, 24) for y in range(10, 15)}       # down the right side
    path |= {(x, y) for x in range(1, 25) for y in (13, 14)}        # along the foot of the hill
    return path


def garden_cells() -> dict:
    path = garden_path()

    def grassy(x, y):
        return not (0 <= x < COLS and 0 <= y < ROWS) or (
            (x, y) not in path and terrace_at(x, y) is None)

    c = {}
    for y in range(ROWS):
        for x in range(COLS):
            t = terrace_at(x, y)
            if (x, y) in path:
                c[(x, y)] = art.GARDEN_PATH
            elif t is not None:
                level, _, _, wall = t
                side = curb_side(x, y)
                if y == wall:  # under the wall face: stairs, or the level below
                    c[(x, y)] = (art.GARDEN_STAIRS if x == STAIRS_COL
                                 else art.GARDEN_SOIL.get(level - 1, art.GARDEN_PATH))
                elif side:
                    c[(x, y)] = (art.GARDEN_CURB_LEFT if side == "left" else art.GARDEN_CURB_RIGHT)[level]
                else:
                    c[(x, y)] = art.GARDEN_SOIL[level]
            elif x in (0, COLS - 1) or y in (0, ROWS - 1):
                c[(x, y)] = art.GARDEN_HEDGE
            else:
                c[(x, y)] = art.grass_index(
                    grassy(x, y - 1), grassy(x + 1, y), grassy(x, y + 1), grassy(x - 1, y),
                    grassy(x + 1, y - 1), grassy(x + 1, y + 1), grassy(x - 1, y + 1), grassy(x - 1, y - 1))
    return c


def wall_cells() -> dict:
    """Front wall faces (garden_walls atlas), ends finished beside the stairs."""
    c = {}
    for _, x0, x1, wall in TERRACES:
        for x in range(x0, x1 + 1):
            if x == STAIRS_COL:
                continue
            kind = art.WALL_PLAIN
            if x in (x0, STAIRS_COL + 1):
                kind = art.WALL_LEFT_END
            elif x in (x1, STAIRS_COL - 1):
                kind = art.WALL_RIGHT_END
            c[(x, wall)] = kind
    return c


def wall_rects() -> list[tuple[int, int, int, int]]:
    """Colliders (x, y, w, h): each front wall either side of the stairs, and
    a raised terrace's curbs (4 px, on the terrace's outer edge)."""
    T = art.TILE
    rects = []
    for level, x0, x1, wall in TERRACES:
        rects.append((x0 * T, wall * T, (STAIRS_COL - x0) * T, T))
        rects.append(((STAIRS_COL + 1) * T, wall * T, (x1 - STAIRS_COL) * T, T))
        if level > 1:
            rects.append((x0 * T, T, 4, (wall - 1) * T))
        rects.append(((x1 + 1) * T - 4, T, 4, (wall - 1) * T))
    return rects


def write_walls_tileset() -> None:
    """Tall wall cells drawn bottom-aligned on their row (texture_origin),
    Y-sorted a little above the wall's foot: whoever stands below the wall is
    drawn over it, whoever stands on the terrace above is drawn behind its
    coping."""
    lines = ['[gd_resource type="TileSet" format=3]', "",
             '[ext_resource type="Texture2D" path="res://assets/art/garden_walls.png" id="1_atlas"]', "",
             '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_walls"]',
             'texture = ExtResource("1_atlas")', "texture_region_size = Vector2i(16, 32)"]
    for i in range(3):
        lines += [f"{i}:0/0 = 0", f"{i}:0/0/texture_origin = Vector2i(0, 8)", f"{i}:0/0/y_sort_origin = 6"]
    lines += ["", "[resource]", "tile_size = Vector2i(16, 16)",
              'sources/0 = SubResource("TileSetAtlasSource_walls")', ""]
    (ROOT / "assets" / "art" / "garden_walls_tileset.tres").write_text("\n".join(lines), newline="\n")


def build_garden() -> None:
    T = art.TILE
    s = Scene()
    s.node('[node name="Garden" type="Node2D"]', "y_sort_enabled = true",
           f'script = {s.res("Script", "res://scripts/garden.gd")}', 'room_id = &"garden"',
           "__BLOCKED__", "__PLANTABLE__")
    s.node('[node name="Tiles" type="TileMapLayer" parent="."]', "z_index = -2",
           f"tile_map_data = {tile_data(garden_cells())}",
           f'tile_set = {s.res("TileSet", "res://assets/art/garden_tileset.tres")}')
    # Terrace front walls sort with the characters (see write_walls_tileset).
    s.node('[node name="TerraceWalls" type="TileMapLayer" parent="."]', "y_sort_enabled = true",
           f"tile_map_data = {tile_data(wall_cells())}",
           f'tile_set = {s.res("TileSet", "res://assets/art/garden_walls_tileset.tres")}')

    s.node('[node name="Plots" type="Node2D" parent="."]', "z_index = -1")
    crop = s.res("PackedScene", "res://scenes/Crop.tscn")
    for i, (col, row) in enumerate(GARDEN_PLOTS, start=1):
        x, y = col * T, row * T
        s.node(f'[node name="Plot{i}" parent="Plots" instance={crop}]',
               f"offset_left = {x}.0", f"offset_top = {y}.0", f"offset_right = {x + T}.0",
               f"offset_bottom = {y + T}.0",
               f'ready_texture = {s.tex(f"crop_ready_{(i - 1) % 6 + 1}")}')
    decor_cells = set()  # cells under non-solid props (no plots there)

    def decor(name, tex, x, y):
        s.prop(d, name, tex, x, y)
        decor_cells.update({(int(x) // T, (int(y) - 1) // T), (int(x) // T, (int(y) - 17) // T)})
    s.node('[node name="Basket" type="TextureRect" parent="."]', "offset_left = 420.0",
           "offset_top = 84.0", "offset_right = 444.0", "offset_bottom = 108.0", "mouse_filter = 2",
           f'texture = {s.tex("basket")}')

    s.node('[node name="Decor" type="Node2D" parent="."]', "y_sort_enabled = true")
    d = "Decor"
    kinds = ["tree", "tree_pine", "tree_apple", "tree", "tree_orange", "tree_pine", "tree"]
    n = 0
    solid_props = []  # (x, y, footprint) for the walk grid

    def tree(x, y):
        nonlocal n
        n += 1
        # Border trees stand on the hedge tiles, which do the colliding.
        s.prop(d, f"Tree{n}", kinds[n % len(kinds)], x, y)

    def solid(name, tex, x, y, footprint):
        s.prop(d, name, tex, x, y, footprint)
        solid_props.append((x, y, footprint))

    for i in range(22):
        tree(10 + 22 * i, 18)            # top treeline (canopies run off-screen)
    for i in range(23):
        tree(4 + 21 * i, 272)            # bottom: canopies overhang the grass
    for y in range(44, 257, 24):
        tree(6, y)                       # left
    for y in (44, 68, 92, 196, 220, 244):
        tree(474, y)                     # right, clear of the door path

    # Lowest terrace, left strip: the well among lavender.
    solid("Well", "well", 25, 58, (14, 8))
    for i, (x, y) in enumerate(((40, 40), (22, 96), (40, 124)), start=1):
        decor(f"Lavender{i}", "lavender", x, y)
    # Lowest terrace, right strip: the scarecrow watching over the hill.
    decor("Scarecrow", "scarecrow", 336, 70)
    # Beehives, hay and lamp on the grass by the door.
    for i, x in enumerate((392, 410, 428), start=1):
        solid(f"Beehive{i}", "beehive", x, 44, (12, 6))
    solid("Hay", "hay", 456, 110, (14, 8))
    solid("Lamp", "lamp", 448, 178, (6, 4))
    flowers = ["flower_pink", "flower_yellow", "flower_red", "tulips", "flower_purple", "flower_bush"]
    spots = [
        (72, 40), (88, 64), (280, 40), (296, 64),             # middle terrace, sides
        (334, 104), (326, 136), (24, 140),                     # lowest terrace, sides
        (40, 254), (100, 252), (168, 254), (232, 250), (304, 254), (360, 250),  # under the trees
        (420, 200), (436, 238), (376, 74), (380, 104),         # grass by the door
    ]
    for i, (x, y) in enumerate(spots, start=1):
        decor(f"Flower{i}", flowers[i % len(flowers)], x, y)
    decor("Bush1", "bush", 456, 210)
    decor("Bush2", "bush", 448, 238)

    solid_script = s.res("Script", "res://scripts/solid_rects.gd")
    # Invisible colliders along the terrace walls and curbs (gaps for the stairs).
    s.node('[node name="TerraceColliders" type="StaticBody2D" parent="."]', f"script = {solid_script}")
    for i, (x, y, w, h) in enumerate(wall_rects(), start=1):
        s.node(f'[node name="Edge{i}" type="ColorRect" parent="TerraceColliders"]', "visible = false",
               f"offset_left = {x}.0", f"offset_top = {y}.0", f"offset_right = {x + w}.0",
               f"offset_bottom = {y + h}.0", "mouse_filter = 2")
    s.node('[node name="ScreenBounds" type="StaticBody2D" parent="."]', f"script = {solid_script}")
    s.node('[node name="Right" type="ColorRect" parent="ScreenBounds"]', "visible = false",
           "offset_left = 480.0", "offset_right = 496.0", "offset_bottom = 270.0", "mouse_filter = 2")
    s.node('[node name="DoorToStore" type="Area2D" parent="."]', "collision_layer = 0",
           "collision_mask = 2", "position = Vector2(472, 136)",
           f'script = {s.res("Script", "res://scripts/door.gd")}', 'target_room = &"store"')
    s.node('[node name="CollisionShape2D" type="CollisionShape2D" parent="DoorToStore"]',
           'shape = SubResource("RectangleShape2D_door")')
    s.node('[node name="Spawns" type="Node2D" parent="."]')
    s.node('[node name="store" type="Marker2D" parent="Spawns"]', "position = Vector2(444, 135)")
    s.node('[node name="Worker" parent="." node_paths=PackedStringArray("plots", "basket") '
           f'instance={s.res("PackedScene", "res://scenes/Worker.tscn")}]',
           f"position = Vector2({STAIRS_COL * T + 8}, 220)", 'plots = NodePath("../Plots")',
           'basket = NodePath("../Basket")')

    # Cells the workers' walk grid avoids: hedge, terrace walls (not the
    # stairs), curbs and solid props.
    path = garden_path()
    blocked = set()
    for y in range(ROWS):
        for x in range(COLS):
            t = terrace_at(x, y)
            border = (x in (0, COLS - 1) or y in (0, ROWS - 1)) and (x, y) not in path
            wall = t is not None and y == t[3] and x != STAIRS_COL
            if border or wall or curb_side(x, y):
                blocked.add((x, y))
    for x, y, (w, h) in solid_props:
        for cy in range(int(y - h) // T, int(y - 1) // T + 1):
            for cx in range(int(x - w / 2) // T, int(x + w / 2 - 1) // T + 1):
                blocked.add((cx, cy))
    flat = ", ".join(f"{x}, {y}" for x, y in sorted(blocked, key=lambda c: (c[1], c[0])))
    s.nodes[0] = s.nodes[0].replace("__BLOCKED__", f"blocked_cells = PackedVector2Array({flat})")

    # Where the player may place new plots: open soil or grass, not the path,
    # the stairs' column, a prop, or the rows the tree canopies cover.
    plantable = set()
    for y in range(2, ROWS - 2):
        for x in range(1, COLS - 1):
            if (x, y) in blocked or (x, y) in path or (x, y) in decor_cells:
                continue
            t = terrace_at(x, y)
            if t is not None and x == STAIRS_COL:
                continue
            plantable.add((x, y))
    flat = ", ".join(f"{x}, {y}" for x, y in sorted(plantable, key=lambda c: (c[1], c[0])))
    s.nodes[0] = s.nodes[0].replace("__PLANTABLE__", f"plantable_cells = PackedVector2Array({flat})")

    (ROOT / "scenes" / "Garden.tscn").write_text(s.text(DOOR_SHAPE), newline="\n")


def main() -> None:
    write_tileset("store", art.STORE_FLOOR_DARK + 1, art.STORE_SOLID)
    write_tileset("garden", art.GARDEN_TILE_COUNT, art.GARDEN_SOLID)
    write_walls_tileset()
    build_store()
    build_garden()


if __name__ == "__main__":
    main()
