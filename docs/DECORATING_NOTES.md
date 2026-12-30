# Decorating notes

Running notes on the cake decorating core: what exists, how to use it, how
to extend it, and what still needs work. Newest milestone first in the log.

## Handoff: where things stand

**Now: round 5 (menu, Story mode, baking), stopped at checkpoint B for the
user's playtest. Read `docs/STORY_NOTES.md` first.**

The project is `C:\Users\celia\CakeGame\CakeIt` (GitHub `katsaa-git/CakeIt`,
branch: see `CLAUDE.md`). Godot is at `C:\Users\celia\CakeGame\Godot_v4.7.2-stable_win64.exe`
(use the `_console` one from a terminal).

**The plan now has numbered milestones** (they replace the old G and H):

| | Milestone | State |
| --- | --- | --- |
| 1 | Stable and smooth, fast long strokes | Done |
| 2 | Look pass and model overhaul | Done |
| 3 | Tips and techniques as separate choices | Done |
| 4 | First decorations: pick up, move, rotate, scale | Done |
| 5 | Spatula in three stages | Done |
| 6 | Sound, animation, interface polish, photo mode, save/load | Done |
| 7 | Demo slice | Begun in round 5: `docs/STORY_NOTES.md` |
| 8 | Full town, Steam, release | |

**Model overhaul:** every model is rated, with pictures and the working order, in
`docs/models/README.md`. The tag `before-model-overhaul` marks the version
before it. Rules: generated code (no outside models or AI art without
asking), variants by seed, same ids so saves and undo keep working, 60+ fps.

**Decided by the user:** the proof models are the standard for the rest, and
the brighter light is the default.

**System verdicts:** keep the cake model, undo, camera, turntable,
interface and decoration system. Piping is refactored (milestone 3) and the
look is done (milestone 2). Saving, gallery and photo mode: see "Keeping cakes
and taking photos" (milestone 6).

## Tips and techniques (milestone 3)

![Rings, one click each](models/techniques.jpg)

- **Tip** (`data/tips/`, `TipDefinition`): the opening. It has a `family`
  and a `default_technique`. **Technique** (`data/techniques/`,
  `TechniqueDefinition`): what the hand does. It lists the `families` it
  suits, and is either `native` (the tip as it is), a `stamp`, or a
  `pattern` (`PathPattern`: zigzag, loops, lattice), plus `overrides` of tip
  settings. Adding a technique is adding a file.
- `Content.recipe(tip, technique)` joins the two into an ordinary
  `TipDefinition`. `StrokeBuilder` sees nothing else.
- **Old cakes:** a stroke without a technique uses its tip unchanged. Shell,
  Bead, Rosette Swirl, Twisted Rope and Lace Scallop tips are `retired`:
  not on the shelf, still in the data because older strokes name them.
- New per stroke: `technique_id`, `spacing` (1 = normal) and `stripe2` (third
  colour). They are only written when used.
- A pattern only uses pressures that can no longer change, so holding still
  does not swell a zigzag. That is what keeps live piping equal to a rebuild.
- **Help** (`PipingGuides`, key G): Free; Guided (pulled to the base, under
  the edge and round the top; a guided ring ends itself when it meets its
  start); Full ring (one click, animated, spacing nudged so a whole number
  of shapes fits). Mirrored stamps report `repeats_every() = 2`.
- Keys: Q / Shift+Q technique, G help, `,` and `.` spacing.
- Samplers: `--scenario=techniques --tip=open_star,petal [--colours=3]`,
  `--scenario=rings`, and `--scenario=ring_bench`.
- Known limits: patterns and wide stamps are laid flat from the drag line, so
  a wide lattice on a very small tier stands off a little at its ends.

### Swags, repeats and vintage piping (checkpoint A feedback)

![A vintage cake](vintage_cake.jpg)

**What the audit found**, worst first: nothing could hang in swags, so no
vintage (Lambeth) cake; ruffles and petals looked like bars and tape; anything
symmetrical had to be piped by hand again and again; star ridges were shallow
and every shape identical, like plastic; no motifs. Already good: swirls,
ropes, shells, scrolls, pearl borders, striped bags, full rings.

- **The course of the line is a third choice**, beside tip and technique:
  `PipingGuides.Route` (straight, swags, waves; how many; how deep), kept in
  `EditorContext.route`, set in the bar above the shelf (`RouteBar`). It bends
  the guide lines (`Line.drop`, `swing()`), for guided piping and full rings,
  so it works with every tip and technique. What is saved is ordinary samples.
- Swags always start at `FIRST_POINT`, so rows and tiers line up. A ring puts
  the same number of shapes in every swag. `Line.pressure()` makes them thin
  at the points and full in the middle. Away from the border lines a swag goes
  through the pointer. Near a point the bag snaps onto it (bows, rosettes).
  On a tier's top, swags scallop inward. The plate only has straight lines.
- **Repeat** (X): a stroke piped by hand appears `route.count` times round the
  cake while it is piped. `LiveStroke.repeat` shares the meshes; on release
  each copy becomes a stroke of its own (`StrokeData.turned`), all in one
  `AddStrokeCommand`, so one undo. The see-through copy of a single dot can
  have its ridges turned differently after a reload.
- **New techniques:** Garland, Cornelli Lace, Bow, Heart, Fleur-de-lis
  (`MotifStamp`: a few `CurveStamp` strokes that always stand upright on a
  side), Rose, Leaf Border. `PathPattern` has `crown` and `swells`.
- **Look:** ruffle folds curl over (`wave_curl`) and shade themselves; deeper
  star ridges and grooves; stamps vary a little in size (`varies()`); fine drag
  marks and small tears along the frosting in `buttercream.gdshader`, from the
  mesh's UV (which runs there and back round the tip, so it has no seam).
  Older cakes load as before and take on the new look.
- Keys: N line, X repeat, - and = how many.
- Pictures: `--scenario=vintage`, `--scenario=piping_ui`; speed:
  `--scenario=vintage_bench`.

The sections below describe the older milestones A to F, all finished.

**What E2 added** (details in the sections below):

- **21 piping tips** (11 new): Writing, French Star, Rosette Swirl (1M),
  Twisted Rope, Bead Border, Lace Scallop, Russian Flower, Tulip,
  Chrysanthemum, Triple Line and Serrated Weave (a true toothed
  basketweave tip with square-ended bars).
- **A two-tone bag** (Bag section on the piping shelf): a second colour
  down one side of the line; flower petals blush into it, multi-line tips
  alternate it.
- **60 decorations** (42 new) in nine tabs, including two new tabs
  (Treats, Ribbons), ribbons and sugar lace dragged round a tier's side,
  fondant letters that bend round the side, and mixed-shape sprinkle
  medleys.
- **Colours**: 40 frosting colours, a Metallic tab (gold, rose gold,
  silver, bronze, copper, champagne and four pearls) that makes piping,
  coats and decorations shine, named colour mixes for decorations, and a
  custom colour picker.
- **Edible glitter** (tool L; it was lustre dust before): a soft brush that
  sprinkles sparkles over the coat, piping and decorations, in four kinds.
- Paged shelves (arrows, wheel, page counter), metallic swatches, a tool
  rail button and shelf for the glitter brush.

**Milestone F (juice and audio) is finished too**:

- **Sound**, all made in code at start-up by `Synth` (no audio files):
  a soft wet squeeze while piping (louder and a touch higher the faster
  the frosting flows), a squish when a squeeze starts and a plip when it
  stops, a patter of sugar ticks under the sprinkle spray, glassy tocks
  for pearls, dragées and candles, soft pats for fondant, flowers and
  fruit, a glug for ganache, a satin swish for ribbons, a smooth swoosh
  for a new coat, the scraper's rasp while smoothing and a little chime at
  silky smooth, a brushing whisper and faint glints for glitter, a
  deep thunk as a tier lands, airy whooshes for undo and redo, wooden toks
  for changing tool, soft taps for buttons, swatches and cards, the low
  rumble of the turntable, and the sea washing outside the window.
- **Volume**: the speaker button on the top bar opens Volume, Effects and
  Seaside sliders, saved between sessions (`user://settings.cfg`).
- **Juice**: placed decorations pop in with a little spring; a soft puff
  of sugar where a coat lands; star glints when the scraper reaches silky
  smooth; glitter drifting off the dust brush; a gentle camera bump and a
  puff of flour when a tier lands; a short cream fade-in at launch that
  covers the shader warm-up (and the GPU prepares the main materials
  behind it).

**Left over from the old plan:** a graphics quality option, click to focus in
photo mode, and a bundled cosy font (an outside asset: ask first).

## Design decisions so far

- The look test from `CakeGame_update_1.zip` was committed as the starting
  point, then replaced by the new architecture.
- `docs/reference/` (Cake Studio screenshots) is git-ignored: they are
  inspiration only, not ours to redistribute. `docs/` has a `.gdignore`, so
  Godot does not import those images.
- New tiers come pre-coated, so the first 30 seconds are spent piping, not on
  setup. "Semi-naked" is a coat option.
- Clear all removes piping and decorations but keeps tiers and coats, and it
  can be undone.
- The stand's plate is the turntable; there is also an on-screen ring to grab.
- Render settings were chosen by measuring each one (see Performance).
- Strokes and decorations stay sorted by id, so undo/redo restores exactly
  the same lists.
- The room is closed on all sides (a wall behind the camera that is never on
  screen) so metal and glossy surfaces reflect a room, not black.
- Static props are merged per group, never into one huge mesh (so culling
  still works).
- Tip thumbnails are rendered in white and tinted on the card, so changing
  colour never re-renders them.
- Decorations draw with one MultiMesh per kind (and shape) per tier; only
  drips, ribbons, signs, plaques and letters (built to fit, or with their
  own words) are separate meshes.
- A ganache drip that goes all the way round covers the whole top.
- Candles and toppers only go on top surfaces; the ghost fades where a
  piece is not allowed.
- Single-click shapes point along the camera's right at the moment of the
  click, and that direction is saved with the stroke.
- Glitter is one mask per tier, wrapped round it, read by everything
  near the tier (coat, piping, decorations), so one brush stroke covers
  whatever is under it, the glitter survives resizing, and it saves as a
  small PNG. Undo stores only the changed rectangle, before and after.
- Metallic colours are a per-item `shine` (vertex-colour alpha for piping,
  so merged strokes keep their own finish; packed into the MultiMesh
  custom data for decorations; a uniform for the coat).
