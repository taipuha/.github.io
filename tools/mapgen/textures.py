"""Процедурные текстуры карты rp_nordgrad_summer (летний город).

Все изображения нарисованы этим кодом (шум, линии, текст шрифтом DejaVu);
чужие картинки и текстуры не используются. Результат - пары VTF + VMT.
"""

import math
import os
import shutil

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from vtf import FLAG_CLAMPS, FLAG_CLAMPT, FLAG_NOLOD, FLAG_NOMIP, write_vtf

FONT_PATHS = ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
              "C:/Windows/Fonts/DejaVuSans-Bold.ttf",
              "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf"]


def font(size):
    for path in FONT_PATHS:
        if os.path.isfile(path):
            return ImageFont.truetype(path, size)
    raise SystemExit("Не найден шрифт DejaVuSans-Bold.ttf")


# ---------------------------------------------------------------- шум ----

def rng_for(name):
    return np.random.default_rng(sum(ord(c) * (i + 7) for i, c in enumerate(name)))


def vnoise(rng, w, h, cx, cy):
    """Бесшовный value-noise 0..1 размером (h, w) с cx*cy ячейками."""
    grid = rng.random((cy, cx))
    xs = np.arange(w) * cx / w
    ys = np.arange(h) * cy / h
    x0, y0 = xs.astype(int), ys.astype(int)
    fx, fy = xs - x0, ys - y0
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    x1, y1 = (x0 + 1) % cx, (y0 + 1) % cy
    a = grid[np.ix_(y0, x0)]
    b = grid[np.ix_(y0, x1)]
    c = grid[np.ix_(y1, x0)]
    d = grid[np.ix_(y1, x1)]
    top = a + (b - a) * fx
    bottom = c + (d - c) * fx
    return top + (bottom - top) * fy[:, None]


def fbm(rng, w, h, cells, octaves=4, aspect=(1, 1)):
    total, amp, norm = 0, 1.0, 0.0
    for o in range(octaves):
        cx = max(1, int(cells * aspect[0] * 2 ** o))
        cy = max(1, int(cells * aspect[1] * 2 ** o))
        total = total + vnoise(rng, w, h, min(cx, w), min(cy, h)) * amp
        norm += amp
        amp *= 0.55
    return total / norm


def solid(w, h, color):
    return np.ones((h, w, 3), np.float32) * np.array(color, np.float32)


def shade(img, noise, amount):
    return img + ((noise - 0.5) * 2 * amount)[..., None]


def speckle(img, rng, density, delta):
    mask = rng.random(img.shape[:2]) < density
    img[mask] += delta
    return img


def clip8(img):
    return np.clip(np.round(img), 0, 255).astype(np.uint8)


# ------------------------------------------------------------ поверхности ----

def snow(name, base=(212, 223, 238), shadow=(184, 199, 224), size=512):
    rng = rng_for(name)
    drift = fbm(rng, size, size, 4, 4)
    img = solid(size, size, base)
    mix = np.clip((0.55 - drift) * 3, 0, 1)[..., None]
    img = img * (1 - mix) + np.array(shadow, np.float32) * mix
    img = shade(img, fbm(rng, size, size, 32, 3), 9)
    return speckle(img, rng, 0.006, 26)


def snow_path(name):
    rng = rng_for(name)
    img = snow(name, (178, 190, 208), (148, 160, 184))
    dirt = fbm(rng, 512, 512, 6, 4)
    img = img - np.clip(dirt - 0.55, 0, 1)[..., None] * np.array((110, 100, 92))
    pil = Image.fromarray(clip8(img))
    draw = ImageDraw.Draw(pil)
    for _ in range(46):
        x, y = rng.integers(0, 512, 2)
        dx, dy = 7, 14
        if rng.random() < 0.5:
            dx, dy = dy, dx
        for ox in (-512, 0, 512):
            for oy in (-512, 0, 512):
                draw.ellipse([x + ox - dx, y + oy - dy, x + ox + dx, y + oy + dy],
                             fill=(150, 160, 182))
    return np.asarray(pil, np.float32)


def asphalt(name, base=(54, 58, 66), size=512):
    """Тёмный зимний асфальт: шум, каменная крошка, подтаявшая грязь."""
    rng = rng_for(name)
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 8, 4), 9)
    dirt = fbm(rng, size, size, 5, 4)
    img = img - np.clip(dirt - 0.5, 0, 1)[..., None] * np.array((26, 24, 22))
    img = img + np.clip(0.62 - fbm(rng, size, size, 24, 3), 0, 1)[..., None] * 14
    for _ in range(2600):
        x, y = rng.integers(0, size, 2)
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                img[(y + oy) % size, (x + ox) % size] += rng.uniform(8, 26)
    return img


