"""Posing a human through controls: spine, head, feet, hands, a held staff, and keyed curves."""

from __future__ import annotations

import numpy as np
from scipy.interpolate import PchipInterpolator

from . import quat
from .clips import FPS, Clip

ARM = {s: (f"upperarm_{s}", f"lowerarm_{s}", f"wrist_{s}") for s in "lr"}
LEG = {s: (f"thigh_{s}", f"calf_{s}", f"foot_{s}") for s in "lr"}
SIDE = {"l": 1.0, "r": -1.0}


def keyed(keys, frames, loop=False):
    """Smooth curve through (seconds, value) keys, sampled per frame; flat at the ends, no overshoot."""
    times = np.array([k[0] for k in keys], float)
    values = np.array([k[1] for k in keys], float)
    at = np.arange(frames) / FPS
    if len(keys) == 1:
        return np.repeat(values, frames, 0)
    if loop:
        span = frames / FPS
        times = np.concatenate([times - span, times, times + span])
        values = np.concatenate([values] * 3)
        return PchipInterpolator(times, values, axis=0)(at)
    return PchipInterpolator(times, values, axis=0)(np.clip(at, times[0], times[-1]))


def wave(frames, cycles=1, phase=0.0):
    """A sine that closes over the clip."""
    return np.sin(2 * np.pi * (cycles * np.arange(frames) / frames + phase))


