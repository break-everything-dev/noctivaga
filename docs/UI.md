# Interface

For whoever draws, extends or translates the interface. The words are in `data/text/ui.json`, the options in `data/settings.json`, the code in `src/ui`.

## 1. The idea

The interface is something the last city would have made: engraved grey metal, instrument dials, fine rules, and one ember of light. In the light theme it is a page from the city's Records, drawn in ink and marked in red.

Four decisions carry everything else. Keep them.

1. **There is one ember, and it is where you are.** It stands beside whatever is chosen, travels there when the choice changes, walks along the road from chapter to chapter, runs along the Word while the player taps it, and stands ahead when he asks for the way. Never use it as decoration and never show two in one menu. (On the title there are two lights: his, and the one in the Tower.)
2. **The Word has a shape.** One turn of a dial is one length of the Word (3.6 s), so its beats stand at 0, 90, 135 and 180 degrees and the left half is the wait. True, hollow, stumbling and mute calls have silhouettes that can be told apart without sound and without colour. Unrolled, the same dial is the row on which the player taps. The dial is also the sign of the game: icon, saving mark, loading, calibration figure.
3. **Lines, not boxes.** Things hang on a plumb line, stand on a road, or lie on a band across the whole screen. No panels, no rounded corners. Text over the game lies on `Look.draw_shadow()`, which has no edge anywhere.
4. **Slow and exact.** Nothing bounces. `Look.QUICK`, `CALM` and `SLOW` are the only durations.

## 2. Type and colour

| Face | Use |
|---|---|
| **Goudy Bookletter 1911** | Titles, names, menu entries, Records. Cut in 1911, a year before the novel |
| **Proza Libre** (regular, italic, semibold) | Everything that must be read quickly: options, prompts, subtitles |

Sizes are constants in `Look`. On the 1920x1080 canvas nothing is smaller than 24.

Colours come from two `UiPalette` resources, `assets/ui/night.tres` and `vellum.tres`. `ThemeBuilder` turns them into engine themes; controls ask with `Look.color(self, &"text")` and get the colour of the theme above them. Text keeps at least 4.5:1 and marks 3:1 on both grounds; `tests/unit/ui/test_look.gd` measures it. **Everything over the game itself uses Night**, whatever the player chose, because a white page in the dark hurts.

`interface.theme` is `night`, `vellum` or `system`; the last follows the desktop while the game runs.

## 3. Parts

`src/ui/interface.tscn` is added once by `main.gd` and never freed. `Interface` decides what is shown when; the parts listen to `Events` themselves.

| Layer | What | Pauses |
|---|---|---|
| 40 | `hud/`: prompts, hints, objective, living presences, listening overlay, Word row, danger, guide marker, notices, classic display | with the game |
| 50 | `Game.veil` (not ours) | |
| 60 | Subtitles and captions, above the veil, because people speak in the dark | with the game |
| 70 | `cards/`: chapter, loading, destroyed, wordmark | never |
| 80 | `menus/`: `MenuStack` with its screens | never |

### Menus
A screen extends `MenuScreen`, fills `column` in `_build()`, names its `first_focus()`, and asks for others with `screen_requested`. `MenuStack` does the rest: ground, ember, going back, lost focus, the mouse pointer. An entry only has to have `focus_mode = ALL` and a method `ember_point()`.

- **Options** are built from `Settings.describe()`. A new setting needs a line in `data/settings.json` and appears by itself, with a label, a description and the right kind of row. `unit` (`percent`, `degrees`, `frames`) says how a number is written. The category `internal` is never shown. For a live sample add a case to `OptionDetail`.
- **Rebinding**: `BindingBook` holds the rules. Keyboard and pad are kept apart. Pairs that may share a button are listed there.
- **Hints at the foot** are buttons, so that the mouse alone is enough.

### Buttons in text
`PromptText` draws `{action}` as the button bound to it on the device in use, in three families (letters, shapes, swapped letters). `{move}` and `{look}` stand for four actions each. `Glyph` draws every key and button from lines; there are no pictures to keep up to date.

### Hints
A line of the script with `prompt`, or `Events.hint_requested.emit(&"tutorial.crouch")`, shows a hint. It goes when every action named in it has been used, and is not shown again. One without an action goes when it has been read.

## 4. For other parts of the game

| You want | You do |
|---|---|
| A prompt at a thing | Give the `Interactable` a `prompt_id` |
| A hint | `Events.hint_requested.emit(text_id)` |
| An objective | `Events.objective_changed.emit(text_id)`. Seen on request (`guide`) and in the pause menu |
| The name of the game over the picture | `Events.wordmark_requested.emit(seconds)` |
| Something shown on the dark before a chapter begins | Answer `Events.chapter_loading` with `Game.hold_curtain()`, later `Game.release_curtain()` |
| A line at the retry | Text id `destroyed.<cause>` |
| A 3D scene behind the title | Set `backdrop_scene` in `src/ui/title/title_screen.tscn`. It brings its own camera. Its light stands at half the width and 11.5% of the height, its horizon at 74.5%. A method `beat(weight)` on its root is called with each beat of the Word |
| Sounds | `ui_move`, `ui_adjust`, `ui_accept`, `ui_back`, `ui_refuse`; music cues `title` and `credits` |

**Brightness.** `Picture` turns `video.brightness` into camera exposure so that display values change about in proportion to the setting. The calibration figure multiplies its two tones by the setting and stays true only as long as that holds.

`CREDITS.md` is read by the credits screen (headings, paragraphs, lists, tables, links), so it is named in the include filter of every export preset.

## 5. Looking at it

```
tools/ui/gallery.sh out/ 1920x1080 night                      every sheet
tools/ui/gallery.sh out/ 1280x720 vellum title,records --long --scale=1.5
```
`--long` makes every text about 40% longer. A new screen gets a method `_sheet_<name>` in `tools/ui/gallery.gd`. Layouts must hold from 1280x720 to 3440x1440, at 160% interface size, with long texts.

`tests/play/ui` plays the menus with keys, pad and mouse: no dead ends, every setting reachable, always a way back.

`tools/ui/draw_marks.py` draws the wordmark, the sign and the icon in all sizes. The I stands in the exact middle of the name, and wherever the name appears a light stands above it.
