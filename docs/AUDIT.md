# Audit of the cake game

28 December 2026. Tested on the current version (`ab8eb32`, "Round 4").

**How it was tested.** I played a separate copy of the game with its own save folder, using simulated mouse and keyboard input, and backed up your cakes first. I read the notes only after the first impressions and the review were done.

**What limits these results**

- **I can't hear or feel the game.** Those questions are in section 7.
- **Your own copy of the game was open throughout**, keeping the graphics card almost fully busy. Loading times and frame rates here are therefore worse than they would normally be.
- **The screenshots are in a temporary folder** that Windows may clear: `C:\Users\celia\AppData\Local\Temp\claude\s\732359833917\scratchpad\shots`. Names like `re_gallery.png` below refer to files there. Every finding also has steps or a code location, so it can be repeated without them.

**Labels.** *Confirmed* means I saw or measured it. *Suspected* means I have a reason to believe it but no proof. *Planned*, *New* and *Conflicts with a decision* compare it with `docs/DECORATING_NOTES.md` ("the notes").

## 1. Overall verdict

The decorating is very good: piping, frosting and most decorations already feel like a finished, cosy game. The weak part is everything around it. The game opens on a blank screen, doesn't bring back a player's very first cake, and shows outdated pictures in My cakes, so people can think their work is lost. None of the top problems needs a redesign, and most are small fixes. Fix those before adding new content.

## 2. First impressions (untouched)

*Written after about ten minutes of play and before reading any code or notes. Not edited afterwards. I played with simulated mouse input, screenshots and no sound.*

**What I felt, in order**

1. **A blank cream screen for about 14 seconds.** No logo, no spinner, no words. The first time, I thought the game had failed to start. My clicks were being accepted behind it, too.
2. **Then a really lovely first picture.** A plain cake on a scalloped stand, tiles, a striped cloth, a jar of sprinkles. It looked like a finished, cosy game straight away.
3. **The little guide card was excellent.** Six short steps, friendly wording, and the button I needed glowed. When I wandered off to another tool, it calmly told me how to get back.
4. **Frosting the cake was a treat.** The colour spreads over the cake from where you click.
5. **Piping was the star.** The shells look like real buttercream, and the bag follows the edge for you. "Full ring" was the best moment of the session.
6. **The shelf at the bottom got in the way.** The guide asked me to pipe along the bottom of the cake just after I had tilted the view, and the shelf was covering that part.
7. **Twice, a click on a tool button did nothing** and I had to click again.
8. **Many decoration pictures are grey.** The macaron, donut, meringue and candle look like unpainted plaster, not treats. I placed a macaron and got a white blob. The fruit, by contrast, looks delicious.
9. **The colour panel changed by itself.** After I visited Glitter, it stayed on "Metallic" for decorations, leaving a mostly empty panel with nothing shown as selected.
10. **Taking a photo was a great ending.** The photo is beautiful, and "Your very first cake!" is a warm finish.
11. **My cakes disappointed me.** The picture of my finished cake was a plain pink cake with no borders, fruit or candle. I briefly thought my work was lost.
12. **Starting the game again gave me a blank cake**, not the one I had been making. I had to know to look in the top-left corner.
13. **Adding a second tier made my candle, raspberries and sprinkles vanish** without a word.
14. **The help page is a wall of keyboard shortcuts.** Useful as a reference, but not something a relaxed mouse player wants to read.
15. **The first spatula stroke looked like a sticker**: a flat pale rectangle with a hard edge, not smeared frosting.
16. **Glitter seemed to do nothing** at first. I was brushing pale glitter over pale frosting.

**Overall first feeling:** I wanted to make another cake. The decorating is far more polished than the parts around it: starting up, coming back, and finding my work again.

## 3. What works well and should be protected

