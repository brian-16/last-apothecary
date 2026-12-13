# Controls

The same list is printed to the Godot console when the game starts
(`scripts/controls.gd`, which reads the keys from the project's InputMap).

| Key | Action |
| --- | --- |
| W A S D / Arrow keys | Move |
| E / Space | Interact: open a station's book, brew/fuse from it, sell to a customer at the bar |
| Tab | Open / close the station book |
| F | Stock the Display Shelf with potions (stand at the shelf) |
| H | Hire the customer waiting at the bar next to you (50 gold) |
| C | Cycle the nearby worker's job: Garden > Brewer > Fuser > Server |
| O | Open / close the shop door |
| N | Skip to the next phase of the day |
| G | Debug: add 1000 gold (prints the new total to the console) |

While a book is open:

| Key | Action |
| --- | --- |
| W / S, Up / Down | Select a recipe |
| E / Space, or left click | Brew/fuse the selected (clicked) recipe |
| Tab / Esc | Close the book |