def roadline(name, base=(198, 184, 122), size=256):
    """Изношенная дорожная разметка."""
    rng = rng_for(name)
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 10, 3), 12)
    wear = fbm(rng, size, size, 14, 4)
    img = img - np.clip(wear - 0.45, 0, 1)[..., None] * np.array((120, 116, 104))
    return img


def grass(name, base=(88, 126, 64), size=512):
    """Летний газон: пятна разной зелени и мелкая травинка-шум."""
    rng = rng_for(name)
    img = solid(size, size, base)
    light = fbm(rng, size, size, 6, 4)
    dark = fbm(rng, size, size, 18, 4)
    img = img + np.clip(light - 0.45, 0, 1)[..., None] * np.array((34, 40, 8))
    img = img - np.clip(0.55 - dark, 0, 1)[..., None] * np.array((18, 30, 10))
    img = shade(img, fbm(rng, size, size, 32, 3), 10)
    img = speckle(img, rng, 0.02, 14)
    return img


def paving(name, size=512):
    """Светлая тротуарная плитка крупных плит."""
    return tiles(name, (172, 166, 154), (160, 154, 140), grout=(112, 108, 100),
                 tile=128, size=size)


def gravel(name, base=(148, 140, 128), size=512):
    """Мелкий гравий и утоптанная земля переулков."""
    rng = rng_for(name)
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 10, 4), 12)
    img = speckle(img, rng, 0.05, 22)
    img = speckle(img, rng, 0.03, -16)
    return img


def leaves(name, size=256):
    """Летняя листва деревьев и кустов."""
    rng = rng_for(name)
    img = Image.new("RGB", (size, size), (44, 84, 42))
    draw = ImageDraw.Draw(img)
    for _ in range(2200):
        x, y = rng.integers(0, size, 2)
        length = rng.integers(6, 14)
        ang = rng.uniform(0, 6.28)
        dx, dy = math.cos(ang) * length, math.sin(ang) * length
        g = int(rng.integers(88, 146))
        colour = (int(g * rng.uniform(0.45, 0.7)), g, int(g * rng.uniform(0.3, 0.5)))
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                draw.line([x + ox, y + oy, x + ox + dx, y + oy + dy],
                          fill=colour, width=2)
    return np.asarray(img, np.float32)


def flowers(name, size=256):
    """Клумба: зелень с мелкими яркими цветами."""
    rng = rng_for(name)
    img = solid(size, size, (62, 78, 46))
    img = shade(img, fbm(rng, size, size, 10, 3), 12)
    pil = Image.fromarray(clip8(img))
    draw = ImageDraw.Draw(pil)
    palette = [(238, 240, 230), (244, 200, 64), (214, 72, 84), (238, 150, 190),
               (150, 120, 220), (246, 140, 60)]
    for _ in range(420):
        x, y = rng.integers(0, size, 2)
        r = int(rng.integers(2, 5))
        c = palette[int(rng.integers(0, len(palette)))]
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                draw.ellipse([x + ox - r, y + oy - r, x + ox + r, y + oy + r], fill=c)
    return np.asarray(pil, np.float32)


def water(name, base=(104, 182, 226), size=512):
    """Летняя вода пруда и фонтанов."""
    rng = rng_for(name)
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 6, 4), 14)
    streak = fbm(rng, size, size, 4, 3) * 0 + rng.random((size, 1))
    img = img + np.clip(0.72 - streak, 0, 1)[..., None] * np.array((30, 36, 30))
    pil = Image.fromarray(clip8(img))
    draw = ImageDraw.Draw(pil)
    for _ in range(90):
        x, y = rng.integers(0, size, 2)
        ln = int(rng.integers(14, 60))
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                draw.line([x + ox, y + oy, x + ox + ln, y + oy],
                          fill=(178, 218, 240), width=2)
    return np.asarray(pil, np.float32)


def soil(name, base=(98, 74, 52), size=256):
    """Тёмная грядковая земля."""
    rng = rng_for(name)
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 8, 4), 14)
    img = speckle(img, rng, 0.03, 18)
    ly = (np.arange(size) % 32)
    img = img - np.where(ly < 3, 22, 0)[..., None]
    return img