- **Piping.** The shells look like real buttercream, the bag follows the edge, and Full ring is the best moment in the game.
- **Frosting.** The colour spreads from where you click. Ombré, fondant, marble, mirror glaze and velvet all look clearly different.
- **The models.** Fruit, flowers, chocolate and sweets look excellent once they have colour.
- **The first-cake guide.** It is short and friendly, and it copes when you wander off.
- **Photo mode.** It makes a lovely ending.
- **The room and the wording.** Both are warm and consistent.
- **Undo and saving.** Undoing everything, redoing everything and reloading gave back identical cakes. Saves keep a backup, and I never lost a cake.
- **Large cakes.** Your 14,689-piece cake opened in 1.8 seconds.
- **The code.** It is cleanly organised, and new content is added as data files. 5,236 of 5,237 automatic checks passed; the exception is in section 6.

## 4. Top 10 improvements

Ranked by how much a player would notice. I rechecked all ten before writing this.

### 1. My cakes shows outdated pictures

- **Problem:** The picture is usually from an early stage of the cake. In the recheck, a blue cake was shown as pink. Your own big snowman and strawberry cake is shown as a plain chocolate-drip cake.
- **Why it matters:** It looks as if hours of work are gone. It also spoils the pleasure of a collection.
- **Suggested fix:** Take a new picture whenever the cake has changed since the last one, both when My cakes opens and when the game closes. Refresh your existing cakes the next time each is opened.
- **Effort:** Small
- **Evidence:** Confirmed. Change a cake, wait about 4 seconds for the autosave, then open My cakes. `scripts/core/main.gd:243-247` skips the picture if the cake is already saved, and `scripts/save/cake_store.gd:85` only takes one if there is none. Screenshots: `re_gallery.png` (pink) and `re_deco.png` (the same cake, blue).
- **Notes:** New. The code's own comment promises "a fresh picture".

### 2. The game starts with a long blank screen

- **Problem:** A plain cream screen with no logo, words or movement. Seven launches took 13 to 22 seconds before the cake appeared.
- **Why it matters:** It is the first thing every player sees, and it looks like a crash.
- **Suggested fix:** Show the game's name and a small animation straight away. Then shorten the wait: the cover stayed up for about 3 to 4 seconds after the game was already drawing.
- **Effort:** Small for the name and animation, medium for the speed
- **Evidence:** Confirmed, but the length is inflated because your own game was open. With graphics switched off, the same start took 4.3 seconds, so a normal launch is probably somewhere between. `scripts/fx/fade_in.gd` draws only a coloured rectangle. Screenshot: `p1_01_launch.png`.
- **Notes:** Conflicts with a decision. The notes describe a deliberate "short cream fade-in" of 4 seconds at most. That limit starts only once the game is running, so the player waits much longer.

### 3. A new player's first cake doesn't come back

- **Problem:** After making the very first cake and closing the game, the next launch shows a blank cake. Later cakes return properly.
- **Why it matters:** It happens to every new player, on their second visit. The cake is safe in My cakes, but they have to know to look there.
- **Suggested fix:** Remember the cake when it is first saved, not only when one is opened or started from My cakes.
- **Effort:** Small
- **Evidence:** Confirmed. Start with an empty save folder, decorate, close, reopen. `scripts/core/main.gd:182-184` remembers a cake only when it is "opened", and `scripts/save/cake_store.gd:48` starts the first one without that step.
- **Notes:** New. The notes say the last cake returns at launch, so this is a bug.

### 4. Treats look like grey plaster until you choose a colour

- **Problem:** Decoration pictures take on the current colour, which starts as cream. Macarons, donuts, meringues and candles look unpainted on the shelf and pale on the cake.
- **Why it matters:** Your lovely models are hidden behind dull pictures, so players may never try them.
- **Suggested fix:** Give each treat its own appetising starting colour, such as a pink macaron. Use the player's colour only after they choose one.
- **Effort:** Medium
- **Evidence:** Confirmed. Open Decorations, then Treats, on a new cake. `scripts/ui/tip_card.gd:84` decides which pictures are tinted. Screenshots: `p1_53.png`, `re_placed.png`.
- **Notes:** Conflicts with a decision. Tinting pictures with the current colour is deliberate, and it helps with frosting. It works against ready-made treats.

### 5. The bottom shelf covers the part you are decorating

