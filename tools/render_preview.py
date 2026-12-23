#!/usr/bin/env python3
"""Программный предпросмотр скомпилированной карты (numpy + Pillow).

Это НЕ скриншот из игры: рисуются только браши, свои текстуры, лайтмапы и
приближённый туман. Модели (двери-пропы, декорации) не отображаются - двери
показаны плоскими щитами. Нужен, чтобы проверить карту без запуска игры.

    python3 tools/render_preview.py map.bsp [-m map/materials] [-o папка]
"""

import argparse
import math
import os
import re
import struct
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "mapgen"))

import physcollide as pc  # noqa: E402
import textures  # noqa: E402
from vtf import read_vtf  # noqa: E402

FOG_COLOR = np.array((132, 148, 178), np.float32)
FOG_START, FOG_END, FOG_MAX = 900.0, 7800.0, 0.62
SURF_SKY, SURF_TRANS, SURF_NODRAW = 0x6, 0x10, 0x80

VIEWS = {
    # имя: (позиция, курс, наклон вниз, поле зрения)
    "overview": ((-150, -1650, 900), 86, 27, 80),
    "square": ((200, -520, 210), 112, 6, 85),
    "city_hall": ((60, 380, 72), 92, -12, 80),
    "north_street": ((-1900, 610, 72), 8, -3, 80),
    "police": ((-1000, 560, 90), 112, -4, 80),
    "police_cells": ((-1000, 1110, 80), 163, 6, 95),
    "police_lobby": ((-990, 860, 80), 150, 6, 95),
    "hospital_ward": ((1530, 860, 90), 55, 10, 95),
    "cafe": ((-70, -860, 80), 232, 8, 95),
    "apartments": ((-1300, -560, 110), 233, -4, 80),
    "market": ((1640, -330, 110), 33, 6, 80),
    "park": ((-300, 1520, 110), 40, 2, 80),
    "top": ((0, -1, 9400), 90, 89.9, 32),
    "mchs": ((-1180, -360, 100), 145, 8, 95),
    "dispatch": ((-1180, 200, 90), 160, 10, 95),
    "bank": ((990, 0, 90), 40, 8, 95),
    "gun_shop": ((990, -390, 90), 40, 8, 95),
    "grocery": ((80, -860, 90), -40, 8, 95),
    "city_hall_1f": ((-420, 860, 90), 45, 6, 95),
    "city_hall_2f": ((-420, 860, 234), 45, 8, 95),
    "hospital": ((900, 650, 110), 50, -2, 85),
    "warehouse": ((180, -1310, 125), 208, 8, 80),
    "garages": ((-1536, -1450, 130), 270, 4, 85),
    "rink": ((-2060, -420, 160), 120, 10, 85),
    "houses": ((1840, -760, 150), -52, 6, 85),
    "flat": ((-1770, -860, 90), 215, 14, 95),
    "kiosk": ((-200, -560, 90), 148, -2, 85),
    "mayor": ((-130, 1215, 236), 118, 8, 95),
    "cell": ((-1330, 1180, 80), 40, 6, 100),
}