def bricks(name, base, mortar=(166, 164, 164), bw=64, bh=24, size=512,
           variation=20, frost=0.0):
    rng = rng_for(name)
    rows = size // bh
    bh = size / rows
    cols = max(1, size // bw)
    bw = size / cols
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    row = (y // bh).astype(int) % rows
    xs = (x + (row % 2) * bw / 2) % size
    col = (xs // bw).astype(int) % cols
    tone = rng.normal(0, variation * 0.6, (rows, cols))
    hue = rng.normal(0, variation * 0.25, (rows, cols, 3))
    img = solid(size, size, base) + tone[row, col][..., None] + hue[row, col]
    ly = y % bh
    lx = xs % bw
    img += np.where(ly < 5, 14, 0)[..., None]
    img -= np.where(ly > bh - 7, 16, 0)[..., None]
    img = shade(img, fbm(rng, size, size, 48, 3), 18)
    joint = (ly < 3) | (lx < 3)
    img[joint] = np.array(mortar, np.float32) + rng.normal(0, 6, (joint.sum(), 1))
    if frost:
        frost_mask = np.clip((fbm(rng, size, size, 5, 4) - 0.6) * 4, 0, 1) * frost
        img = img * (1 - frost_mask[..., None]) + 214 * frost_mask[..., None]
    return img


def plaster(name, base, size=512, stain=14):
    rng = rng_for(name)
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 3, 5), stain)
    img = shade(img, fbm(rng, size, size, 64, 2), 7)
    drip = fbm(rng, size, size, 12, 3, aspect=(4, 0.5))
    img -= np.clip(drip - 0.62, 0, 1)[..., None] * 40
    return speckle(img, rng, 0.004, -14)


def planks(name, base, size=512, plank=64, knots=16, vertical=False):
    rng = rng_for(name)
    rows = size // plank
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    row = (y // plank).astype(int) % rows
    tone = rng.normal(0, 10, rows)
    img = solid(size, size, base) + tone[row][..., None]
    grain = fbm(rng, size, size, 6, 4, aspect=(0.5, 8))
    img = shade(img, grain, 26)
    ly = y % plank
    img += np.where(ly < 7, 16, 0)[..., None]
    img -= np.where(ly > plank - 10, 20, 0)[..., None]
    img[ly < 3] *= 0.45
    joints = rng.integers(0, size, rows)
    end = np.abs(x - joints[row]) < 2
    img[end] *= 0.55
    for _ in range(knots):
        cx, cy = rng.integers(0, size, 2)
        r = rng.integers(4, 9)
        d = ((x - cx) / 2.0) ** 2 + (y - cy) ** 2
        img[d < r * r] *= 0.68
    if vertical:
        img = img.swapaxes(0, 1)
    return img


def cobble(name, stone=(104, 110, 124), gap=(192, 202, 220), size=512, cells=9):
    rng = rng_for(name)
    step = size / cells
    pts, tones = [], []
    for j in range(cells):
        for i in range(cells):
            shift = step / 2 if j % 2 else 0
            pts.append((i * step + shift + rng.uniform(-0.22, 0.22) * step,
                        j * step + rng.uniform(-0.22, 0.22) * step))
            tones.append(rng.normal(0, 11))
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    d1 = np.full((size, size), 1e9, np.float32)
    d2 = d1.copy()
    owner = np.zeros((size, size), int)
    for k, (px, py) in enumerate(pts):
        dx = np.abs(x - px % size)
        dx = np.minimum(dx, size - dx)
        dy = np.abs(y - py % size)
        dy = np.minimum(dy, size - dy)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        owner = np.where(closer, k, owner)
        d1 = np.minimum(d1, d)
    edge = d2 - d1
    img = solid(size, size, stone) + np.array(tones)[owner][..., None]
    img += np.clip(edge - 4, 0, 14)[..., None] * 1.4 - 8
    img = shade(img, fbm(rng, size, size, 32, 3), 14)
    gaps = edge < 5
    img[gaps] = np.array(gap, np.float32) + rng.normal(0, 8, (gaps.sum(), 1))
    cover = np.clip((fbm(rng, size, size, 3, 4) - 0.56) * 5, 0, 1)[..., None]
    return img * (1 - cover) + np.array((206, 216, 234)) * cover


def stone_blocks(name, base=(120, 124, 132)):
    rng = rng_for(name)
    img = bricks(name, base, mortar=(86, 90, 98), bw=128, bh=64, variation=10)
    img = speckle(img, rng, 0.04, 22)
    return speckle(img, rng, 0.04, -22)


def concrete(name, base, panel=256, size=512):
    rng = rng_for(name)
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 4, 5), 16)
    img = shade(img, fbm(rng, size, size, 96, 2), 9)
    img = speckle(img, rng, 0.008, -26)
    y, x = np.mgrid[0:size, 0:size]
    seam = ((x % panel) < 3) | ((y % panel) < 3)
    img[seam] -= 30
    lit = (((x % panel) == 3) | ((y % panel) == 3))
    img[lit] += 16
    return img