- **Problem:** When you zoom in, tilt the view or build three tiers, the shelf hides the lower front of the cake. The guide asks for a border in exactly that place.
- **Why it matters:** It gets in the way of the best part of the game.
- **Suggested fix:** Raise the cake in the view so it sits above the shelf, or let the shelf slide down while the mouse is held on the cake.
- **Effort:** Medium
- **Evidence:** Confirmed. Zoom in with Decorations open. Screenshots: `re_deco.png`, `p2_01.png`.
- **Notes:** New. The notes handle this for the resize knob, but not for the cake.

### 6. The words are small and pale, and enlarging them causes an overlap

- **Problem:** Tool names are drawn at 9 to 13 pixels on a 1080p screen, and smaller in smaller windows. The largest interface setting is only 120%, and at that size the Decorations shelf covers the Tiers button.
- **Why it matters:** Small, faint text is tiring in a relaxing game. The players who need larger text are the ones who meet the overlap.
- **Suggested fix:** Darken the pale text and make 13 pixels the smallest size. Let the interface go to about 150%, and make the tool bar move clear of the shelf.
- **Effort:** Medium
- **Evidence:** Confirmed. Contrast of the pale text is 3.9 to 1, and the usual minimum is 4.5 to 1. Sizes: `scripts/ui/icon_button.gd:79-91`. Limit: `scripts/core/settings.gd:8`. Screenshots: `ui_1280x720_ui120.png`, `ui_1600x900_ui120.png`.
- **Notes:** New. The notes include a layout check at 120%, but don't mention the overlap.

### 7. Adding a tier hides your toppings without a word

- **Problem:** The new tier lands on top of whatever was there. Candles, fruit and sprinkles disappear from view.
- **Why it matters:** It feels like the game destroyed your work. Undo brings everything back, but a player may not think of it.
- **Suggested fix:** Lift the toppings onto the new tier. A simpler version is a message: "Your toppings are under the new tier. Undo brings them back."
- **Effort:** Small for the message, medium for moving the toppings
- **Evidence:** Confirmed. Put a candle and two macarons on top, then choose Tiers and Add on top. `scripts/tools/tier_tool.gd:98` has no check for this. Screenshots: `re_placed.png` before, `re_tier.png` after.
- **Notes:** New.

### 8. The graphics card works flat out, even in the background

- **Problem:** The card was 99% busy with only your own game window open, untouched. There is no quality setting and no frame limit.
- **Why it matters:** Laptops will be hot, loud and short on battery during a calm game. Weaker computers have no way to make it run better.
- **Suggested fix:** Limit the game to 60 frames per second, slow it down when it is in the background, and add Low, Medium and High quality.
- **Effort:** Small for the limit, medium for the quality setting
- **Evidence:** Confirmed: 99% busy and about 30 watts, measured with my copy closed. No limit is set in `project.godot` or in the game's own code.
- **Notes:** The quality setting is planned. The frame limit and the background slowdown are new.

### 9. The colour panel gets stuck on Metallic

- **Problem:** Visiting Glitter switches the panel to Metallic. It stays there when you go to another tool, with no colour shown as selected.
- **Why it matters:** The normal colours seem to have vanished.
- **Suggested fix:** Go back to the previous tab when leaving Glitter.
- **Effort:** Small
- **Evidence:** Confirmed. Choose Glitter, then Decorations. `scripts/ui/palette_panel.gd:211-218`. Screenshot: `re_deco.png`.
- **Notes:** Starting Glitter on Metallic is deliberate and sensible. Not switching back is new.

### 10. The help page is a wall of keyboard shortcuts

- **Problem:** Sixteen rows, mostly keys, in a game played mainly with the mouse.
- **Why it matters:** Someone who opens Help is already stuck, and this makes the game look complicated.
- **Suggested fix:** Start with five or six mouse actions with small pictures. Put the shortcuts on a second page.
- **Effort:** Small
- **Evidence:** Confirmed. Press H. Built in `scripts/ui/hud.gd:398`. Screenshot: `ui_help.png`.
- **Notes:** New.

