"""Builds SpriteFrames resources for the Tiny Tileset characters.

Writes assets/characters/<name>_frames.tres (knight, rogue, monster) with
idle_<dir> and walk_<dir> animations for down/up/left/right, the same
animation names as wizard_frames.tres, so Customer/Worker/Player code can
swap between them freely.

The packs' frames are 32x32 with the feet at (16, 29); the wizard's are
48x48 with the feet at (24, 32). Each frame is an AtlasTexture padded
(margin) to 48x48 with its feet at the wizard's spot, so every character
lines up on the same AnimatedSprite2D (position (0, -8)) without offsets.

Run from the project root: python tools/build_characters.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CHARS = ROOT / "assets" / "characters"
HEROES = "top_down_heroes_lite_v2.1/spritesheets/strips"
MONSTERS = "top_down_monsters_lite_v2/spritesheets/strips"

FRAME = 32
# Pad 32x32 to 48x48, moving the feet from (16, 29) to (24, 32).
MARGIN = (8, 3, 16, 16)

# name -> (strip folder, file prefix, name of its walk animation)
CHARACTERS = {
    "knight": (HEROES, "knight", "walk"),
    "rogue": (HEROES, "rogue", "walk"),
    "monster": (MONSTERS, "skeleton", "move"),  # the Skeleton
}
DIRECTIONS = ("down", "up", "left", "right")
# Frame rates from the packs' frame durations (idle 180 ms, walk 100 ms).
SPEEDS = {"idle": 5.5, "walk": 10.0}


def build(name: str, folder: str, prefix: str, walk_tag: str) -> None:
    ext, subs, anims = [], [], []
    for kind, tag in (("idle", "idle"), ("walk", walk_tag)):
        for direction in DIRECTIONS:
            strip = f"{folder}/{prefix}_{tag}_{direction}.png"
            frames = Image.open(CHARS / strip).width // FRAME
            ext_id = f"{len(ext) + 1}_{kind}_{direction}"
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/characters/{strip}" id="{ext_id}"]')
            entries = []
            for i in range(frames):
                sub_id = f"AtlasTexture_{kind}_{direction}_{i}"
                subs.append(
                    f'[sub_resource type="AtlasTexture" id="{sub_id}"]\n'
                    f'atlas = ExtResource("{ext_id}")\n'
                    f"region = Rect2({i * FRAME}, 0, {FRAME}, {FRAME})\n"
                    f"margin = Rect2{MARGIN}")
                entries.append('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % sub_id)
            anims.append('{\n"frames": [%s],\n"loop": true,\n"name": &"%s_%s",\n"speed": %s\n}'
                         % (", ".join(entries), kind, direction, SPEEDS[kind]))
    text = (f'[gd_resource type="SpriteFrames" load_steps={len(ext) + len(subs) + 1} format=3]\n\n'
            + "\n".join(ext) + "\n\n" + "\n\n".join(subs)
            + "\n\n[resource]\nanimations = [" + ", ".join(anims) + "]\n")
    (CHARS / f"{name}_frames.tres").write_text(text, newline="\n")
    print(f"wrote {name}_frames.tres")


if __name__ == "__main__":
    for name, (folder, prefix, walk_tag) in CHARACTERS.items():
        build(name, folder, prefix, walk_tag)
