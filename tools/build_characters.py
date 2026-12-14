"""Builds SpriteFrames resources for the Tiny Tileset characters.

Writes assets/characters/<name>_frames.tres with idle_<dir> and walk_<dir>
animations for down/up/left/right, the same animation names as
wizard_frames.tres, so Customer/Worker code can swap between them freely.
Frame rates come from each pack's JSON frame durations.

The packs use different frame sizes and feet points. The script prints,
per character, the AnimatedSprite2D offset that puts its feet where the
wizard's are, and how much taller than the wizard it is drawn. Those go
into scripts/character_looks.gd (OFFSETS / HEAD_RAISE).

Run from the project root: python tools/build_characters.py
"""
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
OUT = ASSETS / "characters"

# The wizard sheet: 48x48 frames, feet at (24, 32), about 20 px tall.
WIZARD_FEET_FROM_CENTRE = (0, 8)
WIZARD_HEIGHT = 20

# name -> (pack folder under assets/, file prefix, walk tag, frame size, feet)
CHARACTERS = {
    "knight": ("characters/top_down_heroes_lite_v2.1", "knight", "walk", 32, (16, 29)),
    "rogue": ("characters/top_down_heroes_lite_v2.1", "rogue", "walk", 32, (16, 29)),
    "monster": ("characters/top_down_monsters_lite_v2", "skeleton", "move", 32, (16, 29)),
    "slime": ("characters/top_down_monsters_lite_v2", "slime", "move", 32, (16, 29)),
    "sporeling": ("characters/top_down_monsters_lite_v2", "sporeling", "move", 32, (16, 29)),
    "king_slime": ("characters", "king_slime", "walk", 64, (32, 61)),
    "elemental": ("characters/elemental_spirits_lite_v1", "gnome", "walk", 48, (24, 44)),
    "orc": ("characters/orc_warband_lite_v1", "goblin_stabber", "walk", 48, (24, 44)),
}
DIRECTIONS = ("down", "up", "left", "right")


def frame_rates(sheet_json: Path, walk_tag: str) -> dict:
    data = json.loads(sheet_json.read_text())
    frames, rates = data["frames"], {}
    for tag in data["meta"]["frameTags"]:
        for kind, name in (("idle", "idle_down"), ("walk", f"{walk_tag}_down")):
            if tag["name"] == name:
                durations = [frames[i]["duration"] for i in range(tag["from"], tag["to"] + 1)]
                rates[kind] = round(1000.0 * len(durations) / sum(durations), 1)
    return rates


def visible_top(strip: Path, size: int) -> int:
    alpha = Image.open(strip).convert("RGBA").crop((0, 0, size, size)).getchannel("A")
    return alpha.point(lambda a: 255 if a > 100 else 0).getbbox()[1]


