"""Builds the small icons the workers' action bubbles use that no art pack
has: assets/art/icon_sickle.png (a Gardener harvesting).
Run: python tools/build_action_icons.py"""
from PIL import Image

PALETTE = {
    ".": None,
    "o": (40, 28, 20, 255),     # outline
    "s": (196, 204, 214, 255),  # blade
    "h": (240, 244, 248, 255),  # blade highlight
    "w": (150, 96, 52, 255),    # handle
    "d": (104, 64, 34, 255),    # handle shade
}

SICKLE = [
    "....oooo....",
    "..oohhsso...",
    ".ohs...oso..",
    ".os.....oso.",
    "oso......os.",
    "oso......os.",
    ".o......oso.",
    "........os..",
    ".......owo..",
    "......owdo..",
    ".....owdo...",
    ".....ooo....",
]


def build(rows, path):
    img = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if PALETTE[c]:
                img.putpixel((x, y), PALETTE[c])
    img.save(path)
    print("wrote", path)


if __name__ == "__main__":
    build(SICKLE, "assets/art/icon_sickle.png")
