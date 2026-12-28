#!/usr/bin/env python3
"""Download the CC0 field recordings named in sfx/sources.json into a folder.

    fetch.py FOLDER        then set NOCT_CLIPS=FOLDER
"""

import json
import sys
import time
import urllib.request
from pathlib import Path


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    doc = json.loads((Path(__file__).parent / "sfx" / "sources.json").read_text())
    for c in doc["clips"]:
        f = out / f"{c['id']}.wav"
        if not f.exists():
            urllib.request.urlretrieve(doc["file"].format(**c), f)
            time.sleep(0.2)
    print(f"{len(doc['clips'])} recordings in {out}")


if __name__ == "__main__":
    main()
