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


SIDE_VIEW = {
    "archer": ({"idle": archer_row(0, 5), "walk": archer_row(2, 8)}, {"idle": 6.0, "walk": 10.0}, True),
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


# --- The roster: side-view sheets (most face right), sliced per animation ---
# Each look's idle and walk come from rows of a sheet (or separate strips).
# Frames are trimmed to the character (the union of its idle and walk
# frames), centred on its feet (the middle of its lowest rows of pixels in
# the first idle frame), and written as strips into generated/ with a
# mirrored copy for the other side. Characters drawn more than
# HALVE_ABOVE px tall are halved first (like the Archer). Each tier has a
# height cap (TIER_HEIGHT, before CHARACTER_SCALE), so bosses stand a little
# taller than shoppers without filling a doorway. Pixel art scaled by an odd
# factor drops and doubles rows (it looks chopped, worst next to the
# counters' straight edges), so a look is only ever drawn at one of
# CLEAN_SCALES: its sheet as is (x CHARACTER_SCALE, like every other
# character) or pixel for pixel on screen (0.8 x 1.25 = 1); a look too tall
# for its cap even 1:1 is halved first.
#
# The tool writes scripts/character_roster.gd: frames, offsets, scales,
# head raises, names and the Stars each look needs (CharacterLooks reads it).
HALVE_ABOVE = 44
# tier (min stars) -> drawn height cap (px, before CHARACTER_SCALE)
TIER_HEIGHT = {1.0: 24, 2.0: 24, 3.0: 24, 4.0: 26, 5.0: 28, 6.0: 30, 7.0: 36}

# Looks drawn at a set scale instead.
SCALE_OVERRIDE = {}
# Looks kept at their sheet's full resolution (drawn at a clean scale like
# the rest, never halved): halving these (box-filtered) smears their
# detail - the Cacodaemon's eye, the Cyclops's face, Santa's trim - and
# shrinks the Goblin King, a boss, to shopper size.
NO_HALVE = {"santa", "cyclops", "cacodaemon", "goblin_king"}
# Allowed sprite scales, largest first (CharacterLooks multiplies by 1.25).
CLEAN_SCALES = (1.0, 0.8)
# Screen px per tier-cap px (the cap is in sheet px at CHARACTER_SCALE).
CHARACTER_SCALE = 1.25

C = "characters/"
# name -> (display name, min stars, idle (file, w, h, row, count), walk (...), faces_right, fps idle, fps walk)
ROSTER = {
    # General pool, unlocking as the Stars rise.
    "frog": ("Frog", 2.0, (C + "Frog Sprite Sheet.png", 32, 32, 0, 5), (C + "Frog Sprite Sheet.png", 32, 32, 1, 6), True, 8, 10),
    "adventurer": ("Adventurer", 2.0, (C + "Adventurer Sprite Sheet v1.5.png", 32, 32, 0, 13), (C + "Adventurer Sprite Sheet v1.5.png", 32, 32, 1, 8), True, 8, 10),
    "adventurer_naked": ("Adventurer", 2.0, (C + "Adventurer - Naked Sprite Sheet.png", 32, 32, 0, 13), (C + "Adventurer - Naked Sprite Sheet.png", 32, 32, 1, 8), True, 8, 10),
    "kobold_priest": ("Kobold Priest", 2.0, (C + "Kobold Priest Sprite Sheet.png", 32, 32, 0, 4), (C + "Kobold Priest Sprite Sheet.png", 32, 32, 1, 8), True, 6, 10),
    "adventurer_f": ("Adventurer", 3.0, (C + "Adventurer Female Sprite Sheet (1).png", 32, 32, 0, 6), (C + "Adventurer Female Sprite Sheet (1).png", 32, 32, 1, 8), True, 8, 10),
    "ratfolk_mage": ("Ratfolk Mage", 3.0, (C + "Ratfolk Mage Sprite Sheet.png", 32, 32, 0, 8), (C + "Ratfolk Mage Sprite Sheet.png", 32, 32, 1, 8), True, 8, 10),
    "mini_golem": ("Mini Golem", 3.0, (C + "Mini Golem Sprite Sheet.png", 32, 32, 0, 5), (C + "Mini Golem Sprite Sheet.png", 32, 32, 1, 8), True, 8, 10),
    "space_cadet": ("Space Cadet", 3.0, (C + "Space Cadet Sprite Sheet.png", 32, 32, 0, 4), (C + "Space Cadet Sprite Sheet.png", 32, 32, 1, 8), True, 6, 10),
    "gladiator": ("Gladiator", 4.0, (C + "Gladiator-Sprite Sheet.png", 32, 32, 0, 5), (C + "Gladiator-Sprite Sheet.png", 32, 32, 1, 8), True, 8, 10),
    "archaeologist": ("Archaeologist", 4.0, (C + "Archaeologist Sprite Sheet.png", 64, 32, 0, 8), (C + "Archaeologist Sprite Sheet.png", 64, 32, 1, 8), True, 8, 10),
    "dwarf": ("Dwarf", 4.0, (C + "Dwarf Sprite Sheet 1.3v.png", 64, 32, 0, 5), (C + "Dwarf Sprite Sheet 1.3v.png", 64, 32, 1, 8), True, 8, 10),
    "phoenixling": ("Phoenixling", 4.0, (C + "Phoenixling Sprite Sheet.png", 64, 64, 0, 4), (C + "Phoenixling Sprite Sheet.png", 64, 64, 3, 4), True, 8, 8),
    "warrior": ("Warrior", 5.0, (C + "WarriorChIdle.png", 51, 35, 0, 6), (C + "WarriorChWalk.png", 51, 35, 0, 7), True, 8, 10),
    "minotaur": ("Minotaur", 5.0, (C + "Minotaur - Sprite Sheet.png", 96, 96, 0, 5), (C + "Minotaur - Sprite Sheet.png", 96, 96, 1, 8), True, 8, 10),
    # Past five stars (the shop needs 500 Reputation to get there).
    "bandit_necromancer": ("Bandit Necromancer", 6.0, (C + "Bandit Necromancer Sprite Sheet.png", 32, 32, 0, 8), (C + "Bandit Necromancer Sprite Sheet.png", 32, 32, 1, 8), True, 8, 10),
    "incubus": ("Incubus", 6.0, (C + "Incubus Sprite Sheet.png", 96, 64, 0, 8), (C + "Incubus Sprite Sheet.png", 96, 64, 1, 8), True, 8, 10),
    "santa": ("Santa", 6.0, (C + "Santa - Sprite Sheet.png", 96, 96, 0, 5), (C + "Santa - Sprite Sheet.png", 96, 96, 1, 8), True, 8, 10),
    "cyclops": ("Cyclops", 6.0, (C + "Cyclops Sprite Sheet.png", 64, 64, 0, 15), (C + "Cyclops Sprite Sheet.png", 64, 64, 1, 12), True, 10, 10),
    "imp": ("Imp", 6.0, (C + "Imp Sprite Sheet.png", 32, 32, 0, 7), (C + "Imp Sprite Sheet.png", 32, 32, 1, 8), True, 8, 10),
    "witch": ("Witch", 6.0, (C + "Witch Sprite Sheet.png", 32, 32, 0, 4), (C + "Witch Sprite Sheet.png", 32, 32, 1, 8), True, 6, 10),
    "mimic": ("Mimic", 6.0, (C + "Mimic Sprite Sheet.png", 32, 32, 0, 4), (C + "Mimic Sprite Sheet.png", 32, 32, 2, 4), True, 4, 8),
    "ghoul": ("Ghoul", 6.0, (C + "Ghoul Sprite Sheet.png", 32, 32, 0, 4), (C + "Ghoul Sprite Sheet.png", 32, 32, 1, 8), True, 6, 10),
    "goblin_king": ("Goblin King", 6.0, (C + "Goblin King Sprite Sheet.png", 64, 64, 0, 4), (C + "Goblin King Sprite Sheet.png", 64, 64, 1, 6), True, 6, 8),
    "shardsoul_slayer": ("Shardsoul Slayer", 6.0, (C + "Shardsoul Slayer Sprite Sheet.png", 64, 64, 0, 8), (C + "Shardsoul Slayer Sprite Sheet.png", 64, 64, 1, 8), True, 8, 10),
    "brain_mole_monarch": ("Brain Mole Monarch", 6.0, (C + "Brain Mole Monarch Sprite Sheet.png", 32, 32, 0, 4), (C + "Brain Mole Monarch Sprite Sheet.png", 32, 32, 2, 4), True, 6, 8),
    "akaname": ("Akaname", 6.0, (C + "Akaname Sprite Sheet.png", 32, 32, 0, 5), (C + "Akaname Sprite Sheet.png", 32, 32, 1, 8), True, 8, 10),
    "cacodaemon": ("Cacodaemon", 6.0, (C + "Cacodaemon Sprite Sheet.png", 64, 64, 0, 6), (C + "Cacodaemon Sprite Sheet.png", 64, 64, 0, 6), True, 8, 8),
    # Only at the full seven stars.
    "military_bot": ("Military Incursion Bot", 7.0, (C + "Military Incursion Bot Sprite Sheet.png", 160, 96, 0, 2), (C + "Military Incursion Bot Sprite Sheet.png", 160, 96, 1, 4), True, 3, 6),
    "goblin_mech_rider": ("Goblin Mech Rider", 7.0, (C + "Goblin Mech Rider Sprite Sheet.png", 160, 96, 0, 2), (C + "Goblin Mech Rider Sprite Sheet.png", 160, 96, 1, 8), True, 3, 10),
}


def _cells(spec):
    path, w, h, row, count = spec
    image = Image.open(ASSETS / path).convert("RGBA")
    return [_despeckle_edges(image.crop((c * w, row * h, c * w + w, row * h + h))) for c in range(count)]


def _despeckle_edges(cell: Image.Image) -> Image.Image:
    """Clears lone opaque pixels on a cell's border (grid dots some sheets
    leave in their corners, like Santa's), which would stretch its crop."""
    alpha = cell.getchannel("A")
    w, h = cell.size
    border = [(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)]
    for x, y in border:
        if alpha.getpixel((x, y)) == 0:
            continue
        lonely = all(alpha.getpixel((x + dx, y + dy)) == 0
                     for dx in (-1, 0, 1) for dy in (-1, 0, 1)
                     if (dx or dy) and 0 <= x + dx < w and 0 <= y + dy < h)
        if lonely:
            cell.putpixel((x, y), (0, 0, 0, 0))
    return cell


def _feet_x(frame: Image.Image) -> float:
    alpha = frame.getchannel("A")
    bottom = alpha.getbbox()[3]
    xs = [x for y in range(max(0, bottom - 3), bottom) for x in range(frame.width) if alpha.getpixel((x, y)) > 100]
    return (min(xs) + max(xs) + 1) / 2.0


def _drawn(kinds) -> int:
    bottom = max(f.getchannel("A").getbbox()[3] for frames in kinds.values() for f in frames)
    return bottom - min(f.getchannel("A").getbbox()[1] for f in kinds["idle"])


def _clean_scale(drawn: int, stars: float) -> float:
    """The largest clean scale that fits the tier's cap."""
    cap = TIER_HEIGHT[stars]
    if drawn <= cap:
        return CLEAN_SCALES[0]
    return CLEAN_SCALES[1]


def _too_tall(kinds, stars: float) -> bool:
    """Even drawn 1:1 on screen the look would stand over its cap."""
    return _drawn(kinds) * CLEAN_SCALES[1] * CHARACTER_SCALE > TIER_HEIGHT[stars] * CHARACTER_SCALE


def build_roster() -> None:
    GENERATED.mkdir(exist_ok=True)
    lines = []
    for name, (label, stars, idle, walk, faces_right, fps_idle, fps_walk) in ROSTER.items():
        kinds = {"idle": _cells(idle), "walk": _cells(walk)}
        tall = max(f.getchannel("A").getbbox()[3] - f.getchannel("A").getbbox()[1] for f in kinds["idle"])
        if name not in NO_HALVE and (tall > HALVE_ABOVE or _too_tall(kinds, stars)):
            kinds = {k: [halve(f) for f in frames] for k, frames in kinds.items()}
        cx = _feet_x(kinds["idle"][0])
        union = None
        for frames in kinds.values():
            for f in frames:
                bb = f.getchannel("A").getbbox()
                union = bb if union is None else (min(union[0], bb[0]), min(union[1], bb[1]),
                                                  max(union[2], bb[2]), max(union[3], bb[3]))
        half = int(max(cx - union[0], union[2] - cx) + 0.999)
        width, height = half * 2, union[3] - union[1]
        height += height % 2
        idle_top = min(f.getchannel("A").getbbox()[1] for f in kinds["idle"])
        drawn = union[3] - idle_top
        scale = SCALE_OVERRIDE.get(name, _clean_scale(drawn, stars))
        ext, subs, anims = [], [], []
        reach = 8.0  # widest art reach either side of the cell's centre (CharacterLooks.half_width)
        for kind, frames in kinds.items():
            strip = Image.new("RGBA", (width * len(frames), height))
            for i, f in enumerate(frames):
                cell = f.crop((round(cx - half), union[3] - height, round(cx - half) + width, union[3]))
                strip.paste(cell, (i * width, 0))
                used = cell.getchannel("A").getbbox()
                if used:
                    reach = max(reach, width / 2.0 - used[0], used[2] - width / 2.0)
            facing = {"right": strip, "left": Image.new("RGBA", strip.size)}
            for i in range(len(frames)):
                cell = strip.crop((i * width, 0, i * width + width, height)).transpose(Image.FLIP_LEFT_RIGHT)
                facing["left"].paste(cell, (i * width, 0))
            if not faces_right:
                facing = {"right": facing["left"], "left": facing["right"]}
            ids = {}
            for side, image in facing.items():
                rel = f"characters/generated/{name}_{kind}_{side}.png"
                image.save(ASSETS / rel)
                ids[side] = f"{len(ext) + 1}_{kind}_{side}"
                ext.append(f'[ext_resource type="Texture2D" path="res://assets/{rel}" id="{ids[side]}"]')
                for i in range(len(frames)):
                    subs.append(f'[sub_resource type="AtlasTexture" id="AtlasTexture_{kind}_{side}_{i}"]\n'
                                f'atlas = ExtResource("{ids[side]}")\n'
                                f"region = Rect2({i * width}, 0, {width}, {height})")
            for direction, side in (("down", "right"), ("up", "left"), ("left", "left"), ("right", "right")):
                entries = ['{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_%s_%s_%d")\n}' % (kind, side, i)
                           for i in range(len(frames))]
                anims.append('{\n"frames": [%s],\n"loop": true,\n"name": &"%s_%s",\n"speed": %s\n}'
                             % (", ".join(entries), kind, direction, float(fps_idle if kind == "idle" else fps_walk)))
        text = (f'[gd_resource type="SpriteFrames" load_steps={len(ext) + len(subs) + 1} format=3]\n\n'
                + "\n".join(ext) + "\n\n" + "\n\n".join(subs)
                + "\n\n[resource]\nanimations = [" + ", ".join(anims) + "]\n")
        (OUT / f"{name}_frames.tres").write_text(text, newline="\n")
        # Feet at the bottom of the cell; CharacterLooks.apply puts them on the origin.
        offset_y = round(WIZARD_FEET_FROM_CENTRE[1] / scale - height / 2.0)
        head = max(0.0, round(drawn * scale - WIZARD_HEIGHT, 1))
        lines.append((name, label, stars, offset_y, scale, head, reach))
        print(f"{name:20} cell {width}x{height} drawn {drawn} scale {scale} offset {offset_y} head {head}")
    out = ['class_name CharacterRoster', 'extends RefCounted',
           '## Written by tools/build_characters.py (build_roster): the side-view',
           '## looks sliced from the sheets in assets/characters/. Do not edit by hand.', '',
           'const FRAMES := {']
    out += [f'\t&"{n}": preload("res://assets/characters/{n}_frames.tres"),' for n, *_ in lines]
    out += ['}', '', 'const NAMES := {'] + [f'\t&"{n}": "{l}",' for n, l, *_ in lines]
    out += ['}', '', '## Stars the shop needs before this look walks in.', 'const MIN_STARS := {']
    out += [f'\t&"{n}": {s},' for n, l, s, *_ in lines]
    out += ['}', '', 'const OFFSETS := {'] + [f'\t&"{n}": Vector2(0, {o}),' for n, l, s, o, *_ in lines]
    out += ['}', '', 'const SCALES := {'] + [f'\t&"{n}": Vector2({sc}, {sc}),' for n, l, s, o, sc, h, r in lines]
    out += ['}', '', 'const HEAD_RAISE := {'] + [f'\t&"{n}": {h},' for n, l, s, o, sc, h, r in lines]
    out += ['}', '', '## How far each look\'s art reaches either side of its feet (sheet px,',
            '## over every idle and walk frame), so CharacterLooks.half_width needs no',
            '## texture readback when a look first walks in.', 'const REACH := {']
    out += [f'\t&"{n}": {r},' for n, l, s, o, sc, h, r in lines]
    out += ['}', '']
    (ROOT / "scripts" / "character_roster.gd").write_text("\n".join(out), newline="\n")


if __name__ == "__main__":
    for name, spec in CHARACTERS.items():
        build(name, *spec)
    for name, spec in SIDE_VIEW.items():
        build_side_view(name, *spec)
    build_roster()