class Stage:
    """Wraps a clip; each call edits it in place and returns self, so edits can be chained."""

    def __init__(self, clip):
        self.clip = clip.copy()

    @classmethod
    def stand(cls, skel, seconds, loop=False, pose=None):
        """A pose (by default the rest pose) held for some seconds."""
        n = int(round(seconds * FPS)) + (0 if loop else 1)
        base = pose or Clip(skel, skel.rest_q[None], skel.rest_t[None])
        return cls(Clip(skel, np.repeat(base.q[:1], n, 0), np.repeat(base.t[:1], n, 0), loop))

    def __len__(self):
        return len(self.clip)

    @property
    def skel(self):
        return self.clip.skel

    def curve(self, keys):
        return keyed(keys, len(self), self.clip.loop)

    def position(self, bone):
        return self.clip.fk()[1][:, self.clip.i(bone)]

    def rotation(self, bone):
        return self.clip.fk()[0][:, self.clip.i(bone)]

    # -- body -------------------------------------------------------------
    def hips(self, x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0, keep_feet=True):
        """Move and turn the pelvis; the feet stay where they were."""
        feet = {s: (self.position(f"foot_{s}"), self.rotation(f"foot_{s}")) for s in "lr"}
        self.clip = self.clip.turn("pelvis", pitch, yaw, roll).move(x, y, z)
        if keep_feet:
            for s, (pos, rot) in feet.items():
                self.foot(s, pos, rot)
        return self

    def spine(self, yaw=0.0, pitch=0.0, roll=0.0, share=(.25, .35, .40), level_head=0.0):
        """Bend the trunk; positive pitch leans forward. level_head: how much the head undoes it."""
        for bone, part in zip(("spine_01", "spine_02", "spine_top"), share):
            self.clip = self.clip.turn(bone, np.asarray(pitch) * part, np.asarray(yaw) * part, np.asarray(roll) * part)
        if level_head:
            k = -level_head
            self.head(np.asarray(yaw) * k, np.asarray(pitch) * k, np.asarray(roll) * k)
        return self

    def head(self, yaw=0.0, pitch=0.0, roll=0.0):
        self.clip = self.clip.turn("neck_01", np.asarray(pitch) * .4, np.asarray(yaw) * .4, np.asarray(roll) * .4)
        self.clip = self.clip.turn("head", np.asarray(pitch) * .6, np.asarray(yaw) * .6, np.asarray(roll) * .6)
        return self

    def above_ground(self, radii, floor=0.0):
        """Lift the body wherever one of these bones would sink into the floor. radii: {bone: its thickness}."""
        from scipy.ndimage import gaussian_filter1d, maximum_filter1d

        pos = self.clip.fk()[1]
        low = np.min([pos[:, self.clip.i(b), 1] - r for b, r in radii.items()], 0)
        lift = np.maximum(floor - low, 0)
        if lift.max() > 1e-4:
            mode = "wrap" if self.clip.loop else "nearest"
            lift = np.maximum(gaussian_filter1d(maximum_filter1d(lift, 5, mode=mode), 1.5, mode=mode), 0)
            self.clip = self.clip.move(y=lift)
        return self

    # -- legs -------------------------------------------------------------
    def foot(self, side, position, rotation=None, weight=1.0, knee=None):
        self.clip = self.clip.reach(LEG[side], position, knee, weight, rotation)
        return self

    def step(self, side, keys, turn=()):
        """Keyed foot: keys (t, (x, y, z)) offsets from its rest place, turn (t, (yaw, pitch))."""
        i = self.clip.i(f"foot_{side}")
        rot, pos = self.skel.rest_global()
        turned = self.curve(turn) if turn else np.zeros((len(self), 2))
        yaw, pitch = quat.euler(y=turned[:, 0]), quat.euler(x=turned[:, 1])
        # Raising the heel pivots about the ball of the foot, raising the toe about the heel.
        ball = pos[self.clip.i(f"ball_{side}")] - pos[i]
        pivot = np.where(turned[:, 1:] > 0, ball[None], np.array([[0, -pos[i][1], -.04]]))
        roll = pivot - quat.rotate(pitch, pivot)
        around = np.array([0, 0, ball[2] * .5])
        offset = quat.rotate(yaw, roll) + around - quat.rotate(yaw, np.broadcast_to(around, roll.shape))
        knee = quat.rotate(yaw, np.array([SIDE[side] * .12, 0, 1.0]))
        rotation = quat.mul(quat.mul(yaw, pitch), rot[i][None])
        return self.foot(side, pos[i] + self.curve(keys) + offset, rotation, knee=knee)

    # -- arms -------------------------------------------------------------
    def grasp(self, side, centre, axis, palm=None, weight=1.0, elbow=None, slide=None, roll=None):
        """Put the palm at a point, wrapped round `axis` (out of the thumb side).

        palm: which way the palm faces; towards the body's middle by default.
        slide: metres the held thing's origin lies along the axis from the palm.
        roll: degrees the held thing is turned about its axis within the hand.
        """
        n, k = len(self), SIDE[side]
        centre = np.broadcast_to(np.asarray(centre, float), (n, 3))
        axis = quat.normalize(np.broadcast_to(np.asarray(axis, float), (n, 3)))
        palm = np.broadcast_to(np.asarray((-k, 0, 0) if palm is None else palm, float), (n, 3))
        hand = self.clip.i(f"hand_{side}")
        rest_q, rest_t = self.skel.rest_q[hand], self.skel.rest_t[hand]
        wrist_rot = quat.mul(quat.look(axis, palm), quat.inv(rest_q)[None])
        target = centre - quat.rotate(wrist_rot, np.broadcast_to(rest_t, (n, 3)))
        elbow = np.asarray((k * .55, -1.0, -.45) if elbow is None else elbow, float)
        self.clip = self.clip.reach(ARM[side], target, elbow, weight, wrist_rot)
        self._share_twist(side)
        if slide is not None:
            w = np.broadcast_to(np.asarray(weight, float), (n,)) * np.broadcast_to(slide, (n,))
            self.clip.t[:, hand] = rest_t + quat.rotate(rest_q, np.array([0, 1.0, 0])) * w[:, None]
        if roll is not None:
            w = np.broadcast_to(np.asarray(weight, float), (n,)) * np.broadcast_to(roll, (n,))
            self.clip.q[:, hand] = quat.mul(rest_q, quat.axis_angle((0, 1, 0), w))
        return self

    def _share_twist(self, side, share=0.55):
        """Let the forearm take part of the wrist's twist."""
        lower, wrist = self.clip.i(f"lowerarm_{side}"), self.clip.i(f"wrist_{side}")
        q = quat.mul(self.clip.q[:, wrist], quat.inv(self.skel.rest_q[wrist])[None])
        q = np.where(q[:, 3:] < 0, -q, q)
        twist = quat.normalize(q * np.array([0, 1, 0, 1.0]) + np.array([0, 0, 0, 1e-9]))
        part = quat.slerp(np.array([0, 0, 0, 1.0]), twist, np.full(len(self), share))
        self.clip.q[:, lower] = quat.mul(self.clip.q[:, lower], part)
        self.clip.q[:, wrist] = quat.mul(quat.inv(part), self.clip.q[:, wrist])

    def staff(self, origin, axis, right=0.0, left=None, palm=(1, 0, 0), palm_left=None, weight=1.0,
              left_weight=1.0, elbow=None, elbow_left=None, roll=None):
        """Place the held staff itself: its origin, the way its head points, and where each hand grips.

        right/left: metres along the staff from its origin to the palm.
        """
        n = len(self)
        axis = quat.normalize(np.broadcast_to(np.asarray(axis, float), (n, 3)))
        origin = np.broadcast_to(np.asarray(origin, float), (n, 3))
        at = lambda h: origin + axis * np.broadcast_to(np.asarray(h, float), (n,))[:, None]
        right = np.broadcast_to(np.asarray(right, float), (n,))
        self.grasp("r", at(right), axis, palm, weight, elbow, slide=-right, roll=roll)
        if left is not None:
            palm_left = -np.asarray(palm, float) if palm_left is None else palm_left
            self.grasp("l", at(left), axis, palm_left, left_weight, elbow_left)
        return self

    def let_go(self, side, at, seconds, position, axis, palm):
        """The held thing leaves the hand at a time, falls, and lies still at a place on the ground."""
        hand, wrist = self.clip.i(f"hand_{side}"), self.clip.i(f"wrist_{side}")
        rot, pos = self.clip.fk()
        t = np.arange(len(self)) / FPS
        first = int(np.searchsorted(t, at))
        k = np.clip((t - at) / seconds, 0, 1)
        lie = quat.look(np.asarray(axis, float), np.asarray(palm, float))
        free = quat.slerp(rot[first, hand][None], lie[None], k)
        start = pos[first, hand]
        way = start + (np.asarray(position, float) - start) * np.stack([k, k * k, k], 1)
        after = t >= at
        r = np.where(after[:, None], free, rot[:, hand])
        p = np.where(after[:, None], way, pos[:, hand])
        self.clip.q[:, hand] = quat.mul(quat.inv(rot[:, wrist]), r)
        self.clip.t[:, hand] = quat.rotate(quat.inv(rot[:, wrist]), p - pos[:, wrist])
        return self

    def fingers(self, side, curl=1.0, thumb=None, spread=0.0, only=None):
        """0 is a flat hand, 1 a fist round a rod about 3 cm thick."""
        n = len(self)
        curl = np.broadcast_to(np.asarray(curl, float), (n,))
        thumb = curl if thumb is None else np.broadcast_to(np.asarray(thumb, float), (n,))
        for f, offset in zip(("index", "middle", "ring", "pinky"), (-1, 0, 1, 2)):
            if only and f not in only:
                continue
            for k, bend in ((1, 62), (2, 78), (3, 48)):
                i = self.clip.i(f"{f}_0{k}_{side}")
                q = quat.mul(self.skel.rest_q[i], quat.axis_angle((1, 0, 0), curl * bend))
                if k == 1 and spread:
                    q = quat.mul(quat.axis_angle((0, 0, 1), np.full(n, spread * offset * 7 * -SIDE[side])), q)
                self.clip.q[:, i] = q
        if only is None or "thumb" in only:
            for k, bend in ((1, 18), (2, 34), (3, 46)):
                i = self.clip.i(f"thumb_0{k}_{side}")
                self.clip.q[:, i] = quat.mul(self.skel.rest_q[i], quat.axis_angle((1, 0, 0.0), thumb * bend))
        return self


