# Contributing

Read `docs/GDD.md` (what we are making), then `docs/ARCHITECTURE.md` (how it fits together).

- Small commits, imperative subject, one idea each. Say why in the body when it is not obvious.
- `main` always runs. Work on a branch; before merging, run `tools/qa/check.sh` (format, lint, tests, hygiene).
- Tunables go in `data/tuning/`, words in `data/`, contracts in `docs/`.
- New outside material needs a line in `CREDITS.md` in the same commit.
- **Hygiene.** Nothing about any person or machine goes into this repository: no names, e-mail addresses, home paths, host names, hardware models, network addresses, tokens or keys, in files, commit messages, logs or image metadata. `tools/qa/hygiene.py` checks for this.

## Everyday commands

Godot 4.7.2 and `pip install -r tools/qa/requirements.txt` are all you need. The scripts call `godot`; set `GODOT` if yours has another name.

| | |
|---|---|
| Open the project for the first time | `godot --path . --import`, then `godot --path . -e` |
| Try something out | `godot --path . -- --chapter=arena` |
| Everything that must pass | `tools/qa/check.sh` (`--quick` leaves out the tests) |
| Some of the tests | `tools/qa/run_tests.sh -gselect=test_diskos` |
| Let the autopilot play | `tools/qa/autoplay.sh`, or `tools/qa/autoplay.sh circle` |
| Look at it without playing | `tools/qa/shots.sh shots.json out/` (format in `src/qa/still_capture.gd`) |
| Build it | `godot --headless --path . --export-release Linux build/linux/noctivaga.x86_64` |
| Release it | Raise `config/version` in `project.godot`, write the version into [CHANGELOG.md](CHANGELOG.md), then make the tag `v` + version, on the website or with `git push origin v1.2.3`. The rest happens by itself |
| Make the trailer again | `tools/media/trailer.py film work/`, then `tools/media/trailer.py cut work/ trailer.mp4` |

Static types are enforced: an untyped variable, parameter or return value is an error. How it feels to play is tested as well: `tests/play/` drives the player through real input and measures speeds, distances and timing. If you change a number in `data/tuning/player/` on purpose, change the test that knows it too.
