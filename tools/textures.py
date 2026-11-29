"""Процедурные бесшовные текстуры для полов и стен (PNG 512x512). python3 tools/textures.py"""
import numpy as np
from PIL import Image, ImageFilter
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
N = 512
rng = np.random.default_rng(7)


def tile_noise(scale, octaves=4):
    """Бесшовный value-noise."""
    out = np.zeros((N, N))
    amp = 1.0
    for o in range(octaves):
        g = scale * (2 ** o)
        grid = rng.random((g, g))
        img = Image.fromarray((grid * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)
        # склейка краёв: усредняем с циклическим сдвигом
        a = np.asarray(img, dtype=float) / 255
        a = (a + np.roll(a, N // 2, 0) + np.roll(a, N // 2, 1) + np.roll(np.roll(a, N // 2, 0), N // 2, 1)) / 4
        out += a * amp
        amp *= 0.5
    out -= out.min()
    return out / out.max()


def save(name, rgb):
    Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name))
    print("saved", name)


def col(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def wood_floor():
    n = tile_noise(4)
    y = np.linspace(0, 1, N, endpoint=False)
    planks = 8
    rgb = np.zeros((N, N, 3))
    base = [col("a0703f"), col("8d5f33"), col("b07e4a"), col("94643a")]
    for p in range(planks):
        r0, r1 = p * N // planks, (p + 1) * N // planks
        grain = np.sin((np.arange(N)[None, :] / N * 40 + n[r0:r1] * 6 + p * 3)) * 0.5 + 0.5
        c = base[p % 4]
        rgb[r0:r1] = c * (0.85 + 0.15 * grain[..., None])
        rgb[r0:r0 + 2] *= 0.55                      # шов между досками
        off = (p * 137) % N                          # торцевой шов
        rgb[r0:r1, off:off + 2] *= 0.6
    save("wood_floor.png", rgb)


def carpet(c1="e8a6bd", c2="d48aa5"):
    n = tile_noise(64, 3)
    fine = rng.random((N, N))
    rgb = col(c1) * (1 - n[..., None] * 0.25) * (0.9 + fine[..., None] * 0.1)
    save("carpet_pink.png", rgb)


def tiles(c="dff1fa", grout="9fb3bf", count=8, name="tiles_blue.png"):
    n = tile_noise(8, 3)
    rgb = np.ones((N, N, 3)) * col(c)
    rgb *= (0.94 + 0.06 * n[..., None])
    step = N // count
    for i in range(count):
        rgb[i * step:i * step + 3, :] = col(grout)
        rgb[:, i * step:i * step + 3] = col(grout)
    save(name, rgb)


def checker(c1="f4efe6", c2="2f3542", count=8):
    n = tile_noise(8, 3)
    step = N // count
    yy, xx = np.mgrid[0:N, 0:N]
    m = ((yy // step + xx // step) % 2)[..., None]
    rgb = np.where(m == 0, col(c1), col(c2)) * (0.95 + 0.05 * n[..., None])
    save("kitchen_checker.png", rgb)


def wallpaper(base="f6e3d6", stripe="efd2c2"):
    n = tile_noise(16, 3)
    xx = np.arange(N)[None, :]
    s = ((xx // 32) % 2)[..., None]
    rgb = np.where(s == 0, col(base), col(stripe)) * np.ones((N, 1, 1))
    # мелкие цветочки
    for k in range(40):
        cx, cy = rng.integers(0, N, 2)
        yy, xx2 = np.ogrid[0:N, 0:N]
        d = ((xx2 - cx) % N - 0) ** 2
        mask = (((xx2 - cx + N // 2) % N - N // 2) ** 2 + ((yy - cy + N // 2) % N - N // 2) ** 2) < 25
        rgb[mask] = col("e8a0a8")
    rgb *= (0.96 + 0.04 * n[..., None])
    save("wallpaper.png", rgb)


def concrete():
    n = tile_noise(8, 5)
    rgb = col("8d8f94")[None, None, :] * (0.8 + 0.25 * n[..., None])
    save("concrete.png", rgb)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    wood_floor(); carpet(); tiles(); checker(); wallpaper(); concrete()