# -- walking --------------------------------------------------------------

# Each leg: the two-bone chain that moves it, and the bone that touches the ground.
HUMAN_LEGS = {s: (LEG[s], f"ball_{s}") for s in "lr"}


def contacts(clip, bone, height=0.022):
    """Boolean per frame: is this bone on the ground?"""
    y = clip.fk()[1][:, clip.i(bone), 1]
    return y < y.min() + height


def phase_to_left_strike(clip, bone="ball_l", height=0.022):
    """Rotate a loop so that it begins as the left foot lands: all gaits then stay in step."""
    down = contacts(clip, bone, height)
    land = np.nonzero(down & ~np.roll(down, 1))[0]
    return clip.shift((land[0] if len(land) else 0) / len(clip))


def stride(clip, scale, lift=1.0, narrow=1.0, wide=1.0):
    """Lengthen or shorten the steps of an in-place gait about the hips.

    narrow brings the feet closer to the middle line; wide lengthens sideways steps.
    """
    rot, pos = clip.fk()
    hip = pos[:, clip.i("pelvis")].mean(0)
    targets = {}
    for s in "lr":
        i = clip.i(f"foot_{s}")
        p = pos[:, i].copy()
        p[:, 2] = hip[2] + (p[:, 2] - hip[2]) * scale
        p[:, 0] = hip[0] + (p[:, 0] - hip[0]) * narrow
        p[:, 0] = p[:, 0].mean() + (p[:, 0] - p[:, 0].mean()) * wide
        floor = p[:, 1].min()
        p[:, 1] = floor + (p[:, 1] - floor) * lift
        targets[s] = (p, rot[:, i])
    return _lower_to_reach(Stage(clip), targets).clip


