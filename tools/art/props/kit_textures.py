"""The tiling materials that architecture and machines share."""

from __future__ import annotations

import numpy as np

from lib.noise import smoothstep
from lib.paint import save


class Tile:
    """Periodic noise and drawing on a square of `metres`, `size` texels wide."""

    def __init__(self, metres, size=2048):
        self.metres, self.size = metres, size
        g = (np.arange(size) + .5) / size
        self.x, self.y = np.meshgrid(g * metres, g * metres)

    def noise(self, cells, seed=0, stretch=(1, 1), octaves=4, gain=.5):
        """Fractal value noise in about -1..1 that repeats with the tile. cells: features across the tile."""
        total, norm, amp = 0.0, 0.0, 1.0
        for o in range(octaves):
            nx, ny = int(cells * stretch[0] * 2**o), int(cells * stretch[1] * 2**o)
            if max(nx, ny) > self.size // 2:
                break
            grid = np.random.default_rng(seed * 101 + o).uniform(-1, 1, (max(ny, 1), max(nx, 1)))
            u, v = self.x / self.metres * grid.shape[1], self.y / self.metres * grid.shape[0]
            i, j = np.floor(u).astype(int), np.floor(v).astype(int)
            f, h = u - i, v - j
            f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
            at = lambda a, b: grid[(j + b) % grid.shape[0], (i + a) % grid.shape[1]]
            total = total + amp * ((at(0, 0) * (1 - f) + at(1, 0) * f) * (1 - h) + (at(0, 1) * (1 - f) + at(1, 1) * f) * h)
            norm += amp
            amp *= gain
        return total / norm

    def save(self, folder, name, height, color, rough, metal, cavity=None, strength=1.0):
        texel = self.metres / self.size
        dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * texel) * strength
        dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * texel) * strength
        n = np.stack([-dx, dy, np.ones_like(dx)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        ao = np.ones_like(height) if cavity is None else 1 - .8 * np.clip(cavity, 0, 1)
        images = {"albedo": np.clip(color, 0, 1).astype(np.float32), "normal": (n * .5 + .5).astype(np.float32),
                  "orm": np.stack([ao, np.clip(rough, .05, 1), np.clip(metal, 0, 1)], -1).astype(np.float32)}
        save(images, folder, f"kit_{name}", quality=88)


def seam(d, width):
    return 1 - smoothstep(0, width, np.abs(d))


def blend(a, b, w):
    return np.asarray(a) * (1 - w[..., None]) + np.asarray(b) * w[..., None]


def metal_plates(folder, name="metal", rows=4, columns=2, size=2048):
    """Grey Redoubt metal in riveted courses, stained by a million years of housekeeping."""
    t = Tile(4.0, size)
    big, mid, fine = t.noise(3, 1), t.noise(18, 2), t.noise(220, 3, octaves=2)
    drip = t.noise(46, 4, (1, .06), 3)
    h = 4.0 / rows
    row = np.floor(t.y / h)
    w = 4.0 / columns
    x = (t.x + (row % 2) * w / 2) % w
    y = t.y % h
    ex, ey = np.minimum(x, w - x), np.minimum(y, h - y)
    edge = np.minimum(ex, ey)
    gap = seam(edge, .010)
    lip = np.exp(-((edge - .018) / .006) ** 2)
    ids = np.random.default_rng(5).uniform(-1, 1, (rows, columns + 1))[row.astype(int), (np.floor((t.x + (row % 2) * w / 2) / w) % columns).astype(int)]
    rx = (np.minimum(((x - .06) % .188), .188 - ((x - .06) % .188)))
    ry = np.minimum(((y - .06) % .176), .176 - ((y - .06) % .176))
    rivet = np.minimum(np.hypot(rx, ey - .055), np.hypot(ry, ex - .055))
    dome = np.sqrt(np.clip(1 - (rivet / .0135) ** 2, 0, 1))
    around = np.exp(-(rivet / .026) ** 2) * (dome == 0)
    height = -.006 * gap + .0016 * lip + .0065 * dome + .0011 * mid + .0002 * fine + .0008 * ids
    worn = np.clip(lip * (.5 + .9 * mid) + .7 * (dome > .3) * (.6 + mid) + .5 * smoothstep(.35, .7, mid), 0, 1)
    dirt = np.clip(gap + .8 * around + .5 * smoothstep(.0, .6, drip) * smoothstep(-.4, .4, big) + .35 * smoothstep(.1, .6, big), 0, 1)
    color = np.ones(t.x.shape + (3,)) * (.150, .156, .168) * (1 + .20 * big + .10 * mid + .16 * ids)[..., None]
    color = blend(color, (.34, .35, .36), .75 * worn)
    color = blend(color, (.030, .029, .029), .72 * dirt * (1 - worn))
    rust = smoothstep(.35, .75, t.noise(9, 8) + .4 * around + .3 * drip)
    color = blend(color, (.105, .060, .036), .38 * rust * (1 - worn))
    t.save(folder, name, height, color, .50 + .12 * mid + .28 * dirt - .16 * worn + .15 * rust, 1 - .6 * dirt * (1 - worn) - .4 * rust, gap + .5 * around)


def smooth_plate(folder):
    """Unbroken metal for beams, ribs and rails: brushed along one way, dented, no rivets."""
    t = Tile(4.0, 1024)
    big, mid = t.noise(4, 11), t.noise(26, 12)
    brush = t.noise(420, 13, (.04, 1), 2)
    worn = smoothstep(.15, .7, mid + .4 * big)
    dirt = smoothstep(.0, .7, t.noise(7, 14) - .2 * mid)
    color = np.ones(t.x.shape + (3,)) * (.165, .170, .182) * (1 + .22 * big + .14 * mid + .08 * brush)[..., None]
    color = blend(blend(color, (.31, .32, .33), .55 * worn), (.036, .034, .033), .55 * dirt)
    t.save(folder, "plate", .0022 * mid + .00025 * brush, color, .44 + .10 * mid + .08 * brush + .30 * dirt - .10 * worn, 1 - .5 * dirt)


def brass(folder):
    t = Tile(1.0, 1024)
    big, mid = t.noise(4, 21), t.noise(22, 22)
    turn = t.noise(300, 23, (.03, 1), 2)
    dull = smoothstep(-.1, .6, big + .5 * mid)
    color = np.ones(t.x.shape + (3,)) * (.46, .305, .125) * (1 + .10 * turn + .12 * mid)[..., None]
    color = blend(color, (.110, .080, .050), .62 * dull)
    color = blend(color, (.070, .105, .080), .35 * smoothstep(.45, .8, t.noise(11, 24)))
    t.save(folder, "brass", .0004 * mid + .00006 * turn, color, .30 + .07 * turn + .32 * dull, 1 - .35 * dull)


def stone(folder):
    """Dark dressed stone, split by hairlines, dusted with ash on its flats."""
    t = Tile(4.0, 2048)
    big, mid, fine = t.noise(4, 31), t.noise(24, 32), t.noise(170, 33, octaves=3)
    crack = 1 - np.abs(t.noise(5, 34, octaves=5, gain=.6))
    line = smoothstep(.965, .995, crack)
    pits = smoothstep(.45, .75, t.noise(90, 35, octaves=2))
    height = .010 * big + .006 * mid + .0014 * fine - .010 * line - .0035 * pits
    color = np.ones(t.x.shape + (3,)) * (.092, .086, .082) * (1 + .35 * big + .25 * mid + .18 * fine)[..., None]
    ash = smoothstep(.05, .5, mid + .3 * fine)
    color = blend(blend(color, (.185, .175, .165), .40 * ash), (.020, .018, .018), .8 * np.maximum(line, .6 * pits))
    t.save(folder, "stone", height, color, .86 + .08 * fine - .06 * ash, 0 * big, np.maximum(line, .7 * pits))


def floor(folder):
    """Large worn slabs of metal with a path polished down the middle of each by feet."""
    t = Tile(6.0, 2048)
    big, mid, fine = t.noise(5, 41), t.noise(30, 42), t.noise(260, 43, octaves=2)
    x, y = t.x % 1.5, (t.y + np.floor(t.x / 1.5) % 2 * .75) % 1.5
    edge = np.minimum(np.minimum(x, 1.5 - x), np.minimum(y, 1.5 - y))
    gap = seam(edge, .007)
    diamond = np.abs(((t.x + t.y) / .12) % 1 - .5) + np.abs(((t.x - t.y) / .12) % 1 - .5)
    tread = smoothstep(.20, .12, diamond) * smoothstep(.10, .14, edge)
    polish = smoothstep(-.3, .5, big + .3 * mid)
    height = -.004 * gap + .0022 * tread * (1 - .7 * polish) + .0009 * mid + .0002 * fine
    color = np.ones(t.x.shape + (3,)) * (.110, .112, .118) * (1 + .2 * big + .12 * mid)[..., None]
    color = blend(blend(color, (.27, .275, .28), .35 * polish + .25 * tread), (.022, .021, .021), np.maximum(gap, .45 * (1 - polish)))
    t.save(folder, "floor", height, color, .62 - .26 * polish + .10 * fine, 1 - .4 * gap - .3 * (1 - polish), gap)


def wood(folder):
    """Weathered oak for the gate in the meadow."""
    t = Tile(1.5, 1024)
    grain = t.noise(70, 51, (1, .04), 4, .6)
    wave = np.sin((t.x + .012 * t.noise(5, 52, (1, .3), 3)) / 1.5 * 2 * np.pi * 46 + 3 * t.noise(3, 53, (1, .2), 2))
    split = smoothstep(.55, .8, t.noise(38, 54, (1, .03), 3))
    color = np.ones(t.x.shape + (3,)) * (.30, .245, .185) * (1 + .30 * grain + .10 * wave)[..., None]
    color = blend(blend(color, (.37, .355, .32), .45 * smoothstep(-.2, .5, t.noise(6, 55))), (.045, .034, .026), .85 * split)
    color = blend(color, (.17, .20, .085), .35 * smoothstep(.35, .7, t.noise(8, 56)))
    t.save(folder, "wood", .0011 * grain + .0003 * wave - .0024 * split, color, .84 + .08 * grain, 0 * grain, split)


def cloth_white(folder):
    t = Tile(1.0, 1024)
    weave = np.sin(t.x * 2 * np.pi * 256) * np.sin(t.y * 2 * np.pi * 256)
    soft = t.noise(6, 61)
    color = np.ones(t.x.shape + (3,)) * (.62, .60, .55) * (1 + .06 * soft + .04 * weave)[..., None]
    t.save(folder, "cloth", .00012 * weave + .0014 * soft, color, .9 + 0 * soft, 0 * soft)


def build(folder):
    metal_plates(folder)
    smooth_plate(folder)
    brass(folder)
    stone(folder)
    floor(folder)
    wood(folder)
    cloth_white(folder)


