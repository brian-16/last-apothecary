# Controls

The same list is printed to the Godot console when the game starts
(`scripts/controls.gd`, which reads the keys from the project's InputMap).

| Key | Action |
| --- | --- |
| W A S D / Arrow keys | Move |
| E / Space | Interact: open a station's book, brew/fuse from it, sell to a customer at a counter, pick a seed for an empty garden plot |
| Tab | Open / close the Book at Recipes (at a station: that station's recipe book) |
| H | Hire the customer waiting in line next to you (50 gold) |
| Left click on a waiting customer (or one walking out after paying) | Pops a Hire button over their head (from anywhere); click it to hire them |
| Left click on a worker | Opens its menu: change its job (Garden / Brewer / Fuser / Server) or Fire it |
| Hold and drag a worker | Picks up an idle or walking worker; let go to set it down there (it carries on from the new spot) |
| < > / Summary / Workers (End of Day) | Switch between the day's totals and each worker's breakdown (served and gold, potions and seeds made, herbs harvested and planted); Fire lets a worker go right from its row |
| Mouse wheel | Zoom the camera out to see more of the Store or Garden, or back in (steps that keep the pixel art crisp) |
| Left click on a Cauldron / Seed Forge | Opens its book: queue a recipe, Auto on/off, post a worker there (< >), Sell |
| Left click on other furniture | Pops a Sell button over it: sell it back for 33% of its price |
| Left drag on furniture | Pick up a Cauldron, Seed Forge, Display Shelf, Counter or Harvest Basket and drop it somewhere else (right click / Esc puts it back; R turns a counter round) |
| Left drag on store decor | Move a table, stool, plant, crate, barrel, cabinet or shelf around the shop floor (mugs on a table come with it; right click / Esc puts it back) |
| Left click / hold on a pigeon | Shoo it off (it flutters away), or hold to pick it up and let go to set it loose |
| Right click on a Customer Counter | Turn it round: customers line up on the other side (nobody may be in line) |
| Esc | Pause menu: Settings (master volume, fullscreen), Controls, Main Menu (back to the Title Screen) and Quit; pauses the game |
| M / Map button (top left) | Show / hide the minimap |
| C | Cycle the nearby worker's job: Garden > Brewer > Fuser > Server |
| B | Open the Book at the Shop (stations, plots, seeds) |
| I | Open the Book at Seeds (the seeds and herbs you own) |
| P | Open the Book at Workers (each worker's job, click to reassign) |
| O | Open / close the shop door |
| N | Skip to the next phase of the day |
| G | Debug: add 1000 gold (prints the new total to the console) |

The Book (Tab / B / I / P) doesn't pause the game: customers and workers
carry on behind it, only the player stands still. It has four bookmark
tabs: Recipes, Shop, Seeds and Workers.

| Key | Action |
| --- | --- |
| Tab / B / I / P | Turn to that tab (or close the book if it's already showing) |
| Left click on a bookmark | Turn to that tab |
| Esc, the X button, or a click outside the book | Close the book |
| W / S, Up / Down (Recipes) | Select a recipe |
| Left click (Recipes, a station's book) | Queue that recipe: the station's worker makes only it (Auto off) |
| E / Space (Recipes, standing at the station) | Brew/fuse the selected recipe yourself |
| Auto button (a station's book) | On: the worker makes the most valuable recipe in stock. Off: only the queued one |
| < > (a station's book) | Post the previous / next worker at this station (it becomes its Brewer / Fuser) |
| Left click (Shop) | Start placing a station / plot / harvest basket; or select a seed |
| - / + and Buy (Shop seeds) | Choose how many of the selected seed to buy (1-20), then buy them all |
| Auto-buy box (Shop seeds) | When that seed runs out (0), buy back up to 20 - only while its herb is under the 50 cap and 50g stay spare; auto-bought seeds show a * |
| Auto All button (Shop seeds) | Auto-buy on for every seed; when all are on it reads All Off and turns them all off |
| Left click on a job (Workers) | Reassign that worker: it finishes its current task, then heads to the new job |
| Fire (Workers) | Let that worker go |
| Left click (Sell tab) | Sell one herb (5g) or potion (60% of its price) to the merchant, or All of that kind |

While placing stations, plots or baskets from the Shop:

| Key | Action |
| --- | --- |
| Left click, or press and drag | Drop a ghost where you let go (green where it fits); place as many as you can afford |
| Hold left and drag (Garden Plots) | Paint ghost plots on every free grass tile the mouse passes over; letting go stops painting |
| Left drag a ghost | Move it to another cell before confirming (handy for lining up Garden Plots) |
| Left click / right click on a ghost | Remove that ghost (right click elsewhere removes the last one) |
| Enter, or the Confirm button | Pay for all the ghosts and build them |
| Esc, or the Cancel button | Drop all the ghosts; nothing is paid |
| R (placing a Customer Counter) | Turn it round: customers line up on the left, staff serve from the right |

In the seed popup (E next to an empty plot):

| Key | Action |
| --- | --- |
| Left click | Reserve the plot for that seed; a garden worker plants it (garden workers also plant empty plots on their own while you have seeds) |
| E / Esc | Close the popup |