class Scene:
    def __init__(self, path, material_dir):
        bsp = pc.BSP(path)
        self.g = g = pc.load_geometry(bsp)
        verts = np.frombuffer(bsp.lump(3), np.float32).reshape(-1, 3)
        edges = np.frombuffer(bsp.lump(12), np.uint16).reshape(-1, 2)
        surfedges = np.frombuffer(bsp.lump(13), np.int32)
        light = np.frombuffer(bsp.lump(8), np.uint8).reshape(-1, 4)
        exp = light[:, 3].astype(np.int8).astype(np.float32)
        self.light = light[:, :3].astype(np.float32) * np.power(2.0, exp)[:, None] / 255
        texinfo = np.frombuffer(bsp.lump(6), np.uint8).reshape(-1, 72)
        self.tv = texinfo[:, :32].copy().view(np.float32).reshape(-1, 2, 4)
        self.lv = texinfo[:, 32:64].copy().view(np.float32).reshape(-1, 2, 4)
        flags = texinfo[:, 64:68].copy().view(np.int32).ravel()
        tdi = texinfo[:, 68:72].copy().view(np.int32).ravel()

        self.faces = []
        blob = bsp.lump(7)
        for i in range(len(blob) // 56):
            (planenum, side, _, first, num, ti, _, _, styles, lightofs, _, m0, m1,
             s0, s1) = struct.unpack_from("<HBBihhhh4sif2i2i", blob, i * 56)
            if flags[ti] & SURF_NODRAW:
                continue
            idx = []
            for k in range(first, first + num):
                e = surfedges[k]
                idx.append(edges[e][0] if e >= 0 else edges[-e][1])
            normal = np.array(g["planes"][planenum][:3])  # уже с учётом side
            name = g["texnames"][g["texdata"][tdi[ti]][3]].lower()
            if name.startswith("tools/") and not flags[ti] & SURF_SKY:
                continue  # триггеры, осадки и т.п. в игре не видны
            face = {"pts": verts[idx].astype(np.float64), "n": normal, "ti": ti,
                    "name": name, "flags": flags[ti], "tdi": tdi[ti]}
            if lightofs >= 0 and styles[0] != 255:
                w, h = s0 + 1, s1 + 1
                start = lightofs // 4
                if start + w * h <= len(self.light):  # без vrad лайтмапов нет
                    face["lm"] = self.light[start:start + w * h].reshape(h, w, 3)
                    face["mins"] = (m0, m1)
            self.faces.append(face)

        self.textures = {}
        self.material_dir = material_dir
        self.add_doors(bsp.lump(0).decode("utf-8", "replace"))

    def add_doors(self, entity_text):
        for block in re.findall(r"\{([^{}]*)\}", entity_text):
            kv = dict(re.findall(r'"([^"]+)"\s+"([^"]*)"', block))
            if kv.get("classname") != "prop_door_rotating":
                continue
            x, y, z = map(float, kv["origin"].split())
            yaw = math.radians(float(kv["angles"].split()[1]) + 90)
            d = np.array((math.cos(yaw), math.sin(yaw), 0))
            n = np.array((-d[1], d[0], 0))
            for side in (1, -1):
                o = np.array((x, y, z)) + n * side
                pts = np.array([o + (0, 0, -54), o + d * 47 + (0, 0, -54),
                                o + d * 47 + (0, 0, 54), o + (0, 0, 54)])
                self.faces.append({"pts": pts, "n": n * side, "flat": (92, 70, 54),
                                   "flags": 0, "name": "door"})

    def texture(self, name):
        if name not in self.textures:
            path = os.path.join(self.material_dir, name + ".vtf")
            if os.path.isfile(path):
                img = read_vtf(path).astype(np.float32)
                vmt = open(os.path.join(self.material_dir, name + ".vmt"),
                           encoding="utf-8").read()
                levels = [img]
                while min(levels[-1].shape[:2]) > 1:
                    a = levels[-1]
                    levels.append((a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] +
                                   a[1::2, 1::2]) / 4)
                self.textures[name] = (levels, "UnlitGeneric" in vmt)
            else:
                self.textures[name] = None
        return self.textures[name]


def camera_basis(yaw, pitch):
    y, p = math.radians(yaw), math.radians(pitch)
    f = np.array((math.cos(p) * math.cos(y), math.cos(p) * math.sin(y),
                  -math.sin(p)))
    r = np.array((math.sin(y), -math.cos(y), 0.0))
    u = np.cross(r, f)
    return r, u, f


def clip_near(pts_cam, near=4.0):
    out = []
    n = len(pts_cam)
    for i in range(n):
        a, b = pts_cam[i], pts_cam[(i + 1) % n]
        ina, inb = a[2] >= near, b[2] >= near
        if ina:
            out.append(a)
        if ina != inb:
            t = (near - a[2]) / (b[2] - a[2])
            out.append(a + (b - a) * t)
    return out


