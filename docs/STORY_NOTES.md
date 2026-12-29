# Story, menu and baking notes (round 5)

How the main menu, the two modes and the baking steps work, and how to add
customers and orders without code. Decorating itself: `DECORATING_NOTES.md`.

## Where it stands

| Step | State |
| --- | --- |
| A. Menu, both modes, separate saves | Done |
| B. One whole order, with all six baking steps | Done. **Stopped here for the user's playtest** |
| C. Polish after feedback, two more orders, quick bake | Not started |

**All Story words are placeholders** (Rosa, the letter, the order) until the
user's characters-and-orders document is here; the game marks them
"Placeholder text" (`placeholder = true` in the data file). Not built on
purpose: seasons, shop, the rest of the story.

## Modes

- `main.gd` has `Mode { MENU, SANDBOX, STORY }`. There is still one scene, one
  cake model, one set of tools: both modes borrow the same ones.
- **Sandbox** cakes stay in `user://cakes`, as before. **Story** lives in
  `user://story`: `story.json` (progress) and `cakes/` (ordinary `.cake` files).
  `CakeStore.move_to()` switches between them.
- `Unlocks` (in `EditorContext`) decides what is on the shelves. Sandbox:
  everything. Story: the sets in `StoryProgress.sets`. Shelves, tool buttons,
  colours and keys all ask it.
- Going back to the menu saves first. A new Story asks before it replaces the
  old one, which goes to the recycle bin.
- Developer runs (anything after `--`) skip the menu unless `--start=menu`, and
  use `user://dev_story<slot>`: they never touch the player's Story.

## The Story

`StoryMode` walks through `StoryProgress.STEPS`:
intro > meet > measure > mix > pour > bake > cut > fill > decorate > thanks.
Progress is written after every finished step (new file first, the old one kept
as `.bak`), so Continue starts at the step that was not finished yet. A step in
the middle starts again from its beginning.

- **Nobody can fail.** All wishes met = delighted (price + tip); otherwise
  satisfied (full price). Careful baking adds up to `care_bonus`.
- An order whose cake file has gone missing gets a fresh one of the same kind.
- After `fill`, `StoryMode.baked_tier()` puts a real tier on the stand with the
  order's radius, height, layers, sponge and filling. `TierData` saves these as
  `baked`, only for baked cakes, so Sandbox files are written as before.

### Adding content (one `.tres` file each, no code)

| Folder | What | Class |
| --- | --- | --- |
| `data/customers/` | name, a line about them, looks (skin, hair, clothes, glasses, extra) | `CustomerDefinition` |
| `data/orders/` | words, recipe, tin size, layers, wishes, pay, `unlocks` | `OrderDefinition`, `OrderWish` |
| `data/recipes/` | ingredients and their `marks` (where the pink lines are), batter, sponge and filling colours | `RecipeDefinition` |
| `data/ingredients/` | name, colour, powder or liquid | `IngredientDefinition` |
| `data/unlocks/` | tools, looks, decorations, coats, colours that open together | `UnlockSet` |

Orders play by `sort_order`. Wishes are a coat colour, a number of one
decoration (an id also matches longer ones: `strawberry` counts
`strawberry_half`), or piping (tenths of the way round). `story_tests` checks
that every file is complete and that each order can be delighted with what is
unlocked by then. In `.tres` files write colours as `Color(r, g, b, 1)`.

## Baking

`BakingStage` slides one `BakeStep` in at a time, moves the camera and passes on
hints, praise and care (0 to 1). Props are made in code in `BakeProps`.

| Step | Action | What earns care |
| --- | --- | --- |
| `MeasureStep` | hold to pour, let go at the pink line (it snaps when close) | how close |
| `MixStep` | click each glass, then stir in circles | round circles |
| `PourStep` | hold to pour, move to spread | spreading it about |
| `OvenStep` | drag the tin in; it rises and turns golden | always full |
| `CutStep` | click the tin off, drag along the line | staying on the line |
| `FillStep` | hold and spread to the edges, click to set the next layer | setting it down in the middle |

- `HeightField` is the soft stuff (batter, cream): a grid of heights and a round
  mesh. Its grid is a little wider than the disc on purpose; with none to
  spare, batter leaked away at the rim.
- Shaders: `sponge.gdshader` (crust, crumb, baking colour), `batter.gdshader`
  (lumps that smooth out). `marble.gdshader` has `gloss`: 0 while baking, or the
  sun's glare lies right where the work is.
- `slab()` is a lathe: its normals are (outward, up) with **up positive**. The
  wrong sign looks like a dark hole in the middle of the cake.

## Checking it

- `--path . -- --scenario=menu --start=menu --shots=C:/some/folder`: the menu.
- `--scenario=story --start=menu --shots=...`: plays the order with the real
  mouse and photographs every step. `--from=cut` starts there, `--only=true`
  stops after that step, `--plain=true` hands the cake over undecorated.
  It prints seconds and frames per second for each step.
- `--scenario=story --start=menu --steps=meet,measure`: leaves for the menu and
  goes on again at each of these steps, then checks that Sandbox is unchanged.
- Headless: `story_tests` (`--only=story`).
- A true first launch: no arguments, and `APPDATA` pointing at an empty folder.

**Measured** (RTX 3050 laptop, 1080p, vsync off): baking steps 124 to 145 fps,
decorating 88, customer 117. The script takes 55 s through the six baking steps;
a person will be slower. The Sandbox vintage cake costs the same as before
round 5 (8.7 ms of graphics work now, 8.9 before, alternated once). That
benchmark averaged 48 fps in both versions because of stutters in its first
seconds, so it does not show a steady 60.

## Known issues

- The new sounds (bell, ding, coins, powder, trickle, saw) were measured, not
  listened to.
- The input tests `shapes,spatula` in one run fail in the spatula part, also
  before round 5. Run `spatula` by itself.
- The title on the menu is still the working title "CakeGame".
