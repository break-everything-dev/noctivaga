<p align="center"><img src="assets/ui/wordmark_lit.png" alt="Noctivaga" width="640"></p>

<p align="center"><em>A journey across the Night Land</em></p>

The sun is dead. The last people live in one lit pyramid, miles high, and things the size of
mountains sit around it in the dark and watch. One night you hear a woman's voice from the far side
of the Land, from a second refuge that nobody believes in. You are going to walk there and bring her
home.

<p align="center">
<img src="docs/media/sun.jpg" alt="A man walks through a meadow towards a low sun" width="49%">
<img src="docs/media/city.jpg" alt="The Last Redoubt, a pyramid with a million lit windows" width="49%">
<img src="docs/media/silent.jpg" alt="The Wanderer crouches as a Silent One passes" width="49%">
<img src="docs/media/house.jpg" alt="Young men climb the hill to the House of Silence" width="49%">
<img src="docs/media/echo.jpg" alt="In the gorge without light, sound draws the ground" width="49%">
<img src="docs/media/flame.jpg" alt="The blue flame lights the beasts that crept nearer" width="49%">
</p>

<p align="center"><a href="https://github.com/break-everything-dev/noctivaga/releases/latest/download/noctivaga-trailer.mp4"><b>Watch the trailer</b></a>, one and a half minutes, all of it from the running game</p>

**Noctivaga** is a third-person adventure for one player, about 75 to 90 minutes long, with full
voice acting, an orchestral score and nine chapters. It is adapted from *The Night Land* by William
Hope Hodgson, published in 1912 and in the public domain.

- **Light is a voice.** Your Diskos is weapon, lantern and beacon at once. It shows you the world,
  and it shows the world you.
- **Listen before you walk.** The Master-Word is a rhythm. Those who can beat it are human. The Land
  can imitate a voice, but never the Word. You learn it by ear, or by eye.
- **You go out alone and come home with someone.**

## Play

Download the newest build for Linux or Windows from the
[releases](https://github.com/break-everything-dev/noctivaga/releases), unpack it anywhere and start
`noctivaga.x86_64` or `noctivaga.exe`. There is no installer and no account, and the game never
connects to anything.

To run it from source, get [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/)
(the standard build), open this folder in it once so that it can import the assets, and press F5. Or:

```
git clone --depth 1 https://github.com/break-everything-dev/noctivaga   # without the long history
cd noctivaga
godot --path . --import      # once, a few minutes
godot --path .
```

**What it needs.** A 64-bit system with a Vulkan 1.2 graphics driver, 4 GB of memory and about 1 GB
of disk. Choose a quality preset under *Options, Picture*: Low is meant for integrated graphics, High
for a mid-range graphics card.

### Controls

Every action of play can be rebound under *Options, Controls*. Sprinting, walking, crouching,
listening, spinning the Diskos, holding hands and looking can each be held or toggled.

| | Keyboard and mouse | Gamepad |
|---|---|---|
| Move, look | W A S D, mouse | sticks |
| Sprint, crouch, walk | Shift, C, Alt | left stick press, B, tilt less |
| Roll | Space | A |
| Strike (hold for the Roar) | left button | right trigger |
| Spin the Diskos for light | Q | right bumper |
| Listen, and call the Word | hold right button, then F | hold left trigger, then Y |
| Throw a stone | G | left bumper |
| Use, hold hands | E | X |
| Look at what matters | middle button or V | right stick press |
| Show me the way | T | up |
| Records, pause | Tab, Esc | back, start |

### For every player

Subtitles with speaker names, captions for sounds with their direction, three difficulties and
separate assists (including one that skips the encounter you are stuck in), text up to 150 percent,
a brightness figure, and switches for shake, sway and flashes. The Master-Word can be read entirely
by eye. The menus have a dark and a light theme.

### From the command line

Every option, chapter and checkpoint can also be chosen after a `--`:

```
noctivaga.x86_64 -- --help
noctivaga.x86_64 -- --chapter=gorge --set video.preset=low
noctivaga.x86_64 -- --list-settings
```

### Removing it

Delete the folder you unpacked. Settings, progress and the graphics cache are kept in one place, which
you can delete too: `~/.local/share/noctivaga` on Linux, `%APPDATA%\noctivaga` on Windows.

## Work on it

| Read this | for |
|---|---|
| [docs/GDD.md](docs/GDD.md) | what the game is and why |
| [docs/STORY.md](docs/STORY.md) | the story, the people, and what was changed from the book |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | how the code fits together |
| [docs/WORLD.md](docs/WORLD.md) | building landscapes from text layouts |
| [docs/AUDIO.md](docs/AUDIO.md), [docs/UI.md](docs/UI.md), [docs/ASSETS.md](docs/ASSETS.md) | sound, interface, models |
| [CONTRIBUTING.md](CONTRIBUTING.md) | how we work |

`tools/qa/check.sh` runs the format, lint, test and hygiene checks. `tools/qa/autoplay.sh` lets an
autopilot play the whole journey through the real controls, and fails on any error.

## Who made it

Noctivaga was written, built, voiced and scored by a team of AI agents (Claude). All voices are
invented; none belongs to or imitates a real person. Models, landscapes and music are made by the
scripts in `tools/`, partly from public-domain and openly licensed sources, all listed in
[CREDITS.md](CREDITS.md).

The code is under the [MIT licence](LICENSE). The text of *The Night Land* can be read at
[Project Gutenberg](https://www.gutenberg.org/ebooks/10662), which has no part in this game.
