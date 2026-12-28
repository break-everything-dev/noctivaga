# Contributing

Read `docs/GDD.md` (what we are making), then `docs/ARCHITECTURE.md` (how it fits together).

- Small commits, imperative subject, one idea each. Say why in the body when it is not obvious.
- `main` always runs. Work on a branch; before merging, run `tools/qa/check.sh` (format, lint, tests, hygiene).
- Tunables go in `data/tuning/`, words in `data/`, contracts in `docs/`.
- New outside material needs a line in `CREDITS.md` in the same commit.
- **Hygiene.** Nothing about any person or machine goes into this repository: no names, e-mail addresses, home paths, host names, hardware models, network addresses, tokens or keys, in files, commit messages, logs or image metadata. `tools/qa/hygiene.py` checks for this.
