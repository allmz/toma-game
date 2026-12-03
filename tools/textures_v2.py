"""Текстуры v2: 1024×1024, бесшовные, albedo + normal (+ rough в имени не нужен — задаётся в материале).
Запуск: python3 tools/textures_v2.py  →  assets/textures/v2/<name>_albedo.png, <name>_normal.png"""
import numpy as np
from PIL import Image
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "v2")
os.makedirs(OUT, exist_ok=True)
N = 1024
rng = np.random.default_rng(11)
Y, X = np.mgrid[0:N, 0:N] / N


def col(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def noise(scale, octaves=5, seed=None, persistence=0.5):
    """Бесшовный fractal value noise 0..1."""
    r = np.random.default_rng(seed) if seed is not None else rng
    out = np.zeros((N, N))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        g = int(scale * 2 ** o)
        grid = r.random((g, g))
        grid = np.pad(grid, ((0, 1), (0, 1)), mode="wrap")
        img = Image.fromarray((grid * 65535).astype(np.uint16)).resize((N + N // g, N + N // g), Image.BICUBIC)
        a = np.asarray(img, dtype=float)[:N, :N] / 65535
        out += a * amp
        total += amp
        amp *= persistence
    out /= total
    out -= out.min()
    return out / max(out.max(), 1e-6)


def lerp(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 else t
    return a + (b - a) * t


def normal_from_height(h, strength=4.0):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-dx, -dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def save(name, rgb, height=None, strength=4.0):
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name + "_albedo.png"))
    if height is not None:
        n = normal_from_height(height, strength)
        Image.fromarray((n * 255).astype(np.uint8)).save(os.path.join(OUT, name + "_normal.png"))
    print("saved", name)


# ---------------------------------------------------------------- полы

def parquet():
    """Дубовый ламинат: доски 4 в ширину текстуры, разной длины, с волокнами и швами."""
    rows = 6
    h = np.zeros((N, N))
    rgb = np.zeros((N, N, 3))
    grain = noise(3, 4, seed=1)
    fine = noise(64, 3, seed=2)
    board_h = 1.0 / rows
    row = np.floor(Y / board_h).astype(int)
    offs = rng.random(rows + 1)
    xs = (X + offs[row] * 0.7) % 1.0
    seg = np.floor(xs * 2).astype(int)
    tone = rng.random((rows + 1, 3))
    t = tone[row, seg]
    stretched = np.asarray(Image.fromarray((noise(2, 3, seed=3) * 255).astype(np.uint8)).resize((N // 8, N)).resize((N, N)), float) / 255
    lines = 0.5 + 0.5 * np.sin((Y * rows * 18 + stretched * 6 + grain * 3) * np.pi * 2)
    base = lerp(col("c9965f"), col("a86f3f"), t * 0.8)
    base = lerp(base, col("8a5530"), lines * 0.25 + fine * 0.15)
    gy = (Y / board_h) % 1.0
    gx = (xs * 2) % 1.0
    seam = (np.minimum(gy, 1 - gy) < 0.012) | (np.minimum(gx, 1 - gx) < 0.004)
    base[seam] *= 0.45
    h = lines * 0.15 + fine * 0.1
    h[seam] -= 0.6
    save("parquet", base, h, 3.0)


def carpet():
    n = noise(64, 4, seed=5)
    big = noise(4, 3, seed=6)
    base = lerp(col("e8b7c8"), col("d18aa5"), n * 0.6 + big * 0.3)
    save("carpet", base, n * 0.8 + big * 0.2, 6.0)


def tiles(name, c1, c2, n_tiles=8, grout_c="d8d4cc", glossy_var=0.06, checker=False):
    s = N // n_tiles
    gx = (X * n_tiles) % 1.0
    gy = (Y * n_tiles) % 1.0
    tx = np.floor(X * n_tiles).astype(int)
    ty = np.floor(Y * n_tiles).astype(int)
    var = rng.random((n_tiles, n_tiles))[ty % n_tiles, tx % n_tiles]
    c_a, c_b = col(c1), col(c2)
    if checker:
        sel = ((tx + ty) % 2).astype(float)
        base = lerp(c_a, c_b, sel)
    else:
        base = lerp(c_a, c_b, var)
    base = base * (1 - glossy_var + glossy_var * noise(16, 3, seed=8)[..., None])
    edge = np.minimum(np.minimum(gx, 1 - gx), np.minimum(gy, 1 - gy))
    grout = edge < 0.035
    base[grout] = col(grout_c)
    h = np.clip(edge / 0.06, 0, 1)
    save(name, base, h, 5.0)


def metro_tiles():
    """Белая кабанчик-плитка (фартук кухни)."""
    rows, cols = 16, 8
    gy = (Y * rows) % 1.0
    r = np.floor(Y * rows).astype(int)
    xs = (X * cols + (r % 2) * 0.5) % 1.0
    edge = np.minimum(np.minimum(xs, 1 - xs) * 2, np.minimum(gy, 1 - gy))
    base = np.ones((N, N, 3)) * col("f4f3ef")
    base *= (0.97 + 0.03 * noise(8, 2, seed=9))[..., None]
    grout = edge < 0.05
    base[grout] = col("cfcac2")
    h = np.clip(edge / 0.12, 0, 1) ** 0.5
    save("metro_tiles", base, h, 5.0)


def linoleum():
    """Советский линолеум «под паркет-ёлочку» в бежевых тонах."""
    n = noise(32, 3, seed=10)
    k = 16
    u = (X * k + Y * k) % 2.0
    v = (X * k - Y * k) % 2.0
    pat = ((np.floor(u) + np.floor(v)) % 2)
    base = lerp(col("d8c19a"), col("c3a678"), pat * 0.7 + n * 0.3)
    save("linoleum", base, n * 0.2 + pat * 0.05, 2.0)


# ---------------------------------------------------------------- стены и потолок

def wallpaper():
    """Пастельные обои: мягкие вертикальные полосы + мелкий цветочный узор."""
    stripes = 0.5 + 0.5 * np.sin(X * np.pi * 2 * 6)
    base = lerp(col("f6e6e0"), col("f0d7d2"), (stripes > 0.75).astype(float) * 0.8)
    # мелкие «цветочки» по сетке
    k = 12
    cx = (X * k) % 1.0 - 0.5
    cy = ((Y * k) + 0.5 * (np.floor(X * k) % 2)) % 1.0 - 0.5
    d = np.sqrt(cx ** 2 + cy ** 2)
    ang = np.arctan2(cy, cx)
    petal = 0.16 + 0.06 * np.cos(ang * 5)
    flower = d < petal
    base[flower] = lerp(base[flower], col("e6a7b4"), 0.55)
    base[d < 0.05] = col("f2c86b")
    paper = noise(64, 3, seed=12)
    base *= (0.96 + 0.04 * paper)[..., None]
    save("wallpaper", base, paper * 0.3 + flower * 0.1, 2.0)


def plaster(name, c, rough=1.0):
    n = noise(8, 6, seed=13)
    f = noise(128, 2, seed=14)
    base = np.ones((N, N, 3)) * col(c) * (0.94 + 0.06 * n)[..., None]
    save(name, base, n * 0.4 + f * 0.3 * rough, 2.0)


def soviet_wall():
    """Подъезд: низ — зелёная масляная краска, верх — белёный. Шов на 60% (текстура = 2.5 м)."""
    n = noise(16, 5, seed=15)
    crack = noise(32, 4, seed=16)
    top = lerp(col("efeee6"), col("d9d6c8"), n * 0.6)
    bottom = lerp(col("4f8a6b"), col("3f7257"), n * 0.5)
    t = (Y > 0.4).astype(float)
    base = lerp(top, bottom, t)
    line = np.abs(Y - 0.4) < 0.006
    base[line] = col("2c4f3b")
    peel = (crack > 0.82) & (Y > 0.4)
    base[peel] = lerp(base[peel], col("c9c5b5"), 0.8)
    save("soviet_wall", base, n * 0.3 + peel * 0.3, 3.0)


def concrete():
    n = noise(6, 6, seed=17)
    pores = (noise(200, 1, seed=18) > 0.86).astype(float)
    base = lerp(col("a4a29c"), col("85837d"), n)
    base *= (1 - 0.15 * pores)[..., None]
    save("concrete", base, n * 0.5 - pores * 0.3, 4.0)


def wood_dark():
    grain = noise(2, 4, seed=19)
    s = np.asarray(Image.fromarray((grain * 255).astype(np.uint8)).resize((N // 16, N)).resize((N, N)), float) / 255
    lines = 0.5 + 0.5 * np.sin((Y * 40 + s * 8) * np.pi * 2)
    base = lerp(col("6b4329"), col("4a2c1a"), lines * 0.4 + s * 0.4)
    save("wood_dark", base, lines * 0.2, 2.0)


# ---------------------------------------------------------------- улица (двор)

def asphalt():
    n = noise(8, 6, seed=20)
    grit = noise(256, 1, seed=21)
    # тёплый светлый асфальт (раньше был сине-серым и «грязным»)
    base = lerp(col("7a746d"), col("5e5953"), n * 0.6 + grit * 0.4)
    patches = noise(3, 3, seed=22) > 0.78
    base[patches] *= 0.93
    save("asphalt", base, grit * 0.5 + n * 0.2, 4.0)


def grass():
    n = noise(16, 6, seed=23)
    blades = noise(300, 1, seed=24)
    base = lerp(col("7cc94f"), col("44932f"), n * 0.5 + blades * 0.5)
    dry = noise(4, 3, seed=25) > 0.8
    base[dry] = lerp(base[dry], col("b5b05a"), 0.35)
    save("grass", base, blades * 0.7 + n * 0.3, 5.0)


def dirt():
    n = noise(10, 6, seed=26)
    peb = noise(180, 1, seed=27)
    base = lerp(col("a88a66"), col("7d634a"), n * 0.7 + peb * 0.3)
    save("dirt", base, n * 0.4 + (peb > 0.8) * 0.4, 4.0)


def panel_facade():
    """Фасад панельки: панели 3×? с швами, бежево-белые с подтёками."""
    k = 4
    gx = (X * k) % 1.0
    gy = (Y * k) % 1.0
    tx = np.floor(X * k).astype(int)
    ty = np.floor(Y * k).astype(int)
    var = rng.random((k, k))[ty, tx]
    n = noise(8, 5, seed=28)
    streak = np.asarray(Image.fromarray((noise(16, 2, seed=29) * 255).astype(np.uint8)).resize((N, N // 16)).resize((N, N)), float) / 255
    base = lerp(col("e4ddcf"), col("cfc6b3"), var * 0.5 + n * 0.3)
    base *= (1 - 0.12 * (streak > 0.7) * (gy < 0.7))[..., None]
    seam = (np.minimum(gx, 1 - gx) < 0.01) | (np.minimum(gy, 1 - gy) < 0.01)
    base[seam] = col("8d8678")
    h = n * 0.3
    h[seam] -= 0.6
    save("panel_facade", base, h, 3.0)


def paving():
    """Тротуарная плитка «кирпичик» — розовые, бежевые и серые камни ёлочкой-рядами."""
    rows, cols = 16, 8
    r = np.floor(Y * rows).astype(int)
    xs = (X * cols + (r % 2) * 0.5) % 1.0
    gy = (Y * rows) % 1.0
    edge = np.minimum(np.minimum(xs, 1 - xs) * 2, np.minimum(gy, 1 - gy))
    ci = (np.floor(X * cols + (r % 2) * 0.5)).astype(int) % cols
    pick = np.random.default_rng(41).integers(0, 10, (rows, cols))[r % rows, ci]
    palette = np.array([col("d9a79a"), col("cdb8a3"), col("b9b3ab"), col("c98f82"), col("e0cdb5")])
    base = palette[np.clip(pick // 2, 0, 4)]
    n = noise(24, 4, seed=42)
    base = base * (0.88 + 0.16 * n)[..., None]
    grout = edge < 0.07
    base[grout] = col("8a8379")
    save("paving", base, np.clip(edge / 0.12, 0, 1) * 0.8 + n * 0.2, 4.0)


def rubber():
    n = noise(180, 1, seed=30)
    base = lerp(col("d45a4a"), col("b94236"), n)
    save("rubber", base, n, 6.0)


def brick():
    rows, cols = 16, 8
    r = np.floor(Y * rows).astype(int)
    xs = (X * cols + (r % 2) * 0.5) % 1.0
    gy = (Y * rows) % 1.0
    edge = np.minimum(np.minimum(xs, 1 - xs) * 2, np.minimum(gy, 1 - gy))
    var = rng.random((rows, cols * 2))[r % rows, (np.floor(X * cols * 2)).astype(int) % (cols * 2)]
    n = noise(32, 3, seed=31)
    base = lerp(col("b5583d"), col("8e3e2b"), var * 0.6 + n * 0.3)
    mortar = edge < 0.06
    base[mortar] = col("cbc3b5")
    save("brick", base, np.clip(edge / 0.1, 0, 1) * 0.8 + n * 0.2, 5.0)


def metal_garage():
    """Крашеный гофро-металл гаража с ржавчиной."""
    ribs = 0.5 + 0.5 * np.sin(X * np.pi * 2 * 24)
    n = noise(8, 5, seed=32)
    rust = noise(6, 5, seed=33) > 0.68
    base = lerp(col("4c7fa0"), col("3b6a87"), n * 0.5)
    base[rust] = lerp(base[rust], col("8a4b25"), 0.75)
    save("metal_garage", base, ribs * 0.6 + n * 0.2, 4.0)


if __name__ == "__main__":
    parquet(); carpet(); linoleum(); wallpaper(); metro_tiles()
    tiles("bath_tiles", "cfe7ef", "bcdde8", 8, "e9eef0")
    tiles("bath_floor", "f0ece4", "6f7f8f", 8, "c9c5bd", checker=True)
    plaster("ceiling", "f7f5f0"); plaster("paint_white", "f1eee8"); plaster("paint_mint", "cfe6dc")
    soviet_wall(); concrete(); wood_dark()
    asphalt(); grass(); dirt(); panel_facade(); rubber(); brick(); metal_garage()