def build(name, pack, prefix, walk_tag, size, feet) -> None:
    sheets = ASSETS / pack / "spritesheets"
    rates = frame_rates(sheets / f"{prefix}.json", walk_tag)
    ext, subs, anims = [], [], []
    for kind, tag in (("idle", "idle"), ("walk", walk_tag)):
        for direction in DIRECTIONS:
            strip = f"{pack}/spritesheets/strips/{prefix}_{tag}_{direction}.png"
            count = Image.open(ASSETS / strip).width // size
            ext_id = f"{len(ext) + 1}_{kind}_{direction}"
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/{strip}" id="{ext_id}"]')
            entries = []
            for i in range(count):
                sub_id = f"AtlasTexture_{kind}_{direction}_{i}"
                subs.append(f'[sub_resource type="AtlasTexture" id="{sub_id}"]\n'
                            f'atlas = ExtResource("{ext_id}")\n'
                            f"region = Rect2({i * size}, 0, {size}, {size})")
                entries.append('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % sub_id)
            anims.append('{\n"frames": [%s],\n"loop": true,\n"name": &"%s_%s",\n"speed": %s\n}'
                         % (", ".join(entries), kind, direction, rates[kind]))
    text = (f'[gd_resource type="SpriteFrames" load_steps={len(ext) + len(subs) + 1} format=3]\n\n'
            + "\n".join(ext) + "\n\n" + "\n\n".join(subs)
            + "\n\n[resource]\nanimations = [" + ", ".join(anims) + "]\n")
    (OUT / f"{name}_frames.tres").write_text(text, newline="\n")

    offset = (size // 2 - feet[0], WIZARD_FEET_FROM_CENTRE[1] - (feet[1] - size // 2))
    height = feet[1] - visible_top(ASSETS / f"{pack}/spritesheets/strips/{prefix}_idle_down.png", size)
    print(f"{name:11} offset Vector2{offset}  height {height}  head_raise {max(0, height - WIZARD_HEIGHT)}"
          f"  fps idle {rates['idle']} walk {rates['walk']}")


# Side-view characters drawn about twice the size of the rest of the cast,
# facing one way only. Their frames are halved (box filter, alpha snapped
# back to on/off so the edges stay crisp) into strips under
# assets/characters/generated/, with a mirrored copy for the other side.
# name -> (frames: list of (image path, crop box), fps per kind, faces_right)
GENERATED = OUT / "generated"
ARCHER = "characters/GandalfHardcore Archer/GandalfHardcore Archer sheet.png"


def archer_row(row: int, count: int) -> list:
    return [(ARCHER, (c * 64, row * 64, c * 64 + 64, row * 64 + 64)) for c in range(count)]


def numbered(folder: str, count: int) -> list:
    return [(f"characters/Sprites/{folder}/Idle{i}.png", None) for i in range(1, count + 1)]


SIDE_VIEW = {
    "archer": ({"idle": archer_row(0, 5), "walk": archer_row(2, 8)}, {"idle": 6.0, "walk": 10.0}, True),
    "eleonore": ({"idle": numbered("Eleonore/Idle", 9), "walk": numbered("Eleonore/Idle", 9)},
                 {"idle": 8.0, "walk": 12.0}, True),
    "joanna": ({"idle": numbered("Joanna/Idle", 6), "walk": numbered("Joanna/Idle", 6)},
               {"idle": 6.0, "walk": 10.0}, False),
}


def halve(frame: Image.Image) -> Image.Image:
    small = frame.resize((frame.width // 2, frame.height // 2), Image.BOX)
    r, g, b, a = small.split()
    a = a.point(lambda v: 255 if v >= 110 else 0)
    return Image.merge("RGBA", (r, g, b, a))


def build_side_view(name, frames, rates, faces_right) -> None:
    GENERATED.mkdir(exist_ok=True)
    size = 32
    ext, subs, anims, union = [], [], [], None
    for kind, sources in frames.items():
        cells = []
        for path, box in sources:
            image = Image.open(ASSETS / path).convert("RGBA")
            cells.append(halve(image.crop(box) if box else image))
        strip = Image.new("RGBA", (size * len(cells), size))
        for i, cell in enumerate(cells):
            strip.paste(cell, (i * size, 0))
            bb = cell.getchannel("A").getbbox()
            if bb:
                union = bb if union is None else (min(union[0], bb[0]), min(union[1], bb[1]),
                                                  max(union[2], bb[2]), max(union[3], bb[3]))
        facing = {"right": strip, "left": strip.transpose(Image.FLIP_LEFT_RIGHT)}
        if not faces_right:
            facing = {"right": facing["left"], "left": facing["right"]}
        files = {}
        for side, image in facing.items():
            rel = f"characters/generated/{name}_{kind}_{side}.png"
            image.save(ASSETS / rel)
            ext_id = f"{len(ext) + 1}_{kind}_{side}"
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/{rel}" id="{ext_id}"]')
            files[side] = ext_id
        for side, ext_id in files.items():
            for i in range(len(cells)):
                subs.append(f'[sub_resource type="AtlasTexture" id="AtlasTexture_{kind}_{side}_{i}"]\n'
                            f'atlas = ExtResource("{ext_id}")\n'
                            f"region = Rect2({i * size}, 0, {size}, {size})")
        # Down and up have no art of their own: they reuse the right side.
        for direction, side in (("down", "right"), ("up", "left"), ("left", "left"), ("right", "right")):
            entries = ['{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_%s_%s_%d")\n}' % (kind, side, i)
                       for i in range(len(cells))]
            anims.append('{\n"frames": [%s],\n"loop": true,\n"name": &"%s_%s",\n"speed": %s\n}'
                         % (", ".join(entries), kind, direction, rates[kind]))
    text = (f'[gd_resource type="SpriteFrames" load_steps={len(ext) + len(subs) + 1} format=3]\n\n'
            + "\n".join(ext) + "\n\n" + "\n\n".join(subs)
            + "\n\n[resource]\nanimations = [" + ", ".join(anims) + "]\n")
    (OUT / f"{name}_frames.tres").write_text(text, newline="\n")
    feet_y, height = union[3], union[3] - union[1]
    offset = (0, WIZARD_FEET_FROM_CENTRE[1] - (feet_y - size // 2))
    print(f"{name:11} offset Vector2{offset}  height {height}  head_raise {max(0, height - WIZARD_HEIGHT)}"
          f"  box {union}")


if __name__ == "__main__":
    for name, spec in CHARACTERS.items():
        build(name, *spec)
    for name, spec in SIDE_VIEW.items():
        build_side_view(name, *spec)