## 5. Bugs, by severity

Nothing I found loses or damages a cake.

**High**

- Outdated pictures in My cakes (number 1). Confirmed. New.
- The first cake doesn't return (number 3). Confirmed. New.

**Medium**

- The shelf covers the Tiers button at 120% size (number 6). Confirmed. New.
- The colour panel stays on Metallic (number 9). Confirmed. New.
- The game closed by itself, twice, during or just after loading, with no message. **Suspected.** One of those may have been the window being closed by hand, and it did not happen in later launches. The notes describe something similar when several copies are open.

**Low**

- The first guide step can be completed by clicks made behind the blank start screen, although the code means to block them. Confirmed once.
- If the game drops below about 12 frames per second, the piping bag can stretch wildly for a few seconds. Confirmed by forcing a very slow speed. `scripts/piping/piping_bag.gd:130-133`. The notes record the same fault as solved for the camera and buttons, but the bag was missed.
- Holding A or D while switching to another window may leave the cake spinning. **Suspected**, from a simulated switch. `scripts/tools/tool_controller.gd:283`.

## 6. Smaller issues

- **New gallery pictures** can show the cake small and low, with a lot of window and wall. Confirmed. New.
- **The first spatula stroke** looks like a hard-edged strip until you blend it. Confirmed. New.
- **Pale glitter on pale frosting** is almost invisible. Confirmed. New.
- **Very heavily piped cakes** open slowly: 25 full rings and 6,000 sprinkles took 7 seconds. Confirmed, on a busy computer. New.
- **Keyboard users** can't see which button is selected (`scripts/ui/ui_theme.gd:55`). Confirmed. New.
- **There is no music.** Confirmed, and not mentioned in the notes' open items.
- **The name differs:** the window says "CakeGame" and the photo folder says "Cake It". The README calls it a working title. Settle it before Steam.
- **Not ready for Steam yet:** there are no export settings and no support for translation. Release is planned as milestone 8. Translation is new, and gets harder the longer it waits.
- **One automatic check** (`test_pieces_from_nowhere` in the save tests) fails when the tests are split into four parts, and passes when the save tests run alone. The test is at fault, not the game. New.
- **The developer tool file** `scripts/dev/dev_runner.gd` is the largest in the project, at 4,180 lines. It does no harm now, but should be left out of the released game.

I didn't review story or baking. Their folders are still empty, so there is nothing to judge yet.

## 7. What to playtest yourself

Close every other copy of the game first.

1. **Start-up:** How many seconds pass before you see the cake?
2. **Clicks:** Does a tool button ever ignore your first click? It seemed to happen three times early on, then never in more than 50 later clicks, so it may have been my test tool.
3. **Piping:** Does the frosting feel as if it comes out exactly when you press?
4. **Spatula:** Does your first stroke feel like spreading frosting, or like placing a sticker?
5. **Sound:** After 20 minutes, does any sound annoy you?
6. **Waves:** Can you hear the sea sound repeating? The notes suspect it too.
7. **Silence:** Do you miss music?
8. **Contact:** Do candles and macarons look as if they sit on the cake, or float slightly above it?
9. **Heat:** Does your laptop fan get loud within ten minutes?
10. **A new player:** Can someone who has never seen the game find their first cake again the next day?

## 8. What to do when

**Fix now** (mostly small)

- Gallery pictures (1)
- The first cake returning (3)
- A name and animation on the start screen (2)
- The colour panel (9)
- A message when a tier covers toppings (7)
- A frame limit and background slowdown (8)

**Fix before the demo**

- Starting colours for treats (4)
- The shelf covering the cake (5)
- Text size and the 120% overlap (6)
- A simpler help page (10)
- A faster start (2) and the quality setting (8)

**Can wait**

- The piping bag at very low speed
- Slow opening of extremely full cakes
- Music, translation, visible keyboard selection and export settings, though all should be decided before Steam

**Leave alone**

- Piping, frosting, the decoration models, the room, photo mode, the first-cake guide, and undo and saving. Change these only to fix a specific fault.
