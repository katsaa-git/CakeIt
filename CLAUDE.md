# CakeIt: how to work on this project

A cozy, cute 3D cake-decorating game for Steam (Windows, mouse first), made by two
people. Godot 4.7.2, typed GDScript. Read `docs/STORY_NOTES.md` (menu, Story,
baking, flavours, what is done and what is next) and `docs/DECORATING_NOTES.md`
before changing anything.

## The user

- Not a programmer. Report in plain sentences: what changed, what to playtest,
  what you are unsure about. Use they/them.
- Make technical decisions yourself. Ask about creative direction, spending
  money, or anything hard to undo. Push back on bad ideas.
- They playtest the working folder itself: never leave it broken. They often have
  Godot open; never close programs you did not start.

## What the game must be

- 15 to 30 minute sessions. No visible timers, fail states, angry customers,
  energy systems or forced grinding. Customers are satisfied or delighted.
- Decorating is the main thing; baking is a short, tactile warm-up (planned: 60 to
  90 seconds). Each step is one satisfying mouse action with one short hint that
  fades, movement, sound and a small happy finish. It works at any mouse speed.
- Look: soft, semi-realistic vintage bakery, warm light, a real and slightly
  cluttered kitchen. Avoid progress bars, percentages, scores, "Perfect!"
  pop-ups, sparkles, glows, pastel pink gradients, rounded white cards, emoji
  and default fonts in the baking part.
- Everything original or properly licensed; everything so far is generated in
  code. Outside assets go into `docs/CREDITS.md`. Ask before downloading assets
  or using AI art. Cake Studio and Dressmaker are inspiration only: never copy.
- Cut features, not polish. Steady 60+ pictures a second on an ordinary PC.
- Both modes share one set of decorating tools: never make a second copy.
  Sandbox has every flavour and skips the baking. Do not break saves or undo.
- Content is data (`.tres`), so that adding a cake or order needs little code.

## Routine

1. Look at real screenshots like an art director, not only at test results.
2. Run all tests, check the speed, update the notes in `docs/`.
3. Commit; the game must run at every commit. Before a rebuild, set a Git tag.
4. Report, then wait for the user.

Pushing needs the user's OK. `main` on GitHub is round 4; the Story and all the
baking are on `round-5-checkpoint-b`. Do not merge into `main` before they say so.

## Checking

From Git Bash; Godot is expected next to this folder (or set `GODOT`). Pictures and
logs go to `%TEMP%/cakeit_checks` (or set `OUT`).

| Script | Does |
| --- | --- |
| `tools/check.sh` | imports, prints script errors (nothing = fine) |
| `tools/tests.sh` | all tests without a window, about 30 s |
| `tools/mouse_tests.sh` | all tests with the real mouse, about 4 min |
| `tools/story.sh "2\|special\|--recipe=carrot --only=true"` | plays the Story from a step, with pictures (`slot\|step\|more`) |
| `tools/resume.sh`, `tools/mixers.sh spoon hand_mixer` | leave and continue; the mixers |
| `tools/two_columns.sh out.jpg a.png b.png` | pictures side by side |
| `--script tools/view.gd -- market out.png` | looks at models |

- Any argument after `--` makes a developer run that never touches the player's
  cakes, settings or Story. Always use one.
- At most two games at once, in different slots, and none while the user is
  playing: a busy laptop gives false failures and slow numbers.
- "Leaked RID" at exit and `ERR_PARSE_ERROR` in part 3 of the tests are normal.

## Open

- **Waiting for the user's playtest** of all eight cakes. After it: paper look for
  the letter and payment cards.
- Still to measure on a quiet computer: the speed of the pour step.
- Baking takes longer than planned, marble most of all.
- To come from the user: style stats for the recipes, the characters-and-orders
  document (all Story words are placeholders until then), and whether the
  suggested seasons are right.
- Later: checkpoint C (two more orders, quick bake), a shop for the mixers.
- Not decided, do not act on: music, a bundled font, export templates.
