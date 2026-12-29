# Story, menu and baking notes (round 5)

How the main menu, the two modes and the baking steps work, and how to add
customers and orders without code. Decorating itself: `DECORATING_NOTES.md`.

## Where it stands

| Step | State |
| --- | --- |
| A. Menu, both modes, separate saves | Done |
| B. One whole order, with all six baking steps | Done |
| B2. Mixing and baking rebuilt after the user's feedback (props, butter, eggs, mixers, oven, kitchen upgrades) | Done. **Stopped here for the user's playtest** |
| C. Polish after feedback, two more orders, quick bake | Not started |

**All Story words are placeholders** (Rosa, the letter, the order) until the
user's characters-and-orders document is here; the game marks them
"Placeholder text" (`placeholder = true` in the data file). Not built on
purpose: seasons, the shop (the kitchen upgrades are ready for it, see below), the rest of the story.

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
| `data/recipes/` | ingredients and their `marks` (where the pink lines are; for butter, how much of the block), `eggs`, `oven` (degrees), batter, sponge and filling colours | `RecipeDefinition` |
| `data/ingredients/` | name, colour, `kind` (powder, liquid, butter, egg), `vessel` (sack, canister, bottle, small bottle) | `IngredientDefinition` |
| `data/kitchen/` | things the kitchen can be given: name, line for the shop, price, what it needs first | `EquipmentDefinition` |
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
| `measure_step` | one place after another (`MeasureStation`): slide the knife to the heart and click to cut the butter; hold to pour sugar, flour, milk to the pink line; click eggs to crack them | how close to the line or heart |
| `mix_step` | click each thing to tip it in, then mix with the kitchen's `MixTool` | round circles (spoon), wandering about (hand mixer) |
| `PourStep` | hold to pour, move to spread | spreading it about |
| `oven_step` | turn the dial to the heart, carry the tin in, watch, click to open | setting the dial in one go |
| `CutStep` | click the tin off, drag along the line | staying on the line |
| `FillStep` | hold and spread to the edges, click to set the next layer | setting it down in the middle |

- **Props** are in `KitchenProps` (sack, canister, bottle, butter, eggs, scale,
  bowl, cloth), `BakeProps` (tin, board, knives, sponge), `BakeryOven` and the
  mixers' own files. `KitchenProps.loft()` makes soft bodies, `frame()` frames
  with round corners.
- **Butter:** within `PULL` of the heart the knife is drawn in; further off
  than `ZONE` a click only dents it and the hint says which way to go.
- **Stirring that gets easier:** the spoon hangs on a spring
  (`MixTool.follow`). At first it is weak, slow and catches on lumps, so it
  trails behind the hand; as `done` goes to 1 it stiffens to follow at once,
  the scraping fades, and the batter coasts on after the spoon. The furrow is
  26 fading points given to `batter.gdshader` (`trail`).
- **The oven** is not at the counter: a step with a constant `ELSEWHERE` hides
  the bakery and brings its own corner; `BakingStage._walk_over` fades there and
  back. The sun still shines through (the corner's walls cast no shadow).
- Particles that start one after another showed as black specks before their
  turn, so `Juice` bursts always start all at once; `steam()` is four of them.
- `HeightField` is the soft stuff (batter, cream): a grid of heights and a round
  mesh. Its grid is a little wider than the disc on purpose; with none to
  spare, batter leaked away at the rim.
- Shaders: `sponge.gdshader` (crust, crumb, baking colour), `batter.gdshader`
  (lumps that smooth out). `marble.gdshader` has `gloss`: 0 while baking, or the
  sun's glare lies right where the work is.
- `slab()` is a lathe: its normals are (outward, up) with **up positive**. The
  wrong sign looks like a dark hole in the middle of the cake.

## Kitchen upgrades

`StoryProgress.equipment` is what the kitchen has, `using` what is used in each
slot (so far only `mixer`): spoon (from the start), hand mixer (120 coins),
stand mixer (320, needs the hand mixer). **The prices are guesses.** A shop only
has to call `can_buy(id)` and `buy(id)`; an `UnlockSet` can also give things
(`equipment`). Older saves get the spoon. A new mixer: a `.tres` in
`data/kitchen/`, a `MixTool` subclass, and its name in
`EquipmentDefinition.MIXERS` and `MixTool.of()`.

![The three mixers](mixers.jpg)

**To try the mixers before there is a shop:** press **K** while mixing. It goes to
the next mixer and starts the mixing step again. Nothing is saved, and the key
does not exist in an exported release build.

## Checking it

- `--path . -- --scenario=menu --start=menu --shots=C:/some/folder`: the menu.
- `--scenario=story --start=menu --shots=...`: plays the order with the real
  mouse and photographs every step. `--from=cut` starts there, `--only=true`
  stops after that step, `--plain=true` hands the cake over undecorated,
  `--mixer=hand_mixer` or `stand_mixer` mixes with that.
  It prints seconds and frames per second for each step.
- `--scenario=story --start=menu --steps=meet,measure`: leaves for the menu and
  goes on again at each of these steps, then checks that Sandbox is unchanged.
- Headless: `story_tests` (`--only=story`).
- A true first launch: no arguments, and `APPDATA` pointing at an empty folder.

**Measured** (RTX 3050 laptop, 1080p, vsync off, with pictures being taken):
measuring 98 fps, mixing 107, pouring 123, oven 92, slicing 104, filling 112.
The short decorating part of the script reads about 50 (it includes loading),
the same as the version before the baking was rebuilt, timed in turns. The
script takes about 80 s through the six baking steps (55 before butter, eggs and
the dial came in); a person will be slower.

![Before and after](baking_before_after.jpg)

## Known issues

- The sounds (bell, ding, coins, powder, trickle, saw, crack, plop, mixer, oven) were measured, not
  listened to.
- The input tests `shapes,spatula` in one run fail in the spatula part, also
  before round 5. Run `spatula` by itself.
- The title on the menu is still the working title "CakeGame".
