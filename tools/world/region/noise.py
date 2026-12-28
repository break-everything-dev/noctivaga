"""Seeded lattice noise sampled at world coordinates, so that a layout always bakes to the same land."""
import numpy as np
from scipy.ndimage import map_coordinates


class Noise:
    def __init__(self, seed: int) -> None:
        self.seed = seed

    def value(self, x: np.ndarray, z: np.ndarray, wavelength: float, salt: int = 0) -> np.ndarray:
        """Smooth noise, -1 to 1, with features about one wavelength across."""
        lattice = np.random.default_rng([self.seed, salt]).uniform(-1, 1, (128, 128)).astype(np.float32)
        u = np.mod(x / wavelength + 31.7 * (salt % 17), 128)
        v = np.mod(z / wavelength + 17.3 * (salt % 13), 128)
        return map_coordinates(lattice, [v, u], order=3, mode="grid-wrap", output=np.float32)

    def fbm(self, x, z, wavelength: float, octaves: int = 4, kind: str = "fbm", gain: float = 0.5, salt: int = 0):
        total = np.zeros(np.broadcast(x, z).shape, np.float32)
        weight, norm, carry = 1.0, 0.0, 1.0
        angle = 0.0
        for octave in range(octaves):
            c, s = np.cos(angle), np.sin(angle)
            n = self.value(c * x - s * z, s * x + c * z, wavelength, salt * 31 + octave)
            if kind == "ridged":
                n = (1.0 - np.abs(n)) ** 2 * carry
                carry = np.clip(n * 1.6, 0, 1)
                n = n * 2 - 1
            elif kind == "billow":
                n = np.abs(n) * 2 - 1
            total += n * weight
            norm += weight
            weight *= gain
            wavelength *= 0.49
            angle += 0.9
        return total / norm


def smoothstep(low, high, value):
    t = np.clip((value - low) / (high - low if high != low else 1e-6), 0, 1)
    return t * t * (3 - 2 * t)
