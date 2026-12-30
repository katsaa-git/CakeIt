# Story, menu and baking notes (round 5)

How the main menu, the two modes and the baking steps work, and how to add
customers and orders without code. Decorating itself: `DECORATING_NOTES.md`.

## Where it stands

| Step | State |
| --- | --- |
| A. Menu, both modes, separate saves | Done |
| B. One whole order, with all six baking steps | Done |
| B2. Mixing and baking rebuilt after the user's feedback (props, butter, eggs, mixers, oven, kitchen upgrades) | Done |
| B3. The lived-in kitchen: one counter by hand, new eggs and flour, detailed mixers, paper instead of cards | Done, not playtested yet |
| D1. Cake flavours, part 1: recipe book, pantry, signature steps, vanilla, chocolate and confetti, flavours in Sandbox | Done |
| D2. Lemon blueberry, gluten-free, carrot, marble, red velvet | Done. **Stopped here for the user's playtest** |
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
intro > meet > choose > pantry > measure > mix > special > pour > bake > cut > fill > decorate > thanks.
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
| `data/recipes/` | everything about a flavour, see below: ingredients and their `marks` (where the red lines are; for butter, how much of the block), `eggs`, `oven` (degrees), batter, sponge and filling colours | `RecipeDefinition` |
| `data/ingredients/` | name, colour, `kind` (powder, scoop, liquid, butter, egg), `vessel` (what it is kept in: one of `Pantry.vessel`, with a place in `KitchenCounter.PLACES`), `home` (counter or pantry; from the pantry it also needs a place in `PantryStep.PLACES`) | `IngredientDefinition` |
| `data/kitchen/` | things the kitchen can be given: name, line for the shop, price, what it needs first | `EquipmentDefinition` |
| `data/unlocks/` | tools, looks, decorations, coats, colours that open together; `seasons` that begin | `UnlockSet` |

Orders play by `sort_order`. Wishes are a coat colour, a number of one
decoration (an id also matches longer ones: `strawberry` counts
`strawberry_half`), or piping (tenths of the way round). `story_tests` checks
that every file is complete and that each order can be delighted with what is
unlocked by then. In `.tres` files write colours as `Color(r, g, b, 1)`.

## Flavours

**The user's plan** (words shortened): each cake has its own signature step.
Decided with the user: **cocoa and vanilla stay on the counter** with the flour,
sugar, butter, eggs and milk. The pantry only opens (once per cake) when a recipe
needs something else.

| Cake | From the pantry | Signature step | Season | State |
| --- | --- | --- | --- | --- |
| Vanilla | nothing | `splash`: a splash of vanilla | spring | done |
| Chocolate | nothing | `sift`: scoop cocoa, shake the sieve | spring | done |
| Confetti | sprinkles | `fold`: scatter, then fold | spring | done |
| Lemon blueberry | lemon, blueberries | `zest`: rub a lemon along a fine grater; `berries`: fold, few = whole berries, many = purple ribbons | summer | done |
| Gluten-free | its flour | scooped and levelled in place of flour; then `splash` | summer | done |
| Carrot | carrot | `grate`: long strips of peel, then the box grater | autumn | done |
| Marble | black cocoa | `halve`: half into a little bowl; `sift` black cocoa; the skewer is part of the pour step | autumn | done |
| Red velvet | red colouring | `sift`, then `drops` of red | winter | done |

The seasons are a suggestion; the user has not confirmed them. **Style stats** are
still to come from the user: `RecipeDefinition.stats` is empty and nothing reads it.

- **A new cake is a `.tres` in `data/recipes/`:** names, `about` (the line in the
  book), `season`, measured `ingredients`, `signature` and `specials` (the
  acts in order and the ingredient of each), `plain_batter` before and `batter`
  after them, `sponge` (crumb), `bits` with `bit_colors` (sprinkles baked in).
- **A new signature step** is a `SignatureAct` subclass and its name in
  `SignatureAct.KINDS`. `signature_step` does a recipe's acts one after another,
  so one act serves several cakes. `pick_up`, `carry` and `put_down` hold a
  bottle or jar over the bowl; `MixingBowl.drop_topping` and `take_in` are what
  lies on the batter, `flavour` its colour, `show_bits` what is folded in.
- **`batter_steps`** gives the batter a colour after each act (cocoa brown before
  red). An ingredient used by two acts is only crossed off after the last one.
