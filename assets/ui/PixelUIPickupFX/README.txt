================================================================
 PIXEL UI & PICKUP FX  (v1.0)
 PIXEL FX SERIES - Pack A8 - the juice for collectibles, loot and menus
================================================================
Collectibles (spinning coins, sparkling gems, XP orbs, hearts, stars, keys - 16 and 32 px - plus a coin drop bounce),
pickup and reward bursts (collect burst, magnet pull, chest reward burst, quest complete), loot rarity glows
(uncommon / rare / epic / legendary / mythic), number and text pops (+gain, -damage, crit, heal, +XP, x10 combo, OK,
LEVEL UP banner) and UI feedback (button click, slot hover, selection cursor, cooldown sweep, notification badge,
progress bar sparkle). Same FX64 palette, rules, database columns and engine layout as Packs A1-A7.
This pack completes the PIXEL FX SERIES (A1-A8).

----------------------------------------------------------------
HONEST COUNT
----------------------------------------------------------------
41 original animations - 381 original frames (counted by code: global md5 dedupe over every frame cell in the
pack, empty cells skipped; a frame that appears twice counts once).
NOT counted in those numbers (listed for transparency):
  colour variants (Recolors/: silver / copper coins, sapphire / emerald / amethyst gems, mana orb ...) .. 16 animations, 107 frames
  rotations / shifts <= 3 px / mirrors found among originals .............................................. 0 frames (checked by code)
Per category (originals):
  01_Collectibles           13 animations     91 frames
  02_Pickup_Reward_Bursts    6 animations     66 frames
  03_Rarity_Glows            8 animations     96 frames
  04_Numbers_Text            8 animations     81 frames
  05_UI_Feedback             6 animations     47 frames

----------------------------------------------------------------
HOW TO USE THEM
----------------------------------------------------------------
  - Collectibles loop forever in the world; on pickup hide the item and play collect_burst + a number / text pop.
  - Coins: coin_drop_bounce when a coin is spawned, then coin_gold_spin_loop.
  - Loot: put rarity_<tier>_glow_loop behind the dropped item (same anchor = centre of the item).
  - Numbers: the digits are a 3x5 font with a K outline; the strips show '+100', '-25', '999', '+50' - for your own
    values use Palette/ + the README tip below, or keep these as generic popups.
  - Cooldown: cooldown_sweep_18 sits over a 16x16 ability icon; frame 10 = ready flash.
  - UI rows use anchors that match common layouts (slot centre, arrow tip, bar end) - see the database.
  Tip for custom numbers: every digit is 3x5 px + 1 px gap; cut the digits from number_pop frames (frame 4 = clean
  1x digits) to compose any value.

----------------------------------------------------------------
FOLDERS
----------------------------------------------------------------
  01_Collectibles ... 05_UI_Feedback    horizontal strips: name_WxH_Nf.png (N frames of W x H, left -> right)
  Spritesheets/                         grid sheets (column count in the file name)
  Recolors/                             colour variants (tagged, not in the headline count)
  Data/fx_database.json + .csv          name, file, sheet, cell size, frames, fps, duration, loop/once, anchor + anchor_px,
                                        hit_frame, blend tip, tag
  Engine/Godot4/  Engine/Unity/         SpriteFrames .tres per category, Unity import notes
  Example_Scenes/  Previews/  Palette/  6 example screens, overview pages + GIFs, FX64 palette files

----------------------------------------------------------------
ENGINE SETUP (short)
----------------------------------------------------------------
  Godot 4: Engine/Godot4/README_GODOT.txt (Nearest filter, load the .tres, offset = -anchor_px). UI: use
  AnimatedSprite2D or an AnimatedTexture on TextureRect inside a CanvasLayer.
  Unity: Engine/Unity/UNITY_IMPORT_NOTES.txt (PPU 16, Point, Grid By Cell Size). UI: Image + Animator, or a sprite
  swapper script; set the Canvas Scaler to a whole-number scale.
  GameMaker: 'Import Strip Image' with frames = N from the file name, origin = anchor_px.

----------------------------------------------------------------
PALETTE - FX64 (shared with the whole PIXEL FX series)
----------------------------------------------------------------
Same 66-colour FX64 palette as Packs A1-A7 (files in Palette/). Solid items, digits and badges use the series outline
K #2b1e2f; glows, sparkles and rays have no outline.

----------------------------------------------------------------
THE COMPLETE PIXEL FX SERIES
----------------------------------------------------------------
  A1  Super Pixel Effects        impacts, slashes, dust, smoke, fire, sparkles, rings, auras, portals, electric, water, liquids, light, pickups, deaths
  A2  Projectiles                bullets, arrows, fireballs, orbs, missiles, trails, muzzle flashes
  A3  Explosions                 small to huge blasts, debris, mushroom clouds, chain explosions
  A4  Elemental Magic            fire / ice / earth / wind / water / nature / holy / void spells
  A5  Sci-Fi FX                  lasers, shields, warp, holograms, tech sparks
  A6  Status & Buff FX           poison, burn, freeze, stun, shield, haste, sleep icons + overlays
  A7  Weather & Environment FX   rain, snow, fog, leaves, fireflies, lightning
  A8  UI & Pickup FX             button pops, rarity glows, number pops, reward bursts
  Sister series (same palette + rules): PIXEL BESTIARY (monsters, bosses) and PIXEL ARSENAL (heroes, weapons, ships).
  The example scenes use art from the free 16x16 Pixel series.

----------------------------------------------------------------
MADE WITH
----------------------------------------------------------------
Made with AI assistance - programmatically generated pixel art (Python + Pillow), reviewed and curated. Cleanup pass
(no orphan pixels, no speckle, pixel-perfect lines, palette enforced) + a verifier that checks every frame.
