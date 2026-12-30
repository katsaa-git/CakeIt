# CakeGame (working title)

A cozy seaside bakery game: bake from recipes, decorate cakes by hand in 3D, and
fit each customer's theme. Windows PC on Steam only, mouse-first, built in Godot
(GDScript, Forward+ renderer).

## Open the project

1. Install Godot 4.7.2 (Standard build) from godotengine.org.
2. In Godot's Project Manager choose **Import**, pick this folder's `project.godot`, then **Import & Edit**.
3. Press **F5** to run. You should see the main menu of a seaside bakery:
   **Story** (bake and decorate orders) and **Sandbox** (just decorate; press
   **H** for the controls). Notes: `docs/STORY_NOTES.md` (menu, Story, baking)
   and `docs/DECORATING_NOTES.md` (decorating).

## On another computer

1. Install Git (with Git LFS, which holds the pictures) and put Godot 4.7.2
   (Standard) in the folder that `CakeIt` will be in.
2. `git clone https://github.com/katsaa-git/CakeIt.git`, switch to the branch
   you are working on, then `git lfs pull`.
3. Import `project.godot` in Godot. The first opening takes longer.

Saved cakes, favourites, settings and the Story are not in Git. They are in
`%APPDATA%\Godot\app_userdata\CakeGame` (`cakes`, `story`, `favourites.cfg`,
`settings.cfg`).

## Folder layout

| Folder | What goes there |
| --- | --- |
| `art/` | models, materials, textures, UI art |
| `audio/` | music and sound effects |
| `data/` | content as data files: tips, ingredients, decorations, recipes, customers, orders |
| `scenes/` | Godot scenes: main, bakery, decorating, town, ui |
| `scripts/` | GDScript: core, cake, piping, orders, economy, ui, save |
| `addons/` | plugins, such as the Steam integration later |
| `docs/` | design notes |
| `tools/` | scripts that check the game (see `CLAUDE.md`) |
| `builds/` | local exports (ignored by Git) |

Content lives in data files (Godot custom Resources) instead of code, so adding a
topping, recipe or customer does not need a code change.
