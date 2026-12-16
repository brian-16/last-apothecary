# The Last Apothecary

**A 2D pixel-art potion shop management game, built in Godot 4.**

You are the wizard who owns the last apothecary on the road. Grow herbs in
the back garden, forge seeds and brew potions at your stations, stock the
shelves, and serve a stream of odd customers (adventurers, kobold priests,
cyclopes, the occasional boss-sized Goblin King). As the shop's Stars and
Reputation climb, hire customers as staff, give them jobs, and turn a
one-wizard stall into a shop that runs itself.

The whole game runs in one persistent world. The Store and the Garden are
both simulated all the time, so workers keep harvesting out back while you
serve at the counter.

<!-- Drop a hero GIF here, e.g. docs/media/hero.gif -->
<p align="center"><em>Hero GIF coming soon</em></p>

---

## Contents

- [Features](#features)
- [Screenshots](#screenshots)
- [Tech Stack](#tech-stack)
- [Architecture Highlights](#architecture-highlights)
- [How to Run](#how-to-run)
- [Controls](#controls)
- [Project Structure](#project-structure)
- [Roadmap](#roadmap)
- [Credits](#credits)

---

## Features

### Hands-on owner
- **You are on the shop floor.** The wizard owner walks between the Store
  and the Garden, harvests, plants, brews, fuses and serves customers in
  person. Staff take over these jobs as the shop grows; nothing is
  automated from the start.
- **Door travel** between rooms with a timed fade. Customers can also come
  in through a back-yard path through the garden.

### Crafting loop
- **Two crafting stations, each with its own recipe book:**
  - **Seed Forge:** fuse herbs into seeds.
  - **Cauldron:** brew herbs into potions.
- **13 herbs and seeds, 14 potions**, including a **Tier 2** potion line
  (Phoenix Draught, Midnight Brew, Golden Ale, and more).
- **Per-station queues and Auto mode.** Queue a specific recipe for a
  station's worker, or turn on Auto and the worker brews the most valuable
  recipe you have ingredients for.
- **Lucky Potions:** a Lucky brewer sometimes makes a sparkling variant
  that sells for 1.75x the price.

### Shop economy and reputation
- **Stars (1 to 7):** the shop's daily mood. They rise with satisfied
  sales, fall with walkouts, and carry over into the next day.
  **Stars 6 and 7 stay locked until Reputation reaches 500**, which gives
  late-game players a goal to work toward.
- **Reputation (0 to 1000)** moves through five tiers, from *Unknown* to
  *Legendary*. A tier-floor guard stops one bad day from erasing weeks of
  progress.
- **Higher Stars bring more customers:** spawn rate follows a tuned curve,
  with rush hours that get more frequent at 7 Stars.
- **A 5-star night earns a long Morning:** extra prep time the next day.
- **Day cycle:** Morning (prep, door closed), Day (door open, walk-ins),
  Evening (wages paid, then the **End of Day ledger**: sales, Lucky
  bonuses, tips, spending, customer satisfaction, and a per-worker
  breakdown).
- **Traveling merchant:** sell off surplus herbs and potions.
- **Seed shop with auto-buy:** restock a seed when it runs out, but only
  while its herb is under the 50 cap and a gold reserve is kept.

### Customers
- **A large cast of characters:** adventurers, ratfolk mages, minotaurs,
  witches, mimics, imps and more, plus rare mech riders and a boss-scale
  Goblin King.
- **Patience and walkouts:** customers queue at counters, show impatience
  bubbles, and leave (hurting Stars and Reputation) if they wait too long
  or find the door closed.

### Workers
- **Hire from your customers.** Any customer waiting in line can be hired
  (50g), and so can one who has just paid.
- **Four jobs:** Gardener, Brewer, Fuser and Server. Reassign workers with a
  key, a click, or the Workers tab. A worker finishes its current task
  before switching jobs.
- **Traits:** *Fast* (moves 1.5x, brews 1.75x) and *Lucky* (carries
  double harvests, makes Lucky Potions, earns tips).
- **Daily wages**, firing, and drag-and-drop: pick up an idle worker and
  set it down somewhere else.
- **Shared work-claiming:** workers claim plots and customers so the staff
  spreads out instead of piling onto the same job.

### Building and layout
- **Shop placement mode:** buy Cauldrons, Seed Forges, Display Shelves,
  Customer Counters, Harvest Baskets and Garden Plots, laid out as green or
  red ghosts and paid for in one confirm.
- **Multi-plot painting:** hold and drag to lay ghost plots on every free
  tile you pass over.
- **Move or sell furniture:** drag stations and decor around the floor,
  rotate counters, or sell items back for 33%.

### Presentation
- **Dynamic lighting and ambience:** warm, dim store lighting, sconces and
  lamps, and room-aware ambience that only runs for the room on screen.
- **Minimap** of the current room, toggled with M.
- **Pixel-perfect zoom:** mouse-wheel zoom steps that keep every world
  pixel a whole number of screen pixels. The HUD looks the same at every
  zoom level.
- **Game-feel touches:** coin pops, harvest bursts, hex puffs at the
  Cauldron, critters (bees, pigeons you can shoo or pick up), and
  bobbing item bubbles.
- **Framewright Oakhold UI** throughout: an in-world recipe Book with
  bookmark tabs, a title screen, a pause menu, and settings (master volume,
  fullscreen) saved between sessions.

---

## Screenshots

<!--
  To add media: put files in docs/media/ and replace each placeholder cell
  with an image, e.g. ![Title Screen](docs/media/title.png)
-->

| | |
|---|---|
| *Title Screen: screenshot coming soon* | *The Store during the Day rush: screenshot coming soon* |
| *Workers tending the Garden: screenshot coming soon* | *The Cauldron's recipe Book: screenshot coming soon* |
| *Painting garden plots: GIF coming soon* | *End of Day ledger: screenshot coming soon* |

---|---|
| ![Title Screen](docs/media/title.png) | ![The Store at midday](docs/media/store.png) |
| *Title Screen* | *The Store during the Day rush* |
| ![The Garden](docs/media/garden.png) | ![The recipe Book](docs/media/book.png) |
| *Workers tending the Garden* | *The Cauldron's recipe Book* |
| ![Placement mode](docs/media/placement.gif) | ![End of Day](docs/media/end_of_day.png) |
| *Painting garden plots* | *End of Day ledger* |

---

## Tech Stack

| Area | Tools |
|---|---|
| Engine | **Godot 4.x** (Compatibility renderer), 480x270 pixel-perfect viewport |
| Language | **GDScript**, statically typed |
| Data | **JSON-driven config** (`data/config.json`, `data/recipes.json`) for balance, recipes, prices, timings and traits |
| Art pipeline | Pixel art in **Aseprite**-style sprite sheets, sliced and assembled by **Python build scripts** (`tools/`) into Godot `SpriteFrames`, tilesets and rosters |
| UI | Framewright Lite "Oakhold" nine-slice kit, pixel fonts, a project-wide theme applied in code |
| Version control | **Git / GitHub**, small iterative commits |
| Workflow | **MCP-assisted development**: a Godot MCP bridge lets an AI assistant launch the game, inspect the live scene tree, drive input and take screenshots during development and testing |

---

## Architecture Highlights

- **Data-driven design.** Prices, recipes, phase lengths, spawn curves,
  wages, trait multipliers and rating rules all live in JSON and are read
  through a `Config` autoload, so balance can be tuned without code changes.
- **Small global surface.** Three autoloads (`Config`, `Inventory`,
  `Rating`) hold the cross-scene state. Everything else belongs to the
  `Main` scene and is rebuilt fresh, so **a New Game is just a reset plus a
  scene load** (`GameState.new_game()`).
- **Category-aware inventory.** Herbs, seeds and potions are categories
  with concrete types. A recipe can ask for "any herb" (`remove_all({"herb": 1})`
  takes the most plentiful one) or produce "a random potion", and Lucky
  variants are tracked as prefixed ids that count as their base type.
- **Signal-driven UI.** HUD readouts, the Book and the End of Day panel
  listen to `Inventory.changed` / `Rating.stars_changed` instead of polling.
- **Scalable worker AI.** Workers run a job state machine and re-plan on a
  staggered "think" tick. Answers every worker needs (incoming herbs, free
  servers, seed demand) are computed once per frame and shared, which keeps
  a large staff cheap.
- **Ledger pattern.** One static `Ledger` records every gold movement for
  the day, so the End of Day summary always balances.
- **Iterative prototyping.** The game grew from a two-room movement
  prototype, one feature per commit, with each system playtested in the
  running game before the next was added.

---

## How to Run

1. **Install [Godot 4](https://godotengine.org/download)** (the project
   targets Godot 4.x with the Compatibility renderer; standard build, not
   .NET).
2. **Clone the repo:**
   ```bash
   git clone https://github.com/brian-16/last-apothecary.git
   ```
3. **Open it in Godot:** in the Project Manager choose **Import**, select
   `last-apothecary/project.godot`, then **Import & Edit**. The first
   import of the assets takes a moment.
4. **Press F5 (Play).** The game boots to the Title Screen. Choose
   **New Game** to start Day 1.

> The `addons/godot-mcp` plugin is only used during development. The game
> runs without it.

---

## Controls

| Key | Action |
|---|---|
| **W A S D / Arrow keys** | Move |
| **E / Space** | Interact: use a station, brew or fuse, serve a customer, pick a seed for a plot |
| **Tab** | Open / close the Book at Recipes (a station's own book when standing at one) |
| **B** | Book: Shop (buy stations, plots, seeds) |
| **I** | Book: Seeds and herbs you own |
| **P** | Book: Workers (reassign or fire) |
| **H** | Hire the customer waiting in line next to you (50g) |
| **C** | Cycle the nearby worker's job: Garden > Brewer > Fuser > Server |
| **O** | Open / close the shop door |
| **N** | Skip to the next phase of the day (debug builds) |
| **M** | Show / hide the minimap |
| **Mouse wheel** | Zoom out / in (pixel-perfect steps) |
| **Left click / drag** | Click workers, customers and furniture for their menus; drag stations, decor and idle workers to move them |
| **Right click** | Turn a counter round; remove a ghost while placing |
| **R** | Rotate a counter while placing or moving it |
| **Enter** | Confirm placement (pay for all ghosts) |
| **Esc** | Pause menu: Settings, Controls, Main Menu, Quit (also closes the Book / cancels placement) |
| **G** | Debug: +1000 gold |

The full reference, including Book and placement controls, is in
[CONTROLS.md](CONTROLS.md) and in-game under **Controls** on the title
screen and in the pause menu.

---

## Project Structure

```
last-apothecary/
├── scenes/            # Main, TitleScreen, Store, Garden, Player, Worker, Customer, stations...
├── scripts/
│   ├── autoload/      # Config, Inventory, Rating: the global state
│   ├── book/          # The in-world Book's tabs (Recipes, Shop, Seeds, Workers, Sell)
│   ├── game_state.gd  # New Game reset and scene flow
│   ├── title_screen.gd
│   ├── worker.gd      # Worker job state machine
│   ├── placement.gd   # Ghost placement, multi-plot painting, moving furniture
│   └── ...
├── data/              # config.json (balance), recipes.json (herbs, seeds, potions, recipes)
├── assets/            # Sprites, tilesets, characters, fonts, Framewright UI
├── tools/             # Python asset build scripts (sprite slicing, rosters, tilesets)
└── CONTROLS.md
```

---

## Roadmap

- **Save / Load:** persist runs between sessions, with a Continue option on
  the title screen.
- **Brew Mastery:** recipes improve in speed, yield or quality the more
  you brew them.
- **Regulars and Loyalty:** returning customers with favorite orders who
  reward consistency.
- **Under-the-table orders and Heat:** contraband requests that pay well
  but raise a Heat meter that brings inspections.
- **Boss shifts:** special days built around a demanding VIP customer.
- **More tiers:** Tier 3 potions, station upgrades, and new garden crops.
- **Audio polish:** music, ambient loops for each room, and UI and brewing
  sound effects.
- **Accessibility and options:** rebindable keys, gamepad support, a
  screen-shake toggle, UI scale.
- **Steam-style polish:** achievements, a tutorial morning, and a settings
  profile per save.

---

## Credits

- **Design, programming and integration:** [brian-16](https://github.com/brian-16)
- **UI:** Framewright Lite (Oakhold) pixel UI kit
- **Fonts:** PixelFonts (PicklePixel, PattyPixel)
- **Art:** Third-party pixel-art packs (characters, environment, crops,
  potions) used under their respective licenses. See each folder in
  `assets/` for its license file.
- Built with [Godot Engine](https://godotengine.org).
