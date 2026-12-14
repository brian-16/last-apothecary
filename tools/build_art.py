"""Builds the game-scale art in assets/art/ from the RPG Maker-format packs in
assets/tilesets/ (48 px tiles drawn for 48 px characters).

The game draws at 480x270 with ~16 px characters, so 48 px source tiles are
downscaled 3x to 16 px; object sprites are scaled to their in-game size.
Alpha is snapped to 0/255 so edges stay crisp under nearest filtering.

Run from the project root:  python tools/build_art.py
(tools/build_levels.py imports this to know the atlas layouts.)
"""
from itertools import product
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "tilesets"
OUT = ROOT / "assets" / "art"
TILE = 16

FARM_A2 = "Farm/Tile_A2-1 (2).png"
TAVERN_A2 = "Tavern/Tile_A2 (2).png"
TAVERN_WALLS = "Tavern/Auto-tile-A4-Walls-1.png"
TAVERN_WALLS_2 = "Tavern/Auto-tile-A4-walls-2.png"

# Store atlas indices.
(STORE_FLOOR, STORE_COBBLE, STORE_WALL_FACE, STORE_WALL_TOP, STORE_THRESHOLD,
 STORE_FLOOR_STONE, STORE_FLOOR_DARK) = range(7)
STORE_SOLID = {STORE_WALL_FACE, STORE_WALL_TOP}

# Garden atlas indices: dirt, hedge, then one tile per grass autotile shape.
GARDEN_DIRT, GARDEN_HEDGE = 0, 1
GARDEN_GRASS_BASE = 2
GARDEN_SOLID = {GARDEN_HEDGE}

# Counter: raised this many px above its floor footprint (front panel height).
COUNTER_HEIGHT = 12

