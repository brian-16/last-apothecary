"""Garden art from the "Pixel Art Top Down - Basic" pack (assets/environment/).

Writes assets/art/garden_tiles.png (same atlas layout build_levels.py expects,
plus grass and cobble variants at the end), garden_walls.png (terrace walls
in the pack's grey brick) and the env_*.png decor sprites: trees, bushes,
grass tufts, stone ruins, pots and rocks.

The pack is drawn on a 16 px grid like the game, so tiles and most props are
used 1:1; only the big trees are shrunk to fit a 480x270 screen.

build_art.py calls build() in place of its old garden atlas.
"""
from pathlib import Path

from PIL import Image, ImageEnhance

ROOT = Path(__file__).resolve().parent.parent
TEX = ROOT / "assets" / "environment" / "Texture"
OUT = ROOT / "assets" / "art"
TILE = 16

GRASS = "TX Tileset Grass.png"
WALL = "TX Tileset Wall.png"
PROPS = "Extra/TX Props with Shadow.png"
PLANTS = "Extra/TX Plant with Shadow.png"

# Grass tiles (col, row) on the grass sheet: plain blades first, then the
# ones with flowers and pebbles. Cobbles are the worn paving stones below.
GRASS_PLAIN = [(0, 0), (1, 0), (2, 1), (3, 0), (4, 2), (5, 3), (6, 1), (7, 2),
               (0, 4), (1, 5), (3, 6), (5, 5)]
GRASS_FLOWERS = [(8, 0), (9, 1), (10, 2), (11, 1), (12, 3), (13, 2), (14, 5), (15, 4),
                 (8, 5), (10, 6), (12, 6), (9, 4)]
COBBLES = [(0, 9), (1, 9), (2, 9), (3, 9), (0, 10), (1, 10), (2, 10), (3, 10),
           (5, 9), (6, 9), (5, 10), (6, 10)]

# The long brick wall on the wall sheet: capstones on top, three brick
# courses, a plinth at the foot.
WALL_BOX = (32, 192, 160, 256)

# name -> (sheet, box, scale). Boxes found by tracing the sheets' sprites.
DECOR = {
    "env_tree_big": (PLANTS, (24, 14, 137, 153), 0.55),
    "env_tree_mid": (PLANTS, (161, 17, 258, 153), 0.55),
    "env_tree_small": (PLANTS, (295, 31, 378, 151), 0.6),
    "env_bush_big": (PLANTS, (216, 185, 266, 229), 0.75),
    "env_bush_round": (PLANTS, (282, 186, 323, 233), 0.75),
    "env_bush_wide": (PLANTS, (156, 190, 197, 223), 0.75),
    "env_bush_tall": (PLANTS, (346, 190, 389, 227), 0.75),
    "env_bush_small": (PLANTS, (98, 195, 127, 222), 1.0),
    "env_bush_tiny": (PLANTS, (38, 198, 61, 219), 1.0),
    "env_tuft_1": (PLANTS, (8, 394, 25, 403), 1.0),
    "env_tuft_2": (PLANTS, (41, 394, 57, 404), 1.0),
    "env_tuft_3": (PLANTS, (73, 394, 88, 404), 1.0),
    "env_tuft_4": (PLANTS, (102, 394, 117, 405), 1.0),
    "env_tuft_5": (PLANTS, (43, 427, 56, 436), 1.0),
    "env_tuft_6": (PLANTS, (71, 459, 85, 469), 1.0),
    "env_pillar": (PROPS, (352, 174, 386, 253), 0.6),
    "env_pillar_broken": (PROPS, (416, 194, 450, 253), 0.6),
    "env_statue": (PROPS, (445, 20, 484, 95), 0.6),
    "env_ruin_ring": (PROPS, (420, 359, 477, 410), 0.6),
    "env_rock_big": (PROPS, (3, 430, 62, 474), 0.6),
    "env_rock_1": (PROPS, (162, 482, 191, 511), 0.6),
    "env_rock_2": (PROPS, (130, 484, 159, 508), 0.6),
    "env_rock_3": (PROPS, (68, 487, 94, 508), 0.7),
    "env_rubble": (PROPS, (289, 486, 322, 507), 0.7),
    "env_pot": (PROPS, (163, 86, 191, 127), 0.5),
    "env_pot_round": (PROPS, (164, 288, 191, 317), 0.6),
    "env_gravestone": (PROPS, (227, 183, 255, 223), 0.6),
    "env_sign": (PROPS, (99, 160, 128, 194), 0.6),
}


def sheet(name: str) -> Image.Image:
    return Image.open(TEX / name).convert("RGBA")


def cell(im: Image.Image, col: int, row: int) -> Image.Image:
    return im.crop((col * TILE, row * TILE, col * TILE + TILE, row * TILE + TILE))


def shrink(im: Image.Image, scale: float) -> Image.Image:
    if scale == 1.0:
        return im
    size = (max(1, round(im.width * scale)), max(1, round(im.height * scale)))
    small = im.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")
    # Soft shadows keep their translucency; edges of solid shapes snap.
    alpha = small.getchannel("A").point(lambda a: 0 if a < 40 else (a if a < 150 else 255))
    small.putalpha(alpha)
    return small