def tiles(name, a, b=None, grout=(120, 126, 134), tile=64, size=256):
    rng = rng_for(name)
    y, x = np.mgrid[0:size, 0:size]
    ix, iy = x // tile, y // tile
    img = solid(size, size, a)
    if b is not None:
        img[(ix + iy) % 2 == 1] = b
    n = size // tile
    img += rng.normal(0, 4, (n, n))[iy, ix][..., None]
    img = shade(img, fbm(rng, size, size, 8, 4), 8)
    img += np.where((x % tile < 5) | (y % tile < 5), 10, 0)[..., None]
    img[(x % tile < 2) | (y % tile < 2)] = grout
    return img


def interior_wall(name, base, size=256):
    rng = rng_for(name)
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 4, 4), 6)
    y, x = np.mgrid[0:size, 0:size]
    img += np.where((x % 32) < 2, 5, 0)[..., None]
    return shade(img, fbm(rng, size, size, 64, 2), 4)


def roof(name, base, snowy=True, size=512):
    rng = rng_for(name)
    y, x = np.mgrid[0:size, 0:size]
    if snowy:
        img = snow(name, (206, 218, 236), (176, 192, 218))
        ly = y % 64
        img -= np.where(ly > 54, (ly - 54) * 5, 0)[..., None]
        # лёгкие проталины: сильный контраст даёт заметный повтор на крышах
        patch = np.clip((fbm(rng, size, size, 6, 4) - 0.72) * 3, 0, 0.45)[..., None]
        return img * (1 - patch) + np.array(base, np.float32) * patch
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 6, 4), 14)
    lx = x % 64
    img += np.where(lx < 4, 34, 0)[..., None]
    img -= np.where((lx >= 4) & (lx < 9), 24, 0)[..., None]
    return img


def metal(name, base, rivets=True, size=256):
    rng = rng_for(name)
    img = solid(size, size, base)
    img = shade(img, fbm(rng, size, size, 4, 5, aspect=(0.5, 6)), 14)
    img = speckle(img, rng, 0.01, 18)
    if rivets:
        pil = Image.fromarray(clip8(img))
        draw = ImageDraw.Draw(pil)
        for px in range(16, size, 64):
            for py in range(16, size, 64):
                draw.ellipse([px - 4, py - 4, px + 4, py + 4],
                             fill=tuple(int(c * 1.35) for c in base))
                draw.ellipse([px - 2, py - 2, px + 4, py + 4], fill=tuple(base))
        img = np.asarray(pil, np.float32)
    return img


def spruce(name, size=256):
    rng = rng_for(name)
    img = Image.new("RGB", (size, size), (24, 44, 40))
    draw = ImageDraw.Draw(img)
    for i in range(1500):
        x, y = rng.integers(0, size, 2)
        length = rng.integers(8, 18)
        ang = math.radians(rng.uniform(55, 125))
        dx, dy = math.cos(ang) * length, math.sin(ang) * length
        g = int(rng.integers(52, 92))
        colour = (int(g * 0.42), g, int(g * 0.82))
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                draw.line([x + ox, y + oy, x + ox + dx, y + oy + dy],
                          fill=colour, width=2)
    arr = np.asarray(img, np.float32).copy()
    cover = np.clip((fbm(rng, size, size, 8, 4) - 0.58) * 6, 0, 1)[..., None]
    return arr * (1 - cover) + np.array((198, 212, 230)) * cover


def bark(name):
    rng = rng_for(name)
    img = solid(256, 256, (72, 56, 48))
    img = shade(img, fbm(rng, 256, 256, 8, 4, aspect=(4, 0.6)), 34)
    return speckle(img, rng, 0.01, 40)


def carpet(name, base, edge):
    rng = rng_for(name)
    img = solid(256, 256, base)
    img = shade(img, fbm(rng, 256, 256, 64, 2), 12)
    y, x = np.mgrid[0:256, 0:256]
    lattice = (((x + y) % 64) < 4) | (((x - y) % 64) < 4)
    img[lattice] = img[lattice] * 0.6 + np.array(edge) * 0.4
    return img