# name -> (sheet, source box, size in game px). Scale is 1/3 unless the
# object reads better bigger (trees, basket).
SPRITES = {
    # Store
    "shelf": ("Tavern/tile-B-06.png", (480, 0, 576, 96), (32, 32)),
    "cabinet": ("Tavern/tile-B-03.png", (192, 384, 288, 480), (32, 32)),
    "barrels": ("Tavern/tile-B-06.png", (192, 384, 288, 480), (32, 32)),
    "barrel": ("Tavern/tile-B-01.png", (288, 672, 336, 720), (16, 16)),
    "crates": ("Tavern/tile-B-04.png", (192, 384, 288, 480), (32, 32)),
    "crate": ("Tavern/tile-B-06.png", (0, 576, 48, 624), (16, 16)),
    "plant": ("Tavern/tile-B-06.png", (672, 528, 720, 576), (16, 16)),
    "plant_tall": ("Tavern/tile-B-06.png", (720, 528, 768, 576), (16, 16)),
    "lantern": ("Tavern/tile-B-05.png", (720, 576, 768, 624), (16, 16)),
    "sconce": ("Tavern/tile-B-04.png", (480, 192, 528, 240), (16, 16)),
    "board": ("Tavern/tile-B-04.png", (288, 0, 384, 96), (16, 16)),
    "armor": ("Tavern/tile-B-05.png", (672, 288, 720, 384), (16, 32)),
    "mug": ("Tavern/tile-B-02.png", (0, 576, 48, 624), (16, 16)),
    "candle": ("Tavern/tile-B-02.png", (0, 672, 48, 720), (16, 16)),
    "window": (TAVERN_WALLS_2, (192, 144, 288, 240), (16, 16)),
    "door": (TAVERN_WALLS_2, (384, 144, 480, 240), (16, 48)),
    "table_set": ("Tavern/tile-B-02.png", (0, 0, 144, 96), (48, 32)),
    "table_bench": ("Tavern/tile-B-02.png", (480, 0, 576, 96), (32, 32)),
    "table_round": ("Tavern/tile-B-01.png", (0, 0, 96, 96), (32, 32)),
    "stool": ("Tavern/tile-B-01.png", (336, 48, 384, 96), (16, 16)),
    "wine_rack": ("Tavern/tile-B-05.png", (0, 0, 96, 96), (32, 32)),
    "barrel_rack": ("Tavern/tile-B-05.png", (288, 0, 384, 96), (32, 32)),
    "sword_rack": ("Tavern/tile-B-05.png", (192, 288, 288, 384), (32, 32)),
    "banner_red": ("Tavern/tile-B-05.png", (624, 576, 672, 672), (16, 32)),
    "banner_green": ("Tavern/tile-B-05.png", (672, 576, 720, 672), (16, 32)),
    "hanging_lamp": ("Tavern/tile-B-05.png", (576, 576, 624, 624), (16, 16)),
    "hutch": ("Tavern/tile-B-01.png", (672, 288, 768, 384), (32, 32)),
    "cheese_shelf": ("Tavern/tile-B-03.png", (480, 96, 576, 192), (32, 32)),
    "big_crate": ("Tavern/tile-B-04.png", (384, 288, 480, 384), (32, 32)),
    "cauldron": ("Tavern/tile-B-05.png", (576, 192, 672, 288), (32, 32)),
    "seed_forge": ("Tavern/tile-B-03.png", (0, 0, 96, 96), (32, 32)),
    # Garden
    "tree": ("Farm/tile-B-05.png", (0, 0, 96, 96), (40, 40)),
    "tree_pine": ("Farm/tile-B-05.png", (96, 0, 192, 96), (40, 40)),
    "tree_apple": ("Farm/tile-B-05.png", (192, 0, 288, 96), (40, 40)),
    "tree_orange": ("Farm/tile-B-05.png", (288, 0, 384, 96), (40, 40)),
    "bush": ("Farm/tile-B-05.png", (0, 384, 48, 432), (16, 16)),
    "flower_pink": ("Farm/tile-B-05.png", (144, 384, 192, 432), (16, 16)),
    "flower_red": ("Farm/tile-B-05.png", (192, 384, 240, 432), (16, 16)),
    "flower_bush": ("Farm/tile-B-05.png", (144, 432, 192, 480), (16, 16)),
    "flower_purple": ("Farm/tile-B-05.png", (192, 432, 240, 480), (16, 16)),
    "flower_yellow": ("Farm/tile-B-05.png", (144, 528, 192, 576), (16, 16)),
    "lavender": ("Farm/tile-B-05.png", (0, 528, 48, 576), (16, 16)),
    "tulips": ("Farm/tile-B-05.png", (48, 528, 96, 576), (16, 16)),
    "beehive": ("Farm/tile-B-05.png", (480, 384, 528, 432), (16, 16)),
    "scarecrow": ("Farm/tile-B-05.png", (288, 288, 336, 384), (16, 32)),
    "lamp": ("Farm/tile-B-05.png", (96, 576, 144, 672), (16, 32)),
    "well": ("Farm/tile-B-01.png", (576, 672, 624, 768), (16, 32)),
    "hay": ("Farm/tile-B-01.png", (720, 576, 768, 624), (16, 16)),
    "basket": ("Farm/tile-B-04.png", (672, 672, 768, 768), (24, 24)),
}

# Mature crop per plot (Farm B-01, final growth stage): cabbage, corn,
# carrot, strawberry, pepper, garlic.
PLOT_CROPS = [(384, 288), (144, 336), (240, 192), (528, 288), (432, 288), (720, 288)]


def crop(sheet: str, box: tuple[int, int, int, int]) -> Image.Image:
    return Image.open(SRC / sheet).convert("RGBA").crop(box)