def raster(tri_screen, tri_attr, width, height):
    """Возвращает индексы пикселей и атрибуты (перспективно-корректно)."""
    (x0, y0, z0), (x1, y1, z1), (x2, y2, z2) = tri_screen
    xmin = max(int(math.floor(min(x0, x1, x2))), 0)
    xmax = min(int(math.ceil(max(x0, x1, x2))), width - 1)
    ymin = max(int(math.floor(min(y0, y1, y2))), 0)
    ymax = min(int(math.ceil(max(y0, y1, y2))), height - 1)
    if xmin > xmax or ymin > ymax:
        return None
    den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
    if abs(den) < 1e-9:
        return None
    xs = np.arange(xmin, xmax + 1) + 0.5
    ys = np.arange(ymin, ymax + 1) + 0.5
    gx, gy = np.meshgrid(xs, ys)
    w0 = ((y1 - y2) * (gx - x2) + (x2 - x1) * (gy - y2)) / den
    w1 = ((y2 - y0) * (gx - x2) + (x0 - x2) * (gy - y2)) / den
    w2 = 1 - w0 - w1
    inside = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
    if not inside.any():
        return None
    w0, w1, w2 = w0[inside], w1[inside], w2[inside]
    iz = w0 / z0 + w1 / z1 + w2 / z2
    attr = ((w0 / z0)[:, None] * tri_attr[0] + (w1 / z1)[:, None] * tri_attr[1] +
            (w2 / z2)[:, None] * tri_attr[2]) / iz[:, None]
    px = (gx[inside] - 0.5).astype(int)
    py = (gy[inside] - 0.5).astype(int)
    return py * width + px, 1 / iz, attr


def shade(scene, face, pos, dist, focal):
    if "flat" in face:
        base = np.tile(np.array(face["flat"], np.float32), (len(pos), 1))
        return base * 0.75, np.ones(len(pos))
    tex = scene.texture(face["name"])
    tv = scene.tv[face["ti"]]
    if tex is None:
        base = np.tile(np.array((255, 0, 255), np.float32), (len(pos), 1))
        unlit, alpha = True, np.ones(len(pos))
    else:
        levels, unlit = tex
        width = scene.g["texdata"][face["tdi"]][4]
        height = scene.g["texdata"][face["tdi"]][5]
        u = (pos @ tv[0, :3] + tv[0, 3]) / width
        v = (pos @ tv[1, :3] + tv[1, 3]) / height
        texels = dist / focal * np.linalg.norm(tv[0, :3])
        level = np.clip(np.log2(np.maximum(texels, 1)).astype(int), 0,
                        len(levels) - 1)
        rgba = np.empty((len(pos), 4), np.float32)
        for lv in np.unique(level):
            m = level == lv
            img = levels[lv]
            h, w = img.shape[:2]
            fx = (u[m] % 1) * w - 0.5
            fy = (v[m] % 1) * h - 0.5
            ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int)
            ax, ay = (fx - ix)[:, None], (fy - iy)[:, None]
            ix0, iy0 = ix % w, iy % h
            ix1, iy1 = (ix + 1) % w, (iy + 1) % h
            rgba[m] = (img[iy0, ix0] * (1 - ax) * (1 - ay) + img[iy0, ix1] * ax *
                       (1 - ay) + img[iy1, ix0] * (1 - ax) * ay +
                       img[iy1, ix1] * ax * ay)
        base, alpha = rgba[:, :3], rgba[:, 3] / 255
    if unlit or "lm" not in face:
        return base, alpha
    lm = face["lm"]
    lv = scene.lv[face["ti"]]
    h, w = lm.shape[:2]
    s = np.clip(pos @ lv[0, :3] + lv[0, 3] - face["mins"][0], 0, w - 1)
    t = np.clip(pos @ lv[1, :3] + lv[1, 3] - face["mins"][1], 0, h - 1)
    s0, t0 = np.floor(s).astype(int), np.floor(t).astype(int)
    s1, t1 = np.minimum(s0 + 1, w - 1), np.minimum(t0 + 1, h - 1)
    a, b = (s - s0)[:, None], (t - t0)[:, None]
    light = (lm[t0, s0] * (1 - a) * (1 - b) + lm[t0, s1] * a * (1 - b) +
             lm[t1, s0] * (1 - a) * b + lm[t1, s1] * a * b)
    linear = (base / 255) ** 2.2 * light
    return np.clip(linear, 0, 1) ** (1 / 2.2) * 255, alpha


def fogged(color, dist):
    f = np.clip((dist - FOG_START) / (FOG_END - FOG_START), 0, 1) * FOG_MAX
    return color * (1 - f[:, None]) + FOG_COLOR * f[:, None]