- **Berries:** `StoryProgress.touches["burst"]` (0 whole, 1 ribbons) is what the
  player chose, simply by letting go after three folds or going on. An order may
  prefer one (`OrderDefinition.berries`, Wilf likes ribbons): a small extra on the
  slip ("Berries just right"), never needed to delight.
- **Marble:** `MarblePattern` is a picture of where the dark batter is. The skewer
  moves the *places*, not the colours, so fine lines stay crisp. It is saved in
  `touches["pattern"]` (about 2 KB) and shows in the tin, the oven and every cut.
- **For playtesting:** "Testing: show all cakes" under the recipe book (or **K**)
  opens every flavour, whatever was asked for. "Testing: bake another cake" on
  "Closed for today" brings the last customer back at the book.
  Debug builds only (`OS.is_debug_build`).
- **The book** (`RecipeBook`) opens at what the customer asked for, and only that
  can be baked. An order with an empty `recipe` is "surprise me": any open one.
- **Seasons:** `UnlockSet.seasons` opens them; the recipes of a season then appear
  in the book and their things in the pantry. What is not open is not shown.
- `StoryProgress.recipe` keeps the choice; `skips()` leaves out steps that a
  recipe does not need. Saves from before have none and bake what was asked.
- **Pantry and counter** share `ItemPlace` (pointing, names, shaking the head).
- **Sandbox:** all flavours, no baking. "Cake flavour" on the Tiers shelf
  (`TierCommands.FlavourTier`, can be undone); it shows on semi-naked tiers.
- Sprinkles are drawn all through the cake by `cake_bits.gdshaderinc`, so
  every cut goes through some. On the decorating stand only the crumb's colour
  is carried over.

**Placeholder art that wants a final version:** the pantry cupboard and its
shelves, jam jars, cookbooks, sprinkle jar, sieve (all `ShelfThings` and
`pantry_step.gd`), the recipe book's cover and pages (`recipe_book.gd`), the cake
slice in its photos (`BakeProps.slice`), and Wilf with his order. From part 2, all in
`market_things.gd` unless noted: gluten-free flour bag, black cocoa tin and red
bottle (recoloured in `pantry.gd`), carrots, peel, peeler, box grater, lemons and
their dish, fine grater, blueberry punnet, skewer, the little blue bowl (the mixing
bowl again, smaller).

![Flavours](flavours.jpg)

![The other five](flavours_2.jpg)

**Measured** (same laptop, 1080p, graphics card time per picture): pantry 5.7 ms,
signature step 8.8 ms. In the automatic player's hands the book takes 5 s, the pantry
4 s, vanilla 5 s, confetti 12 s and chocolate 13 s; a person takes longer.
Part 2: zest and berries 8.8 ms, carrot 9.1 ms. The pour step was only measured while
another game was running (marble 17 ms, vanilla 19 ms side by side): marble costs no
more, but the real number is still to be taken. The automatic player needs 17 s for
carrot, red velvet and whole berries, 24 s for ribbons, and 20 s more than vanilla for
marble (two bowls and the skewer). With all of the baking that is above the 60 to 90 s
that were planned.

## Baking