def rows(im: Image.Image, picks: list[int]) -> Image.Image:
    """A strip made of the given pixel rows of im, in order."""
    out = Image.new("RGBA", (im.width, len(picks)))
    for i, y in enumerate(picks):
        out.paste(im.crop((0, y, im.width, y + 1)), (0, i))
    return out


def wall_strip() -> Image.Image:
    """The brick wall squeezed to the game's 16 px face plus a 6 px lip of
    capstones (22 rows): capstone highlight and shadow, one brick course,
    the plinth."""
    w = sheet(WALL).crop(WALL_BOX)
    lip = [0, 1, 2, 3, 16, 17]
    face = list(range(18, 27)) + list(range(57, 64))
    return rows(w, lip + face)


def wall_tiles() -> list[Image.Image]:
    """16x32 cells: plain, left end, right end (same order as build_art)."""
    strip = wall_strip()
    lip = 6
    pieces = [strip.crop((16, 0, 32, strip.height)),   # plain
              strip.crop((0, 0, 16, strip.height)),    # left end (finished edge)
              strip.crop((112, 0, 128, strip.height))]  # right end
    out = []
    for piece in pieces:
        c = Image.new("RGBA", (TILE, TILE * 2))
        c.paste(piece, (0, TILE - lip))
        out.append(c)
    return out


def stone_palette() -> tuple:
    w = sheet(WALL).crop(WALL_BOX)
    px = w.load()
    return px[40, 1], px[40, 8], px[40, 14], px[40, 9 + 18 - 9]  # light, mid, shade, mortar-ish


def stairs_tile(grass: Image.Image) -> Image.Image:
    """Four capstone steps climbing north between stone cheeks."""
    w = sheet(WALL).crop(WALL_BOX)
    tile = Image.new("RGBA", (TILE, TILE))
    step = rows(w.crop((20, 0, 36, w.height)), [1, 6, 12, 18])  # highlight, face, shade, mortar
    for y in range(0, TILE, 4):
        tile.paste(step, (0, y))
    cheek = w.crop((0, 18, 3, 34))  # the wall's finished left edge
    tile.paste(cheek, (0, 0))
    tile.paste(cheek.transpose(Image.FLIP_LEFT_RIGHT), (TILE - 3, 0))
    return tile


def curb_tile(grass: Image.Image, side: str) -> Image.Image:
    """Grass with a 4 px capstone curb down one side."""
    w = sheet(WALL).crop(WALL_BOX)
    cap = rows(w.crop((40, 0, 56, w.height)), [0, 1, 3, 16]).rotate(90, expand=True)  # 4 x 16
    tile = grass.copy()
    tile.paste(cap, (0 if side == "left" else TILE - 4, 0))
    shade = Image.new("RGBA", (1, TILE), (0, 0, 0, 60))
    tile.alpha_composite(shade, (4 if side == "left" else TILE - 5, 0))
    return tile


def grass_tiles() -> dict:
    g = sheet(GRASS)
    plain = [cell(g, c, r) for c, r in GRASS_PLAIN]
    flowers = [cell(g, c, r) for c, r in GRASS_FLOWERS]
    cobbles = [cell(g, c, r) for c, r in COBBLES]
    hedge = ImageEnhance.Brightness(plain[0]).enhance(0.8)
    return {"plain": plain, "flowers": flowers, "cobbles": cobbles, "hedge": hedge}


def build(grass_shape_count: int) -> tuple[list[Image.Image], int, int, int, int]:
    """Writes garden_walls.png and the decor sprites; returns the garden atlas
    tiles and where the variant tiles start / how many there are:
    (tiles, grass_variant_base, grass_variant_count, cobble_base, cobble_count)."""
    t = grass_tiles()
    base = t["plain"][0]
    walls = wall_tiles()
    sheet_out = Image.new("RGBA", (TILE * len(walls), TILE * 2))
    for i, c in enumerate(walls):
        sheet_out.paste(c, (i * TILE, 0))
    sheet_out.save(OUT / "garden_walls.png")

    tiles = [t["cobbles"][0], t["hedge"]]
    tiles += [base] * grass_shape_count                    # grass autotile shapes: all grass now
    tiles += [base, base, base, t["cobbles"][0], stairs_tile(base)]  # soils 1-3, path, stairs
    tiles += [curb_tile(base, "left")] * 3 + [curb_tile(base, "right")] * 3
    grass_variants = t["plain"] + t["flowers"]
    grass_base = len(tiles)
    tiles += grass_variants
    cobble_base = len(tiles)
    tiles += t["cobbles"]

    for name, (src, box, scale) in DECOR.items():
        shrink(sheet(src).crop(box), scale).save(OUT / f"{name}.png")
    return tiles, grass_base, len(grass_variants), cobble_base, len(t["cobbles"])