def render(scene, pos, yaw, pitch, fov, width=1280, height=720, ss=2, fog=True):
    W, H = width * ss, height * ss
    r, u, f = camera_basis(yaw, pitch)
    basis = np.array((r, u, f))
    eye = np.array(pos, np.float64)
    focal = (W / 2) / math.tan(math.radians(fov) / 2)
    zbuf = np.full(W * H, np.inf)
    face_id = np.full(W * H, -1)
    world = np.zeros((W * H, 3))
    translucent = []

    def triangles(face):
        rel = face["pts"] - eye
        cam = rel @ basis.T
        poly = [np.concatenate((c, p)) for c, p in zip(cam, face["pts"])]
        poly = clip_near(poly)
        if len(poly) < 3:
            return
        screen = [(W / 2 + focal * p[0] / p[2], H / 2 - focal * p[1] / p[2], p[2])
                  for p in poly]
        for i in range(1, len(poly) - 1):
            yield ((screen[0], screen[i], screen[i + 1]),
                   np.array((poly[0][3:], poly[i][3:], poly[i + 1][3:])))

    for fi, face in enumerate(scene.faces):
        if np.dot(eye - face["pts"][0], face["n"]) <= 0:
            continue
        if face["flags"] & SURF_TRANS:
            translucent.append(fi)
            continue
        for tri, attr in triangles(face):
            hit = raster(tri, attr, W, H)
            if hit is None:
                continue
            idx, z, attr_px = hit
            closer = z < zbuf[idx] - 1e-4
            idx = idx[closer]
            zbuf[idx] = z[closer]
            face_id[idx] = fi
            world[idx] = attr_px[closer]

    # небо для пустых пикселей и sky-граней
    image = np.zeros((W * H, 3), np.float32)
    sky = face_id < 0
    for fi, face in enumerate(scene.faces):
        if face["flags"] & SURF_SKY:
            sky |= face_id == fi
    ys, xs = np.divmod(np.nonzero(sky)[0], W)
    dirs = (f[None, :] + ((xs + 0.5 - W / 2) / focal)[:, None] * r[None, :] -
            ((ys + 0.5 - H / 2) / focal)[:, None] * u[None, :])
    image[sky] = textures.sky_colour(dirs)

    order = np.argsort(face_id, kind="stable")
    ids = face_id[order]
    starts = np.searchsorted(ids, np.arange(len(scene.faces)), "left")
    ends = np.searchsorted(ids, np.arange(len(scene.faces)), "right")
    for fi, face in enumerate(scene.faces):
        if face["flags"] & SURF_SKY or starts[fi] == ends[fi]:
            continue
        idx = order[starts[fi]:ends[fi]]
        p = world[idx]
        dist = np.linalg.norm(p - eye, axis=1)
        color, _ = shade(scene, face, p, dist, focal)
        image[idx] = fogged(color, dist) if fog else color

    translucent.sort(key=lambda i: -np.linalg.norm(
        scene.faces[i]["pts"].mean(axis=0) - eye))
    for fi in translucent:
        face = scene.faces[fi]
        for tri, attr in triangles(face):
            hit = raster(tri, attr, W, H)
            if hit is None:
                continue
            idx, z, p = hit
            vis = z < zbuf[idx] - 1e-4
            idx, p = idx[vis], p[vis]
            if not len(idx):
                continue
            dist = np.linalg.norm(p - eye, axis=1)
            color, alpha = shade(scene, face, p, dist, focal)
            color = fogged(color, dist) if fog else color
            image[idx] = image[idx] * (1 - alpha[:, None]) + color * alpha[:, None]

    image = np.clip(image, 0, 255).reshape(height, ss, width, ss, 3)
    return Image.fromarray(np.round(image.mean(axis=(1, 3))).astype(np.uint8))


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("bsp")
    ap.add_argument("-m", "--materials",
                    default=os.path.join(HERE, "..", "map", "materials"))
    ap.add_argument("-o", "--output", default=".")
    ap.add_argument("views", nargs="*", help="имена видов (по умолчанию все)")
    ap.add_argument("--width", type=int, default=1280)
    ap.add_argument("--ss", type=int, default=2)
    args = ap.parse_intermixed_args()
    scene = Scene(args.bsp, args.materials)
    os.makedirs(args.output, exist_ok=True)
    for name in args.views or VIEWS:
        pos, yaw, pitch, fov = VIEWS[name]
        img = render(scene, pos, yaw, pitch, fov, args.width,
                     args.width * 9 // 16, args.ss, fog=name != "top")
        path = os.path.join(args.output, name + ".jpg")
        img.save(path, quality=86)
        print(path)


if __name__ == "__main__":
    main()
