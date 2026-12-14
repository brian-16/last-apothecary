# Controls

The same list is printed to the Godot console when the game starts
(`scripts/controls.gd`, which reads the keys from the project's InputMap).

| Key | Action |
| --- | --- |
| W A S D / Arrow keys | Move |
| E / Space | Interact: open a station's book, brew/fuse from it, sell to a customer at a counter, pick a seed for an empty garden plot |
| Tab | Open / close the station book |
| H | Hire the customer waiting in line next to you (50 gold) |
| C | Cycle the nearby worker's job: Garden > Brewer > Fuser > Server |
| B | Open / close the Build & Seed Shop (pauses the game) |
| I | Show / hide the Seed Inventory (the seeds you own) |
| P | Open / close the Worker panel (each worker's job, click to reassign) |
| O | Open / close the shop door |
| N | Skip to the next phase of the day |
| G | Debug: add 1000 gold (prints the new total to the console) |

While a book is open:

| Key | Action |
| --- | --- |
| W / S, Up / Down | Select a recipe |
| E / Space, or left click | Brew/fuse the selected (clicked) recipe |
| Tab / Esc | Close the book |

While the Build & Seed Shop is open:

| Key | Action |
| --- | --- |
| Left click | Buy the clicked station, plot or seed |
| B / Esc | Close the shop |

While placing something you bought:

| Key | Action |
| --- | --- |
| Left click | Place it (the ghost is green where it fits) |
| Right click / Esc | Cancel and get the gold back |

In the seed popup (E next to an empty plot):

| Key | Action |
| --- | --- |
| Left click | Reserve the plot for that seed; a garden worker plants it (garden workers also plant empty plots on their own while you have seeds) |
| E / Esc | Close the popup |

In the Worker panel (P):

| Key | Action |
| --- | --- |
| Left click on a job | Reassign that worker: it finishes its current task, then heads to the new job |
| P / Esc | Close the panel |