- Decoration shaders find a piece's place on its tier through the global
  shader parameter `cake_from_world` (declared in `project.godot`, set
  each frame by `CakeView`). Each tier has its own copies of the piping and
  decoration materials (`TierMaterials`) carrying its dust; same shader,
  so no extra draw calls.
- All sounds are synthesised in code at start-up rather than recorded or
  downloaded: no licensing, tiny repository, and every sound can be tuned
  by changing a number.
- Launch fade-in and shader warm-up are skipped in automated runs so
  screenshots and benchmarks stay comparable with earlier milestones.

## Engine version

- Godot **4.7.2** (installed at `C:\Users\celia\CakeGame\Godot_v4.7.2-stable_win64.exe`).
- The project was created on 4.6.2. It opens on 4.7.2 without an upgrade
  prompt and imports with no errors or deprecation warnings.
  `config/features` in `project.godot` already says `4.7`.

## Controls

| Input | Action |
| --- | --- |
| Left-drag on the cake | Pipe |
| Left-click on the cake | A dot / kiss / single stamp (hold still to make it bigger) |
| Decorations: click / drag / hold | Place one, a string (pearls), a spray (sprinkles), drag along the rim (drips) or round the side (ribbons; a click wraps all the way) |
| Decorations: hold and drag a single piece | Slide it before letting go |
| Arrange: click / Shift + click / double-click | Choose a piece / add or take away / choose everything placed in the same press |
| Arrange: drag | Slide the chosen pieces over the top, sides, tiers and plate |
| Arrange: the knobs on the ring | Turn, resize, and (left knob) lean a piece |
| Arrange: Ctrl + arrows | Lean a piece 5 degrees at a time |
| Arrange: click piping | Choose a piped line, then move, turn, resize, recolour, copy or remove it |
| Decorations, Clusters tab: click / drag | One bunch / a bank of flowers, leaves and fruit |
| , and . or Shift + wheel | Turn the decoration (placing or arranging) |
| Spatula: click / drag / hold still while the cake spins | One dab (Dabs) / a stroke / an even band all the way round |
| Spatula: Q | Next mode: Dabs, Blend, Texture, Smooth |
| Spatula: , and . or Shift + wheel | Thickness, strength or depth |
| Arrange: Ctrl + D, Delete, Esc | Copy, remove, let go (Esc during a drag puts it back) |
| Edible glitter: hold and brush | Sprinkle sparkles where you brush; the longer, the more |
| Right-drag | Orbit the camera |
| Mouse wheel | Zoom (over a shelf: next / previous page) |
| Middle-drag | Pan up and down |
| E | Look straight down, and back |
| Drag the stand's rim, or Space + left-drag | Spin the turntable (flick it to let it coast) |
| A / D (hold) | Spin the turntable smoothly |
| R | Auto-spin on / off |
| 1, 2, 3 | Size presets of whatever is in hand: tip, decoration, spatula or dust brush |
| Ctrl + wheel, or [ and ] | Fine-tune that size |
| Tab / Shift + Tab | Next / previous thing on the open tab of the simple shelf (on the full shelf: next / previous tip) |
| Click the heart on a card | Keep it in Favourites, or take it out |
| N, X, - and = (piping) | Straight, swags or waves / repeat round the cake / fewer or more |
| B, C, F, V, M, L, T | Tools: piping bag, frosting coat, spatula, decorations, arrange, edible glitter, tiers |
| Turntable ring (bottom right) | Drag round to spin; click the middle for auto-spin |
| H | Controls card |
| Ctrl + O, or the button top left | My cakes and photos |
| Ctrl + S | Save now (it also saves by itself) |
| P | Photo mode (Space takes the picture, G shows guide lines, Esc leaves) |
| F11 | Full screen |
| Sliders button (top right) | Sound, interface size, full screen, save and close |
| Ctrl + Z, Ctrl + Y (or Ctrl + Shift + Z) | Undo, redo |

## How it is built

Everything is created from code; there are no hand-made models.

- **Data (gameplay side)** lives in `scripts/cake/`: `CakeModel` holds the
  tiers (`TierData`, with its coat, finish and dust), piped strokes
  (`StrokeData`, with tip id, size preset, colour, stripe, finish and path)
  and decorations (`DecorationData`). A future scoring system only needs to
  read this.
- **Every change is a command** (`scripts/commands/`), run through
  `CommandStack`, so undo and redo work the same for everything.
- **Visuals** (`CakeView`, `TierView`, `StrokeBatch`) only react to the model's
  signals. Undo, redo, loading and tools all go through the same path.
- **Piping** (`scripts/piping/`): `StrokeBuilder` turns mouse samples into
  frosting, incrementally. Only the last few "slices" near the nozzle are
  rebuilt each frame; the rest is frozen in chunks. The exact same code
  rebuilds a stroke from saved data, so what you saw while piping is exactly
  what is kept (tested).
- **Following the hand** (`PipingTool._follow`): while drawing, every mouse
  report is used, not one per frame (`Input.use_accumulated_input` is off,
  `ToolController` collects them in `trail`). The path is smoothed on
  screen with a lag of at most 4 pixels, then stepped along the cake 6
  pixels at a time, halving a step to tell a real gap from a fast curve.
- **Merging**: finished strokes are merged into a few big meshes per tier
  (`StrokeBatch`) in the background, a little per frame, so a busy cake is
  only a handful of draw calls and releasing a stroke never hitches. A very
  long stroke is merged piece by piece and may span several meshes.
- **Frosting look** (`art/shaders/frosting.gdshaderinc`): shared noise with
  exact slopes for the coat and piping, scraper marks, a spiral on top and
  air bubbles. `edge_calm` (in `shimmer.gdshaderinc`) stops the room's
  reflection from drawing a pale outline round food. The plate and other
  props use standard materials and are not covered.
- **Turntable**: the cake spins, but its collision shapes don't. The mouse ray
  is turned into the cake's own frame instead, so picking is exact even while
  spinning fast.

## The tools