def shrink(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    # Premultiplied resize so transparent pixels don't bleed dark fringes.
    small = im.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")
    alpha = small.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
    small.putalpha(alpha)
    return small


def over(base: Image.Image, top: Image.Image) -> Image.Image:
    out = base.copy()
    out.alpha_composite(top)
    return out


def a2_fill(sheet: str, col: int, row: int) -> Image.Image:
    """Seamless interior tile of an RPG Maker A2 autotile (2x3 tiles per
    block): the centre 48x48 of the block's lower 2x2 area."""
    x, y = col * 96, row * 144
    return crop(sheet, (x + 24, y + 72, x + 72, y + 120))


def a4_fill(sheet: str, col: int, band: int, face: bool) -> Image.Image:
    """Interior tile of an A4 wall autotile. Each band is 5 tiles tall: a
    2x3 wall-top block, then a 2x2 wall-face block."""
    x, y = col * 96, band * 240
    if face:
        return crop(sheet, (x + 24, y + 168, x + 72, y + 216))
    return crop(sheet, (x + 24, y + 72, x + 72, y + 120))


# --- A2 autotile shapes ------------------------------------------------------
# A cell is drawn from four 24 px quarters picked from the block's 4x6 grid of
# minitiles by which of its 8 neighbours are the same terrain.

def autotile_quarters(n, e, s, w, ne, se, sw, nw) -> tuple:
    def pick(v, h, d, corner, h_edge, v_edge, inner, fill):
        if not v and not h:
            return corner
        if not v:
            return h_edge
        if not h:
            return v_edge
        return fill if d else inner
    return (
        pick(n, w, nw, (0, 2), (2, 2), (0, 4), (2, 0), (2, 4)),
        pick(n, e, ne, (3, 2), (1, 2), (3, 4), (3, 0), (1, 4)),
        pick(s, w, sw, (0, 5), (2, 5), (0, 3), (2, 1), (2, 3)),
        pick(s, e, se, (3, 5), (1, 5), (3, 3), (3, 1), (1, 3)),
    )


def autotile_shapes() -> list[tuple]:
    shapes = []
    for bits in product((False, True), repeat=8):
        q = autotile_quarters(*bits)
        if q not in shapes:
            shapes.append(q)
    return shapes


GRASS_SHAPES = autotile_shapes()


def grass_index(n, e, s, w, ne, se, sw, nw) -> int:
    return GARDEN_GRASS_BASE + GRASS_SHAPES.index(autotile_quarters(n, e, s, w, ne, se, sw, nw))


# Terraced garden tiles, after the grass shapes in the garden atlas: the
# soil of each terrace level (1 = lowest), the cobbled path, stone stairs
# cut through a terrace wall, and each level's soil with a stone curb down
# its left / right side (the edge of a raised terrace seen from above).
GARDEN_TERRACE_BASE = GARDEN_GRASS_BASE + len(GRASS_SHAPES)
GARDEN_SOIL = {1: GARDEN_TERRACE_BASE, 2: GARDEN_TERRACE_BASE + 1, 3: GARDEN_TERRACE_BASE + 2}
GARDEN_PATH = GARDEN_TERRACE_BASE + 3
GARDEN_STAIRS = GARDEN_TERRACE_BASE + 4
GARDEN_CURB_LEFT = {lvl: GARDEN_TERRACE_BASE + 4 + lvl for lvl in (1, 2, 3)}
GARDEN_CURB_RIGHT = {lvl: GARDEN_TERRACE_BASE + 7 + lvl for lvl in (1, 2, 3)}
GARDEN_TERRACE_COUNT = GARDEN_TERRACE_BASE + 11
# Then grass variants (plain blades, then flowers and pebbles) and cobble
# variants from the environment pack (tools/build_garden_art.py).
import build_garden_art as garden_art  # noqa: E402
GARDEN_GRASS_PLAIN = (GARDEN_TERRACE_COUNT, len(garden_art.GRASS_PLAIN))
GARDEN_GRASS_FLOWERS = (GARDEN_TERRACE_COUNT + len(garden_art.GRASS_PLAIN), len(garden_art.GRASS_FLOWERS))
GARDEN_COBBLES = (GARDEN_GRASS_FLOWERS[0] + GARDEN_GRASS_FLOWERS[1], len(garden_art.COBBLES))
GARDEN_TILE_COUNT = GARDEN_COBBLES[0] + GARDEN_COBBLES[1]

# Terrace front walls (garden_walls.png, 16x32 cells drawn on a Y-sorted
# layer): the bottom 16 px is the stone face filling the wall's own row,
# the top holds the coping lip that overhangs the terrace edge above.
WALL_PLAIN, WALL_LEFT_END, WALL_RIGHT_END = range(3)
WALL_LIP = 5  # px of coping above the face


def autotile_tile(sheet: str, col: int, row: int, quarters: tuple) -> Image.Image:
    bx, by = col * 96, row * 144
    tile = Image.new("RGBA", (48, 48))
    for i, (mx, my) in enumerate(quarters):
        q = crop(sheet, (bx + mx * 24, by + my * 24, bx + mx * 24 + 24, by + my * 24 + 24))
        tile.paste(q, ((i % 2) * 24, (i // 2) * 24))
    return tile


# --- Output -----------------------------------------------------------------

def atlas(name: str, tiles: list[Image.Image]) -> None:
    """One row of 16 px tiles; 48 px source tiles are shrunk, tiles already
    drawn at game scale are pasted as they are."""
    sheet = Image.new("RGBA", (TILE * len(tiles), TILE), (0, 0, 0, 0))
    for i, tile in enumerate(tiles):
        sheet.paste(tile if tile.size == (TILE, TILE) else shrink(tile, (TILE, TILE)), (i * TILE, 0))
    sheet.save(OUT / f"{name}.png")


# --- Terraces ---------------------------------------------------------------
# Fieldstone retaining walls (Farm A4 Walls-1, rough grey stone face) with a
# pale coping drawn in the stone's own palette.

STONE_DARK = (44, 48, 64, 255)
STONE_MID = (100, 102, 104, 255)
STONE_LIGHT = (150, 150, 138, 255)
STONE_PALE = (178, 176, 160, 255)
WOOD_DARK = (62, 38, 24, 255)
WOOD = (122, 80, 44, 255)
WOOD_LIGHT = (168, 116, 64, 255)


def terrace_soils() -> dict[int, Image.Image]:
    """Game-scale soil per terrace level, richer and darker up the hill:
    brown dirt, red-brown loam, dark furrowed tilth (Farm B-01)."""
    return {1: shrink(a2_fill(FARM_A2, 0, 0), (TILE, TILE)),
            2: shrink(a2_fill(FARM_A2, 1, 3), (TILE, TILE)),
            3: shrink(crop("Farm/tile-B-01.png", (120, 408, 168, 456)), (TILE, TILE))}


def stone_face() -> Image.Image:
    return shrink(a4_fill("Farm/Auto-tile-A4-Walls-1.png", 7, 0, face=True), (TILE, TILE))


def coping(width: int, height: int) -> Image.Image:
    """A run of pale capstones: dark outline, light top, mid underside,
    with a joint every 8 px."""
    im = Image.new("RGBA", (width, height), STONE_LIGHT)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, width - 1, height - 1), outline=STONE_DARK)
    d.line((1, 1, width - 2, 1), fill=STONE_PALE)
    d.line((1, height - 2, width - 2, height - 2), fill=STONE_MID)
    for x in range(7, width - 1, 8):
        d.line((x, 1, x, height - 2), fill=STONE_MID)
    return im


def curb_tile(soil: Image.Image, side: str) -> Image.Image:
    """Soil with a 4 px stone curb down one side: the raised terrace's edge."""
    tile = soil.copy()
    curb = coping(TILE, 4).rotate(90, expand=True)  # 4 x 16
    tile.paste(curb, (0 if side == "left" else TILE - 4, 0))
    # A soft shadow cast onto the soil just inside the curb.
    shade = Image.new("RGBA", (1, TILE), (0, 0, 0, 70))
    tile.alpha_composite(shade, (4 if side == "left" else TILE - 5, 0))
    return tile


def stairs_tile() -> Image.Image:
    """Four stone steps climbing north, with stone cheeks either side."""
    tile = Image.new("RGBA", (TILE, TILE), STONE_DARK)
    d = ImageDraw.Draw(tile)
    for i, y in enumerate(range(0, TILE, 4)):
        d.rectangle((2, y, TILE - 3, y + 2), fill=STONE_LIGHT if i % 2 else STONE_PALE)
        d.line((2, y + 3, TILE - 3, y + 3), fill=STONE_MID)
    face = stone_face()
    for x in (0, TILE - 2):
        tile.paste(face.crop((x, 0, x + 2, TILE)), (x, 0))
    d.line((1, 0, 1, TILE - 1), fill=STONE_DARK)
    d.line((TILE - 2, 0, TILE - 2, TILE - 1), fill=STONE_DARK)
    return tile


def wall_tiles() -> list[Image.Image]:
    """garden_walls.png cells (16x32): face in the bottom half, coping lip
    above it; the end pieces finish the wall beside stairs and corners."""
    tiles = []
    for kind in (WALL_PLAIN, WALL_LEFT_END, WALL_RIGHT_END):
        cell = Image.new("RGBA", (TILE, TILE * 2), (0, 0, 0, 0))
        face = stone_face()
        d = ImageDraw.Draw(face)
        d.line((0, TILE - 1, TILE - 1, TILE - 1), fill=STONE_DARK)  # foot of the wall
        if kind == WALL_LEFT_END:
            d.line((0, 0, 0, TILE - 1), fill=STONE_DARK)
        if kind == WALL_RIGHT_END:
            d.line((TILE - 1, 0, TILE - 1, TILE - 1), fill=STONE_DARK)
        cell.paste(face, (0, TILE))
        cell.paste(coping(TILE + 8, WALL_LIP).crop((4, 0, TILE + 4, WALL_LIP)), (0, TILE - WALL_LIP + 1))
        cd = ImageDraw.Draw(cell)
        if kind == WALL_LEFT_END:
            cd.line((0, TILE - WALL_LIP + 1, 0, TILE), fill=STONE_DARK)
        if kind == WALL_RIGHT_END:
            cd.line((TILE - 1, TILE - WALL_LIP + 1, TILE - 1, TILE), fill=STONE_DARK)
        tiles.append(cell)
    return tiles


def build_terrace_art() -> list[Image.Image]:
    """Saves garden_walls.png; returns the terrace tiles for the garden atlas."""
    walls = wall_tiles()
    sheet = Image.new("RGBA", (TILE * len(walls), TILE * 2), (0, 0, 0, 0))
    for i, cell in enumerate(walls):
        sheet.paste(cell, (i * TILE, 0))
    sheet.save(OUT / "garden_walls.png")
    soils = terrace_soils()
    path = shrink(a2_fill(FARM_A2, 2, 0), (TILE, TILE))  # sandy dirt
    return ([soils[1], soils[2], soils[3], path, stairs_tile()]
            + [curb_tile(soils[lvl], "left") for lvl in (1, 2, 3)]
            + [curb_tile(soils[lvl], "right") for lvl in (1, 2, 3)])


def save(name: str, im: Image.Image) -> None:
    im.save(OUT / f"{name}.png")


def build_counter() -> None:
    """Vertical bar counter from the Tavern bar (B-06): a 16x16 top-surface
    segment, and an end segment with the front panel below it."""
    bar = crop("Tavern/tile-B-06.png", (24, 408, 72, 465))
    top = shrink(bar.crop((0, 0, 48, 21)).rotate(90, expand=True), (TILE, TILE))
    front = shrink(bar.crop((0, 21, 48, 57)), (TILE, COUNTER_HEIGHT))
    save("counter_mid", top)
    end = Image.new("RGBA", (TILE, TILE + COUNTER_HEIGHT))
    end.paste(top, (0, 0))
    end.paste(front, (0, TILE))
    save("counter_end", end)


def build_plots() -> None:
    """A one-tile (16x16) raised bed: seeded tilth (Farm B-01) in a plank
    frame, so it stands out on any terrace soil; and 16x16 plant sprites for
    the crop stages: a shared sprout and leafy growing stage, then the
    mature crops (Farm B-01 growth sheet)."""
    bed = Image.new("RGBA", (TILE, TILE), WOOD)
    d = ImageDraw.Draw(bed)
    d.rectangle((0, 0, TILE - 1, TILE - 1), outline=WOOD_DARK)
    d.line((1, 1, TILE - 2, 1), fill=WOOD_LIGHT)
    d.line((1, 1, 1, TILE - 2), fill=WOOD_LIGHT)
    bed.paste(shrink(crop("Farm/tile-B-01.png", (192 + 18, 384 + 18, 192 + 78, 384 + 78)), (12, 12)), (2, 2))
    d.line((2, 2, TILE - 3, 2), fill=(0, 0, 0, 255))
    shade = Image.new("RGBA", (12, 1), (0, 0, 0, 90))
    bed.alpha_composite(shade, (2, 3))
    save("plot_soil", bed)
    save("crop_sprout", shrink(crop("Farm/tile-B-01.png", (48, 192, 96, 240)), (16, 16)))
    save("crop_growing", shrink(crop("Farm/tile-B-01.png", (240, 0, 288, 48)), (16, 16)))
    for i, (cx, cy) in enumerate(PLOT_CROPS, start=1):
        save(f"crop_ready_{i}", shrink(crop("Farm/tile-B-01.png", (cx, cy, cx + 48, cy + 48)), (16, 16)))


# Potion icons from the "Tier 1 - Simple" sheet (row 1: red, blue, green,
# yellow, purple; row 2: orange, pink, teal).
POTION_SHEET = ROOT / "assets/potions/Gemini_Generated_Image_ewvo4yewvo4yewvo.png"
POTION_ICONS = {
    "potion_red": (163, 397, 517, 836),
    "potion_blue": (716, 397, 984, 836),
    "potion_green": (1183, 397, 1537, 836),
    "potion_orange": (163, 950, 517, 1388),  # row 2
    "potion_yellow": (1785, 403, 1954, 828),
    "potion_purple": (2231, 403, 2528, 828),
    "potion_pink": (701, 956, 998, 1381),
    "potion_teal": (1232, 956, 1487, 1381),
}
POTION_ICON_HEIGHT = 12


def build_potions() -> None:
    sheet = Image.open(POTION_SHEET).convert("RGBA")
    for name, box in POTION_ICONS.items():
        im = sheet.crop(box)
        w = max(1, round(im.width * POTION_ICON_HEIGHT / im.height))
        shrink(im, (w, POTION_ICON_HEIGHT)).save(POTION_SHEET.parent / f"{name}.png")


def build_display_table() -> None:
    """A long plain table for the potion display: the Tavern B-01 table with
    its middle third repeated so three potion slots fit on top."""
    src = crop("Tavern/tile-B-01.png", (576, 0, 672, 96))
    # Drop the grey floor shadow under the table top.
    px = src.load()
    for y in range(src.height):
        for x in range(src.width):
            r, g, b, a = px[x, y]
            if a and max(r, g, b) - min(r, g, b) < 24 and min(r, g, b) > 110:
                px[x, y] = (0, 0, 0, 0)
    left, mid, right = (src.crop((x, 0, x + 32, 96)) for x in (0, 32, 64))
    wide = Image.new("RGBA", (32 * 5, 96))
    for i, part in enumerate((left, mid, mid, mid, right)):
        wide.paste(part, (32 * i, 0))
    save("display_table", shrink(wide, (54, 32)))


def build_rug(size: tuple[int, int]) -> None:
    """Runner rug (the packs have none): red weave with a gold border, in the
    palette of the Tavern banner."""
    w, h = size
    red, dark, gold = (128, 36, 38, 255), (84, 22, 26, 255), (201, 154, 72, 255)
    rug = Image.new("RGBA", size, red)
    d = ImageDraw.Draw(rug)
    d.rectangle((0, 0, w - 1, h - 1), outline=dark)
    d.rectangle((2, 2, w - 3, h - 3), outline=gold)
    d.rectangle((3, 3, w - 4, h - 4), outline=dark)
    for y in range(10, h - 8, 12):
        cx = w // 2
        d.polygon([(cx, y - 3), (cx + 3, y), (cx, y + 3), (cx - 3, y)], outline=gold)
        d.point([(cx, y)], fill=gold)
    for y in range(6, h - 5, 4):
        d.point([(5, y), (w - 6, y)], fill=dark)
    save("rug", rug)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)

    # Garden: the environment pack's grass, cobbles and brick walls (see
    # tools/build_garden_art.py), in the atlas layout above.
    tiles = garden_art.build(len(GRASS_SHAPES))[0]
    assert len(tiles) == GARDEN_TILE_COUNT
    atlas("garden_tiles", tiles)

    atlas("store_tiles", [
        a2_fill(TAVERN_A2, 1, 0),
        a2_fill(TAVERN_A2, 7, 2),
        a4_fill(TAVERN_WALLS, 4, 0, face=True),
        a4_fill(TAVERN_WALLS, 4, 0, face=False),
        a2_fill(TAVERN_A2, 6, 2),
        a2_fill(TAVERN_A2, 2, 1),   # small beige stone tiles (customer area)
        a2_fill(TAVERN_A2, 4, 0),   # dark parquet (dining alcove)
    ])

    for name, (sheet, box, size) in SPRITES.items():
        save(name, shrink(crop(sheet, box), size))
    build_counter()
    build_plots()
    build_rug((28, 186))
    build_potions()
    build_display_table()


if __name__ == "__main__":
    main()
