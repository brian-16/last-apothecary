# Top-Down Heroes LITE (FREE) v2.1

Thanks for downloading! ⚔️

These are two free animated chibi heroes for top-down games: the **Knight** and the **Rogue**.
They are a free sample of the full **Top-Down Heroes** pack (12 heroes).

- 🛒 **Get the full pack (12 heroes):** https://tinytileset.itch.io/top-down-heroes
- 🏰 **More asset packs from Tiny Tileset:** https://tinytileset.itch.io
- ⭐ If these sprites help your game, a rating or comment on the itch page helps a lot. Follow the store to hear about new packs.

---

## Moves

| Hero | Attack 1 | Attack 2 | Special | Defend |
|---|---|---|---|---|
| Knight (sword + shield + cape) | Slash | Shield Bash | Blade Spin | Shield Block |
| Rogue (dagger) | Slash | Throwing Knife | Shadow Dash | Parry |

## Specs
- 32 x 32 px frames, feet on y = 29, centred on x = 16
- 4 directions: down, up, right, left
- 8 animations per direction (32 tags per hero):

| Animation | Frames | Notes |
|---|---|---|
| idle | 4 | breathing, weapon glint |
| walk | 6 | cape and cloth sway |
| attack1 | 6 | wind-up, hit frame, follow-through |
| attack2 | 6 | |
| special | 7–8 | |
| defend | 5 | raise guard; loop frames 2–3 while blocking; frame 4 = block impact; frame 5 = recover |
| hurt | 3 | white hit-flash and knockback |
| death | 8 | the last frame is a clean corpse; hold it |

- Soft drop shadow on its own layer in the `.aseprite` files
- 364 frames in total

## Folders
- `aseprite/`: `.aseprite` source per hero (tags such as `special_left`, `defend_up`)
- `spritesheets/<hero>.png`: full sheet, one row per tag. `<hero>.json` holds frames, durations and tags (Aseprite JSON array format)
- `spritesheets/strips/`: one horizontal strip per animation
- `gifs/`: 4x previews of each animation
- `previews/`: promo GIFs (cover + showcase). Feel free to use them when you show your game or credit the pack.

## Tips
- Use nearest-neighbour (point) filtering and whole-number scaling (2x, 3x, 4x).
- Frame durations in the JSON are tuned for game feel.

## License
- ✅ Free for personal **and commercial** games
- ✅ Edit freely. Credit to **Tiny Tileset** (https://tinytileset.itch.io) is appreciated but not required
- ❌ Don't resell or redistribute these assets as an asset pack, as-is or modified
- ❌ No NFT use

## Want the whole party?
The full pack adds the **Wizard, Archer, Cleric, Barbarian, Monk, Necromancer, Lancer, Paladin, Blademaster and Hunter**. They have the same animation set, with fireballs, holy pillars, skull summons, leap slams, bomb throws and more. That's 2,212 frames in total.

👉 **https://tinytileset.itch.io/top-down-heroes**
🏰 **All packs:** https://tinytileset.itch.io