def awning(name, a, b):
    rng = rng_for(name)
    y, x = np.mgrid[0:256, 0:256]
    img = solid(256, 256, a)
    img[(x // 32) % 2 == 1] = b
    return shade(img, fbm(rng, 256, 256, 16, 4), 14)


def crate(name):
    rng = rng_for(name)
    img = planks(name, (150, 112, 70), size=256, plank=32, knots=8, vertical=True)
    pil = Image.fromarray(clip8(img))
    draw = ImageDraw.Draw(pil)
    frame = (104, 74, 46)
    draw.rectangle([0, 0, 255, 255], outline=frame, width=22)
    draw.line([14, 14, 242, 242], fill=frame, width=22)
    draw.rectangle([20, 20, 235, 235], outline=(70, 50, 34), width=2)
    for p in (11, 244):
        for q in (11, 128, 244):
            draw.ellipse([p - 3, q - 3, p + 3, q + 3], fill=(60, 60, 66))
    return shade(np.asarray(pil, np.float32), fbm(rng, 256, 256, 32, 3), 10)


def ice(name):
    rng = rng_for(name)
    img = solid(512, 512, (128, 160, 190))
    img = shade(img, fbm(rng, 512, 512, 4, 5), 24)
    cover = np.clip((fbm(rng, 512, 512, 3, 5) - 0.52) * 5, 0, 1)[..., None]
    pil = Image.fromarray(clip8(img))
    draw = ImageDraw.Draw(pil)
    for _ in range(14):
        x, y = rng.integers(40, 470, 2).astype(float)
        ang = rng.uniform(0, 6.28)
        for _ in range(9):
            nx = x + math.cos(ang) * 24
            ny = y + math.sin(ang) * 24
            draw.line([x, y, nx, ny], fill=(196, 218, 236), width=1)
            x, y = nx, ny
            ang += rng.uniform(-0.6, 0.6)
    img = np.asarray(pil, np.float32)
    return img * (1 - cover) + np.array((208, 219, 237)) * cover


def books(name):
    rng = rng_for(name)
    img = Image.new("RGB", (256, 256), (58, 40, 28))
    draw = ImageDraw.Draw(img)
    palette = [(122, 40, 40), (40, 78, 110), (46, 98, 70), (150, 118, 60),
               (90, 60, 100), (168, 150, 122), (60, 62, 70)]
    for shelf in range(4):
        top = shelf * 64
        x = 3
        while x < 250:
            w = int(rng.integers(8, 19))
            h = int(rng.integers(40, 56))
            colour = palette[rng.integers(0, len(palette))]
            draw.rectangle([x, top + 58 - h, min(x + w, 252), top + 58], fill=colour)
            draw.line([x + 2, top + 66 - h, min(x + w, 252) - 2, top + 66 - h],
                      fill=(214, 190, 120), width=2)
            x += w + 2
        draw.rectangle([0, top + 59, 255, top + 63], fill=(104, 74, 48))
    return np.asarray(img, np.float32)


def flat_glow(colour, size=64):
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    d = np.hypot(x - size / 2, y - size / 2) / size
    return solid(size, size, colour) + (0.35 - d)[..., None] * 60


def glass_pane():
    rng = rng_for("glass")
    y, x = np.mgrid[0:256, 0:256].astype(np.float32)
    streak = np.clip(np.sin((x + y) / 24) - 0.8, 0, 1) * 5
    rgb = solid(256, 256, (150, 186, 214)) + streak[..., None] * 55
    alpha = 46 + streak * 46 + (fbm(rng, 256, 256, 8, 3) - 0.5) * 20
    return np.dstack([rgb, alpha])


def flag(name):
    img = Image.new("RGB", (512, 256), (34, 74, 122))
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 170, 511, 255], fill=(230, 236, 244))
    snowflake(draw, 256, 96, 70, (240, 246, 252), 9)
    return np.asarray(img, np.float32)


def snowflake(draw, cx, cy, r, fill, width):
    for k in range(6):
        a = math.radians(60 * k + 30)
        ex, ey = cx + math.cos(a) * r, cy + math.sin(a) * r
        draw.line([cx, cy, ex, ey], fill=fill, width=width)
        for frac in (0.55,):
            mx, my = cx + math.cos(a) * r * frac, cy + math.sin(a) * r * frac
            for side in (-1, 1):
                b = a + side * math.radians(48)
                draw.line([mx, my, mx + math.cos(b) * r * 0.3,
                           my + math.sin(b) * r * 0.3], fill=fill, width=width - 3)


def fit_text(draw, text, box_w, box_h, start=96):
    size = start
    while size > 10:
        f = font(size)
        left, top, right, bottom = draw.textbbox((0, 0), text, font=f)
        if right - left <= box_w and bottom - top <= box_h:
            return f, right - left, bottom - top, left, top
        size -= 2
    f = font(10)
    left, top, right, bottom = draw.textbbox((0, 0), text, font=f)
    return f, right - left, bottom - top, left, top