def _lower_to_reach(stage, targets, limit=0.985, legs=None, hips="pelvis"):
    """Sink the pelvis just enough for both legs to reach their targets, smoothly."""
    from scipy.ndimage import gaussian_filter1d, maximum_filter1d

    clip, legs = stage.clip, legs or HUMAN_LEGS
    pos = clip.fk()[1]
    need = np.zeros(len(clip))
    for s, (p, _) in targets.items():
        a, b, c = (pos[:, clip.i(x)] for x in legs[s][0])
        reach = (np.linalg.norm(b - a, axis=1) + np.linalg.norm(c - b, axis=1)) * limit
        flat = np.linalg.norm((p - a)[:, [0, 2]], axis=1)
        tall = np.sqrt(np.maximum(reach**2 - flat**2, 0.01))
        need = np.maximum(need, (a[:, 1] - p[:, 1]) - tall)
    mode = "wrap" if clip.loop else "nearest"
    need = gaussian_filter1d(maximum_filter1d(np.maximum(need, 0), 5, mode=mode), 1.6, mode=mode)
    stage.clip = clip.move(y=-need, bone=hips)
    for s, (p, r) in targets.items():
        stage.clip = stage.clip.reach(legs[s][0], p, None, 1.0, r)
    return stage


def lock_feet(clip, direction=(0, 0, 1), speed=None, legs=None, height=0.022, hips="pelvis"):
    """Remove foot sliding from an in-place loop. Returns (clip, ground speed).

    While a foot is down it is moved at exactly the ground's speed; between
    steps the correction fades from one contact to the next.
    """
    d, legs = np.asarray(direction, float), legs or HUMAN_LEGS
    n = len(clip)
    rot, pos = clip.fk()
    plans, speeds = {}, []
    for s, (_, sole) in legs.items():
        p = pos[:, clip.i(sole)]
        down = contacts(clip, sole, height)
        velocity = (np.roll(p, -1, 0) - p) * FPS @ -d
        both = down & np.roll(down, -1)
        if both.any():
            speeds.append(np.median(velocity[both]))
        plans[s] = (p, down)
    speed = float(np.mean(speeds)) if speed is None else speed
    targets = {}
    for s, (p, down) in plans.items():
        i = clip.i(legs[s][0][2])
        if down.all() or not down.any():
            targets[s] = (pos[:, i], rot[:, i])
            continue
        offset, known = np.zeros((n, 3)), np.zeros(n, bool)
        for a in np.nonzero(down & ~np.roll(down, 1))[0]:
            run = [a]
            while down[(run[-1] + 1) % n]:
                run.append(run[-1] + 1)
            idx = np.array(run)
            here = p[idx % n]
            line = here.mean(0) - d * speed * ((idx - idx.mean()) / FPS)[:, None]
            line[:, 1] = here[:, 1]
            offset[idx % n], known[idx % n] = line - here, True
        free, held = np.nonzero(~known)[0], np.nonzero(known)[0]
        if len(free):
            when = np.concatenate([held - n, held, held + n])
            offset[free] = PchipInterpolator(when, np.concatenate([offset[held]] * 3), axis=0)(free)
        targets[s] = (pos[:, i] + offset, rot[:, i])
    clip = _lower_to_reach(Stage(clip), targets, legs=legs, hips=hips).clip
    # Stand exactly on the floor: the lowest sole of the cycle at the height it has at rest.
    pos, rest = clip.fk()[1], clip.skel.rest_global()[1]
    gap = max(rest[clip.i(sole), 1] - pos[:, clip.i(sole), 1].min() for _, sole in legs.values())
    return clip.move(y=gap, bone=hips), speed


def gait(source, seconds, scale=1.0, lift=1.0, direction=(0, 0, 1), narrow=1.0, wide=1.0, height=0.022):
    """Source loop to a finished in-place gait: (clip, metres per second). height: how far from the floor still counts as standing."""
    clip = phase_to_left_strike(source, height=height)
    if (scale, lift, narrow, wide) != (1.0, 1.0, 1.0, 1.0):
        clip = stride(clip, scale, lift, narrow, wide)
    return lock_feet(clip.retime(seconds), direction, height=height)