- **Piping bag (B)**: opens on the simple shelf of ready-made things to pipe;
  "All tips" has every tip, technique and fine setting (see "The simple
  shelf, favourites and the first cake"). Colours are on the right.
- **Frosting coat (C)**: pick a coat (buttercream, ombré, semi-naked, fondant,
  marble, mirror glaze, velvet) and a colour, then click a tier. The new coat spreads from the top centre
  down the sides. A metallic colour gives a painted gold (silver...) coat.
- **Spatula (F)**: works the frosting already on the cake, in four modes:
  Dabs, Blend, Texture and Smooth (see "The spatula"). One undo step per
  press.
- **Decorations (V)**: pick a tab and an item on the shelf, then click,
  drag or hold on the cake (see "The decorations" below). Colours come from
  the palette (a metallic swatch makes them shine; a Mix gives each piece
  a colour from it) unless the item has its own (cherries, gold dragées).
- **Arrange (M)**: pick up anything already placed and move, turn, resize,
  recolour, copy or remove it (see "Arranging placed pieces").
- **Edible glitter (L)**: a soft brush. Pick a colour (the palette opens on
  Metallic), a brush size, a kind (Fine, Chunky, Stars, Rainbow) and how much
  (A pinch, Sparkly, Lots), then brush over the cake: coat, piping and
  decorations under the brush all take it. New glitter goes over old. "Brush
  off" takes it away. One undo step per press. See "Edible glitter and
  metallic colours".
- **Tiers (T)**: click a tier to select it, then pick a width (Petite, Small,
  Medium, Large) and height (Short, Classic, Tall), add a tier on top or
  remove one. Piping, decorations and dust on a resized tier move with its
  surface.

## The piping tips

21 tips, all data in `data/tips/` (shelf order is `sort_order`):

| Tip | How it works | Drag | Click |
| --- | --- | --- | --- |
| Round | `RoundProfile` | lines, writing | dot / pearl (hold to grow) |
| Writing | `RoundProfile`, tiny sizes, `smoothing` 8 | steady lettering | a small dot |
| Open Star | `StarProfile`, 8 soft ridges | ridged lines, borders | star kiss with a twist |
| French Star | `StarProfile`, 14 fine ridges | pleated borders | soft star kiss |
| Closed Star | `StarProfile`, 6 bold lobes with deep creases | bold borders, ropes | twisted star |
| Rosette Swirl | `RosetteStamp` (1M-style swirl) | a row of rosettes | one rosette |
| Twisted Rope | `RopeProfile` (3 strands) + `twist_rate` | rope border | twisted kiss |
| Shell | `ShellStamp` on a star profile | a row of overlapping shells | one shell |
| Bead Border | `ShellStamp` on a round profile | a string of beads | one bead |
| Lace Scallop | `ScallopStamp` (arcs, dots, teardrop) | scalloped lace (hangs down on the side, bows out on top) | one scallop |
| Drop Flower | `DropFlowerStamp` on a 5-lobed star | a row of flowers | one flower with a sunny middle |
| Russian Flower | `PetalFlowerStamp`, three rows round a bud | a row of flowers | one flower |
| Tulip | `PetalFlowerStamp`, six tall pointed petals | a row of tulips | one tulip |
| Chrysanthemum | `SpikyFlowerStamp` | a row of mums | one mum |
| Leaf | `LeafProfile` (V-notch vein, pointed sides that ripple with `frill`), `end_style` POINT | a leaf drawn out to a point | a small leaf |
| Petal | `PetalProfile` (slanted teardrop) | swags, ribbons | one petal |
| Ruffle | `PetalProfile` with `frill`, plus `wave_amplitude` | a frilly border | one petal |
| Basketweave | `RibbonProfile` (flat band, ribbed top) | ribbons | one bar of the weave |
| Serrated Weave | `CombProfile` (one smooth side, one toothed like a comb) | a toothed stripe | one square-ended bar (`click_ends` 0.1) |
| Triple Line | round profile, `openings` (three lines) | three parallel lines | three dots |
| Grass | `GrassStamp` (tufts of tapered strands) | a lawn | one tuft |

- **Clicks** (`click_length` above 0): a short piece laid along the surface
  the way the bag is held (the camera's right). The direction is stored in
  `StrokeData.forward`, so rebuilding from data (resizing a tier, loading)
  gives exactly the same piece. `click_ends` says how rounded its ends are
  (0.5 soft and lens-like, 0.1 square bars for basketweave).
- **Stamps** (`behavior` STAMP): `StrokeBuilder` places one every
  `stamp_spacing` tip radii along the drag; a `StampShape` subclass builds
  each one. Stamps are gathered into pieces of ~6000 vertices, and each gets
  a 24-triangle dome for picking (`StampShape.add_collision` /
  `collision_extent`) instead of its full geometry. Round stamps (flowers,
  rosettes) ignore the drag direction, so a stamp still being piped is
  reused from the last frame instead of rebuilt; stamps that follow the
  drag (shells, grass, scallops) say so in `follows_direction()`.
- **Several openings** (`openings`, `opening_size`): one child builder per
  line. Samples wait until the drag direction is clear, so the lines start
  side by side, then each line gets the sample moved sideways.
- **Two-tone bag** (`StrokeData.stripe`, alpha 0 = plain): the side of the
  opening with x below 0 takes the stripe colour (`TubeBuilder.bag_colors`),
  so lines get a stripe and twisted shapes swirl; Russian flower and tulip
  petals blush into it toward their edges, grass and multi-line tips
  alternate it.
- **Thumbnails**: `ThumbnailRenderer` pipes a small white sample of each tip
  in a hidden mini scene once at start-up (a single stamp for tips whose
  `StampShape.shows_alone()`); the tip cards tint it with the current
  colour. Its multisampling matches the main view (2x): a different setting
  made the GPU build a new pipeline and caused a 60 ms hitch. The mini scene
  has a soft cream sky so metal (gold dragées, glitter) has something to
  reflect, while the cards stay see-through.
- Sampler of the tips: `--scenario=tips --shots=... --angles=overhead,close`
  shows the first ten; `--page=2` the E2 tips (some in a two-tone bag).
  `--scenario=weave` covers a cake in basketweave (`--tip=basketweave` for
  the plain tip).

## Adding a new piping tip

1. Copy a file in `data/tips/` (for example `02_open_star.tres`) and rename it.
2. Change `id`, `display_name`, `description` and `sort_order`.
3. Adjust the profile numbers (points, depth, ridge fullness...) and the feel
   settings (end style, lift, click length and ends, speed thinning, dwell
   growth, smoothing, sizes). Several openings: list them in `openings`.
4. Run the tests (they check every tip: valid data, sound geometry, live
   piping identical to a rebuild, fast enough). No code changes needed.

A brand-new cross-section shape needs a small `TipProfile` subclass in
`scripts/piping/profiles/` (one function that returns the outline points;
`counter_clockwise()` fixes the winding). A new repeated shape needs a
`StampShape` subclass in `scripts/piping/stamps/` (`emit` adds one stamp's
geometry, using `context.colors_for(...)` so two-tone bags work;
`follows_direction()` and `shows_alone()` if they apply). **After adding
any new script with a `class_name`, run the editor import once**
(`--headless --path . --import`), or the game fails to start with
"Identifier not declared".

## The decorations

60 decorations, all data in `data/decorations/` (one `DecorationDefinition`
each), in nine shelf tabs (a page of eight at a time):

| Tab | Decorations | How you place them |
| --- | --- | --- |
| Sprinkles | rainbow sprinkles, confetti, nonpareils, heart sprinkles, star sprinkles, glitter stars, pearl mix, sanding sugar, festive medley, pastel medley | hold and move to spray |
| Pearls | sugar pearls, gold and silver dragées | click for one, drag for a string |
| Chocolate | ganache drip, chocolate curls, chocolate shards | drag along the top edge / spray / click on top |
| Fondant | heart, star, blossom, butterfly, moon, cloud, leaf, letters, bow, plaque, bunny, bee, toadstool | click (cut-outs face up the screen; figures sit on top) |
| Edible flowers | rose, daisy, peony, tulip, sunflower, pansy, viola, nasturtium, borage, cornflower, calendula, chamomile, rose petals, lavender, leaves; sugar forget-me-nots and baby's breath | click (petals, forget-me-nots: spray) |
| Icing flowers | rose, rosebud, peony, ranunculus, carnation, mum, dahlia, hydrangea, blossom, daisy, leaf | click |
| Fruit | raspberry, blueberry, cherry, strawberry, halved strawberry, blackberry, orange, lemon and kiwi slices, halved fig, grapes, pomegranate seeds | click (seeds: spray) |
| Treats | macaron, meringue kiss, mini donut, wafer roll | click (meringues: drag for a row; wafer rolls on top) |
| Ribbons | satin ribbon, ribbon & bow, sugar lace | drag round the side of a tier; a click wraps it all the way |
| Candles & toppers | candle (lit), topper sign with your own words, bunting | click, top of a tier only |

Sizes are real: a strawberry is 3 cm tall, an orange slice 5 cm across, a
macaron 3.4 cm, letters 2.4 cm tall, a ribbon 2 cm wide (1 unit = 10 cm).

How it works:

- **Definition** (`scripts/decorations/decoration_definition.gd`): what it
  is (id, name, tab, tags), how it is placed (`placement` SINGLE / LINE /
  SCATTER / RIM / BAND, `align` on the surface or upright, `facing` random
  or toward the viewer, `top_only`, spacing, spray radius and rate, sink,
  tilt and size jitter), how it looks (`builder`, optional `variants` for
  mixed shapes, `scene_override` .glb or `shader_override`, `color_mode`
  PICKED / FIXED / MIX with `colors`, roughness, metallic, clearcoat,
  subsurface, pearl, sheen, shadows) and its three sizes.
- **Builders** (`scripts/decorations/builders/`) make one piece at size 1
  with `MeshArrays`; vertex colour alpha marks the parts that take the
  piece's colour (a daisy's yellow middle keeps its own). Helpers in
  `DecorationBuilder`: spheres and blobs, lathes, tubes, `extrude` for any
  flat outline (triangulated, with a soft bevel), `wrap_round` to bend flat
  pieces round a tier's side. "Unique" builders build each placed piece on
  its own: drips (rim angles in `DecorationData.path`), ribbons (path plus
  height and size in the transform, built in the tier's frame:
  `piece_transform`), topper signs and plaques (words in
  `DecorationData.text`, a Label3D), and letters (a `TextMesh` word bent
  round the side). Builders that keep their own placement data say how to
  move on a resized tier (`remap_unique`: a ribbon at the base stays at
  the base).
- **Mixes**: `variants` lists extra builders; each piece's shape comes from
  its seed (`variant_for`), so a medley needs nothing extra saved.
- **Colours**: PICKED pieces take the picked colour and its finish
  (`DecorationData.shine`), or a random colour of the picked Mix; MIX
  pieces use their own colours unless a Mix is picked; FIXED never change.
- **Drawing** (`DecorationLayer`, one per tier and one for the stand's
  plate): one MultiMesh per kind and shape, with each piece's colour, finish
  and a random number in the instance custom data
  (`art/shaders/decoration.gdshader`). Unique pieces get their finish from
  the `piece_shine` instance uniform. Sugar lace uses `lace.gdshader`, which
  cuts the lace holes from the texture coordinates. Candle flames are one
  MultiMesh of billboards plus one flickering warm light per tier.
- **Tool** (`DecorationTool`, key V): a translucent ghost shows the piece
  before you click (faded where it is not allowed); sprays re-pick the
  surface under every sprinkle so they land on piping, over the edge and on
  the stand; drips and ribbons follow the cursor round the tier, and
  spinning the cake while holding goes further round. Ribbons snap to the
  base or the top edge when pressed close to them. Everything from one
  press is one undo step.
- **Shelf**: tabs over pages of 3D cards (pictures by `ThumbnailRenderer`),
  three sizes, a hint for the current item, and a Words box for signs,
  plaques and letters.
- Sampler: `--scenario=gallery --tab=fruit` (any tab id) lays a tab's
  decorations out on a plain cake, ribbons round the side and word pieces
  on the side too; `--scenario=decorations` is the original showcase.

## Arranging placed pieces (milestone 4)

Arrange is a tool of its own so that placing pieces close together never
grabs one by accident.

![Placing a rose, and a rose chosen with Arrange](arrange_tool.jpg)

- `PiecePicker` finds the piece under the pointer (rough balls first, then
  the exact mesh; tiny pieces get 13 pixels of grace). Decorations still
  have no physics shapes.
- `PieceMoves` is the sums: carrying a piece round an edge without it
  spinning, keeping its foot on the surface when resized (35% to 260%).
- `ArrangeTool` takes the chosen pieces out of their tier's layer into a
  "hand" layer (`PieceLayers`) while they change, and writes to the cake
  only at the end, as one `EditDecorationsCommand`. Key and wheel changes
  close together become one undo step (0.45 s).
- Up to 60 pieces follow the surface piece by piece. Bigger groups move as
  one stiff piece and settle on the surface when released.
- Pieces that only make sense on top (candles, signs) refuse the sides.
  Ribbons slide up, down and round; drips slide round.
- Pieces placed in one press share `DecorationData.set_id` (saved as
  `"set"`, left out when there is none, so old saves are unchanged).
- The glow is drawn with the stencil buffer (`piece_mask`, `piece_glow`):
  a pale line with a rose one outside it, so it shows on any colour.
- `PieceHandles` is the ring, knobs and small bar on the cake. The size knob
  moves to the top left when the shelf would cover it.

### Building upwards, clusters and piping afterwards (December 2026)

![Clusters laid in one drag](clusters.jpg)

- **Resting on things.** `CakePicker.pick_on` also finds placed pieces, so
  decorations and piping can go on top of them. `rest_id` (saved as `"on"`,
  left out when 0) on `DecorationData` and `StrokeData` names what an item was
  put on. What rests on something rides along when it moves. When the
  support is removed, pieces drop down and piping on it goes too.
- A line begun on the cake stays on the cake (it never climbs petals); one
  begun on a decoration works on decorations. Resting pieces lean at most 48
  degrees by themselves, 95 by hand (`PieceMoves.MAX_TILT`).
- `PieceMoves.depth` keeps a leaning piece on the surface.
- **Clusters.** `Placement.CLUSTER` with a `ClusterMix` of `ClusterMember`s.
  `ClusterLayer` lays large pieces, then medium, small and leaves, some resting
  on others. They become ordinary decorations: one undo step, one `set_id`.
- **Piping afterwards.** `StrokeHand` (used by `ArrangeTool`) chooses and
  changes piping; `StrokeMoves` has the sums. Its `Chart` unrolls a tier so a
  line can slide over the edge. Rings and long borders only slide round,
  up and down, or in and out. Repeats round the cake share a `set_id`
  (saved as `"set"`). `ChangeItemsCommand` is the undo step for mixed changes.

## The spatula (milestone 5)

![An ombre, knife petals and combed ridges](spatula.jpg)

- **Dabs**: a click presses down a thick petal (2 to 6 mm, by strength): fat
  where the blade lands, thin and torn where it lifts. A drag lays a bed of
  frosting with squeezed-out ridges and a bank where it stops. Any colour or
  metallic. Works on semi-naked tiers too.
- **Blend**: drags colours along in streaks that fold into each other. One
  pass only smears; about eight mix fully. Ombre: lay bands of colour, then
  hold still between two of them while the cake spins, several turns.
- **Texture**: ridges, waves, swirl, or free hand (the comb follows the
  path). The first three are fixed to the tier, so separate strokes line up.
- **Smooth**: flattens what is under the blade, and the whole coat gets
  silkier with every turn (as the old scraper did).
- A **new coat covers** the spatula's work on that tier; undo uncovers it.

How it works:

- Each tier can have two pictures of its surface: the side (2048 x 256) and
  the top (512 x 512), each a colour layer and a height layer. `FrostPaint`
  is the saved copy, `PaintCanvas` the one on the graphics card. Tiers never
  touched by the spatula have neither.
- `art/compute/frost_paint.glsl` paints: every pixel knows its point on the
  cake, so strokes cross the edge without a seam.
- **The thickness is real.** A painted tier wears `FineTierMesh`, one dense
  mesh shared by all round tiers, and `tier_frosting.gdshader` moves it out by
  the height layer: outline, shadows and occlusion follow. Unpainted tiers keep
  their light mesh. `CakePicker` lifts its hits by `FrostPaint.height_at`, so
  what is placed afterwards lies on the frosting.
- **Blending is not a blur.** Each step pulls colour from behind; every streak
  of the blade grips differently, and some lay down colour taken from further
  along the blade. `BLEND_STEP` keeps steps long: very short ones would blur
  the streaks by copying them too often.
- `SpatulaTool` turns the hand's path into short steps. On release the
  touched rectangles are read back and become one `PaintFrostingCommand`
  (before and after, squeezed). Heights are stored in 12 bits. The
  pictures hold half floats, which some cards cut off instead of rounding, so
  from 3 mm up only every second (from 6 mm every fourth) step is used. Without
  that, saved and shown frosting drift apart.
- Without a graphics card (headless tests) saving, undo and coats still
  work; only painting does not.
- **New texture:** copy a file in `data/textures/`, change `id`,
  `display_name`, `spacing`, `height` and `turns`, and add an icon
  `texture_<id>` in `UiIcons`. A new kind of pattern needs a branch in
  `texture_height` in the paint program.

## Keeping cakes and taking photos (milestone 6)

![Gallery, a photo being taken, photos](gallery_and_photo.jpg)

- **File** (`CakeFile`, `scripts/save/`): one `.cake` per cake in
  `user://cakes`: a version number, a small card (name, dates, counts), the
  picture, then the squeezed cake. Bump `VERSION` and add a step to
  `_upgrade()` when the format changes. Written to `.new` first; the last good
  one stays as `.bak` and is used if the file is damaged.
- **`CakeStore`** owns the cake on the stand: saves by itself after 2 quiet
  seconds (20 at most) on a worker thread. Closing the window saves first
  (`Main.quit_game`). The last cake returns at launch (`Settings.last_cake`).
  The very first cake counts as the last cake once it is saved.
- **Card pictures keep up:** every change makes the picture old
  (`CakeFile.picture_current`, saved as "pictured"), and opening the gallery or
  closing the game takes a new one. Cakes from before get theirs after they have
  been on the stand once. A new picture alone is not an edit: the order stays.
- **`CakeCamera`** takes pictures in a hidden viewport of the same room,
  without tools or interface: gallery cards and full-size photos.
- **Photo mode** (`PhotoMode`, `PhotoFrame`): shape, frame, look, light and
  blur. Looks and lights are the tables at the top of `photo_mode.gd`. Photos
  go to `Pictures/Cake It`, up to 3840x2160. The same `PhotoFrame` draws over
  the live view and on the finished picture.
- **`UiMotion`** opens and closes every panel. Ask `UiMotion.is_open(panel)`,
  never `panel.visible`: a closing panel stays visible while it fades.
- **Scripted runs never touch the player's cakes**: they use
  `user://dev_cakes` and `user://dev_photos` (`--slot=2` for runs side by
  side), and nothing saves by itself.

## Adding a new decoration

A cluster: copy `data/decorations/80_garden_roses.tres` and change its mix
(no builder needed).

1. Copy a file in `data/decorations/` and change `id`, `display_name`,
   `description` (the shelf tooltip), `category` (one of the tabs in
   `DecorationDefinition.CATEGORIES`) and `sort_order`.
2. Pick a builder and its numbers (a new shape needs a small
   `DecorationBuilder` subclass with `build()` and `radius()`), the placement
   settings and the look. A mix of shapes: add builders to `variants`
   (see `24_festive_medley.tres`). A ribbon-like band: `placement` 4 with a
   `RibbonBuilder`. Words: a builder whose `uses_text()` is true.
3. Run the import once if you added a script, then the tests (every
   decoration, and every shape of a mix, is checked for valid data and
   sound geometry).

## The simple shelf, favourites and the first cake (audit round 4)

Picture: `docs/simple_shelf.jpg`. Tag before it: `before-round-4`.

- **Looks** (`PipingLook`, one `.tres` each in `data/looks/`, 35 so far): a
  ready-made thing to pipe. It sets tip, technique, size, help, line, repeat and
  spacing in one click; colours stay the player's. To add one, copy a file and
  change it. `look_tests` checks that the tip can do the technique and that no
  two looks are the same (`key()` = tip, technique, course, repeat).
- **Simple shelf** (`LookShelf`): five tabs, bag colours, three sizes, "Full
  ring". Pictures are drawn when a tab is first opened; swags and waves are shown
  hanging. "Full ring" stays on from border to border but not for flowers.
  `RouteBar` only appears here when there are swags, waves or repeats to set.
- **Full shelf** (`Shelves.PipeShelf`): as before, plus a heart that keeps the
  current mix and "Simple" to go back. The choice is remembered
  (`Settings.all_tips`).
- **Favourites** (`Favourites`, `user://favourites.cfg`): hearts for looks and
  decorations, and the last eight used of each. The Favourites tab shows hearts
  first. Unknown tips or pieces in the file are left out quietly.
- **First cake** (`FirstCake`): a card with six steps (look, coat, border, full
  ring, decorate, photo). It only listens to the tools' signals and glows round
  the next button. It starts by itself when there are no saved cakes, can be
  skipped at any step, and is on the help card afterwards. The border step
  puts a colour in the bag that shows on the coat.
- **Developer runs** start on the full shelf (`--simple=true` for the simple one),
  use `user://dev_favourites*.cfg` and never write settings (`Settings.hands_off`).
  To see a real first launch without touching the player's files, start the game
  with no arguments and `APPDATA` pointing at an empty folder.

## Shapes, coats and stands (audit round 3)

Picture: `docs/shapes_coats_stands.jpg`. Tag before it: `before-shapes-and-stands`.

**Round space** is the idea behind heart and square tiers
(`scripts/cake/shapes/tier_outline.gd`, `TierOutline`). Every shape is a round
cake with its edge drawn in or out. Tools keep doing their sums on a round cake:
`to_round` / `round_radius` take a real point there, `point` / `real_radius`
bring it back, `outward` is the way straight out of the side. Rules:

- An *angle* is the real direction from the middle. A *turn* runs evenly along
  the edge, so swags, repeats and drips are equally long everywhere; both agree
  at the front. Anything stored as "angles" in a drip or ribbon path is turns.
  Lengths along the edge are radius x `girth` x turn.
- Never write `Vector3(cos(a) * tier.radius, ...)` in a tool: use the outline.
- The shaders have twins of these sums: `outline.gdshaderinc` (all materials on a
  tier) and `frost_paint.glsl` (the spatula). Change all three together. The
  outline reaches them as a 1024 x 1 picture: edge distance, slope, way round, reach.
- For a round tier every function returns early, so round cakes are unchanged.
- Changing the shape is `TierCommands.ResizeTier` with a shape; `ItemRemap` carries
  the pieces and strokes over. Spatula work and glitter stay at their angle.
- A new shape: add its id to `SHAPES` and its line to `TierOutline`, and a word on the shelf.

**Coats** are listed in `CoatStyle` and drawn by `tier_frosting.gdshader`
(`coat_look`). Combing and smoothing need a soft coat (`takes_combing`); dabs work
on all. Saved as "coat" on the tier, left out for plain buttercream.

**Coat colours were wrong until round 3**: the engine and the shader both turned them
into linear light, so coats came out much stronger than the swatch and than
piping of the same colour. They now match (`TierView._plain`), which makes
coats on older cakes paler. Near-white coats keep a little warm shade.

**Stands** are `.tres` files in `data/stands/` (`StandDefinition`), built by
`StandBuilder` and `stand.gdshader`. The plate is always the same size and
height. To add one, copy a file: `pedestal` is its outline from floor to plate.
Saved as "stand" on the cake; changing it can be undone.

## The light (audit, December 2026)

Before and after: `docs/light_before_after.jpg`. Tag before it: `before-light-audit`.
All of it is in `StudioLighting`; `--scenario=light_audit --shots=...` reads how bright
bare cakes come out, and `--file=` tries other settings (see `light_trial`).

| White cake, 0 to 255 | Before | Now |
| --- | --- | --- |
| Top (middle value, range) | 254 (234 to 254) | 244 (242 to 247) |
| Shaded side | 174, khaki | about 192, neutral |

- **Sun**: low, from behind and left, so it rakes over the top and draws the swirls.
  It comes through `BakerySet._build_sun_mask` (shadow only), not the window you see,
  so no hard edge or bar lies on the cake.
- **Front fill**: low and from the left; shapes the side, hardly touches the top. Turned
  further left, the line where it ends crosses the cake's face and looks grainy.
- **Shade near the cake** is `probe.ambient_color`, *not* the environment's ambient
  light. Yellow there turns white icing khaki.
- **Reflections**: the window in `reflected_room.gdshader` is small and high on purpose;
  a big one turned dark ganache into a grey sheet.
- **Room**: tiles and counter are a step darker than the palest cake, so it stands out.
- **Photo lights** (`PhotoMode.LIGHTS`): "Morning" must equal the usual light
  (`tests/light_tests.gd` checks it).
- Cost: none measurable (vintage cake, alternated: 8.8 and 9.4 ms GPU before, 9.1 and
  9.3 ms after; 56 to 63 fps before, 54 to 58 after, with the same pauses as noted
  under Performance).

## Adding tier sizes or colours

- Tier sizes: add a `.tres` in `data/tiers/` (copy one): `kind` 0 = width
  (value is the radius), 1 = height. The tier shelf picks it up automatically.
- Colours: each `.tres` in `data/palettes/` is a tab of the colour panel
  (`sort_order`): `frosting.tres` (40 colours with names), `metallic.tres`
  (with a `shines` value per colour: 1 metallic, about 0.5 pearl) and
  `mixes.tres` (`mix_sizes` cuts the colour list into named mixes; `tools`
  limits the tab to the decoration tool). Add colours by adding to the
  lists, or a new palette by adding a file. Keep the first fourteen frosting
  colours where they are (tests and scenarios use them).

## Edible glitter and metallic colours

![The four kinds of glitter](edible_glitter.jpg)

- **Metallic colours** are a finish, `shine` (0 plain, 1 metallic, about
  0.5 pearl), stored with each stroke, decoration and coat. Piping carries
  it in vertex-colour alpha (so merged strokes keep their own finish),
  decorations in the MultiMesh custom data, coats in a uniform. The shaders
  share `apply_finish` (`art/shaders/shimmer.gdshaderinc`): metal and lower
  roughness for gold and silver, a soft rainbow sheen for pearl.
- **Edible glitter** replaced lustre dust after checkpoint A feedback ("too
  subtle"). The audit: from normal distance the dust was only a peachy stain.
  Its flakes were 0.3 mm and faded out once smaller than a pixel, and they
  could only glint by mirroring a plain room.
- It lives in one `ShimmerMask` per tier: a 256x128 picture wrapped round the
  tier (round the side, then in across the top) with the colour (premultiplied,
  linear) and amount, and a second one, `kinds`: the share of chunky flakes
  (r), stars (g) and rainbow (b); the rest is fine. The coat, piping and
  decoration shaders look both up at their own position (`apply_shimmer`).
- The flakes are drawn in the shader, on turned grids laid along the surface.
  A flake is never smaller than a few pixels: fine glitter melts into the next
  size with distance, so it is seen from anywhere and never fizzes. Each one
  has its own angle and flashes brighter than white (`sparkle`, added to
  EMISSION, over the glow threshold) as the cake or camera turns, and now and
  then by itself.
- `SparkleField` (one per glittered tier, one draw call) adds the four-point
  star glints. They animate in `sparkle.gdshader`. While brushing only the
  spots inside the changed rectangle are looked at: doing the whole tier each
  frame was far too slow.
- The tool id, `DustTool` and the save key `shimmer` keep their old names.
  Cakes saved with lustre dust have no `shimmer_kinds` and get fine glitter.
- Because the picture is stretched over the tier, glitter stays put when the
  tier is resized. Both save as small PNGs in base64 (`TierData.to_dict`).
  One press of the brush is one `TierCommands.PaintShimmer` holding only the
  changed rectangle, before and after. Clear all brushes glitter off too.
- Each tier has its own copies of the piping and decoration materials
  (`TierMaterials`) carrying its glitter pictures and size. Decorations find
  their place on the tier through the global shader parameter
  `cake_from_world` (declared in `project.godot`, set each frame by
  `CakeView`).
- The four kinds side by side: `--scenario=glitter` (`--much=0..2`, `--kind=0..3`
  for the top, `--coat=<hex>`).
- Sampler: `--scenario=shimmer` (gold dust, gold-painted roses, gold leaf
  stars, a metallic piped scroll and pearl dust).

## Sound and juice

- **Every sound is made in code** (`scripts/audio/synth.gd`): noise and
  sine blips shaped with simple filters and envelopes into 16-bit
  `AudioStreamWAV`s, looping where needed (loops are crossfaded into
  themselves so they never click). Fixed seeds: the same sounds every
  launch. No audio files, so nothing to license (see `docs/CREDITS.md`).
- **AudioManager** (`scripts/audio/audio_manager.gd`, a node of the main
  scene) builds all sounds on a worker thread right after start-up (about
  0.75 s, hidden by the fade-in), plays short sounds on one polyphonic
  player (with a little random pitch so repeats never sound mechanical,
  and a rate limit for sprinkle ticks and dust glints), and runs the
  continuous sounds (squeeze, scrape, brush, turntable, waves) as loops
  whose volume glides toward a goal that fades unless the game keeps
  setting it. Two buses under Master, Effects and Ambience, follow the
  volumes in `Settings` (`user://settings.cfg`).
- **What makes which sound** is all in `AudioManager.attach`: tool signals
  (`PipingTool.flow_changed`, `DecorationTool.piece_placed`,
  `CoatTool.coat_applied`, `SpatulaTool.smoothing` / `fully_smooth`,
  `DustTool.dusting`, `TierTool.tier_removed` / `tier_resized`), undo and
  redo, tool changes, a tier landing, the turntable's speed, and every
  button under the HUD (buttons with the meta `silent` stay quiet: tool
  buttons and undo/redo have their own sounds). Decorations choose by
  placement and tab: sprays tick, drips pour, ribbons swish, sweets and
  candles tock, everything else pats.
- **Juice** (`scripts/fx/juice.gd`): CPU particle puffs (a soft billowing
  cloud plus fine specks) where a coat lands and when a tier lands, star
  glints when a coat reaches silky smooth, glitter falling off the dust
  brush, and a camera nudge when a tier lands. Decorations pop in through
  `DecorationLayer.pop_new` (set only on the placing preview, so undo,
  redo and loading never pop; running pops are handed to the tier's own
  layer when the press ends).
- **Start screen** (`scripts/fx/fade_in.gd`, `StartPicture`): a little cake
  being piped and the game's name (from the project settings), there before the
  rest is built; `Main._ready` lets it draw between the heavy steps. The engine
  shows `art/ui/start.png` first, the same drawing (make it again with
  `--scenario=start_picture`). Once all is built it stays at least 0.6 s,
  until six frames in a row are quick (or 4 s at most), while a few
  warm-up pieces in front of the camera get their shaders prepared. It is
  skipped in automated runs (any arguments after `--`), so screenshots and
  benchmarks are unchanged.
- To add a sound: write a recipe in `Synth` (return samples), build it in
  `AudioManager._synthesize`, and play it with `play(&"name")` from a
  signal in `attach`. The audio tests check every recipe for level,
  clicks at the end and seamless loops: add it to their list.
- Sampler: `--scenario=fx --shots=C:/some/folder` saves a sugar puff, a
  sparkle, the dust brush's glitter and a decoration mid-pop.

## Tests and tools

- Headless tests:
  `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd`
  (about 50 s; start several at once, `-- --share=1/6` to `--share=6/6`; every share runs different tests)
- End-to-end input test (injects real mouse/keyboard events):
  `Godot_v4.7.2-stable_win64_console.exe --path . -- --scenario=input_test`
- Only some groups of the input test: `--part=spatula,keeping` (also `looks`, `tools`,
  `decorations`, `e2`, `techniques`, `arrange`, `sound`)
- Gallery, settings and photo mode pictures: `--scenario=keeping --shots=C:/some/folder` (`--part=gallery` or `photo`)
- Layout at other windows: `--path . --resolution 1280x960 -- --scenario=sizes --ui_scale=1.2 --label=name --shots=C:/some/folder`
- Cost of saving, gallery and photos: `--scenario=keep_bench`; of the spatula: `--scenario=spatula_bench`
- Fast and very long strokes, measured: `... --path . -- --scenario=fast_strokes` (`--part=fast` for the short part)
- Model photos: `--scenario=catalog --shots=C:/some/folder` (every model, on sheets), `--scenario=proof` (the three proof models, fixed cameras). `--only=tips,borders` limits the catalogue to some groups, `--big=true` also saves large pictures; `borders` shows dressed cakes at play distance and close.
- Put pictures side by side: `... --headless --path . --script res://scripts/dev/contact_sheet.gd -- out.jpg name,name before_folder after_folder`
- Screenshots with the real renderer:
  `... --path . -- --scenario=showcase --shots=C:/some/folder --angles=front,close,high`
- Benchmark: `... --path . -- --scenario=bench`
- Render settings cost sweep: `... --path . -- --scenario=sweep`
- What each part of the bakery set costs: `... --path . -- --scenario=set_sweep`
- Shadow layout comparison: `... --path . -- --scenario=shadow_sweep`
- Tier demo: `... --path . -- --scenario=tiers --shots=C:/some/folder`
- Ten tips on one cake: `... --path . -- --scenario=tips --shots=C:/some/folder --angles=overhead,close` (`--page=2` for the E2 tips)
- Every decoration on a two-tier cake: `... --path . -- --scenario=decorations --shots=C:/some/folder --angles=front,close,high`
- Arrange tool pictures: `... --path . -- --scenario=arrange --shots=C:/some/folder` (the folder must exist)
- Arrange tool cost with 2,400 pieces: `... --path . -- --scenario=arrange_bench`
- Spatula cakes and the tool at work: `... --path . -- --scenario=spatula --shots=C:/some/folder` (`--part=1` ombre and petals, `--part=2` textures and help card, `--part=3` blending after 0, 1, 3 and 8 passes)
- Broken frames: `... --path . -- --scenario=steady --shots=C:/some/folder` watches a still picture and saves any frame that jumps
- Simple shelf, favourites and first-cake pictures: `--scenario=round4 --simple=true --shots=...`
- Heart and square cakes: `--scenario=shapes --cake=vintage --shots=...` (`sweets`, `decorated`, `stacks`); every coat and stand: `--what=coats`
- Decorated cake benchmark: `... --path . -- --scenario=deco_bench`
- Both flower families on one cake: `--scenario=flower_cake --shots=...`; its speed: `--scenario=flower_bench`
- Every fruit on one cake: `--scenario=fruit_cake --shots=...`; its speed: `--scenario=fruit_bench`
- Some models, close: `--scenario=catalog --only=strawberry,cherry --big=true --near=0.62 --tilt=0.7` (`--off=sss,probe` without an effect)
- One tab of decorations up close: `... --path . -- --scenario=gallery --tab=fruit --shots=C:/some/folder --angles=overhead,front`
- The four kinds of edible glitter: `--scenario=glitter --shots=...`
- Chocolate and treats on one cake: `--scenario=sweets_cake --shots=...`; its speed: `--scenario=sweets_bench`
- Glitter and metallic colours: `... --path . -- --scenario=shimmer --shots=C:/some/folder --angles=close,front`
- A basketweave cake: `... --path . -- --scenario=weave --shots=C:/some/folder`
- Benchmark with every tier fully dusted: `... --path . -- --scenario=bench --dust=true` (`--quick=true` stops after the first measurement)
- Sound and juice moments: `... --path . -- --scenario=fx --shots=C:/some/folder`
- `--hide_ui=true` hides the interface during a benchmark (its draw calls
  are then only the 3D scene's).
- Extra flags: `--ui=true` keeps the interface in shots, `--tools=true` shows
  the piping bag, `--tool=tiers` picks a tool first.
- Benchmarks at a tiny window (`--resolution 384x216` before `--`) show the
  CPU cost on its own.
- Both executables live in `C:\Users\celia\CakeGame\`. Use the `_console`
  one from a terminal so you see the output.

## Performance

Measured on the target laptop (RTX 3050 6 GB Laptop GPU, 1600x900 window,
vsync off, on mains power).

**Laptop speed changes a lot.** Throttled (hot, or on battery) the same build
measured 47 fps where it now measures 149 fps. Only compare numbers taken
side by side, and alternate the two builds (B, C, B, C) when you do.

### The simple shelf (December 2026)

Vintage cake, spinning, alternated with the tag `before-round-4`: GPU 18.0 and
16.0 ms before, 15.7 and 18.2 ms after; 22 and 27 fps before, 22 and 19 after.
No difference beyond the spread between runs. **These are not real frame rates:**
another copy of the game was open on the same graphics card (96 % busy, 86 °C).
A steady 60 fps still has to be shown with everything else closed.

### Shapes, coats and stands (December 2026)

Alternated with the tag `before-shapes-and-stands`:

| | GPU before | GPU after |
| --- | --- | --- |
| Vintage cake, spinning | 8.5 to 9.4 ms | 8.9 to 9.3 ms |
| 650 cluster pieces, close up | 12.5 to 12.8 ms | 12.5 to 12.9 ms |

- Pieces now carry lighter versions of themselves (`DecorationDefinition._with_lods`):
  the cluster cake went from 6.0 to 0.8 million triangles with no visible
  difference. On this graphics card that does not change the time (it is busy with
  pixels, not triangles); it should help weaker ones. Making them takes 0.35 s for
  all pieces together, spread out as each is first used.
- **Open:** the average frame rate is lower than the GPU time allows: 58 to 67 fps
  (once 37) for the vintage cake and 58 to 61 for the clusters, with pauses of
  0.2 to 0.4 s. The version before has them too, and so does a 384x216 window, so
  it is neither round 3 nor the graphics load. A browser was using more than one
  processor core and the desktop most of another meanwhile. Measure once with
  everything else closed; if the pauses stay, look for them in presenting frames.
- Heart and square cakes have not been timed on their own.

### New light, stacking and clusters (December 2026): partly measured

Vintage cake, spinning, alternated with the tag `before-light-and-building`:

| | GPU | Average |
| --- | --- | --- |
| Before | 9.1 to 9.7 ms | 74 to 78 fps |
| New light, sun with a size (dropped) | 10.5 to 11.4 ms | 46 to 58 fps |
| New light, sun without a size (kept) | 8.7 to 9.5 ms | 60 to 68 fps |

- The kept version was then given a wider `shadow_blur` (3.2, was 2.4). That
  exact version has only been measured while another copy of the game was
  running, so those numbers do not count. **Still owed:** a clean run of it,
  and the reason the average is lower although the GPU time is not.
- A cake with 631 cluster pieces (`--scenario=stack_bench`), with the dropped
  sun: 13.8 ms GPU, 55 fps, 5.7 million triangles. **Under the 60 fps goal;
  measure again with the kept sun, and simplify far pieces if it is still low.**
- Finding the piece under the pointer there: 0.07 ms. Slowest bunch: 7.4 ms.

### Edible glitter, chocolate and treats (December 2026)

Old and new taking turns on the overloaded bench cake (2.5 million
primitives), with the user's own game window open as well:

| Case | Before | After |
| --- | --- | --- |
| Every tier covered in lustre / glitter | 13.0 ms GPU, 66 fps | 13.8 ms GPU, 63 fps |
| No glitter | 11.8 and 13.3 ms GPU, 71 and 65 fps | 12.3 and 13.8 ms GPU, 69 and 62 fps |

So glitter over the whole cake costs about 0.8 ms more than lustre did, and
about 0.4 ms of that is there without any glitter (the longer shader). Per
brush dab: 1.4 ms, plus 0.1 ms for the star glints (1.2 ms before). A cake full
of sweets takes as long to draw as one full of flowers (15.7 ms GPU each, on a
hot, busy card). Models build in 4 to 32 ms each.

### Fruit remodel (December 2026)

A cake with 64 pieces of fruit, spinning, old and new taking turns while
another game window kept the graphics card busy (so only compare the two):
graphics 20.1 / 22.5 ms before, 21.4 / 21.5 ms after. Primitives 526,000
before, 614,000 after; draw calls the same.

### Vintage piping (December 2026): still to be measured

The four game windows that were open used the whole graphics card, so frame
times said nothing (the same old build gave 36 and 146 ms). What can be compared:
the ring cake draws 1.92 million primitives (before 1.71), shadows included, in
657 draw calls (before 610); the vintage cake draws 2.79 million. Its scripts
take 0.3 ms per frame. Piping live costs 0.1 to 6 ms a step, lattice 4.6.

### Milestone 6 (December 2026)

On battery (no clean mains run yet). Milestone 5 and 6 alternated:

| Avg fps | Milestone 5 | Milestone 6 |
| --- | --- | --- |
| Decorated cake spinning | 55.3 / 51.8 | 51.0 / 55.0 |
| Heavy cake spinning | 59.9 / 66.0 | 55.3 / 76.7 / 65.6 |

Those were throttled. When the laptop recovered, the heavy cake ran at 126 to
132 fps (scripts 0.25 ms). Saving a very full cake (500 strokes, 1.7 MB):

| | |
| --- | --- |
| Autosave, pause on the main thread | 5 to 9 ms |
| Frame rate while autosaving, against not | 127 / 126 fps |
| First picture of a new cake | one frame of about 28 ms |
| Opening the gallery (12 cakes) | no slow frames; the first time in a session two of ~100 ms |
| Opening this cake, curtain and all | 2.1 to 2.3 s |
| A 3840x2160 photo | 0.16 to 0.25 s |

### Thick frosting and new occlusion (December 2026)

On mains, but the graphics card was hot and throttled, so only compare within
a row. A clean run is still to be done.

| Graphics time | Before | After |
| --- | --- | --- |
| Decorated cake spinning (2 runs each) | 13.1 / 12.7 ms (55 / 57 fps) | 13.8 / 14.9 ms (53 / 50 fps) |
| Fully painted tier close up, against plain | 10.7 / 10.9 ms | 16.2 / 12.7 ms |

Script while painting 0.1 to 0.2 ms; letting go 33 to 38 ms (before 30 to 34);
undo 12 to 30 ms (before 11 to 24); 10 full-turn blends keep 40 MB of undo
(before 16); a painted tier takes 370 ms to pack for saving (before 211) and
775 kB (before 454). SSAO at high quality cost 3 ms for no visible gain.

### Spatula (milestone 5)

Largest blade, whole turns: script 0.1 ms a frame (0.5 slowest); no
measurable graphics cost, also close up; letting go 18 to 22 ms; undo 8 to
16 ms; 10 full-turn blends keep 16 MB of undo.

### Arranging (milestone 4, December 2026)

Script time on a cake with 2,425 pieces, another game running:

| | Typical | Slowest |
| --- | --- | --- |
| Finding the piece under the pointer | 0.5 ms | 7.8 ms |
| Moving one rose, each frame | 0.5 ms | 0.7 ms |
| Moving a spray of 50, each frame | 4.0 ms | 6.6 ms |
| Moving 2,000 at once, each frame | 0.2 ms | 57 ms (picking up) |
| Putting down 1 / 50 / 2,000 | 1 / 9 / 457 ms | |

### Model overhaul, batch 1 (December 2026)

Old and new models, both under the new light, alternated, two runs each:

| Case | Before | After |
| --- | --- | --- |
| Heavy 3-tier cake spinning, avg fps | 137.0 / 131.1 | 135.0 / 133.8 |
| Decorated cake spinning, avg fps | 146.9 / 145.6 | 135.2 / 143.9 |
| Piping a long line live, avg cost | 1.97 / 1.77 ms | 2.21 / 2.08 ms |
| Worst frame after releasing a 6 m shell line | | 10.2 ms |

One "after" run had a single 176 ms stall on the empty cake; the other did
not. Watch for it, but nothing in this batch runs on an empty cake.

### Milestones 2 and 3 (December 2026): measure again

Another copy of the game was running and using most of the graphics card, so
only the comparison means anything, not the frame rates themselves. Same
load, one run at a time, old = `63af4ba` (before batch 2):

| Decorated cake, spinning | Old | New |
| --- | --- | --- |
| Milestone 2, avg fps | 64.1 / 58.8 | 63.4 / 62.5 |
| Milestone 3, avg fps | 58.3 / 60.2 | 55.7 |
| GPU time (milestone 3) | 14.1 / 13.2 ms | 14.2 ms |
| Triangles | 522,000 | 852,000 |

The ring cake (eight full rings, 1.9 million triangles) ran at 51.5 fps
under that load. The old build once ran with the card free: 134.9 fps. **To
do: run `deco_bench`, `ring_bench` and `bench` with nothing else open.**

### Milestone 1 and the three proof models (December 2026)

Old and new builds alternated, two runs each:

| Case | Before | After |
| --- | --- | --- |
| Heavy 3-tier cake spinning, avg fps | 124.5 / 135.7 | 133.0 / 118.6 |
| Same, 1% low | 102 / 103 | 100 / 94 |
| Empty cake, avg fps | 154.4 / 156.4 | 142.2 / 142.4 |
| Empty cake, GPU | 5.4 / 5.4 ms | 5.9 / 5.9 ms |
| Piping a long line live, avg cost | 1.71 / 1.66 ms | 1.61 / 1.33 ms |

The new frosting costs about 0.5 ms of GPU time up close.

| Fast and long strokes | Before | After |
| --- | --- | --- |
| Pieces a fast stroke broke into | 2 to 6 | 1 |
| Average distance from the hand's path | 7 to 12 mm | 0.1 to 0.2 mm |
| Worst distance | 43 mm | 1.5 mm |
| Worst frame after releasing a 6 m shell line | 143.8 ms | 14.8 ms |
| Same, triple line | 28.9 ms | 11.4 ms |

### End of milestone F (side by side with E2, on battery)

On battery the frame rate swings a lot for both builds (45 to 82 fps on
the heavy cake), so the clean comparison is the CPU side at a tiny window
(`--resolution 384x216`), decorated cake spinning, alternating builds:

| Build | avg fps | scripts per frame |
| --- | --- | --- |
| E2 | 115 / 136 | 0.32 / 0.21 ms |
| F | 120 / 120 | 0.27 / 0.26 ms |

So sound, particles and pops cost nothing measurable. Building every sound
takes about 0.75 s on a worker thread at start-up (hidden by the fade-in).

### End of milestone E2 (side by side with E, on mains power)

Each build run twice, alternating (E, E2, E2 with every tier dusted, E,
E2, E2 dusted):

| Case | E | E2 | E2, every tier dusted |
| --- | --- | --- | --- |
| Heavy 3-tier cake spinning (avg fps) | 139 / 130 | 137 / 142 | 137 / 138 |
| Same, GPU ms | 6.5 / 7.0 | 6.7 / 6.5 | 6.7 / 6.6 |
| Decorated cake spinning (`deco_bench`, avg fps) | 173 / 158 | 168 / 169 | |
| Piping a long line live (stroke cost avg) | 1.7 / 1.5 ms | 1.7 / 1.7 ms | 1.5 / 1.7 ms |

So the finish and dust shading cost nothing measurable, even with all the
cake dusted (the dust lookup is skipped on tiers without dust). Live
piping of flower tips got about 3x cheaper (pending stamps are reused).
Draw calls went from ~360 to ~550, all of it the interface (bigger palette
panel, paged shelves): with `--hide_ui=true` the decorated cake is 117 draw
calls. At start-up the thumbnail stage renders 81 pictures over roughly two
seconds.

### End of milestone C (full bakery set)

| Case | Result |
| --- | --- |
| Empty cake | ~176 fps, GPU 5.1 ms |
| Overloaded 3-tier cake: 375 strokes, 373k frosting vertices, spinning | **149 fps avg, 129 fps 1% low**, no hitches, GPU 6.1 ms, CPU render 0.7 ms, scripts 0.3 ms |
| Piping a very long line live on that cake | stroke cost 1.5 ms avg per frame, scene 153 fps |
| Releasing that long line | 1.7 ms |
| Undo / redo of it | 0.2 ms / 1.7 ms |

At a tiny resolution (so the GPU barely works) the whole frame costs only
~2 ms of CPU, so the game is GPU-bound. What the set costs, measured with
`--scenario=set_sweep` (each part switched off on its own):

- Shading the room itself (walls, counter, backsplash) instead of a flat
  background: ~1 ms. That is the price of having a room.
- SSAO ~0.8–1.0 ms, depth of field ~0.6 ms, glow ~0.3–0.4 ms, the reflection
  probe ~0.2 ms, the window glow light ~0.2 ms, SMAA ~0.2 ms.
- Fog, colour adjustment, dust motes, vignette, curtains, window view: ~0.

What changed in C's performance pass:

- The "scripts" number in the benchmark was misleading: Godot's
  `TIME_PROCESS` monitor is the worst frame of the last second, not a
  per-frame value. The benchmark now times every node's `_process` itself
  (two probe nodes, first and last), counts hitches, skips its own warm-up
  frame, and no longer prints inside timed sections (console printing on
  Windows took ~28 ms and showed up as a fake "release" cost).
- The herb pot's 12 leaves were default spheres: 50,000 triangles. Now a
  low-poly basil (~700). The whole set went from 72k to 23k triangles.
- Static props are merged per group (window frame, shelf, each prop) into one
  mesh per material (`StaticBatcher`): about 45 fewer draw calls. Merging the
  whole set into one mesh was worse (nothing could be culled any more).
- The reflection probe only influences the space around the cake (it still
  captures the whole room).
- Idle interface widgets (buttons, swatches, tip cards, turntable ring) no
  longer redraw or tick every frame.

For weaker or throttling laptops the next step is a graphics quality option
(SSAO, depth of field, glow, render scale), planned with the settings in G.

### End of milestone A (before the set; grey background)

| Case | Result |
| --- | --- |
| Empty cake | ~160 fps, GPU 3.9 ms |
| Overloaded 3-tier cake, spinning | 112 fps avg, 94 fps 1% low, GPU 7.0 ms, 74 draw calls |
| Piping a very long line live on that cake | stroke cost 2.0 ms avg / 4.7 ms worst per frame, scene 104 fps |

Before milestone A the same cake ran at 30 fps (GPU 27 ms), and releasing
a long stroke cost ~39 ms. What changed then:

- Rings are only placed where the line bends or changes thickness (2.5x fewer
  vertices, no visible difference).
- The most expensive render settings were measured one by one and dialled
  down where the look did not suffer (soft shadow filter, sun disc size,
  bokeh quality, MSAA 4x -> 2x): empty-scene GPU time went from 18 ms to 4 ms.
- The live stroke's meshes are handed to the batch on release instead of
  being rebuilt; collision is built in small slices over a few frames.

## Known issues

- A wide tier of one shape on a smaller tier of another can stick out over it
  (a round tier over the notch of a heart); nothing warns about it.
- Ribbon bows sparkle
  along their edges; peonies sink under piped rims.

- The sounds were tuned by measuring them (level, length, smooth endings,
  seamless loops), not by ear: they need a listening pass on real speakers
  and headphones. All recipes are in `Synth`, easy to adjust.
- Sounds are ready about 0.75 s after launch (they are built on a worker
  thread); anything done in that first moment is silent, but the fade-in
  usually covers it.
- The seaside ambience is a 10.5 s loop of two waves; a longer or
  varied loop (or occasional gulls) would hide the repetition better.
- Very dark glitter colours are stored a little coarsely (8 bits).
- Fondant letters and plaque words use a system font (Segoe UI); letters
  have crisp, unbevelled edges. A bundled cosy font would look better (G).
- The colour panel and paged shelves add about 190 interface draw calls
  (no measurable frame cost); swatches could be drawn into one texture in G.
- Ribbons are drawn on top of piping on the side (they do not tuck under
  borders) and only wrap round tiers, not the stand.
- Ribbons and pieces placed *before* thick frosting is laid over them can be
  partly covered by it. Ribbons put on afterwards still wrap the bare tier, so
  very thick dabs may poke through them.
- Piping and decorations keep their place when the frosting under them is
  textured or smoothed; the blade passes under them.
- A painted tier adds up to about 800 kB to a saved cake.
- Putting down about 2,000 pieces at once pauses for half a second.
- (Solved) A picture with the cake missing: one very long frame made the
  camera's spring fly apart. The camera and the buttons now take small steps.
- With four other game windows open (video memory 5.8 of 6.1 GB) scripted runs
  sometimes ended right after loading, without a message. Every part passed
  when it was run again.
- The input test as a whole takes minutes on a busy computer; run its parts.
- Petal clicks are still plain little petals.
- Start-up: the fade-in covers shader warm-up for the main materials; a
  material seen for the first time later can still hitch once.
- Clicks with the petal and ruffle tips lean one way or the other depending
  on drag direction (like a real slanted tip); possibly worth an "always
  thin edge up" option.
- The topper sign's words come from a system font (Segoe UI); a bundled
  cosy font would look better (G).
- On battery the speed checks in `stroke_builder_tests` and `technique_tests`
  can fail although nothing changed (1 ms becomes 5 ms after a second of
  work, on old versions too). Run them on mains power.
- On battery the laptop throttles to about half speed (heavy cake ~90 fps
  instead of ~150). Compare benchmark numbers only side by side.
- While the laptop ran at 17 to 40 fps on an almost empty battery, the input
  test's ribbon click failed several times ("a click on the side wraps a
  ribbon"), and once the paint on screen differed from the saved paint after
  many undos in one frame. Neither came back in later runs, also not with
  slowed frames (`--frame-delay 50`), and the cause was not found. The test
  now prints what differs in the paint.
- The first opening of the gallery in a session has two ~100 ms frames.
- Photo frame captions use system fonts (Segoe Print, Ink Free).

## Ideas for later

- Pressure-sensitive pen tablet support (pressure straight into stroke pressure).
- A "steady hand" slider for players who want extra smoothing.

## Milestone log

- **Round 5, checkpoint B: menu, Story mode and baking.** See
  `docs/STORY_NOTES.md`. For Sandbox only the way in is new (the main menu).
  The tag `before-round-5` (local) marks the version before.

- **Mixing and baking rebuilt (28 December 2026).** Butter, eggs, three mixers, the
  bakery oven, kitchen upgrades: all in `docs/STORY_NOTES.md`. The local tag
  `before-baking-rebuild` marks the version before.
- **The lived-in kitchen (29 December 2026).** One counter arranged by hand, eggs
  that are flicked open, flour that is levelled, detailed mixers, paper hints:
  see "Baking" in `docs/STORY_NOTES.md`. Tag before it: `before-lived-in-kitchen`.

- **Audit fixes (28 December 2026, see `docs/AUDIT.md`).** Gallery pictures keep up,
  the first cake comes back, a start screen, starting colours for macarons,
  meringues, donuts and candles (`DecorationDefinition.starting_color`, kept until a
  colour is picked with Decorations in hand; "Own colours" brings them back), and
  a view that stays above the shelf (`OrbitCamera.lift`; the shelf also slides
  away when a stroke comes near).
- **Cake flavours.** "Cake flavour" on the Tiers shelf changes the cake under the
  frosting (`TierTool.set_flavour`, `TierCommands.FlavourTier`). It shows on
  semi-naked tiers, and dark cakes get a thinner veil so they do not turn grey.
  Recipes and baking: `STORY_NOTES.md`, "Flavours".
- **Audit round 4: easier to learn.** A simple piping shelf of 35 ready-made
  looks, favourites and last used for piping and decorations, and a gentle walk
  through a first cake. New `look_tests`, the `looks` input test and the `round4`
  picture run.
- **Light audit.** The top of pale cakes no longer bleaches out, no window shadow
  across the cake, neutral shade, brown ganache, a room the cake stands out from.
- **Audit round 3: shapes, coats and stands.** Heart and square tiers that every
  tool follows, five new coats, six cake stands, coat colours that match their
  swatches, lighter versions of small pieces. See "Shapes, coats and stands".
- **Audit round 1: light and colour.** New tone curve, sun and fill, so white
  icing is white and colours are clearer; the hard shadow line across the cake
  is gone. Metals and glaze reflect a painted room (`reflected_room.gdshader`,
  on its own layer so cameras skip it). Clean glossy ganache, softer
  buttercream, a semi-naked coat of real sponge layers, a new piped rose
  (`RoseStamp`). The tag `before-light-and-building` is the version before.
- **Audit round 2: building.** Stacking, leaning, eight clusters, and piping
  that can be changed afterwards (see "Building upwards"). New
  `building_tests`, the `building` input test and `stack_bench`.

- **Checkpoint A feedback: chocolate, treats, edible glitter.** Chocolate and
  treats remodelled, each part with its own surface (`SweetSkin`,
  `sweets.gdshader`; what was wrong is in `docs/models/README.md`). The earlier
  sunflower is back. Lustre dust became edible glitter: four kinds, flakes that
  show at any distance and flash, star glints (`SparkleField`), new shelf. Old
  cakes with lustre load with fine glitter. The photo step of the `keeping`
  input test waited 300 frames, too short on a fast card: it now waits by the
  clock.

- **Checkpoint A feedback: flowers, citrus and strawberries.** All nine flowers
  remodelled, eight new edible ones, and a new tab of eleven icing flowers
  (`PetalShape`, `FreshFlowerBuilder`, `IcingFlowerBuilder`; what was wrong is
  in `docs/models/README.md`). Old ids, so old cakes just look better.
  `RoseBuilder` is only still used for the tulips in the kitchen jug. Shelf
  pictures are now built one at a time, the open tab first, instead of all at
  start-up. Speed, side by side on a busy, slow graphics card (three game
  windows open): fruit cake 49.5 ms GPU at 610k triangles, flower cake 48.4 ms
  at 735k. The absolute numbers say nothing about the target; a clean run on a
  free, cool machine is still to do. In that state the "fast to pipe" timing
  tests also fail, on the version before as well (same numbers).

- **Checkpoint A feedback: fruit.** All twelve fruit remodelled
  (`strawberry.gdshader`, `fruit.gdshader` and their builders); what was wrong
  and why is in `docs/models/README.md`. `flesh_cells()` draws juice sacs,
  pulp, seeds and oil glands. Never give fruit a clear coat: in Godot it ignores
  the bumps. Ids, sizes and placement are the same, so old cakes just look
  better. The tag `before-fruit-remodel` marks the version before.

- **Checkpoint A feedback: piping.** Swags, waves and repeats for every tip and
  technique, seven new techniques, fabric-like ruffles, deeper ridges. The tag
  `before-piping-overhaul` marks the version before.

- **Checkpoint A feedback: the spatula and ambient occlusion.** Frosting from
  the spatula has real thickness, blending smears and folds in streaks and takes
  many passes, combs cut deeper. Occlusion in three parts: worked out exactly
  where tiers and plate meet (`closed_in` in the coat's shader and
  `contact_shade.gdshader`), warm shade in the frosting's own folds, and
  smaller, crisper SSAO for contact between pieces. The tag
  `before-spatula-rework` marks the version before. The input test now
  ignores the real mouse and keyboard, so the computer can be used meanwhile.

- **6. Keeping, sharing, polish.** Versioned saves with backup and autosave,
  the gallery (name, copy, throw away), photo mode with frames, looks and
  light, one settings panel, soft opening and closing of every panel, layouts
  that fit other window shapes. Fixed on the way: a closing question
  swallowed the next key or click, and a press on the cake trusted where the
  pointer was a frame ago.

- **5. The spatula.** Palette-knife dabs and strokes, blending (ombre),
  four combed textures and smoothing, over top, edge and sides, with size
  and strength, new shelf, icons, knife and comb. Painted on the graphics
  card in colour and height layers, saved with the cake, undoable. Speed
  measuring and tuning are left for later on purpose.

- **4. Arranging decorations.** Pick up, move, turn, resize, recolour, copy
  and remove placed pieces, alone or in groups, each one undo step. Placing:
  the waiting piece is lit and shows the exact turn and size that will land,
  single pieces can slide before release, decorations have a size slider,
  and size keys no longer change the piping tip by mistake. The camera aims
  a little lower so the shelf hides less of the cake.

- **3. Techniques.** 23 techniques, 18 tips on the shelf (two new: Jumbo Star
  and Jumbo Round), adjustable spacing, guided piping and one-click full
  rings, up to three colours in the bag, a technique row on the shelf.

- **2 (batch 2). Every remaining model, and the room.** Fruit with cut
  faces drawn per pixel (`fruit.gdshader`), roses, peonies and tulips built
  from rings of real petals (`RoseBuilder` styles), pillowed fondant,
  rounder figures, better treats, ribbons and toppers, with variants by
  seed. Room: sprinkle jar, jug of tulips, bowl, plates, jars, shelf, cloth
  folds, tiles, window view, cake stand. Pale frosting keeps a little
  warmth in the shade. Same ids and sizes, so saves and undo are untouched.
  Shared helpers are in `DecorationBuilder`: `add_surface`, `add_petal`,
  `pillow`, `scalloped`. The decorated cake went from 522,000 to 854,000
  triangles.

- **2 (batch 1). Piping, drip, sprinkles, candle; brighter light.** Fuller
  star tips with soft pulled ends, plump tucked shells, ruffles with real
  folds, cupped petals, veined rippled leaves, round-bodied tulips, a
  basketweave and a serrated weave you can tell apart. New tip settings:
  `wobble` (natural swell), `wave_variety` (uneven folds). Clicks with
  frilly tips ripple too. The drip is now a sheet per drip that melts into
  the pool. Medium tip sizes are a little bigger; saved strokes keep theirs.

- **2 (part one). Model overhaul proof.** Cake tier (plump edge, foot,
  scraper marks), strawberry (`StrawberryBuilder`, four shapes, sunken
  seeds, leafy cap) and piping bag (pleated bag, coupler, cut steel tip
  that matches the tip in use, leans clear of the cake). Pale outlines on
  food removed. Every model photographed and rated.
- **1. Stable and smooth.** Fast strokes follow the hand; long strokes no
  longer freeze on release; E looks straight down. New input tests.

- **F. Juice and audio.** Every sound made in code (`Synth`): piping
  squeeze, squish and plip, sprinkle ticks, tocks and pats for placed
  pieces, ganache glug, ribbon swish, coat swoosh, scraper rasp and silky
  chime, dust brushing and glints, tier thunk, undo/redo whooshes, tool
  toks, button taps, turntable rumble and seaside waves. `AudioManager`
  (worker-thread synthesis, polyphonic one-shots, gliding loops, Effects
  and Ambience buses) and a sound panel with saved volumes (`Settings`).
  Juice: decorations pop in, sugar puffs and star glints, dust glitter,
  camera nudge on a tier landing, a launch fade-in with shader warm-up.
  Audio tests (levels, endings, seamless loops, settings, the manager, the
  pop), a steadier tip-speed test, input-test steps for the sound panel,
  an fx scenario.
- **E2. More content and shimmer.** Eleven new tips (Writing, French Star,
  Rosette Swirl, Twisted Rope, Bead Border, Lace Scallop, Russian Flower,
  Tulip, Chrysanthemum, Triple Line, Serrated Weave) with new profiles and
  stamps, tips with several openings, square-ended click bars, and a
  two-tone bag. 42 new decorations (fruit, fondant shapes, letters, bows,
  plaques and figures, flowers, sprinkle medleys, chocolate shards,
  treats, ribbons and sugar lace, bunting) with new builders, mixed-shape
  variants, BAND placement and a lace shader. 40 frosting colours, a
  metallic palette that gives pieces a shiny finish, colour mixes, a
  tabbed colour panel with a custom picker. Lustre dust: a per-tier dust
  mask, a dust brush tool (L) and a shared shimmer shader. Paged shelves.
  New tests (shimmer, palettes, mixes, letters, ribbons, two-tone, triple
  line, serrated bars), input-test steps, and gallery, shimmer and weave
  scenarios. Benchmarks side by side: no measurable cost.
- **E. Decorations.** Eighteen decorations as data in seven shelf tabs:
  sprinkles, confetti, nonpareils, sugar pearls, gold and silver dragées,
  ganache drip, chocolate curls, fondant heart / star / blossom, daisy,
  rose, raspberry, blueberry, cherry, lit candles and a topper sign with
  your own words. `DecorationDefinition` + builders, `DecorationLayer`
  (MultiMesh per kind, flames and a candle light per tier),
  `DecorationTool` (click, string, spray, rim drag; ghost preview; one undo
  step per press), a tabbed shelf with 3D cards (`ThumbnailRenderer`, now
  shared with the tips). Decoration tests, input test steps, showcase and
  benchmark scenarios. The per-tip speed test now compares with the round
  tip so it does not fail on battery.
- **D. The ten tips.** Closed star, shell, drop flower, leaf, petal, ruffle,
  basketweave and grass join round and open star, all as data. New
  `LeafProfile`, `PetalProfile` (with a frill for ruffles), `RibbonProfile`,
  and `ShellStamp`, `DropFlowerStamp`, `GrassStamp`. Clicks with leaf, petal
  and basketweave make a small leaf, petal or bar pointing the way the bag
  is held; that direction is now saved with the stroke, so rebuilds match.
  Stamps are gathered into large pieces with light dome collision. 3D tip
  thumbnails tinted with the current colour. Content tests, a per-tip speed
  test and a tip sampler scenario.
- **C. Lighting and set.** Seaside bakery set built in code, new light rig,
  reflection probe, haze, dust motes, vignette, stronger depth of field,
  camera orbit limits. Performance pass (see Performance). Art pass: the
  cake now shades across its face with a soft sheen band (fill light swung
  to the side with more specular, less flat ambient, AgX contrast up, less
  subsurface and rim), no more bright fringe on white piping (higher bloom
  threshold, frosting ripples fade out at the silhouette, SMAA on top of 2x
  MSAA), a soft periwinkle sky and calm blue sea with big clouds and a hazy
  horizon, sheer café curtains tied back with a ribbon, a low-poly basil
  plant instead of the "cactus", marble with flowing veins instead of
  contour rings, a filled piping bag, and a wall behind the camera so the
  steel nozzle and glossy surfaces reflect a room instead of black.
- **B. Turntable and tiers.** Tier tool with data-driven width/height presets,
  add/remove/resize with undo (piping follows the surface), frosting coat
  tool with a spreading-coat animation, semi-naked sponge look, smoothing
  scraper, on-screen turntable ring, new cozy interface layout (tool rail,
  shelves, palette, top bar, help card, clear-all confirm), command tests.
- **A. Version check and piping core.** 4.7.2 check. New data model,
  command-based undo/redo, incremental stroke builder, merged stroke batches,
  turntable-proof picking, piping bag and cursor preview, dev runner for
  screenshots, benchmarks and input tests.