**What it should be** (the user's words): "a short, tactile warm-up to
DECORATING", in "a real, slightly cluttered home kitchen". **Never in here:**
progress bars, percentages, stars, scores, "Perfect!" words, sparkles, glows,
stir-in-a-circle prompts, pastel pink gradients, rounded white cards, emoji,
default fonts.

`BakingStage` brings one `BakeStep` in at a time, moves the camera and passes on
hints and care (0 to 1). A finished step says so with its own sound and
movement, never with a word.

| Step | Action | What earns care |
| --- | --- | --- |
| `measure_step` | take what the recipe card names, in any order; each has its `MeasureStation` (below) | how close to the line |
| `mix_step` | mix with the kitchen's `MixTool` | round circles (spoon), wandering about (hand mixer) |
| `pantry_step` | click what the recipe needs | nothing, it is only fetching |
| `signature_step` | the recipe's own `SignatureAct`s | sifting all over the bowl |
| `pour_step` | hold to pour, move to spread | spreading it about |
| `oven_step` | turn the dial to the red pencil mark, carry the tin in, watch, click to open | setting the dial in one go |
| `cut_step` | click the tin off, draw the knife along the string | staying on the string |
| `fill_step` | hold and spread to the edges, click to set the next layer | setting it down in the middle |

| Station | What it is |
| --- | --- |
| `ButterStation` | slide the knife to the red string and click; far off only dents it |
| `PourStation` | hold to pour sugar or milk into the jug, up to its red line |
| `EggStation` | flick the egg against the bowl, drag the halves apart |
| `ScoopStation` | dip the cup in the tin, then sweep to level it, or click to tip it in heaped |

### The counter

- `KitchenCounter` is one counter for measuring, mixing and pouring: steps with
  a constant `AT_COUNTER` are handed it over without a cut. `TIDY` steps
  (slicing, filling) stand on `KitchenCounter.tidied()`, `ELSEWHERE` (oven) is
  its own corner.
- **Every place is set by hand** in `PLACES` (position, turn) and never changes.
  Dry things back left, eggs and dairy right, small flavourings on the tray,
  the middle free for the bowl. `Pantry` models the containers and the clutter.
- What the recipe does not need is scenery: it has a name too, but a click only
  says "No vanilla in this one".
- **Pointing never fails because of an overlap:** `pointed_at()` compares
  distances on the screen to each item's own middle line instead of asking what
  is in front. The runner hovers every item and checks that it is the one named.
- The light comes low from the left during baking (`BakingStage._turn_light`)
  and is put back in `stop()`.
- Paper, not cards: `PaperSlip` draws the hint, the order card, name tags and the
  Menu button. Its two fonts are Windows' own (Segoe Print, Georgia) by name,
  nothing is bundled. `UiTheme` fonts are left alone: letter plaques use them.

### Eggs and flour

- **Eggs at any mouse sensitivity:** `EggStation.feel()` measures the hit in
  times *this player's own* usual speed, learned while they move about.
  Under `SOFT` a hairline (the next tap always opens it), over `HARD` a bit of
  shell to fish out, in between clean. `story_tests` plays slow, quick, gaming
  (1000 a second) mice and a slow computer.
- **Flour:** left heaped, `stage.notes["dense"]` is 1. It is saved in the Story,
  the sponge gets a tighter crumb and the tier is 8 % lower
  (`FillStepMaths.LOWER`). Never worse, just different.
- **A quick hand is right too:** things that follow the hand smoothly (egg
  halves, oven dial) are judged by where the hand *was going* when let go, not by
  how far the model had got. Both were faults the runner found.

### How it is made

- **Materials:** `homeware.gdshader` (enamel, stoneware, glaze: chips, speckles,
  bands; COLOR.r = outside, COLOR.g = wear), `old_wood`, `worktop` (staves,
  flour dust, a wet ring), `towel`. For colours use `frost_value`, half the
  price of `frost_noise`. **A local name in an `.gdshaderinc` must not be the
  name of a uniform in any material using it**: the engine mixes them up.
- `add_surface(rows, cols, place(u, v))` faces where v x u points.
- **Butter:** within `PULL` of the string the knife is drawn in; further off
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
- `--order=2` plays the second order, `--recipe=confetti` bakes that one.
  `--every=true` clicks "show all cakes" (`--every=key`: presses K), so any recipe can be baked for any order;
  `--folds=9` folds blueberries until they are ribbons.
- `--heaped=true` tips the flour in heaped. `--from=mix --only=true --cost=true`
  prints what each material of a step costs the graphics card.
- `--scenario=story --start=menu --steps=meet,measure`: leaves for the menu and
  goes on again at each of these steps, then checks that Sandbox is unchanged.
- Headless: `story_tests` (`--only=story`).
- A true first launch: no arguments, and `APPDATA` pointing at an empty folder.

**Measured** (RTX 3050 laptop, 1080p, vsync off, old and new in turns with
`--cost`): the measuring picture takes 9.3 ms (6.9 before the lived-in kitchen),
mixing 10.0 ms (7.1): about 100 frames a second. On a busy laptop running hot the
same scene took 57 ms, so check `nvidia-smi` before believing a slow number.
The script takes about 100 s through the six baking steps, a dozen of them spent
hovering over everything; a person will be slower the first time.

![Before and after](baking_before_after.jpg)

## Known issues

- The sounds (bell, ding, coins, powder, trickle, saw, crack, plop, mixer, oven) were measured
  not listened to. The book, pantry and signature steps reuse sounds the game had.
- The input tests `shapes,spatula` in one run fail in the spatula part, also
  before round 5. Run `spatula` by itself.
- The title on the menu is still the working title "CakeGame".
