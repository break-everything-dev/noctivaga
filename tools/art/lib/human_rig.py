"""The game's human skeleton: Mesh2Motion bones under shared names, leaf bones dropped, palms added.

The deforming hand bones are called wrist_l and wrist_r. `hand_l` and `hand_r`, which
the game attaches things to, are extra bones in the palm.
"""

from __future__ import annotations

from pathlib import Path

import numpy as np

from .skeleton import Skeleton

NAMES = {"spine_03": "spine_top", "hand_l": "wrist_l", "hand_r": "wrist_r"}


def source(folder):
    return Skeleton.from_glb(Path(folder) / "human/model.glb", rename=NAMES)


def skeleton(folder, grips=True):
    """Bones as in Mesh2Motion minus the leaves, plus the palm frames `hand_r` and `hand_l`.

    A palm bone's +Y runs along whatever the hand holds (out of the thumb side),
    its +Z points out of the palm.
    """
    full = source(folder)
    keep = [i for i, n in enumerate(full.names) if "leaf" not in n]
    slot = {i: k for k, i in enumerate(keep)}
    skel = Skeleton([full.names[i] for i in keep], [slot.get(full.parents[i], -1) for i in keep],
                    full.rest_t[keep], full.rest_q[keep])
    if grips:
        _, pos = skel.rest_global()
        for side, sign in (("l", 1), ("r", -1)):
            wrist = pos[skel.index[f"wrist_{side}"]]
            # Palm faces down at rest and the thumb points forwards.
            skel.add(f"hand_{side}", f"wrist_{side}", wrist + np.array([sign * .080, -.030, .0]), (0, 0, 1), (0, -1, 0))
    return skel
