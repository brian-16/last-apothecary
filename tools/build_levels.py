"""Generates scenes/Store.tscn and scenes/Garden.tscn: tile ground, decorated
props and the gameplay nodes (doors, stations, spawns, spawner...).

Layout conventions:
- Rooms are 30x17 cells of 16 px (480x272; the screen shows 270).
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

# Store layout: a long bar runs down the left (x 128..144, y 32..208) with
# the staff area behind it (garden door, Cauldron, Seed Forge, Display
# Shelf) and a passage below its end (y 208..256). The right is open floor
# for customers. The room isn't a plain box: the wall juts in at the top
# right corner (a wall block's top shows as wall-top tiles, its south side
# as wall face), and the bottom wall steps up to frame a dining alcove.
STORE_NOTCH_TOP_RIGHT = range(22, 26)  # cols; wall down to row 3 (y 64)
STORE_BOTTOM_WALL_DEEP = range(16, 20)  # cols whose bottom wall is 3 rows (y 224..)
BAR_X = 128             # bar footprint x 128..144
BAR_TOP, BAR_BOTTOM = 32, 208
SPOT_X = 156            # customers queue just right of the bar


def store_cells() -> dict:
    c = {}
    for y in range(ROWS):
        for x in range(COLS):
            if x >= 27:
                t = art.STORE_COBBLE
            elif y == 0 or y == ROWS - 1 or x in (0, 26):
                t = art.STORE_THRESHOLD if (x in (0, 26) and y in DOOR_ROWS) else art.STORE_WALL_TOP
            elif x in STORE_NOTCH_TOP_RIGHT and y <= 3:
                t = art.STORE_WALL_FACE if y == 3 else art.STORE_WALL_TOP
            elif y == 1:
                t = art.STORE_WALL_FACE
            elif x in STORE_BOTTOM_WALL_DEEP and y >= 14:
                t = art.STORE_WALL_TOP
            elif 9 <= x <= 12 and 2 <= y <= 13:
                t = art.STORE_FLOOR_STONE   # the queue along the bar
            elif 20 <= x <= 25 and y >= 13:
                t = art.STORE_FLOOR_DARK    # dining alcove
            else:
                t = art.STORE_FLOOR
            c[(x, y)] = t
    return c


def build_store() -> None:
    s = Scene()
    room = s.res("Script", "res://scripts/room.gd")
    s.node('[node name="Store" type="Node2D"]', "y_sort_enabled = true", f"script = {room}",
           'room_id = &"store"')
    s.node('[node name="Tiles" type="TileMapLayer" parent="."]', "z_index = -2",
           f"tile_map_data = {tile_data(store_cells())}",
           f'tile_set = {s.res("TileSet", "res://assets/art/store_tileset.tres")}')

    # Warm, dim tavern: a dark amber tint over the room (Room only enables
    # it while the store is on screen) with pools of firelight.
    s.node('[node name="Ambience" type="CanvasModulate" parent="."]',
           "color = Color(0.56, 0.42, 0.34, 1)")
    s.node('[node name="Lights" type="Node2D" parent="."]')
    for name, x, y, scale, energy in (
            ("CauldronFire", 56, 200, 1.6, 0.75),
            ("ForgeFire", 40, 76, 1.3, 0.55),
            ("DisplayGlow", 94, 34, 1.0, 0.5),
            ("BarCandleUpper", 136, 80, 1.2, 0.5),
            ("BarCandleLower", 136, 176, 1.2, 0.5),
            ("DoorLantern", 400, 136, 1.2, 0.5),
            ("HangingLampFloor", 216, 40, 1.1, 0.5),
            ("HangingLampCorner", 384, 72, 1.0, 0.5),
            ("DiningAlcove", 364, 236, 1.1, 0.45),
            ("SconceTop", 14, 64, 0.8, 0.45),
            ("SconceBottom", 14, 208, 0.8, 0.45)):
        s.node(f'[node name="{name}" type="PointLight2D" parent="Lights"]',
               f"position = Vector2({x}, {y})", "color = Color(1, 0.72, 0.42, 1)",
               f"energy = {energy}", 'texture = SubResource("GradientTexture2D_light")',
               f"texture_scale = {scale}")

    # Rug along the customer queue (counter spots at x=SPOT_X, y 56..176).
    s.node('[node name="Rug" type="Sprite2D" parent="."]', "z_index = -1",
           f"position = Vector2({BAR_X + 18}, 36)", f'texture = {s.tex("rug")}', "centered = false")
    # Where the player stands behind the bar to serve.
    s.node('[node name="CashierSpot" type="ColorRect" parent="."]', "z_index = -1",
           "offset_left = 104.0", "offset_top = 112.0", "offset_right = 120.0", "offset_bottom = 128.0",
           "mouse_filter = 2", "color = Color(0.9, 0.75, 0.2, 0.6)")

    # The bar: a column of bar-top segments (Y-sorted individually) raised
    # COUNTER_HEIGHT above their footprint, the front panel on the last one.
    # It meets the back wall, so the only way around is the passage below.
    h = art.COUNTER_HEIGHT
    s.node('[node name="Counter" type="StaticBody2D" parent="."]', "y_sort_enabled = true")
    s.node('[node name="BarShape" type="CollisionShape2D" parent="Counter"]',
           f"position = Vector2({BAR_X + 8}, {(BAR_TOP + BAR_BOTTOM) // 2})",
           'shape = SubResource("RectangleShape2D_bar")')
    bottoms = list(range(BAR_TOP + 16, BAR_BOTTOM + 1, 16))
    for i, b in enumerate(bottoms):
        tex = "counter_end" if b == BAR_BOTTOM else "counter_mid"
        s.node(f'[node name="Bar{i + 1}" type="Sprite2D" parent="Counter"]',
               f"position = Vector2({BAR_X}, {b})", f"texture = {s.tex(tex)}", "centered = false",
               f"offset = Vector2(0, {-(16 + h)})")
    light = (
        '[sub_resource type="Gradient" id="Gradient_light"]\n'
        'offsets = PackedFloat32Array(0, 0.35, 1)\n'
        'colors = PackedColorArray(1, 1, 1, 1, 0.7, 0.7, 0.7, 0.6, 0, 0, 0, 0)\n\n'
        '[sub_resource type="GradientTexture2D" id="GradientTexture2D_light"]\n'
        'gradient = SubResource("Gradient_light")\nwidth = 128\nheight = 128\n'
        'fill = 1\nfill_from = Vector2(0.5, 0.5)\nfill_to = Vector2(0.5, 0)')
    counter_shapes = ('[sub_resource type="RectangleShape2D" id="RectangleShape2D_bar"]\n'
                      f'size = Vector2(16, {BAR_BOTTOM - BAR_TOP})')

    s.node('[node name="Decor" type="Node2D" parent="."]', "y_sort_enabled = true")
    d = "Decor"
    # On the bar top (drawn just after their segment).
    for name, tex, b in (("Mug1", "mug", 80), ("Candle1", "candle", 128), ("Mug2", "mug", 176)):
        s.prop(d, name, tex, BAR_X + 8, b + 0.5, lift=h + 4.5)
    # Wall decor (non-solid; origin = base of the wall face it hangs on:
    # y 32 for the back wall, y 64 for the jutting corner block).
    for name, tex, x, y in (
            ("WindowFloor", "window", 184, 32),
            ("LampFloor", "hanging_lamp", 216, 32),
            ("Board", "board", 264, 32),
            ("BannerFloor", "banner_red", 296, 32),
            ("WindowCorner", "window", 328, 32),
            ("BannerCornerGreen", "banner_green", 366, 64),
            ("LampCorner", "hanging_lamp", 384, 64),
            ("BannerCornerRed", "banner_red", 402, 64),
            ("SconceLeft1", "sconce", 8, 72),
            ("SconceLeft2", "sconce", 8, 216),
            ("WindowRight1", "window", 424, 96),
            ("WindowRight2", "window", 424, 192)):
        s.prop(d, name, tex, x, y)

    # Furniture: (name, texture, x, base y, footprint). Footprints cover only
    # the bottom of each piece, so characters walk behind its upper part.
    # Customer-side pieces stay clear of the straight lanes customers walk
    # from the door (400, 151) to the counter spots (SPOT_X, 56..176).
    for name, tex, x, y, fp in (
            # Behind the bar.
            ("BottleShelf", "shelf", 40, 40, (30, 8)),
            ("PlantDoorTop", "plant", 24, 108, (10, 6)),
            ("PlantDoorBottom", "plant_tall", 24, 176, (10, 6)),
            ("BarrelStack", "barrels", 36, 256, (30, 12)),
            ("Crate", "crate", 96, 256, (14, 8)),
            # Customer floor: small tables with stools, clutter at the edges.
            ("TableTopLeft", "table_round", 232, 60, (26, 8)),
            ("StoolTopLeftA", "stool", 210, 62, (8, 4)),
            ("StoolTopLeftB", "stool", 254, 62, (8, 4)),
            ("TableTopMid", "table_round", 300, 64, (26, 8)),
            ("StoolTopMidA", "stool", 278, 66, (8, 4)),
            ("StoolTopMidB", "stool", 322, 66, (8, 4)),
            ("CornerTable", "table_round", 384, 90, (26, 8)),
            ("CornerStoolLeft", "stool", 362, 92, (8, 4)),
            ("CornerStoolRight", "stool", 406, 92, (8, 4)),
            ("PlantByDoorTop", "plant", 402, 112, (10, 6)),
            ("PlantByDoorBottom", "plant_tall", 402, 186, (10, 6)),
            ("TableBottomLeft", "table_round", 216, 236, (26, 8)),
            ("StoolBottomLeftA", "stool", 194, 238, (8, 4)),
            ("StoolBottomLeftB", "stool", 238, 238, (8, 4)),
            ("CratesBottom", "crates", 170, 256, (30, 12)),
            ("DiningTable", "table_round", 330, 210, (26, 8)),
            ("DiningStoolLeft", "stool", 308, 212, (8, 4)),
            ("DiningStoolRight", "stool", 352, 212, (8, 4)),
            ("AlcoveTable", "table_set", 354, 254, (44, 10)),  # the recessed alcove
            ("AlcoveBarrels", "barrels", 398, 256, (30, 12)),
            ("CheeseShelf", "cheese_shelf", 304, 222, (30, 8))):
        s.prop(d, name, tex, x, y, fp)
    # A drink on each table.
    for name, tex, x, b in (("MugTopLeft", "mug", 232, 60), ("MugTopMid", "mug", 300, 64),
                            ("MugCorner", "mug", 384, 90), ("MugBottomLeft", "mug", 216, 236),
                            ("MugDining", "mug", 330, 210)):
        s.prop(d, name, tex, x, b + 0.5, lift=14)
    s.prop(d, "CandleAlcove", "candle", 354, 254.5, lift=12)

    # The Display Shelf: brewed potions are stocked here (F) and sold from it.
    s.node(f'[node name="PotionDisplay" parent="." '
           f'instance={s.res("PackedScene", "res://scenes/PotionDisplay.tscn")}]',
           "position = Vector2(94, 44)")

    station = s.res("PackedScene", "res://scenes/Station.tscn")
    s.node(f'[node name="SeedForge" parent="." instance={station}]', "position = Vector2(40, 80)",
           'job_name = "Fuse"', 'config_key = "seed_forge"', 'book_title = "Seed Forge Book"',
           f'texture = {s.tex("seed_forge")}')
    s.node(f'[node name="Cauldron" parent="." instance={station}]', "position = Vector2(56, 208)",
           'job_name = "Brew"', 'config_key = "cauldron"', 'book_title = "Cauldron Book"',
           f'texture = {s.tex("cauldron")}')

    solid = s.res("Script", "res://scripts/solid_rects.gd")
    s.node('[node name="ScreenBounds" type="StaticBody2D" parent="."]', f"script = {solid}")
    for name, l, t, r, b in (("Left", -16, 0, 0, 270), ("Right", 480, 0, 496, 270),
                             ("SidewalkTop", 432, -16, 480, 0), ("SidewalkBottom", 432, 270, 480, 286)):
        s.node(f'[node name="{name}" type="ColorRect" parent="ScreenBounds"]', "visible = false",
               f"offset_left = {l}.0", f"offset_top = {t}.0", f"offset_right = {r}.0",
               f"offset_bottom = {b}.0", "mouse_filter = 2")

    door = s.res("Script", "res://scripts/door.gd")
    s.node('[node name="DoorToGarden" type="Area2D" parent="."]', "collision_layer = 0",
           "collision_mask = 2", "position = Vector2(8, 136)", f"script = {door}",
           'target_room = &"garden"')
    s.node('[node name="CollisionShape2D" type="CollisionShape2D" parent="DoorToGarden"]',
           'shape = SubResource("RectangleShape2D_door")')
    s.node('[node name="DoorToOutside" type="TextureRect" parent="."]', "z_index = -1",
           "offset_left = 416.0", "offset_top = 112.0", "offset_right = 432.0", "offset_bottom = 160.0",
           "mouse_filter = 2", f'texture = {s.tex("door")}',
           f'script = {s.res("Script", "res://scripts/outside_door.gd")}')

    s.node('[node name="Spawns" type="Node2D" parent="."]')
    s.node('[node name="garden" type="Marker2D" parent="Spawns"]', "position = Vector2(36, 135)")
    s.node('[node name="CounterSpots" type="Node2D" parent="."]')
    for i, y in enumerate((128, 104, 152, 80, 176, 56), start=1):
        s.node(f'[node name="Spot{i}" type="Marker2D" parent="CounterSpots"]', f"position = Vector2({SPOT_X}, {y})")
    s.node('[node name="Customers" type="Node2D" parent="."]', "y_sort_enabled = true")
    s.node('[node name="CustomerSpawner" type="Node2D" parent="." '
           'node_paths=PackedStringArray("door", "counter_spots", "customers_parent")]',
           "position = Vector2(456, -16)",
           f'script = {s.res("Script", "res://scripts/customer_spawner.gd")}',
           f'customer_scene = {s.res("PackedScene", "res://scenes/Customer.tscn")}',
           'door = NodePath("../DoorToOutside")', 'counter_spots = NodePath("../CounterSpots")',
           'customers_parent = NodePath("../Customers")')
    for name, y in (("DoorFront", 151), ("Inside", 151), ("Exit", 302)):
        x = -56 if name == "Inside" else 0
        s.node(f'[node name="{name}" type="Marker2D" parent="CustomerSpawner"]', f"position = Vector2({x}, {y})")
    s.node('[node name="CounterService" type="Node" parent="." '
           'node_paths=PackedStringArray("customers_parent", "display")]',
           f'script = {s.res("Script", "res://scripts/counter_service.gd")}',
           'customers_parent = NodePath("../Customers")', 'display = NodePath("../PotionDisplay")')

    (ROOT / "scenes" / "Store.tscn").write_text(s.text(DOOR_SHAPE + "\n\n" + counter_shapes + "\n\n" + light), newline="\n")


# --- Garden --------------------------------------------------------------------

def garden_dirt() -> set:
    dirt = set()
    # A bed of dirt around each plot (plots: x 96/192/288 + 48, y 56..104
    # and 166..214), with grass between the beds.
    for x0 in (5, 11, 17):
        for rows in (range(3, 7), range(10, 14)):
            dirt |= {(x, y) for x in range(x0, x0 + 5) for y in rows}
    dirt |= {(x, y) for x in range(4, 30) for y in DOOR_ROWS}       # main path to the store door
    dirt |= {(x, y) for x in range(25, 29) for y in range(4, 10)}   # patch by the basket
    return dirt


def garden_cells() -> dict:
    dirt = garden_dirt()

    def grassy(x, y):
        return not (0 <= x < COLS and 0 <= y < ROWS) or (x, y) not in dirt

    c = {}
    for y in range(ROWS):
        for x in range(COLS):
            if (x, y) in dirt:
                c[(x, y)] = art.GARDEN_DIRT
            elif x in (0, COLS - 1) or y in (0, ROWS - 1):
                c[(x, y)] = art.GARDEN_HEDGE
            else:
                c[(x, y)] = art.grass_index(
                    grassy(x, y - 1), grassy(x + 1, y), grassy(x, y + 1), grassy(x - 1, y),
                    grassy(x + 1, y - 1), grassy(x + 1, y + 1), grassy(x - 1, y + 1), grassy(x - 1, y - 1))
    return c


def build_garden() -> None:
    s = Scene()
    s.node('[node name="Garden" type="Node2D"]', "y_sort_enabled = true",
           f'script = {s.res("Script", "res://scripts/room.gd")}', 'room_id = &"garden"')
    s.node('[node name="Tiles" type="TileMapLayer" parent="."]', "z_index = -2",
           f"tile_map_data = {tile_data(garden_cells())}",
           f'tile_set = {s.res("TileSet", "res://assets/art/garden_tileset.tres")}')

    s.node('[node name="Plots" type="Node2D" parent="."]', "z_index = -1")
    plots = [(96, 56), (192, 56), (288, 56), (96, 166), (192, 166), (288, 166)]
    crop = s.res("PackedScene", "res://scenes/Crop.tscn")
    for i, (x, y) in enumerate(plots, start=1):
        s.node(f'[node name="Plot{i}" parent="Plots" instance={crop}]',
               f"offset_left = {x}.0", f"offset_top = {y}.0", f"offset_right = {x + 48}.0",
               f"offset_bottom = {y + 48}.0", f'ready_texture = {s.tex(f"crop_ready_{i}")}')
    s.node('[node name="Basket" type="TextureRect" parent="."]', "offset_left = 420.0",
           "offset_top = 84.0", "offset_right = 444.0", "offset_bottom = 108.0", "mouse_filter = 2",
           f'texture = {s.tex("basket")}')

    s.node('[node name="Decor" type="Node2D" parent="."]', "y_sort_enabled = true")
    d = "Decor"
    kinds = ["tree", "tree_pine", "tree_apple", "tree", "tree_orange", "tree_pine", "tree"]
    n = 0

    def tree(x, y):
        nonlocal n
        n += 1
        # Border trees stand on the hedge tiles, which do the colliding.
        s.prop(d, f"Tree{n}", kinds[n % len(kinds)], x, y)

    for i in range(22):
        tree(10 + 22 * i, 18)            # top treeline (canopies run off-screen)
    for i in range(23):
        tree(4 + 21 * i, 272)            # bottom: canopies overhang the grass
    for y in range(44, 257, 24):
        tree(6, y)                       # left
    for y in (44, 68, 92, 196, 220, 244):
        tree(474, y)                     # right, clear of the door path

    s.prop(d, "Well", "well", 40, 60, (14, 8))
    for i, (x, y) in enumerate(((22, 70), (58, 64), (24, 86)), start=1):
        s.prop(d, f"Lavender{i}", "lavender", x, y)
    for i, x in enumerate((392, 410, 428), start=1):
        s.prop(d, f"Beehive{i}", "beehive", x, 44, (12, 6))
    s.prop(d, "Hay", "hay", 456, 110, (14, 8))
    s.prop(d, "Lamp", "lamp", 448, 178, (6, 4))
    s.prop(d, "Scarecrow", "scarecrow", 264, 100)
    flowers = ["flower_pink", "flower_yellow", "flower_red", "tulips", "flower_purple", "flower_bush"]
    spots = [(28, 112), (54, 130), (30, 154), (60, 182), (28, 206), (62, 230),
             (100, 252), (168, 254), (232, 250), (304, 254), (360, 250),
             (380, 196), (412, 222), (378, 236), (436, 238), (372, 74), (366, 100)]
    for i, (x, y) in enumerate(spots, start=1):
        s.prop(d, f"Flower{i}", flowers[i % len(flowers)], x, y)
    s.prop(d, "BushPath1", "bush", 360, 184)
    s.prop(d, "BushPath2", "bush", 448, 238)

    solid = s.res("Script", "res://scripts/solid_rects.gd")
    s.node('[node name="ScreenBounds" type="StaticBody2D" parent="."]', f"script = {solid}")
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
           "position = Vector2(240, 135)", 'plots = NodePath("../Plots")', 'basket = NodePath("../Basket")')

    (ROOT / "scenes" / "Garden.tscn").write_text(s.text(DOOR_SHAPE), newline="\n")


def main() -> None:
    write_tileset("store", art.STORE_FLOOR_DARK + 1, art.STORE_SOLID)
    write_tileset("garden", art.GARDEN_GRASS_BASE + len(art.GRASS_SHAPES), art.GARDEN_SOLID)
    build_store()
    build_garden()


if __name__ == "__main__":
    main()