def sign(text, w=512, h=128, bg=(28, 52, 82), fg=(240, 244, 250),
         border=(196, 208, 224), sub=None):
    img = Image.new("RGB", (w, h), bg)
    draw = ImageDraw.Draw(img)
    draw.rectangle([4, 4, w - 5, h - 5], outline=border, width=4)
    main_h = h - 36 if not sub else h - 62
    f, tw, th, left, top = fit_text(draw, text, w - 36, main_h, int(h * 0.62))
    y = (h - th) // 2 if not sub else 18
    draw.text(((w - tw) // 2 - left, y - top), text, font=f, fill=fg)
    if sub:
        f2, tw2, th2, l2, t2 = fit_text(draw, sub, w - 40, 28, 30)
        draw.text(((w - tw2) // 2 - l2, h - 42 - t2), sub, font=f2, fill=border)
    return np.asarray(img, np.float32)


def clock_face():
    img = Image.new("RGB", (256, 256), (46, 54, 70))
    draw = ImageDraw.Draw(img)
    draw.ellipse([6, 6, 249, 249], fill=(238, 232, 210), outline=(150, 120, 60),
                 width=9)
    for i in range(1, 13):
        a = math.radians(i * 30 - 90)
        f = font(24)
        t = str(i)
        left, top, right, bottom = draw.textbbox((0, 0), t, font=f)
        cx, cy = 128 + math.cos(a) * 92, 128 + math.sin(a) * 92
        draw.text((cx - (right - left) / 2 - left, cy - (bottom - top) / 2 - top),
                  t, font=f, fill=(40, 40, 48))
    for angle, length, width in ((305, 52, 10), (60, 80, 6)):
        a = math.radians(angle - 90)
        draw.line([128, 128, 128 + math.cos(a) * length,
                   128 + math.sin(a) * length], fill=(30, 30, 36), width=width)
    draw.ellipse([119, 119, 137, 137], fill=(150, 120, 60))
    return np.asarray(img, np.float32)


def poster(title, lines, bg=(232, 226, 210), accent=(40, 80, 130)):
    img = Image.new("RGB", (256, 256), bg)
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 0, 255, 54], fill=accent)
    f, tw, th, left, top = fit_text(draw, title, 232, 34, 30)
    draw.text((128 - tw / 2 - left, 27 - th / 2 - top), title, font=f,
              fill=(244, 244, 246))
    y = 72
    for line in lines:
        f, tw, th, left, top = fit_text(draw, line, 228, 24, 22)
        draw.text((14 - left, y - top), line, font=f, fill=(44, 42, 40))
        y += 34
    snowflake(draw, 222, 222, 20, accent, 5)
    return np.asarray(img, np.float32)


def cross_sign():
    img = Image.new("RGB", (256, 256), (238, 240, 244))
    draw = ImageDraw.Draw(img)
    draw.rectangle([4, 4, 251, 251], outline=(170, 34, 40), width=8)
    draw.rectangle([98, 36, 158, 220], fill=(196, 36, 42))
    draw.rectangle([36, 98, 220, 158], fill=(196, 36, 42))
    return np.asarray(img, np.float32)


# ------------------------------------------------------------------ небо ----

def _hash3(ix, iy, iz):
    h = (ix * 374761393 + iy * 668265263 + iz * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise3(p):
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dz in (0, 1):
        for dy in (0, 1):
            for dx in (0, 1):
                wx = f[..., 0] if dx else 1 - f[..., 0]
                wy = f[..., 1] if dy else 1 - f[..., 1]
                wz = f[..., 2] if dz else 1 - f[..., 2]
                out = out + _hash3(i[..., 0] + dx, i[..., 1] + dy,
                                   i[..., 2] + dz) * wx * wy * wz
    return out


SKY_HORIZON = np.array((188, 216, 238), np.float32)
SKY_ZENITH = np.array((72, 144, 224), np.float32)


def sky_colour(d):
    """d: (..., 3) - направления (z вверх)."""
    d = d / np.linalg.norm(d, axis=-1, keepdims=True)
    x, y, z = d[..., 0], d[..., 1], d[..., 2]
    t = np.clip(z, 0, 1) ** 0.62
    col = SKY_HORIZON * (1 - t[..., None]) + SKY_ZENITH * t[..., None]
    horiz = np.hypot(x, y) + 1e-6
    west = np.clip(-x / horiz * 0.9 - y / horiz * 0.35, 0, 1) ** 3
    glow = np.exp(-((z - 0.07) / 0.085) ** 2) * west
    col = col + glow[..., None] * np.array((40, 22, 4), np.float32)
    p = d * np.array((3.2, 3.2, 9.0))
    cloud = noise3(p) * 0.55 + noise3(p * 2.3 + 11) * 0.3 + noise3(p * 5.1 + 3) * 0.15
    cloud = np.clip((cloud - 0.52) * 3.2, 0, 1) * np.clip(z * 6, 0, 1) * \
        np.clip(1.25 - z, 0, 1)
    cloud_col = np.array((242, 248, 253), np.float32) + glow[..., None] * \
        np.array((24, 12, 2), np.float32)
    col = col * (1 - cloud[..., None] * 0.75) + cloud_col * cloud[..., None] * 0.75
    az = np.arctan2(y, x)
    ring = np.stack([np.cos(az), np.sin(az), np.zeros_like(az)], axis=-1)
    hills = 0.004 + 0.018 * noise3(ring * 2.6 + 40) + 0.006 * noise3(ring * 9 + 7)
    far = z < hills
    col[far] = np.array((154, 184, 150), np.float32)
    teeth = np.abs(((az * 95 / math.pi) % 1.0) - 0.5) * 2
    size = noise3(ring * 40 + 90)
    forest = 0.003 + 0.008 * noise3(ring * 5 + 3) + (1 - teeth) * (0.002 + 0.007 * size)
    near = z < forest
    col[near] = np.array((98, 142, 104), np.float32)
    ground = z < -0.004
    col[ground] = np.array((116, 146, 112), np.float32)
    return col


def sky_face(face, size=512):
    cols, rows = np.meshgrid(np.arange(size), np.arange(size))
    s = 2 * (cols + 0.5) / size - 1
    t = 1 - 2 * (rows + 0.5) / size
    one = np.ones_like(s)
    d = {"rt": (one, -s, t), "lf": (-one, s, t), "bk": (s, one, t),
         "ft": (-s, -one, t), "up": (-t, -s, one), "dn": (t, -s, -one)}[face]
    return sky_colour(np.stack(d, axis=-1))


# ------------------------------------------------------------- материалы ----

class Material:
    def __init__(self, name, image, surfaceprop="default", shader="LightmappedGeneric",
                 scale=0.25, extra=None, alpha=False, flags=0):
        self.name = "nordgrad/" + name
        self.image = image
        self.surfaceprop = surfaceprop
        self.shader = shader
        self.scale = scale
        self.extra = extra or {}
        self.alpha = alpha
        self.flags = flags
        self.size = (256, 256)


def catalogue():
    """Список всех материалов карты (кроме табличек, их добавляет карта)."""
    m = []

    def add(name, image, *args, **kwargs):
        m.append(Material(name, image, *args, **kwargs))

    add("grass", lambda: grass("grass"), "grass", scale=0.5)
    add("paving", lambda: paving("paving"), "concrete", scale=0.3)
    add("gravel", lambda: gravel("gravel"), "dirt", scale=0.375)
    add("leaves", lambda: leaves("leaves"), "default", scale=0.5)
    add("flowers", lambda: flowers("flowers"), "dirt", scale=0.375)
    add("water", lambda: water("water"), "water", scale=0.375)
    add("soil", lambda: soil("soil"), "dirt", scale=0.375)
    add("cobble", lambda: cobble("cobble"), "concrete", scale=0.3)
    add("stone", lambda: stone_blocks("stone"), "concrete")
    add("brick_red", lambda: bricks("brick_red", (132, 74, 66)), "brick")
    add("brick_dark", lambda: bricks("brick_dark", (94, 72, 70), (128, 126, 128)),
        "brick")
    add("brick_yellow", lambda: bricks("brick_yellow", (176, 142, 96)), "brick")
    add("plaster_blue", lambda: plaster("plaster_blue", (104, 130, 158)), "plaster")
    add("plaster_cream", lambda: plaster("plaster_cream", (188, 170, 134)), "plaster")
    add("plaster_green", lambda: plaster("plaster_green", (106, 138, 122)), "plaster")
    add("plaster_rose", lambda: plaster("plaster_rose", (166, 116, 108)), "plaster")
    add("plaster_white", lambda: plaster("plaster_white", (200, 206, 214)), "plaster")
    add("wood_red", lambda: planks("wood_red", (128, 66, 54)), "wood")
    add("wood_blue", lambda: planks("wood_blue", (78, 104, 132)), "wood")
    add("wood_logs", lambda: planks("wood_logs", (112, 80, 56), plank=48), "wood")
    add("wood_floor", lambda: planks("wood_floor", (140, 102, 68), plank=64), "wood")
    add("wood_dark", lambda: planks("wood_dark", (84, 58, 42), plank=128,
                                    knots=4), "wood")
    add("trim_white", lambda: planks("trim_white", (206, 212, 220), size=256,
                                     plank=128, knots=0), "wood")
    add("concrete", lambda: concrete("concrete", (126, 130, 138)), "concrete")
    add("concrete_floor", lambda: concrete("concrete_floor", (102, 104, 110)),
        "concrete")
    add("tile_floor", lambda: tiles("tile_floor", (186, 190, 196), (128, 138, 152)),
        "tile")
    add("tile_white", lambda: tiles("tile_white", (214, 222, 224), tile=32), "tile")
    add("wall_warm", lambda: interior_wall("wall_warm", (200, 182, 150)), "plaster")
    add("wall_blue", lambda: interior_wall("wall_blue", (136, 154, 174)), "plaster")
    add("wall_green", lambda: interior_wall("wall_green", (168, 194, 182)), "plaster")
    add("ceiling", lambda: interior_wall("ceiling", (188, 188, 184)), "plaster")
    add("roof_red", lambda: roof("roof_red", (116, 58, 50), snowy=False), "metal")
    add("roof_green", lambda: roof("roof_green", (86, 128, 106), snowy=False), "metal")
    add("metal", lambda: metal("metal", (116, 122, 132)), "metal")
    add("metal_dark", lambda: metal("metal_dark", (62, 66, 76), rivets=False), "metal")
    add("metal_red", lambda: metal("metal_red", (142, 46, 42), rivets=False), "metal")
    add("metal_green", lambda: metal("metal_green", (68, 108, 88)), "metal")
    add("bark", lambda: bark("bark"), "wood")
    add("carpet_red", lambda: carpet("carpet_red", (116, 34, 40), (196, 160, 90)),
        "carpet")
    add("carpet_blue", lambda: carpet("carpet_blue", (36, 60, 100), (170, 180, 200)),
        "carpet")
    add("awning_red", lambda: awning("awning_red", (150, 48, 46), (220, 222, 228)),
        "carpet")
    add("awning_blue", lambda: awning("awning_blue", (48, 84, 130), (220, 222, 228)),
        "carpet")
    add("awning_green", lambda: awning("awning_green", (52, 108, 82), (220, 222, 228)),
        "carpet")
    add("crate", lambda: crate("crate"), "wood")
    add("books", lambda: books("books"), "wood")
    add("flag", lambda: flag("flag"), "carpet")
    # Светящиеся поверхности - только "самосветящиеся" (UnlitGeneric). Свет дают
    # энтити light: texlight-ы vrad при касающихся гранях давали NaN.
    add("clock", clock_face, "wood", shader="UnlitGeneric")
    add("lamp_glow", lambda: flat_glow((255, 214, 142)), "glass",
        shader="UnlitGeneric")
    add("panel_glow", lambda: flat_glow((240, 238, 224)), "glass",
        shader="UnlitGeneric")
    add("bulb_red", lambda: flat_glow((236, 60, 56)), "glass", shader="UnlitGeneric")
    add("bulb_green", lambda: flat_glow((70, 216, 110)), "glass",
        shader="UnlitGeneric")
    add("bulb_blue", lambda: flat_glow((80, 140, 250)), "glass",
        shader="UnlitGeneric")
    add("bulb_yellow", lambda: flat_glow((255, 206, 66)), "glass",
        shader="UnlitGeneric")
    add("screen", lambda: flat_glow((62, 108, 140)), "glass", shader="UnlitGeneric")
    add("glass", glass_pane, "glass", alpha=True,
        extra={"$translucent": "1"})
    return m


def sky_materials():
    out = []
    for face in ("rt", "lf", "bk", "ft", "up", "dn"):
        out.append(Material("sky_" + face, (lambda f=face: sky_face(f)),
                            shader="UnlitGeneric",
                            flags=FLAG_CLAMPS | FLAG_CLAMPT | FLAG_NOMIP | FLAG_NOLOD,
                            extra={"$nofog": "1", "$ignorez": "1"}))
    return out


def write_materials(materials, out_dir):
    """Пишет VTF + VMT в out_dir/nordgrad (и VMT неба в out_dir/skybox)."""
    # Папка nordgrad целиком принадлежит генератору - убираем устаревшие файлы.
    shutil.rmtree(os.path.join(out_dir, "nordgrad"), ignore_errors=True)
    os.makedirs(os.path.join(out_dir, "nordgrad"))
    skybox_dir = os.path.join(out_dir, "skybox")
    os.makedirs(skybox_dir, exist_ok=True)
    for mat in materials:
        img = clip8(mat.image())
        mat.size = (img.shape[1], img.shape[0])
        base = mat.name
        write_vtf(os.path.join(out_dir, base + ".vtf"), img, alpha=mat.alpha,
                  flags=mat.flags)
        lines = ['"%s"' % mat.shader, "{", '\t"$basetexture" "%s"' % base]
        if mat.shader == "LightmappedGeneric":
            lines.append('\t"$surfaceprop" "%s"' % mat.surfaceprop)
        for key, value in mat.extra.items():
            lines.append('\t"%s" "%s"' % (key, value))
        lines.append("}")
        with open(os.path.join(out_dir, base + ".vmt"), "w", encoding="utf-8",
                  newline="\n") as f:
            f.write("\n".join(lines) + "\n")
        if base.startswith("nordgrad/sky_"):
            face = base.rsplit("_", 1)[1]
            with open(os.path.join(skybox_dir, "nordgrad_sky" + face + ".vmt"), "w",
                      encoding="utf-8", newline="\n") as f:
                f.write('"UnlitGeneric"\n{\n\t"$basetexture" "%s"\n\t"$nofog" "1"\n'
                        '\t"$ignorez" "1"\n}\n' % base)

