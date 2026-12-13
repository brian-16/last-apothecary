"""Builds the game-scale art in assets/art/ from the RPG Maker-format packs in
assets/tilesets/ (48 px tiles drawn for 48 px characters).

The game draws at 480x270 with ~16 px characters, so 48 px source tiles are
downscaled 3x to 16 px; object sprites are scaled to their in-game size.
Alpha is snapped to 0/255 so edges stay crisp under nearest filtering.

Run from the project root:  python tools/build_art.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "tilesets"
OUT = ROOT / "assets" / "art"
TILE = 16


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


def atlas(name: str, tiles: list[Image.Image]) -> None:
    sheet = Image.new("RGBA", (TILE * len(tiles), TILE), (0, 0, 0, 0))
    for i, tile in enumerate(tiles):
        sheet.paste(shrink(tile, (TILE, TILE)), (i * TILE, 0))
    sheet.save(OUT / f"{name}.png")


def sprite(name: str, im: Image.Image, size: tuple[int, int]) -> None:
    shrink(im, size).save(OUT / f"{name}.png")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)

    # --- Garden atlas: 0 grass, 1 fence (horizontal), 2 fence (vertical),
    #     3 dirt path.
    grass = a2_fill("Farm/Tile_A2-1 (2).png", 0, 1)
    fence = crop("Farm/tile-B-05.png", (480, 576, 528, 624))
    atlas("garden_tiles", [
        grass,
        over(grass, fence),
        over(grass, fence.rotate(90, expand=True)),
        a2_fill("Farm/Tile_A2-1 (2).png", 0, 0),
    ])

    # --- Store atlas: 0 wood floor, 1 cobblestone (sidewalk), 2 wall face,
    #     3 wall top, 4 counter, 5 stone threshold.
    walls = "Tavern/Auto-tile-A4-Walls-1.png"
    # Bar counter (B-06) seen side-on: top + front panel, turned so the
    # front faces the customers on the right of the counter.
    bar = crop("Tavern/tile-B-06.png", (24, 408, 72, 465)).rotate(90, expand=True)
    atlas("store_tiles", [
        a2_fill("Tavern/Tile_A2 (2).png", 1, 0),
        a2_fill("Tavern/Tile_A2 (2).png", 7, 2),
        a4_fill(walls, 4, 0, face=True),
        a4_fill(walls, 4, 0, face=False),
        bar,
        a2_fill("Tavern/Tile_A2 (2).png", 6, 2),
    ])

    # --- Sprites at in-game size.
    sprite("cauldron", crop("Tavern/tile-B-05.png", (576, 192, 672, 288)), (32, 32))
    sprite("seed_forge", crop("Tavern/tile-B-03.png", (0, 0, 96, 96)), (32, 32))
    sprite("plot", crop("Farm/tile-B-02.png", (480, 576, 576, 672)), (48, 48))
    sprite("basket", crop("Farm/tile-B-01.png", (336, 576, 384, 624)), (16, 16))
    # Door: vertical log planks (A4 wall face), 16x48 to fill the doorway.
    sprite("door", crop(walls, (96, 144, 144, 240)), (16, 48))


if __name__ == "__main__":
    main()
