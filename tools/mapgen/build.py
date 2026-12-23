#!/usr/bin/env python3
"""Генератор карты rp_nordgrad_summer (летний северный город для DarkRP).

Создаёт из кода:
    map/rp_nordgrad_summer.vmf     - исходник карты (открывается в Hammer++)
    mapsrc/rp_nordgrad_summer/rp_nordgrad_summer.vmf - копия исходника
    map/materials/...              - свои текстуры (VTF + VMT)
    garrysmod/addons/darkrpmodification/lua/darkrp_modules/nordgrad_map/
        sv_mapdata.lua             - координаты камер, спавнов и декораций

Запуск:  python3 tools/mapgen/build.py [корень_репозитория]
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import textures  # noqa: E402
from vmf import (NODRAW, VMF, Fit, box, extrude, polyhedron,  # noqa: E402
                 pyramid)

MAP_NAME = "rp_nordgrad_summer"

SKY = "tools/toolsskybox"
CLIP = "tools/toolsplayerclip"
TRIGGER = "tools/toolstrigger"
T = 8          # толщина стен
STOREY = 144   # высота этажа (пол - пол)
FLOOR = 2      # уровень пола первого этажа

# Группы дверей - названия должны совпадать с darkrp_customthings/doorgroups.lua
G_POLICE = "Полиция"
G_MAYOR = "Мэрия"
G_MEDIC = "Больница"
G_RESCUE = "МЧС"
G_BANK = "Банк"
G_DISPATCH = "Диспетчерская"


def M(name):
    return name if "/" in name else "nordgrad/" + name


def split_openings(a0, a1, z0, z1, openings):
    """Разбивает стену (u, z) с прямоугольными проёмами на сплошные куски."""
    us = sorted({a0, a1} | {max(a0, min(a1, v)) for o in openings for v in o[:2]})
    pieces = []
    for u0, u1 in zip(us, us[1:]):
        if u1 - u0 < 0.5:
            continue
        mid = (u0 + u1) / 2
        z = z0
        for lo, hi in sorted((o[2], o[3]) for o in openings if o[0] < mid < o[1]):
            if lo > z + 0.5:
                pieces.append((u0, u1, z, min(lo, z1)))
            z = max(z, hi)
        if z < z1 - 0.5:
            pieces.append((u0, u1, z, z1))
    pieces.sort(key=lambda p: (p[2], p[3], p[0]))
    merged = []
    for p in pieces:
        last = merged[-1] if merged else None
        if last and last[2:] == p[2:] and abs(last[1] - p[0]) < 0.01:
            merged[-1] = (last[0], p[1], p[2], p[3])
        else:
            merged.append(p)
    return merged


def tile_rects(xs, ys, label):
    """Разбивает сетку на непересекающиеся прямоугольники с одинаковой меткой."""
    nx, ny = len(xs) - 1, len(ys) - 1
    grid = [[label((xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2)
             for i in range(nx)] for j in range(ny)]
    used = [[False] * nx for _ in range(ny)]
    out = []
    for j in range(ny):
        for i in range(nx):
            lab = grid[j][i]
            if used[j][i] or lab is None:
                continue
            i2 = i
            while i2 + 1 < nx and not used[j][i2 + 1] and grid[j][i2 + 1] == lab:
                i2 += 1
            j2 = j
            while j2 + 1 < ny and all(not used[j2 + 1][k] and grid[j2 + 1][k] == lab
                                      for k in range(i, i2 + 1)):
                j2 += 1
            for jj in range(j, j2 + 1):
                for kk in range(i, i2 + 1):
                    used[jj][kk] = True
            out.append((xs[i], ys[j], xs[i2 + 1], ys[j2 + 1], lab))
    return out


def rects_minus(rect, holes):
    x0, y0, x1, y1 = rect
    xs = sorted({x0, x1} | {v for h in holes for v in (h[0], h[2]) if x0 < v < x1})
    ys = sorted({y0, y1} | {v for h in holes for v in (h[1], h[3]) if y0 < v < y1})

    def label(cx, cy):
        if any(h[0] < cx < h[2] and h[1] < cy < h[3] for h in holes):
            return None
        return True

    return [r[:4] for r in tile_rects(xs, ys, label)]


class Town:
    def __init__(self):
        catalogue = textures.catalogue() + textures.sky_materials()
        catalogue.append(textures.Material(
            "gold", lambda: textures.metal("gold", (196, 156, 62), rivets=False),
            "metal"))
        self.materials = {m.name: m for m in catalogue}
        self.vmf = VMF(self.materials, "nordgrad_sky")
        self.rng = random.Random(2612)
        self.signs = 0
        self.door_count = 0
        self.ground_rects = []
        self.props = []
        self.spawns = {}
        self.jail = []
        self.dispatch_console = None

    # ================================================================ основа

    def box(self, x0, y0, z0, x1, y1, z1, mat, detail=True, **faces):
        faces = {k: (v if isinstance(v, Fit) else M(v)) for k, v in faces.items()}
        return self.vmf.add(box(x0, y0, z0, x1, y1, z1, M(mat), **faces), detail)

    def solid(self, x0, y0, z0, x1, y1, z1, mat, **faces):
        faces = {k: (v if isinstance(v, Fit) else M(v)) for k, v in faces.items()}
        return box(x0, y0, z0, x1, y1, z1, M(mat), **faces)

    def prism(self, base, offset, mat, caps=None, sides=None, detail=True):
        return self.vmf.add(extrude(base, offset, M(mat), M(caps) if caps else None,
                                    [M(s) for s in sides] if sides else None),
                            detail)

    def pyr(self, x, y, z0, half, z1, mat):
        return self.vmf.add(pyramid(x, y, z0, half, z1, M(mat)), True)

    def light(self, x, y, z, color, brightness):
        self.vmf.entity("light", origin="%g %g %g" % (x, y, z),
                        _light="%d %d %d %d" % (color + (brightness,)),
                        _constant_attn="0", _linear_attn="0", _quadratic_attn="1")

    def ground(self, x0, y0, x1, y1, mat):
        self.ground_rects.append((x0, y0, x1, y1, mat))

    def prop(self, model, x, y, z, yaw=0):
        """Декорация, которую создаёт серверный Lua (z - уровень пола под ней)."""
        self.props.append(("models/" + model + ".mdl", x, y, z, yaw))

    def spawn(self, group, x, y, z=FLOOR + 4):
        self.spawns.setdefault(group, []).append((x, y, z))

    # ================================================================ таблички

    def new_material(self, image_fn, size, shader="UnlitGeneric"):
        self.signs += 1
        mat = textures.Material("sign_%02d" % self.signs, image_fn, "metal",
                                shader=shader)
        mat.size = size
        self.materials[mat.name] = mat
        return mat.name

    def panel(self, facing, cx, cy, cz, width, height, material, depth=2,
              back="metal_dark"):
        """Плоская панель на стене; facing - куда смотрит лицевая сторона."""
        side = {"n": "north", "s": "south", "e": "east", "w": "west"}[facing]
        sign = 1 if facing in "ne" else -1
        if facing in "ns":
            x0, x1 = cx - width / 2, cx + width / 2
            y0, y1 = sorted((cy, cy + sign * depth))
        else:
            y0, y1 = cy - width / 2, cy + width / 2
            x0, x1 = sorted((cx, cx + sign * depth))
        self.box(x0, y0, cz - height / 2, x1, y1, cz + height / 2, back,
                 **{side: Fit(M(material))})

    def sign(self, facing, cx, cy, cz, text, width=256, tex=(512, 128), sub=None,
             bg=(28, 52, 82), fg=(240, 244, 250), depth=4):
        name = self.new_material(
            lambda: textures.sign(text, tex[0], tex[1], bg=bg, fg=fg, sub=sub), tex)
        self.panel(facing, cx, cy, cz, width, width * tex[1] / tex[0], name, depth)

    def poster(self, facing, cx, cy, cz, title, lines, size=64, accent=(40, 80, 130)):
        name = self.new_material(
            lambda: textures.poster(title, lines, accent=accent), (256, 256),
            shader="LightmappedGeneric")
        self.panel(facing, cx, cy, cz, size, size, name, depth=2, back="wood_dark")

    # ================================================================ двери

    def door(self, axis, mid, a0, a1, zf, double=False, title=None, group=None,
             nonownable=False, locked=False, skin=0):
        # Шарниры вплотную к краям проёма: иначе по краям полотна
        # остаются светящиеся щели (модель door01_left шириной 48).
        leaves = [(a0, 270 if axis == "x" else 0)]
        if double:
            leaves.append((a1, 90 if axis == "x" else 180))
        names = []
        for _ in leaves:
            self.door_count += 1
            names.append("door_%03d" % self.door_count)
        for i, (pos, yaw) in enumerate(leaves):
            x, y = (pos, mid) if axis == "x" else (mid, pos)
            z = zf + 54
            keys = {
                "targetname": names[i],
                "origin": "%g %g %g" % (x, y, z),
                "angles": "0 %d 0" % yaw,
                "axis": "%g %g %g, %g %g %g" % (x, y, z, x, y, z),
                "model": "models/props_c17/door01_left.mdl",
                "skin": str(skin), "hardware": "1", "speed": "100",
                "distance": "90", "returndelay": "-1", "opendir": "0",
                "spawnflags": str(8192 + (2048 if locked else 0)),
            }
            if double:
                keys["slavename"] = names[1 - i]
            if title:
                keys["DarkRPTitle"] = title
            if group:
                keys["DarkRPDoorGroup"] = group
            if nonownable:
                keys["DarkRPNonOwnable"] = "1"
            self.vmf.entity("prop_door_rotating", **keys)

    def brush_door(self, solids, movedir, title=None, group=None, locked=False,
                   lip=4, speed=90, nonownable=False):
        keys = {"movedir": movedir, "speed": str(speed), "lip": str(lip),
                "wait": "-1", "spawnflags": str(256 + 32 + (2048 if locked else 0)),
                "disablereceiveshadows": "0"}
        if title:
            keys["DarkRPTitle"] = title
        if group:
            keys["DarkRPDoorGroup"] = group
        if nonownable:
            keys["DarkRPNonOwnable"] = "1"
        self.vmf.entity("func_door", solids, **keys)

    # ================================================================ стены

    def wall_x(self, y0, y1, x0, x1, z0, z1, openings=(), south="plaster_white",
               north=None, jamb=None, detail=False):
        north = north or south
        jamb = jamb or south
        for u0, u1, zb, zt in split_openings(x0, x1, z0, z1, openings):
            self.box(u0, y0, zb, u1, y1, zt, jamb, detail=detail,
                     south=south, north=north)

    def wall_y(self, x0, x1, y0, y1, z0, z1, openings=(), west="plaster_white",
               east=None, jamb=None, detail=False):
        east = east or west
        jamb = jamb or west
        for u0, u1, zb, zt in split_openings(y0, y1, z0, z1, openings):
            self.box(x0, u0, zb, x1, u1, zt, jamb, detail=detail,
                     west=west, east=east)

    def iwall(self, axis, pos, a0, a1, zf, height, mat, doors=(), mat2=None):
        """Внутренняя стена вдоль оси axis; doors: (центр, параметры)."""
        openings = []
        for centre, kw in doors:
            half = 48 if kw.get("double") else 24
            openings.append((centre - half, centre + half, zf, zf + 110))
        args = (zf - FLOOR, zf + height, openings)
        if axis == "x":
            self.wall_x(pos - 4, pos + 4, a0, a1, *args, south=mat, north=mat2 or mat,
                        detail=True)
        else:
            self.wall_y(pos - 4, pos + 4, a0, a1, *args, west=mat, east=mat2 or mat,
                        detail=True)
        for centre, kw in doors:
            if kw.get("open"):
                continue
            half = 48 if kw.get("double") else 24
            opts = {k: v for k, v in kw.items() if k != "open"}
            self.door(axis, pos, centre - half, centre + half, zf, **opts)

    def window(self, axis, mid, outer, outward, a0, a1, zb, zt):
        def along(u0, u1, v0, v1, w0, w1, mat):
            if axis == "x":
                self.box(u0, v0, w0, u1, v1, w1, mat)
            else:
                self.box(v0, u0, w0, v1, u1, w1, mat)

        def frame(u0, u1, w0, w1, depth):
            v0, v1 = sorted((outer, outer + outward * depth))
            along(u0, u1, v0, v1, w0, w1, "trim_white")

        along(a0, a1, mid - 1, mid + 1, zb, zt, "glass")
        centre = (a0 + a1) / 2
        along(centre - 2, centre + 2, mid - 2, mid + 2, zb, zt, "trim_white")
        frame(a0 - 4, a1 + 4, zt, zt + 6, 3)
        frame(a0 - 6, a1 + 6, zb - 6, zb, 6)
        frame(a0 - 4, a0, zb, zt, 3)
        frame(a1, a1 + 4, zb, zt, 3)

    # ================================================================ здание

    def building(self, x0, y0, x1, y1, ext, inner, floor, floors=1, height=None,
                 upper_floor=None, ceil="ceiling", doors=(), windows=None,
                 roof="flat", roof_mat="roof_green", trim="trim_white", holes=()):
        """Коробка здания: стены, проёмы, окна, перекрытия, крыша, двери.

        doors: dict(side='n'|'s'|'e'|'w', at=центр, kind='door'|'open'|'gate',
        width, h, double, title, group, nonownable, locked)."""
        storey = height + 8 if height else STOREY
        top = FLOOR + storey * floors
        openings = {k: [] for k in "nsew"}
        for d in doors:
            width = d.get("width", 96 if d.get("double") else 48)
            openings[d["side"]].append((d["at"] - width / 2, d["at"] + width / 2,
                                        FLOOR, FLOOR + d.get("h", 110)))
        for side, centres in (windows or {}).items():
            for level in range(floors):
                zf = FLOOR + storey * level
                for c in centres:
                    if level == 0 and any(
                            d["side"] == side and abs(c - d["at"]) <
                            d.get("width", 96 if d.get("double") else 48) / 2 + 40
                            for d in doors):
                        continue
                    openings[side].append((c - 32, c + 32, zf + 38, zf + 104))
                    axis = "x" if side in "ns" else "y"
                    outer = {"s": y0, "n": y1, "w": x0, "e": x1}[side]
                    mid = {"s": y0 + T / 2, "n": y1 - T / 2,
                           "w": x0 + T / 2, "e": x1 - T / 2}[side]
                    outward = -1 if side in "sw" else 1
                    self.window(axis, mid, outer, outward, c - 32, c + 32,
                                zf + 38, zf + 104)

        self.wall_x(y0, y0 + T, x0, x1, 0, top, openings["s"], ext, inner, ext)
        self.wall_x(y1 - T, y1, x0, x1, 0, top, openings["n"], inner, ext, ext)
        self.wall_y(x0, x0 + T, y0 + T, y1 - T, 0, top, openings["w"], ext, inner, ext)
        self.wall_y(x1 - T, x1, y0 + T, y1 - T, 0, top, openings["e"], inner, ext, ext)

        self.box(x0 + T, y0 + T, 0, x1 - T, y1 - T, FLOOR, floor, bottom=NODRAW)
        for level in range(1, floors):
            zf = FLOOR + storey * level
            for rx0, ry0, rx1, ry1 in rects_minus((x0 + T, y0 + T, x1 - T, y1 - T),
                                                  holes):
                self.box(rx0, ry0, zf - 8, rx1, ry1, zf, upper_floor or floor,
                         detail=False, bottom=ceil)
        self.box(x0 + T, y0 + T, top - 8, x1 - T, y1 - T, top, ceil, detail=False)

        if roof == "flat":
            self.box(x0 - 6, y0 - 6, top, x1 + 6, y1 + 6, top + 12, trim,
                     detail=False, top=roof_mat)
        elif roof == "gable":
            self.gable(x0, y0, x1, y1, top, 88, ext, roof_mat)

        for d in doors:
            side = d["side"]
            kind = d.get("kind", "door")
            if kind != "door":
                continue
            width = d.get("width", 96 if d.get("double") else 48)
            axis = "x" if side in "ns" else "y"
            mid = {"s": y0 + T / 2, "n": y1 - T / 2,
                   "w": x0 + T / 2, "e": x1 - T / 2}[side]
            opts = {k: v for k, v in d.items() if k in
                    ("double", "title", "group", "nonownable", "locked", "skin")}
            self.door(axis, mid, d["at"] - width / 2, d["at"] + width / 2, FLOOR,
                      **opts)
        return top

    def gable(self, x0, y0, x1, y1, z, rise, wall_mat, roof_mat):
        over = 18
        ym = (y0 + y1) / 2
        ze, zr = z - 4, z + rise
        for ys in (y0 - over, y1 + over):
            base = [(x0 - over, ys, ze), (x0 - over, ym, zr),
                    (x0 - over, ym, zr + 10), (x0 - over, ys, ze + 10)]
            self.prism(base, (x1 - x0 + 2 * over, 0, 0), "trim_white",
                       sides=["wood_dark", "trim_white", roof_mat, "trim_white"],
                       detail=False)
        zs = ze + (zr - ze) * over / (ym - y0 + over)
        for gx in (x0, x1 - T):
            base = [(gx, y0, z), (gx, y1, z), (gx, y1, zs), (gx, ym, zr),
                    (gx, y0, zs)]
            self.prism(base, (T, 0, 0), wall_mat)
        self.box(x0, y0, z, x1, y0 + T, zs, wall_mat)
        self.box(x0, y1 - T, z, x1, y1, zs, wall_mat)

    def stairs(self, x0, ystart, width, direction, zf=FLOOR, mat="wood_dark"):
        for i in range(18):
            a, b = ystart + direction * 16 * i, ystart + direction * 16 * (i + 1)
            self.box(x0, a, zf, x0 + width, b, zf + 8 * (i + 1), mat)

    # ================================================================ мебель

    def lamp(self, x, y, zc, brightness=170, color=(255, 222, 184), half=20):
        self.box(x - half, y - 10, zc - 4, x + half, y + 10, zc, "metal_dark",
                 bottom="panel_glow")
        self.light(x, y, zc - 20, color, brightness)

    def counter(self, x0, y0, x1, y1, zf=FLOOR, height=40, body="wood_floor",
                top="wood_dark"):
        self.box(x0, y0, zf, x1, y1, zf + height - 4, body)
        self.box(x0 - 2, y0 - 2, zf + height - 4, x1 + 2, y1 + 2, zf + height, top)

    def shelf(self, x0, y0, x1, y1, zf=FLOOR, goods=("crate",), levels=3):
        length_x = (x1 - x0) >= (y1 - y0)
        self.box(x0, y0, zf, x1, y1, zf + 6, "wood_dark")
        for k in range(1, levels + 1):
            z = zf + k * 30
            self.box(x0, y0, z, x1, y1, z + 4, "wood_dark")
        for k in range(levels):
            z = zf + 6 + k * 30 if k == 0 else zf + 4 + k * 30
            u = (x0 if length_x else y0) + 4
            end = (x1 if length_x else y1) - 4
            while u + 10 <= end:
                w = self.rng.randint(8, 16)
                h = self.rng.randint(10, 20)
                if u + w > end:
                    break
                mat = self.rng.choice(goods)
                if length_x:
                    self.box(u, y0 + 3, z, u + w, y1 - 3, z + h, mat)
                else:
                    self.box(x0 + 3, u, z, x1 - 3, u + w, z + h, mat)
                u += w + self.rng.randint(3, 8)
        for px, py in ((x0, y0), (x1 - 3, y0), (x0, y1 - 3), (x1 - 3, y1 - 3)):
            self.box(px, py, zf, px + 3, py + 3, zf + levels * 30 + 4, "wood_dark")

    def bookcase(self, x0, y0, x1, y1, front, zf=FLOOR, height=96):
        """Книжный шкаф у стены; front - сторона с корешками книг."""
        side = {"n": "north", "s": "south", "e": "east", "w": "west"}[front]
        self.box(x0, y0, zf, x1, y1, zf + height, "wood_dark",
                 **{side: Fit(M("books"))})

    def desk(self, x, y, zf=FLOOR, along="x"):
        w, d = (32, 18) if along == "x" else (18, 32)
        self.box(x - w, y - d, zf + 28, x + w, y + d, zf + 32, "wood_dark")
        for px in (x - w + 2, x + w - 5):
            for py in (y - d + 2, y + d - 5):
                self.box(px, py, zf, px + 3, py + 3, zf + 28, "metal_dark")

    # ================================================================ улица

    def streetlamp(self, x, y):
        self.box(x - 8, y - 8, 0, x + 8, y + 8, 14, "metal_dark")
        self.box(x - 3, y - 3, 14, x + 3, y + 3, 168, "metal_dark")
        self.box(x - 12, y - 12, 168, x + 12, y + 12, 182, "metal_dark",
                 bottom="lamp_glow", north="lamp_glow", south="lamp_glow")
        self.box(x - 15, y - 15, 182, x + 15, y + 15, 187, "metal")
        self.light(x, y, 158, (255, 186, 116), 340)

    def spruce(self, x, y, scale=1.0):
        """Летнее лиственное дерево: ствол и округлые ярусы кроны."""
        def s(v):
            return round(v * scale)

        self.box(x - s(7), y - s(7), 0, x + s(7), y + s(7), s(64), "bark")
        self.box(x - s(20), y - s(4), s(30), x + s(20), y + s(4), s(38), "bark")
        for half, z0, height, dx, dy in ((72, 44, 62, 0, 0), (58, 84, 56, 16, -10),
                                          (40, 124, 50, -10, 10)):
            self.pyr(x + s(dx), y + s(dy), s(z0), s(half), s(z0 + height), "leaves")

    def bush(self, x, y, scale=1.0, mat="leaves"):
        def s(v):
            return round(v * scale)

        self.pyr(x, y, 0, s(26), s(38), mat)
        self.pyr(x + s(14), y + s(8), 0, s(18), s(28), mat)

    def bench(self, x, y, yaw):
        self.prop("props_c17/bench01a", x, y, 0, yaw)

    def sign_post(self, x, y, text, facing):
        self.box(x - 3, y - 3, 0, x + 3, y + 3, 112, "metal_dark")
        for face, off in ((facing, 3), ({"n": "s", "s": "n", "e": "w",
                                          "w": "e"}[facing], 3)):
            dx, dy = {"n": (0, off), "s": (0, -off), "e": (off, 0),
                      "w": (-off, 0)}[face]
            self.sign(face, x + dx, y + dy, 128, text, width=128, tex=(512, 128),
                      depth=2)

    # ================================================================ здания

    def police(self):
        x0, y0, x1, y1 = -2048, 832, -960, 1536
        top = self.building(
            x0, y0, x1, y1, "brick_dark", "wall_blue", "tile_floor", height=176,
            doors=[dict(side="s", at=-1200, double=True, nonownable=True,
                        title="Отдел полиции")],
            windows={"s": [-1920, -1408, -1056], "w": [952, 1160],
                     "e": [952, 1160]})
        # крыша: антенна
        self.box(-1800, 1400, top + 12, -1760, 1440, top + 40, "metal_dark")
        self.box(-1782, 1418, top + 40, -1778, 1422, top + 200, "metal")
        for z in (top + 100, top + 150, top + 196):
            self.box(-1800, 1419, z, -1760, 1421, z + 2, "metal")
        self.sign("s", -1200, y0, 151, "ПОЛИЦИЯ", width=256, tex=(512, 128),
                  sub="ОТДЕЛ ПОЛИЦИИ № 1 · НОРДГРАД", bg=(22, 44, 96))
        for x, mat, col in ((-1352, "bulb_blue", (90, 140, 255)),
                            (-1048, "bulb_red", (255, 70, 60))):
            self.box(x - 8, y0 - 10, 136, x + 8, y0, 152, "metal_dark",
                     south=mat, bottom=mat)
            self.light(x, y0 - 28, 140, col, 60)

        zc = FLOOR + 176
        # перегородки: кабинет и оружейная в юго-западной части
        self.iwall("y", -1540, y0 + T, 1072, FLOOR, 176, "wall_blue", doors=[
            (956, dict(group=G_POLICE, locked=True, title="Оружейная"))])
        self.iwall("y", -1790, y0 + T, 1072, FLOOR, 176, "wall_blue")
        self.iwall("x", 1076, x0 + T, x1 - T, FLOOR, 176, "wall_blue", doors=[
            (-1916, dict(group=G_POLICE, title="Кабинет начальника")),
            (-1100, dict(group=G_POLICE, title="Камеры"))])

        # камеры вдоль северной стены
        yf = 1268
        width = (x1 - T - (x0 + T)) / 4
        for i in range(4):
            a = x0 + T + width * i
            b = a + width
            cx = round((a + b) / 2)
            if i:
                self.box(a - 4, yf - 2, FLOOR, a + 4, y1 - T, zc, "concrete")
            door0, door1 = cx - 28, cx + 28
            for u0, u1 in ((a + (4 if i else 0), door0), (door1, b - (4 if i < 3
                                                                    else 0))):
                u = u0 + 6
                while u < u1 - 4:
                    self.box(u - 1, yf - 1, FLOOR, u + 1, yf + 1, FLOOR + 112, "metal")
                    u += 9
                self.box(u0, yf - 2, FLOOR + 112, u1, yf + 2, FLOOR + 118,
                         "metal_dark")
            self.box(door0, yf - 2, FLOOR + 118, door1, yf + 2, zc, "metal_dark")
            self.box(door0, yf - 2, FLOOR + 112, door1, yf + 2, FLOOR + 118,
                     "metal_dark")
            bars = []
            u = door0 + 4
            while u < door1 - 2:
                bars.append(self.solid(u - 1, yf + 2, FLOOR + 6, u + 1, yf + 4,
                                       FLOOR + 106, "metal_dark"))
                u += 9
            for z in (FLOOR + 1, FLOOR + 52, FLOOR + 106):
                bars.append(self.solid(door0, yf + 2, z, door1, yf + 4, z + 5,
                                       "metal_dark"))
            self.brush_door(bars, "0 0 0", title="Камера №%d" % (i + 1),
                            group=G_POLICE, locked=True, lip=2)
            # нары
            bx0 = a + (8 if i else 0) + 4
            self.box(bx0, 1400, FLOOR + 18, bx0 + 44, y1 - T - 4, FLOOR + 24, "wood_dark")
            self.box(bx0 + 2, 1402, FLOOR + 24, bx0 + 42, y1 - T - 6, FLOOR + 28,
                     "carpet_blue")
            for py in (1402, y1 - T - 10):
                self.box(bx0 + 2, py, FLOOR, bx0 + 6, py + 4, FLOOR + 18, "metal_dark")
                self.box(bx0 + 38, py, FLOOR, bx0 + 42, py + 4, FLOOR + 18, "metal_dark")
            self.prop("props_wasteland/prison_toilet01", b - 36, y1 - 40, FLOOR, 270)
            self.jail.append((cx, 1400, FLOOR + 4))
            self.lamp(cx, 1390, zc, 110, (200, 214, 255), 12)

        # вестибюль
        self.counter(-1452, 984, -1300, 1004)
        self.prop("props_lab/monitor01a", -1420, 996, FLOOR + 40, 270)
        self.prop("props_c17/chair_office01a", -1376, 1040, FLOOR, 270)
        for x in (-1100, -1024):
            self.prop("props_trainstation/bench_indoor001a", x, 866, FLOOR, 90)
        self.poster("w", x1 - T, 940, 90, "РОЗЫСК",
                    ["Особые приметы:", "носит шапку-ушанку", "Звонить 112"],
                    accent=(140, 40, 40))
        # кабинет начальника
        self.desk(-1920, 940)
        self.prop("props_c17/chair_office01a", -1920, 900, FLOOR, 90)
        self.prop("props_lab/filecabinet02", -2020, 1050, FLOOR, 0)
        self.box(-1980, 880, FLOOR, -1860, 1000, FLOOR + 1, "carpet_red")
        # оружейная
        self.shelf(-1760, 1052, -1564, 1068, goods=("metal_dark", "crate", "metal_green"))
        for x, y in ((-1756, 880), (-1710, 884), (-1752, 926)):
            self.box(x, y, FLOOR, x + 32, y + 32, FLOOR + 32, "crate")
        self.prop("props_c17/lockers001a", -1600, 868, FLOOR, 90)

        for x, y in ((-1390, 950), (-1100, 950), (-1915, 956), (-1665, 956)):
            self.lamp(x, y, zc, 170)
        for x in (-1780, -1240):
            self.lamp(x, 1170, zc, 150)
        for x, y in ((-1320, 930), (-1240, 930), (-1400, 900), (-1150, 1000)):
            self.spawn("police", x, y)

    def city_hall(self):
        x0, y0, x1, y1 = -448, 832, 448, 1472
        up = FLOOR + STOREY
        top = self.building(
            x0, y0, x1, y1, "plaster_cream", "wall_warm", "tile_floor", floors=2,
            upper_floor="wood_floor",
            doors=[dict(side="s", at=0, double=True, nonownable=True,
                        title="Администрация")],
            windows={"s": [-352, -224, -96, 0, 96, 224, 352],
                     "n": [-320, -160, 0, 160], "w": [960, 1120, 1280, 1390],
                     "e": [960]},
            holes=[(344, 1040, 440, 1328)])
        # лестница и перила
        self.stairs(344, 1328, 96, -1)
        for y in range(1044, 1192, 36):
            self.box(338, y, up, 342, y + 4, up + 36, "wood_dark")
        self.box(336, 1040, up + 36, 344, 1188, up + 40, "wood_dark")

        # первый этаж
        self.counter(-150, 1216, 150, 1248)
        self.prop("props_lab/monitor01a", -60, 1236, FLOOR + 40, 270)
        self.prop("props_c17/chair_office01a", 0, 1300, FLOOR, 270)
        self.sign("s", 0, y1 - T, 110, "РЕГИСТРАТУРА", width=160, tex=(512, 128))
        for y in (920, 1040, 1160):
            self.prop("props_trainstation/bench_indoor001a", -404, y, FLOOR, 0)
        self.box(-60, 840, FLOOR, 60, 1200, FLOOR + 1, "carpet_red")
        for x, y in ((-220, 990), (220, 990), (-220, 1330), (180, 1330)):
            self.lamp(x, y, FLOOR + 136, 190)
        self.poster("e", x0 + T, 1380, 80, "ОБЪЯВЛЕНИЕ",
                    ["Приём граждан", "пн-пт с 9 до 18", "кабинет мэра - 2 этаж"])
        # зал суда (юго-западная часть первого этажа)
        self.iwall("y", -160, y0 + T, 1192, FLOOR, 136, "wall_warm", doors=[
            (1000, dict(nonownable=True, title="Зал суда"))])
        self.box(-420, 880, FLOOR, -180, 920, FLOOR + 42, "wood_dark")
        self.box(-424, 876, FLOOR + 42, -176, 924, FLOOR + 48, "wood_floor")
        for cx in (-360, -300, -240):
            self.prop("props_c17/chair_office01a", cx, 852, FLOOR, 0)
        self.box(-176, 930, FLOOR, -170, 970, FLOOR + 38, "wood_floor")
        self.box(-176, 1030, FLOOR, -170, 1180, FLOOR + 38, "wood_floor")
        self.sign("e", -158, 1000, 126, "ЗАЛ СУДА", width=128, tex=(256, 64),
                  bg=(70, 44, 30))
        self.sign("s", -300, y0 + T, 122, "СУД", width=96, tex=(256, 64),
                  bg=(70, 44, 30))
        for x, y in ((-300, 960), (-340, 940)):
            self.spawn("mayor", x, y)
        # редакция газеты (юго-восточная часть первого этажа)
        self.iwall("y", 190, y0 + T, 1036, FLOOR, 136, "wall_blue", doors=[
            (940, dict(nonownable=True, title="Редакция газеты"))])
        self.desk(300, 960, FLOOR)
        self.prop("props_c17/chair_office01a", 300, 920, FLOOR, 0)
        self.desk(380, 900, FLOOR)
        self.prop("props_c17/chair_office01a", 380, 940, FLOOR, 180)
        self.bookcase(426, 860, 440, 1020, "w")
        self.sign("e", 192, 940, 126, "РЕДАКЦИЯ", width=128, tex=(256, 64),
                  bg=(40, 80, 52))
        self.sign("s", 300, y0, 132, "РЕДАКЦИЯ «НОРДГРАДСКИЙ ВЕСТНИК»",
                  width=288, tex=(512, 64), bg=(40, 80, 52))
        self.spawn("citizen", 300, 900)

        # второй этаж: кабинет мэра и зал заседаний
        self.iwall("x", 1192, x0 + T, 336, up, 136, "wall_warm", doors=[
            (-272, dict(group=G_MAYOR, title="Кабинет мэра")),
            (104, dict(nonownable=True, title="Зал заседаний"))])
        self.iwall("y", -100, 1196, y1 - T, up, 136, "wall_warm")
        self.iwall("y", 340, 1188, y1 - T, up, 136, "wall_warm")
        self.box(-330, 1250, up, -140, 1420, up + 1, "carpet_red")
        self.desk(-250, 1370, up)
        self.prop("props_c17/chair_office01a", -250, 1420, up, 270)
        self.prop("props_lab/filecabinet02", -130, 1216, up, 90)
        self.prop("props_c17/furniturecouch001a", -420, 1270, up, 0)
        self.sign("w", -104, 1310, up + 92, "МЭРИЯ НОРДГРАДА", width=160,
                  tex=(512, 128), bg=(90, 30, 34))
        self.bookcase(x0 + T, y1 - T - 14, -360, y1 - T, "s", up)
        # флаг города в углу кабинета
        self.box(-120, 1448, up, -108, 1460, up + 4, "metal_dark")
        self.box(-116, 1452, up + 4, -112, 1456, up + 108, "gold")
        self.box(-115, 1404, up + 70, -113, 1452, up + 102, "metal_dark",
                 east=Fit(M("flag")), west=Fit(M("flag")))
        self.bookcase(326, 1220, 340 - 4, 1340, "w", up)
        self.bookcase(x0 + T, 1004, x0 + T + 14, 1084, "e", up)
        self.prop("props_c17/bench01a", -200, 866, up, 90)
        self.prop("props_c17/bench01a", 200, 866, up, 90)
        self.box(30, 1290, up + 28, 250, 1370, up + 32, "wood_dark")
        for px in (44, 232):
            self.box(px, 1300, up, px + 8, 1360, up + 28, "wood_dark")
        for x in (70, 140, 210):
            self.prop("props_c17/furniturechair001a", x, 1266, up, 90)
            self.prop("props_c17/furniturechair001a", x, 1396, up, 270)
        for x, y in ((-200, 1000), (200, 1000), (-270, 1340), (130, 1340)):
            self.lamp(x, y, up + 136, 180)
        for x, y in ((-200, 1300), (-280, 1280), (-330, 1350)):
            self.spawn("mayor", x, y, up + 4)

        # фасад
        # уже колонн портика (±154) и ниже его козырька
        self.sign("s", 0, y0, 132, "АДМИНИСТРАЦИЯ НОРДГРАДА", width=288,
                  tex=(512, 64), bg=(96, 34, 36))
        for x in (-160, 160):
            self.box(x - 10, y0 - 20, 0, x + 10, y0, 16, "stone")
            self.box(x - 6, y0 - 16, 16, x + 6, y0 - 4, up + 8, "trim_white")
        self.box(-180, y0 - 28, up + 8, 180, y0, up + 20, "trim_white",
                 top="roof_red")

        # часовая башня и флаг
        base = top + 12
        self.box(-72, 848, base, 72, 992, base + 164, "plaster_cream", detail=False)
        self.panel("s", 0, 848, base + 96, 104, 104, "clock", depth=3)
        self.panel("e", 72, 920, base + 96, 104, 104, "clock", depth=3)
        self.panel("w", -72, 920, base + 96, 104, 104, "clock", depth=3)
        self.box(-84, 836, base + 164, 84, 1004, base + 176, "trim_white")
        self.pyr(0, 920, base + 176, 80, base + 290, "roof_green")
        self.box(-2, 918, base + 250, 2, 922, base + 390, "metal_dark")
        self.box(2, 919, base + 340, 94, 921, base + 386, "metal_dark",
                 south=Fit(M("flag")), north=Fit(M("flag")))
        self.light(0, 790, base + 80, (255, 226, 170), 160)

    def hospital(self):
        x0, y0, x1, y1 = 960, 832, 2048, 1472
        self.building(
            x0, y0, x1, y1, "plaster_white", "wall_green", "tile_white", height=160,
            doors=[dict(side="s", at=1216, double=True, nonownable=True,
                        title="Городская больница")],
            windows={"s": [1040, 1392, 1600, 1760, 1920],
                     "n": [1600, 1760, 1920], "e": [940, 1100, 1260],
                     "w": [940, 1280]})
        zc = FLOOR + 160
        self.iwall("y", 1506, y0 + T, y1 - T, FLOOR, 160, "wall_green", doors=[
            (968, dict(open=True))])
        self.iwall("x", 1108, x0 + T, 1502, FLOOR, 160, "wall_green", doors=[
            (1092, dict(group=G_MEDIC, title="Кабинет врача")),
            (1362, dict(group=G_MEDIC, title="Операционная"))])
        self.iwall("y", 1222, 1112, y1 - T, FLOOR, 160, "wall_green")
        # регистратура
        self.counter(1320, 984, 1440, 1008, body="tile_white", top="metal")
        self.prop("props_lab/monitor01a", 1352, 1000, FLOOR + 40, 270)
        self.prop("props_c17/chair_office01a", 1384, 1050, FLOOR, 270)
        for x in (1040, 1120):
            self.prop("props_trainstation/bench_indoor001a", x, 866, FLOOR, 90)
        self.poster("e", x0 + T, 1010, 84, "112",
                    ["Скорая помощь", "Не бросайте", "пострадавших"],
                    accent=(150, 40, 40))
        # палата
        for y in (920, 1070, 1220, 1370):
            self.prop("props_c17/furniturebed001a", 1980, y, FLOOR, 180)
            self.prop("props_interiors/furniture_cabinetdrawer01a", 2016, y + 62,
                      FLOOR, 180)
            self.box(1900, y + 66, FLOOR, 2036, y + 68, FLOOR + 90, "wall_blue")
        # кабинет врача и операционная
        self.desk(1060, 1300, along="y")
        self.prop("props_c17/chair_office01a", 1010, 1300, FLOOR, 0)
        self.prop("props_lab/filecabinet02", 1000, 1440, FLOOR, 270)
        self.box(1330, 1250, FLOOR + 30, 1390, 1370, FLOOR + 36, "metal")
        self.box(1352, 1290, FLOOR, 1368, 1330, FLOOR + 30, "metal_dark")
        self.box(1340, 1290, zc - 12, 1380, 1330, zc - 4, "metal", bottom="panel_glow")
        self.box(1358, 1308, zc - 4, 1362, 1312, zc, "metal_dark")
        self.light(1360, 1310, zc - 34, (235, 244, 255), 150)
        for x, y in ((1100, 970), (1380, 970), (1640, 1000), (1900, 1000),
                     (1640, 1320), (1900, 1320), (1096, 1290)):
            self.lamp(x, y, zc, 160, (236, 242, 255))
        for x, y in ((1100, 930), (1170, 930), (1100, 1000)):
            self.spawn("medic", x, y)
        # фасад
        self.sign("s", 1520, y0, 140, "ГОРОДСКАЯ БОЛЬНИЦА", width=336, tex=(512, 64),
                  bg=(236, 240, 244), fg=(170, 34, 40))
        cross = self.new_material(lambda: textures.cross_sign(), (256, 256))
        self.panel("s", 1100, y0, 140, 48, 48, cross, depth=4)
        self.light(1216, y0 - 48, 130, (240, 244, 255), 90)

    def mchs(self):
        x0, y0, x1, y1 = -2048, -384, -1152, 96
        top = self.building(
            x0, y0, x1, y1, "brick_red", "concrete", "concrete_floor", height=184,
            doors=[dict(side="s", at=-1900, group=G_RESCUE, title="Вход МЧС")],
            windows={"s": [-1700, -1500, -1300], "n": [-1960, -1760, -1560, -1360],
                     "w": [-256, -32], "e": [-320, -160, 0]})
        self.sign("e", x1, -144, 176, "МЧС · СПАСАТЕЛЬНАЯ СЛУЖБА", width=320,
                  tex=(512, 64), bg=(150, 34, 30))
        zc = FLOOR + 184
        self.iwall("y", -1800, y0 + T, y1 - T, FLOOR, 184, "concrete", doors=[
            (-120, dict(group=G_RESCUE, title="Раздевалка"))])
        for y in (-320, -260, -200):
            self.prop("props_c17/lockers001a", -2016, y, FLOOR, 0)
        self.prop("props_c17/furnituretable002a", -1920, 20, FLOOR, 0)
        self.prop("props_c17/furniturechair001a", -1920, 62, FLOOR, 270)
        # зал оборудования: стеллажи, ящики, баллоны (без техники)
        self.shelf(-1400, 40, -1180, 64, goods=("metal_red", "crate", "metal"))
        for x, y in ((-1620, -120), (-1500, -120)):
            self.box(x, y, FLOOR, x + 56, y + 56, FLOOR + 56, "crate")
            self.box(x + 8, y + 8, FLOOR + 56, x + 48, y + 48, FLOOR + 92, "metal_red")
        self.prop("props_borealis/bluebarrel001", -1300, -180, FLOOR, 0)
        self.prop("props_borealis/bluebarrel001", -1352, -180, FLOOR, 0)
        for x, y in ((-1920, -240), (-1920, -20), (-1600, -144), (-1350, -144),
                     (-1600, 40)):
            self.lamp(x, y, zc, 170, (255, 236, 210))
        for x, y in ((-1900, -160), (-1900, -60), (-1850, -300)):
            self.spawn("rescue", x, y)
        self.box(-1640, -150, top + 12, -1540, -130, top + 24, "metal_dark")
        self.box(-1630, -148, top + 24, -1550, -132, top + 38, "bulb_red")

    def dispatch(self):
        x0, y0, x1, y1 = -1792, 176, -1152, 400
        top = self.building(
            x0, y0, x1, y1, "plaster_blue", "wall_blue", "carpet_blue",
            doors=[dict(side="e", at=288, group=G_DISPATCH, title="Служба 112")],
            windows={"e": [216, 356], "s": [-1680, -1500, -1320],
                     "n": [-1680, -1500, -1320]})
        self.sign("e", x1, 288, 130, "ДИСПЕТЧЕРСКАЯ 112", width=208, tex=(512, 64),
                  bg=(150, 34, 30))
        # пульт
        self.counter(-1784, 208, -1744, 368, height=40, body="metal_dark",
                     top="metal")
        for y in (240, 288, 336):
            self.panel("e", x0 + T, y, 74, 40, 30, "screen", depth=3)
        self.prop("props_lab/citizenradio", -1766, 350, FLOOR + 40, 0)
        self.prop("props_c17/computer01_keyboard", -1756, 250, FLOOR + 40, 0)
        self.prop("props_c17/chair_office01a", -1712, 288, FLOOR, 180)
        self.prop("props_lab/filecabinet02", -1200, 376, FLOOR, 270)
        self.poster("n", -1420, y0 + T, 76, "КАРТА ВЫЗОВОВ",
                    ["Адрес и что", "случилось -", "в двух словах"])
        self.dispatch_console = ((-1760, 290, FLOOR + 40), 0)
        for x in (-1660, -1340):
            self.lamp(x, 288, FLOOR + 136, 160)
        for x, y in ((-1600, 260), (-1500, 300)):
            self.spawn("dispatcher", x, y)
        # мачта связи
        self.box(-1400, 270, top + 12, -1360, 310, top + 20, "metal_dark")
        self.box(-1383, 287, top + 20, -1377, 293, top + 260, "metal")
        self.box(-1383, 287, top + 260, -1377, 293, top + 268, "bulb_red")
        for z in (top + 90, top + 170):
            self.box(-1404, 288, z, -1356, 292, z + 3, "metal")

    def bank(self):
        x0, y0, x1, y1 = 960, -32, 1600, 416
        self.building(
            x0, y0, x1, y1, "stone", "wall_warm", "tile_floor", height=168,
            doors=[dict(side="w", at=192, double=True, nonownable=True,
                        title="Банк «Север»")],
            windows={"w": [48, 336], "s": [1072, 1200], "n": [1072, 1200]})
        zc = FLOOR + 168
        # кассы: барьер со стеклом и дверь в служебную часть
        self.counter(1280, y0 + T, 1300, 300, height=44, body="wood_dark",
                     top="stone")
        for a, b in ((y0 + T, 76), (116, 188), (228, 300)):
            self.box(1288, a, FLOOR + 44, 1292, b, FLOOR + 110, "glass")
        for y in (76, 116, 188, 228, 300):
            self.box(1286, y - 2, FLOOR + 44, 1294, y + 2, FLOOR + 114, "metal")
        self.box(1286, y0 + T, FLOOR + 110, 1294, 300, FLOOR + 118, "metal")
        self.box(1286, y0 + T, FLOOR + 118, 1294, 300, zc, "wood_dark")
        self.iwall("y", 1290, 300, y1 - T, FLOOR, 168, "wall_warm", doors=[
            (354, dict(group=G_BANK, title="Служебный вход", locked=True))])
        # хранилище
        self.wall_y(1412, 1424, y0 + T, y1 - T, 0, zc,
                    [(152, 232, FLOOR, FLOOR + 112)], "concrete", "metal_dark",
                    "metal_dark", detail=True)
        self.brush_door([self.solid(1408, 148, FLOOR, 1412, 236, FLOOR + 114,
                                    "metal"),
                         self.solid(1404, 180, FLOOR + 44, 1408, 204, FLOOR + 68,
                                    "metal_dark")],
                        "0 90 0", title="Хранилище", group=G_BANK, locked=True,
                        lip=4, speed=40)
        for y in (20, 90, 300):
            self.shelf(1560, y, 1592, y + 56, goods=("gold",), levels=2)
        self.box(1470, 180, FLOOR, 1520, 220, FLOOR + 26, "wood_dark")
        for k, (dx, dz) in enumerate(((0, 0), (16, 0), (32, 0), (8, 8), (24, 8),
                                      (16, 16))):
            self.box(1472 + dx, 186, FLOOR + 26 + dz, 1486 + dx, 214,
                     FLOOR + 34 + dz, "gold")
        self.desk(1350, 90, along="y")
        self.prop("props_c17/chair_office01a", 1390, 90, FLOOR, 180)
        self.prop("props_trainstation/bench_indoor001a", 1100, 20, FLOOR, 90)
        self.prop("props_trainstation/bench_indoor001a", 1100, 390, FLOOR, 270)
        self.poster("s", 1180, y1 - T, 84, "ВКЛАДЫ",
                    ["8% годовых", "Кредиты", "Без очередей"])
        for x, y in ((1100, 90), (1100, 300), (1350, 190), (1500, 100), (1500, 300)):
            self.lamp(x, y, zc, 160, (255, 230, 196))
        for x, y in ((1340, 160), (1340, 220)):
            self.spawn("bank", x, y)
        self.sign("w", x0, 192, 146, "БАНК «СЕВЕР»", width=288, tex=(512, 64),
                  bg=(30, 62, 48), fg=(236, 214, 140))

    def gun_shop(self):
        x0, y0, x1, y1 = 960, -416, 1472, -96
        self.building(
            x0, y0, x1, y1, "wood_logs", "wood_dark", "wood_floor", height=144,
            doors=[dict(side="w", at=-256, title="Оружейный магазин")],
            windows={"w": [-356, -160], "s": [1100, 1300], "n": [1100]})
        zc = FLOOR + 144
        self.counter(1220, -408, 1244, -170, height=40)
        self.shelf(1440, -396, 1460, -180, goods=("metal_dark", "wood_floor",
                                                  "metal_green"), levels=3)
        for x, y in ((1384, -400), (1420, -150), (1372, -150)):
            self.box(x, y, FLOOR, x + 34, y + 34, FLOOR + 26, "crate")
        self.poster("s", 1340, y1 - T, 84, "ВНИМАНИЕ",
                    ["Оружие только", "по лицензии", "от мэра"],
                    accent=(140, 40, 40))
        for x, y in ((1100, -256), (1340, -256)):
            self.lamp(x, y, zc, 170, (255, 214, 164))
        for x, y in ((1330, -300), (1330, -220)):
            self.spawn("gundealer", x, y)
        self.sign("w", x0, -256, 134, "ОХОТНИК", width=128, tex=(256, 64),
                  bg=(60, 40, 26), fg=(244, 210, 140))
        self.light(930, -256, 100, (255, 200, 130), 70)

    def cafe(self):
        x0, y0, x1, y1 = -528, -1280, -48, -832
        self.building(
            x0, y0, x1, y1, "wood_red", "wall_warm", "wood_floor", height=144,
            doors=[dict(side="n", at=-160, title="Кафе «Летний сад»")],
            windows={"n": [-440, -304], "w": [-1200, -1056, -928], "e": [-1056]})
        zc = FLOOR + 144
        self.counter(-456, -1192, -288, -1164, height=42)
        self.shelf(-440, -1272, -300, -1256, goods=("bulb_green", "carpet_red",
                                                    "wood_floor", "bulb_yellow"))
        for x in (-430, -380, -330):
            self.prop("props_c17/chair_stool01a", x, -1138, FLOOR, 0)
        for x, y in ((-200, -940), (-400, -940), (-160, -1150)):
            self.prop("props_c17/furnituretable001a", x, y, FLOOR, 0)
            self.prop("props_c17/furniturechair001a", x - 44, y, FLOOR, 0)
            self.prop("props_c17/furniturechair001a", x + 44, y, FLOOR, 180)
        self.prop("props_interiors/vendingmachinesoda01a", -90, -1244, FLOOR, 90)
        self.poster("w", x1 - T, -940, 76, "МЕНЮ",
                    ["Чай - 20$", "Пельмени - 60$", "Морс - 25$"])
        for x, y in ((-400, -940), (-180, -940), (-380, -1180), (-160, -1150)):
            self.lamp(x, y, zc, 130, (255, 196, 130), 14)
        for x, y in ((-240, -1080), (-280, -1040)):
            self.spawn("cafe", x, y)
        self.sign("n", -288, y1, 130, "КАФЕ «ЛЕТНИЙ САД»", width=240,
                  tex=(512, 64), bg=(40, 80, 52), fg=(250, 230, 170))
        for a in (-440, -304):
            base = [(a - 40, y1, 116), (a - 40, y1 + 34, 104), (a - 40, y1 + 34, 108),
                    (a - 40, y1, 120)]
            self.prism(base, (80, 0, 0), "awning_red")
        self.light(-200, y1 + 40, 100, (255, 190, 120), 90)

    def grocery(self):
        x0, y0, x1, y1 = 48, -1216, 528, -832
        self.building(
            x0, y0, x1, y1, "brick_yellow", "wall_blue", "tile_floor", height=144,
            doors=[dict(side="n", at=420, title="Книжный магазин")],
            windows={"n": [128, 232, 328], "e": [-960], "w": [-960]})
        zc = FLOOR + 144
        self.counter(396, -1100, 420, -960, height=40, body="trim_white",
                     top="metal")
        self.prop("props_c17/chair_office01a", 470, -1030, FLOOR, 180)
        for y in (-1100, -990):
            self.shelf(96, y, 288, y + 22, goods=("crate", "awning_red",
                                                  "awning_blue", "awning_green",
                                                  "gold"))
        self.shelf(96, -1208, 320, -1190, goods=("bulb_red", "bulb_green",
                                                 "bulb_yellow", "bulb_blue"))
        self.bookcase(x0 + T, -1050, x0 + T + 14, -900, "e")
        self.desk(462, -1120, FLOOR)
        self.prop("props_c17/chair_office01a", 462, -1156, FLOOR, 0)
        self.prop("props_c17/furnituretable002a", 300, -1030, FLOOR, 0)
        self.prop("props_c17/furniturechair001a", 258, -1030, FLOOR, 90)
        self.prop("props_c17/furniturechair001a", 342, -1030, FLOOR, 270)
        for x, y in ((180, -1030), (380, -940), (380, -1150)):
            self.lamp(x, y, zc, 150, (232, 240, 255))
        for x, y in ((470, -1070), (460, -990)):
            self.spawn("shop", x, y)
        self.sign("n", 232, y1, 130, "КНИЖНЫЙ МАГАЗИН", width=224, tex=(512, 64),
                  bg=(70, 44, 30))
        base = [(84, y1, 116), (84, y1 + 30, 105), (84, y1 + 30, 109),
                (84, y1, 120)]
        self.prism(base, (290, 0, 0), "awning_blue")
        self.light(420, y1 + 40, 104, (230, 240, 255), 80)

    def apartments(self, x0, first, ext):
        y0, y1 = -1344, -832
        x1 = x0 + 832
        up = FLOOR + STOREY
        cw0, cw1 = x0 + 336, x0 + 496
        stair = (cw0, -1240, cw0 + 80, -952)
        door_x = x0 + 456
        self.building(
            x0, y0, x1, y1, ext, "wall_warm", "wood_floor", floors=2,
            upper_floor="wood_floor",
            doors=[dict(side="n", at=door_x, nonownable=True,
                        title="Подъезд дома № %d" % (1 if first == 1 else 2))],
            windows={"n": [x0 + 100, x0 + 232, x0 + 456, x0 + 600, x0 + 732],
                     "s": [x0 + 100, x0 + 232, x0 + 600, x0 + 732],
                     "w": [-1200, -976], "e": [-1200, -976]},
            holes=[stair])
        self.stairs(cw0, -1240, 80, 1)
        for y in range(-1236, -950, 40):
            self.box(cw0 + 80, y, up, cw0 + 84, y + 4, up + 36, "wood_dark")
        self.box(cw0 + 79, -1240, up + 36, cw0 + 85, -956, up + 40, "wood_dark")
        self.box(cw0, -1246, up, cw0 + 85, -1240, up + 40, "wood_dark")

        number = first
        for level, zf in ((0, FLOOR), (1, up)):
            self.iwall("y", cw0 - 4, y0 + T, y1 - T, zf, 136, "wall_warm", doors=[
                (-896, dict(title="Квартира № %d" % number))])
            self.iwall("y", cw1 + 4, y0 + T, y1 - T, zf, 136, "wall_warm", doors=[
                (-1040, dict(title="Квартира № %d" % (number + 1)))])
            for fx0, fx1, mirror in ((x0 + T, cw0 - 8, 0), (cw1 + 8, x1 - T, 1)):
                bed_x = fx1 - 50 if mirror else fx0 + 50
                face = 180 if mirror else 0
                self.prop("props_c17/furniturebed001a", bed_x, -1290, zf, face)
                self.prop("props_c17/furniturecouch001a", bed_x, -1120, zf, face)
                self.prop("props_c17/furnituretable002a", (fx0 + fx1) / 2, -1060,
                          zf, 0)
                self.prop("props_c17/furniturechair001a", (fx0 + fx1) / 2 + 40,
                          -1060, zf, 180)
                self.prop("props_c17/furniturestove001a", bed_x, -866, zf, 270)
                self.prop("props_c17/furniturefridge001a",
                          bed_x + (-52 if mirror else 52), -868, zf, 270)
                self.box(fx0 + 60, -1140, zf, fx1 - 60, -980, zf + 1,
                         "carpet_red" if level == mirror else "carpet_blue")
                self.lamp((fx0 + fx1) / 2, -1140, zf + 136, 150, (255, 212, 160), 14)
                self.lamp((fx0 + fx1) / 2, -920, zf + 136, 90, (255, 212, 160), 10)
            number += 2
            self.lamp(cw0 + 120, -1100, zf + 136, 90, (220, 230, 255), 10)
            self.lamp(cw0 + 80, -880, zf + 136, 80, (220, 230, 255), 10)
        self.sign("n", x0 + 360, y1, 128, "ДОМ № %d" % (1 if first == 1 else 2),
                  width=96, tex=(256, 64))
        self.light(door_x, y1 + 36, 130, (255, 200, 130), 70)
        self.box(door_x - 36, y1, 116, door_x + 36, y1 + 40, 122, "metal_dark",
                 top="roof_red")

    def house(self, x0, y0, x1, y1, ext, number):
        cx = (x0 + x1) // 2
        cy = (y0 + y1) // 2
        top = self.building(
            x0, y0, x1, y1, ext, "wood_floor", "wood_dark", height=136, roof="gable",
            doors=[dict(side="n", at=cx, title="Частный дом № %d" % number)],
            windows={"n": [x0 + 64, x1 - 64], "s": [x0 + 80, x1 - 80],
                     "w": [cy], "e": [cy]})
        self.box(x0 + 40, cy - 70, top + 20, x0 + 72, cy - 38, top + 112,
                 "brick_red", top="metal_dark")
        self.box(x0 + 36, cy - 74, top + 112, x0 + 76, cy - 34, top + 118,
                 "metal_dark")
        self.prop("props_c17/furniturebed001a", x0 + 56, y0 + 56, FLOOR, 0)
        self.prop("props_c17/furnituretable002a", cx + 30, cy - 20, FLOOR, 0)
        self.prop("props_c17/furniturechair001a", cx - 14, cy - 20, FLOOR, 0)
        self.prop("props_c17/furniturestove001a", x1 - 40, y0 + 44, FLOOR, 180)
        self.bookcase(x1 - T - 14, y1 - 120, x1 - T, y1 - 40, "w", height=80)
        self.box(cx - 70, cy - 80, FLOOR, cx + 70, cy + 40, FLOOR + 1, "carpet_red")
        self.lamp(cx, cy, FLOOR + 136, 150, (255, 204, 146), 14)
        self.light(cx, y1 + 40, 96, (255, 196, 120), 50)

    def warehouse(self):
        x0, y0, x1, y1 = -512, -1888, 320, -1536
        self.building(
            x0, y0, x1, y1, "metal_green", "concrete", "concrete_floor",
            height=184,
            doors=[dict(side="n", at=-224, width=160, h=144, kind="gate"),
                   dict(side="n", at=160, title="Склад № 7")],
            windows={"n": [-440, 32], "w": [-1712], "e": [-1712]})
        gate = [self.solid(-304, y1 - 6, FLOOR, -144, y1 - 2, FLOOR + 144,
                           "metal_dark")]
        for k in range(1, 5):
            z = FLOOR + 28 * k
            gate.append(self.solid(-304, y1 - 2, z, -144, y1 - 1, z + 3, "metal"))
        self.brush_door(gate, "-90 0 0", title="Склад № 7", lip=10)
        zc = FLOOR + 184
        for x, y, n in ((-500, -1870, 3), (-430, -1870, 2), (-500, -1800, 2),
                        (200, -1870, 3), (130, -1870, 1), (240, -1800, 2),
                        (-150, -1870, 2), (-84, -1870, 1)):
            for k in range(n):
                z = FLOOR + 56 * k
                self.box(x, y, z, x + 56, y + 56, z + 56, "crate")
        for x, y in ((-440, -1620), (-380, -1640), (250, -1620)):
            self.prop("props_borealis/bluebarrel001", x, y, FLOOR, 0)
        self.prop("props_junk/wood_pallet001a", 60, -1700, FLOOR, 30)
        self.prop("props_c17/furnituretable002a", -100, -1720, FLOOR, 0)
        self.prop("props_c17/furniturecouch001a", 40, -1864, FLOOR, 90)
        for x, y in ((-320, -1712), (80, -1712)):
            self.box(x - 2, y - 2, zc - 60, x + 2, y + 2, zc, "metal_dark")
            self.box(x - 14, y - 14, zc - 72, x + 14, y + 14, zc - 60, "metal_green",
                     bottom="lamp_glow")
            self.light(x, y, zc - 92, (255, 206, 140), 170)
        # помещение электрика в западной части склада
        self.iwall("y", -320, y0 + T, y1 - T, FLOOR, 176, "concrete", doors=[
            (-1712, dict(nonownable=True, title="Электрощитовая"))])
        for py in (-1860, -1780, -1700):
            self.box(x0 + T + 2, py - 26, FLOOR + 40, x0 + T + 16, py + 26,
                     FLOOR + 116, "metal_dark")
            self.box(x0 + T + 16, py - 18, FLOOR + 84, x0 + T + 20, py - 6,
                     FLOOR + 96, "bulb_yellow")
            self.box(x0 + T + 16, py + 2, FLOOR + 84, x0 + T + 20, py + 14,
                     FLOOR + 96, "bulb_red")
            self.box(x0 + T + 16, py - 4, FLOOR + 58, x0 + T + 20, py + 4,
                     FLOOR + 70, "bulb_green")
        self.box(x0 + T + 4, y0 + 60, FLOOR + 150, x1 - T - 4, y0 + 72,
                 FLOOR + 162, "metal_dark")
        self.sign("e", -316, -1712, 130, "ЩИТОВАЯ", width=128, tex=(256, 64),
                  bg=(58, 66, 44))
        for x, y in ((-100, -1660), (0, -1660), (-200, -1760), (80, -1780)):
            self.spawn("criminal", x, y)
        self.sign("n", -40, y1, 164, "СКЛАД № 7", width=192, tex=(512, 128),
                  bg=(44, 52, 48))

    def farm(self):
        """Фермерский участок на месте бывших гаражей: теплица, грядки, сарай."""
        x0, y0, x1, y1 = -2048, -1888, -1024, -1632

        def fence(a0, a1, fixed, axis, gap=None):
            for a in range(int(a0), int(a1) + 1, 128):
                if gap and gap[0] - 48 <= a <= gap[1] + 48:
                    continue
                if axis == "x":
                    self.box(a - 3, fixed - 3, 0, a + 3, fixed + 3, 44, "wood_dark")
                else:
                    self.box(fixed - 3, a - 3, 0, fixed + 3, a + 3, 44, "wood_dark")
            segs = [(a0, a1)]
            if gap:
                segs = [(a0, gap[0]), (gap[1], a1)]
            for lo, hi in segs:
                for z in (16, 32):
                    if axis == "x":
                        self.box(lo, fixed - 2, z, hi, fixed + 2, z + 5, "wood_floor")
                    else:
                        self.box(fixed - 2, lo, z, fixed + 2, hi, z + 5, "wood_floor")

        fence(x0, x1, y0, "x")
        fence(x0, x1, y1, "x", gap=(-1600, -1504))
        fence(y0, y1, x0, "y")
        fence(y0, y1, x1, "y")
        # грядки
        for bx in (-1700, -1480, -1260):
            self.box(bx, -1824, 0, bx + 150, -1776, 12, "soil", top="leaves")
        for bx in (-1590, -1370, -1150):
            self.box(bx, -1714, 0, bx + 150, -1666, 12, "soil", top="flowers")
        # теплица (западная часть участка)
        gx0, gy0, gx1, gy1 = -2000, -1864, -1744, -1720
        for px, py in ((gx0, gy0), (gx1, gy0), (gx0, gy1), (gx1, gy1),
                       ((gx0 + gx1) // 2, gy0), ((gx0 + gx1) // 2, gy1)):
            self.box(px - 3, py - 3, 0, px + 3, py + 3, 108, "metal_dark")
        self.box(gx0, gy0, 12, gx1, gy0 + 4, 108, "glass")
        self.box(gx0, gy1 - 4, 12, gx1, gy1, 108, "glass")
        self.box(gx0, gy0, 12, gx0 + 4, gy1, 108, "glass")
        self.box(gx1 - 4, gy0, 12, gx1, gy1, 108, "glass")
        gm = (gx0 + gx1) // 2
        for xa, xb in ((gx0, gm), (gm, gx1)):
            base = [(xa, gy0 - 4, 108), (xb, gy0 - 4, 108), (xb, gy0 - 4, 114),
                    (xa, gy0 - 4, 114)] if xa == gx0 else \
                [(xa, gy0 - 4, 114), (xb, gy0 - 4, 114), (xb, gy0 - 4, 108),
                 (xa, gy0 - 4, 108)]
            self.prism(base, (0, gy1 - gy0 + 8, 0), "glass", caps="metal_dark")
        self.box(gx0 + 20, gy0 + 24, 0, gx1 - 20, gy0 + 64, 12, "soil", top="leaves")
        self.box(gx0 + 20, gy1 - 64, 0, gx1 - 20, gy1 - 24, 12, "soil", top="flowers")
        # сарай (восточная часть)
        self.building(-1408, -1872, -1152, -1720, "wood_logs", "wall_warm",
                      "wood_floor", height=128, roof="gable", roof_mat="roof_red",
                      doors=[dict(side="n", at=-1280, title="Сарай", nonownable=True)],
                      windows={"n": [-1360]})
        self.shelf(-1392, -1864, -1180, -1842, goods=("crate", "metal", "wood_floor"))
        self.prop("props_borealis/bluebarrel001", -1200, -1800, FLOOR, 0)
        self.prop("props_junk/wood_crate001a", -1330, -1780, FLOOR, 15)
        for x, y in ((-1552, -1590), (-1600, -1760)):
            self.spawn("citizen", x, y)
        self.sign_post(-1552, -1592, "ФЕРМА", "s")
        self.bush(-1980, -1660, 1.1)
        self.bush(-1080, -1800, 1.1)

    def utility(self):
        """Коммунальный сарай и помещение электрика у склада."""
        x0, y0, x1, y1 = 352, -1888, 544, -1696
        self.building(
            x0, y0, x1, y1, "metal_green", "concrete", "concrete_floor", height=128,
            doors=[dict(side="n", at=448, title="Коммунальный участок",
                        nonownable=True)],
            windows={"n": [392, 504], "e": [-1792]})
        self.shelf(x0 + T + 8, y0 + T + 8, x1 - T - 8, y0 + T + 30,
                   goods=("metal", "crate", "metal_red"))
        for x, y in ((420, -1820), (472, -1820)):
            self.box(x, y, FLOOR, x + 48, y + 48, FLOOR + 48, "crate")
        self.prop("props_borealis/bluebarrel001", 390, -1740, FLOOR, 0)
        self.prop("props_junk/wood_pallet001a", 480, -1740, FLOOR, 20)
        self.lamp(448, -1792, FLOOR + 120, 140, (255, 230, 190), 14)
        self.sign("n", 448, y1, 118, "КОММУНАЛЬНЫЙ УЧАСТОК", width=192,
                  tex=(512, 64), bg=(58, 66, 44))

    # ============================================================ площадки

    def square(self):
        self.fountain(0, 64)
        # монумент основателям города
        self.box(-56, -344, 0, 56, -232, 12, "stone")
        self.box(-40, -328, 12, 40, -248, 56, "stone")
        self.box(-20, -308, 56, 20, -268, 196, "concrete")
        self.pyr(0, -288, 196, 20, 236, "concrete")
        self.sign("n", 0, -248, 36, "НОРДГРАД · 1967", width=72, tex=(512, 128),
                  bg=(60, 50, 34), fg=(236, 214, 150), depth=2)
        self.light(0, -200, 40, (255, 210, 140), 40)
        for x, yaw in ((-220, 90), (220, 90)):
            self.bench(x, -330, yaw)
        for x, yaw in ((-330, 0), (330, 180)):
            self.bench(x, -60, yaw)
            self.bench(x, 180, yaw)
        for x, y in ((-520, -392), (520, -392), (-520, 392), (520, 392),
                     (-260, 392), (260, 392)):
            self.streetlamp(x, y)
        for x, y in ((-470, -250), (470, -250), (-470, 270), (470, 270)):
            self.spruce(x, y, 0.8)
            self.box(x - 36, y - 36, 0, x + 36, y + 36, 10, "soil", top="flowers")
        for x, y in ((-168, -392), (168, -392)):
            self.prop("props_junk/trashbin01a", x, y, 0, 0)
        self.kiosk(-440, -340)
        self.board(360, -400)

        for x, y in ((-240, -130), (240, -130), (-240, 250), (240, 250),
                     (-120, -160), (120, -160), (-400, 60), (400, 60)):
            self.vmf.entity("info_player_start", origin="%d %d 8" % (x, y),
                            angles="0 90 0")
            self.spawn("citizen", x, y, 8)

    def fountain(self, x, y):
        """Восьмигранный фонтан: каменный бортик, вода, центральная чаша."""
        pts = []
        for k in range(8):
            a = math.radians(22.5 + 45 * k)
            pts.append((math.cos(a), math.sin(a)))
        for k in range(8):
            (c0, s0), (c1, s1) = pts[k], pts[(k + 1) % 8]
            base = [(x + c0 * 104, y + s0 * 104, 0), (x + c1 * 104, y + s1 * 104, 0),
                    (x + c1 * 88, y + s1 * 88, 0), (x + c0 * 88, y + s0 * 88, 0)]
            base = [(round(p[0], 2), round(p[1], 2), p[2]) for p in base]
            self.prism(base, (0, 0, 30), "stone")
        water = [(round(x + c * 89, 2), round(y + s * 89, 2), 0) for c, s in pts]
        self.prism(water, (0, 0, 14), "water")
        self.box(x - 10, y - 10, 14, x + 10, y + 10, 84, "stone")
        self.box(x - 36, y - 36, 84, x + 36, y + 36, 96, "stone", top="water")
        self.pyr(x, y, 96, 15, 128, "water")
        self.box(x - 4, y - 4, 84, x + 4, y + 4, 150, "metal")
        self.pyr(x, y, 150, 10, 176, "water")

    def kiosk(self, x, y):
        self.box(x - 56, y - 44, 0, x + 56, y + 44, FLOOR, "wood_dark")
        self.box(x - 56, y - 44, FLOOR, x + 56, y - 36, 116, "wood_blue")
        self.box(x - 56, y - 36, FLOOR, x - 48, y + 44, 116, "wood_blue")
        self.box(x + 48, y - 36, FLOOR, x + 56, y + 8, 116, "wood_blue")
        self.counter(x - 48, y + 28, x + 48, y + 44, height=40, body="wood_blue")
        self.box(x - 68, y - 52, 116, x + 68, y + 60, 126, "trim_white",
                 top="roof_red")
        self.sign("n", x, y + 60, 135, "КИОСК", width=72, tex=(256, 64), depth=2)
        self.lamp(x, y, 116, 90, (255, 214, 160), 10)

    def board(self, x, y):
        for px in (x - 112, x + 104):
            self.box(px, y - 4, 0, px + 8, y + 4, 120, "wood_dark")
        self.box(x - 104, y - 3, 32, x + 104, y + 3, 112, "wood_floor")
        self.box(x - 120, y - 10, 120, x + 120, y + 10, 128, "trim_white",
                 top="roof_red")
        self.poster("n", x - 70, y + 3, 72, "ЗВОНИ 112",
                    ["/112 полиция ...", "/112 скорая ...", "/112 пожар ..."],
                    size=64, accent=(150, 34, 30))
        self.poster("n", x, y + 3, 72, "ПРАВИЛА",
                    ["Не убивай без", "причины (RDM)", "Играй свою роль"])
        self.poster("n", x + 70, y + 3, 72, "НАБОР",
                    ["Полиция, МЧС,", "скорая, 112 -", "F4 → Профессии"],
                    accent=(40, 110, 80))
        self.light(x, y + 56, 130, (255, 218, 160), 60)

    def market(self):
        colors = ("awning_red", "awning_blue", "awning_green")
        k = 0
        for x in (1900, 2140, 2380):
            for y, out in ((-200, 1), (200, -1)):
                mat = colors[k % 3]
                k += 1
                self.counter(x - 56, y - 12, x + 56, y + 12, zf=0, height=40,
                             body="wood_floor")
                for px in (x - 60, x + 56):
                    for py in (y - 44, y + 40):
                        self.box(px, py, 0, px + 4, py + 4, 104, "wood_dark")
                base = [(x - 68, y + out * 52, 96), (x - 68, y - out * 52, 118),
                        (x - 68, y - out * 52, 122), (x - 68, y + out * 52, 100)]
                self.prism(base, (136, 0, 0), mat)
                for dx in (-36, -4, 28):
                    self.box(x + dx, y - 8, 40, x + dx + 14, y + 8,
                             40 + self.rng.randint(8, 16),
                             self.rng.choice(("crate", "gold", "carpet_red",
                                              "bulb_green", "bulb_red")))
                self.light(x, y + out * 30, 84, (255, 200, 120), 50)
        self.sign_post(1760, 0, "РЫНОК", "w")
        self.prop("props_junk/pushcart01a", 2020, 0, 0, 20)
        self.prop("props_junk/trashdumpster01a", 2480, 340, 0, 180)
        self.prop("props_junk/wood_crate001a", 2260, 40, 0, 15)
        self.prop("props_junk/wood_crate002a", 2300, 70, 0, 0)

    def pond(self):
        """Пруд с мостиком в западном парке."""
        x0, y0, x1, y1 = -2496, -320, -2112, 320
        for side in ((x0 - 8, y0 - 8, x1 + 8, y0), (x0 - 8, y1, x1 + 8, y1 + 8),
                     (x0 - 8, y0, x0, y1), (x1, y0, x1 + 8, -56),
                     (x1, 56, x1 + 8, y1)):
            self.box(side[0], side[1], 0, side[2], side[3], 30, "wood_floor")
            self.box(side[0], side[1], 30, side[2], side[3], 36, "wood_dark")
        for px in range(x0, x1 + 1, 96):
            self.box(px - 4, y0 - 6, 0, px + 4, y0 + 2, 40, "wood_dark")
            self.box(px - 4, y1 - 2, 0, px + 4, y1 + 6, 40, "wood_dark")
        # мостик через пруд
        self.box(x0 - 16, -26, 12, x1 + 16, 26, 22, "wood_floor")
        for px in (x0 + 24, (x0 + x1) // 2, x1 - 24):
            self.box(px - 5, -30, 0, px + 5, -24, 52, "wood_dark")
            self.box(px - 5, 24, 0, px + 5, 30, 52, "wood_dark")
        for py in (-30, 26):
            self.box(x0 - 16, py, 46, x1 + 16, py + 4, 52, "wood_dark")
        self.sign_post(x1 + 60, 96, "ПРУД", "e")
        for x, y in ((x1 + 40, -240), (x1 + 40, 240), (x0 + 40, y1 + 60)):
            self.streetlamp(x, y)
        self.bench(x1 + 56, -110, 180)
        self.bush(x1 + 80, -180, 1.2)
        self.bush(x1 + 80, 180, 1.2)

    def park(self):
        x, y = 0, 1720
        pts = []
        for k in range(8):
            a = math.radians(22.5 + 45 * k)
            pts.append((math.cos(a), math.sin(a)))
        for k in range(8):
            (c0, s0), (c1, s1) = pts[k], pts[(k + 1) % 8]
            base = [(x + c0 * 112, y + s0 * 112, 0), (x + c1 * 112, y + s1 * 112, 0),
                    (x + c1 * 94, y + s1 * 94, 0), (x + c0 * 94, y + s0 * 94, 0)]
            base = [(round(p[0], 2), round(p[1], 2), p[2]) for p in base]
            self.prism(base, (0, 0, 30), "stone")
        water = [(round(x + c * 95, 2), round(y + s * 95, 2), 0) for c, s in pts]
        self.prism(water, (0, 0, 16), "water")
        self.box(x - 12, y - 12, 16, x + 12, y + 12, 80, "stone")
        self.box(x - 34, y - 34, 80, x + 34, y + 34, 92, "stone", top="water")
        self.pyr(x, y, 92, 14, 132, "water")
        self.box(x - 4, y - 4, 92, x + 4, y + 4, 150, "metal")
        self.pyr(x, y, 150, 10, 176, "water")
        self.light(x, y - 150, 120, (150, 200, 255), 90)
        for bx, yaw in ((-200, 0), (200, 180)):
            self.bench(bx, y, yaw)
        for bx, by in ((-260, 1560), (260, 1560), (-260, 1880), (260, 1880)):
            self.box(bx - 60, by - 18, 0, bx + 60, by + 18, 12, "soil",
                     top="flowers")
        for sx in (-400, -300, 300, 400):
            self.spruce(sx, 1660, 1.0)
            self.spruce(sx + 40, 1810, 1.15)
        self.streetlamp(-150, 1584)
        self.streetlamp(150, 1584)

    def yards(self):
        # тихие дворы: фонари, контейнеры, клумбы (без транспорта)
        for x, y in ((-1470, 1620), (1380, 1620), (-2200, 1100)):
            self.streetlamp(x, y)
        self.prop("props_junk/trashdumpster01a", -2150, 1400, 0, 0)
        self.prop("props_junk/trashdumpster01a", -2180, -900, 0, 90)
        self.prop("props_junk/trashdumpster01a", 700, -1700, 0, 0)
        for x, y in ((-900, -1760), (-820, -1700), (-860, -1620)):
            self.prop("props_borealis/bluebarrel001", x, y, 0, 0)
        for x, y in ((-930, -1800), (-780, -1800)):
            self.spawn("hobo", x, y, 8)
        for x, y in ((-1700, -700), (-1200, -700), (1100, -700), (1600, -700),
                     (-1700, 200), (1400, 200)):
            self.box(x - 56, y - 20, 0, x + 56, y + 20, 14, "soil", top="flowers")
            self.bush(x - 34, y, 0.9)
            self.bush(x + 34, y, 0.9)
        self.sign_post(-560, 432, "ПР. СЕВЕРНЫЙ", "s")
        self.sign_post(560, -432, "УЛ. ЛЕТНЯЯ", "n")

    def lamps(self):
        for x in (-2400, -1760, -1040, -560, 560, 1040, 1760, 2400):
            self.streetlamp(x, 720)
        for x in (-2400, -1820, -1090, -620, 620, 900, 1900, 2400):
            self.streetlamp(x, -724)
        for y in (-1500, -1100, -500, 120, 1240, 1760):
            self.streetlamp(-868, y)
            self.streetlamp(868, y)

    def forest(self):
        rng = self.rng
        points = []
        for x in range(-2660, 2661, 190):
            points.append((x, 2015))
            points.append((x, -2015))
        for y in range(-1830, 1831, 180):
            points.append((2655, y))
            points.append((-2655, y))
        for x, y in points:
            self.spruce(x + rng.randint(-24, 24), y + rng.randint(-18, 18),
                        rng.choice((1.1, 1.3, 1.5)))
        for x, y in ((-2400, 1700), (-2250, 1830), (-2450, 1450), (-2300, 1300),
                     (-2400, 850), (2350, 1700), (2200, 1820), (2420, 1350),
                     (2280, 1050), (2420, 800), (-2400, -700), (-2420, -1150),
                     (-2300, -1350), (1200, -1800), (1450, -1760), (2400, -1860),
                     (650, 1700), (-650, 1760), (-750, 1600), (760, 1850),
                     (-2400, 560), (2420, -600), (-700, 40), (700, -300)):
            self.spruce(x, y, rng.choice((0.9, 1.0, 1.2)))

    # ============================================================ окружение

    def terrain(self):
        sx, sy = 2752, 2112
        full = (-sx - 64, -sy - 64, sx + 64, sy + 64)
        self.ground_rects.insert(0, full + ("grass",))
        # переулки (под улицами: плитка перекрывает их на пересечениях)
        for x in (-2304, -864, -224, 736, 1664):
            self.ground(x, -1920, x + 128, 1920, "gravel")
        for y in (-1536, -704, 96):
            self.ground(-2368, y, 2368, y + 128, "gravel")

        def street(x0, y0, x1, y1, axis):
            # пешеходная улица: плитка, каменистые кромки; без дорожной разметки
            self.ground(x0, y0, x1, y1, "paving")
            if axis == "x":
                self.ground(x0, y0 - 56, x1, y0, "cobble")
                self.ground(x0, y1, x1, y1 + 56, "cobble")
            else:
                self.ground(x0 - 56, y0, x0, y1, "cobble")
                self.ground(x1, y0, x1 + 56, y1, "cobble")

        street(-2560, 448, 2560, 768, "x")
        street(-2560, -768, 2560, -448, "x")
        street(-896, -1920, -576, 1920, "y")
        street(576, -1920, 896, 1920, "y")
        self.ground(-576, -448, 576, 448, "cobble")
        self.ground(-64, 448, 64, 832, "cobble")
        self.ground(-1264, 768, -1136, 832, "cobble")
        self.ground(1152, 768, 1280, 832, "cobble")
        self.ground(-2496, -320, -2112, 320, "water")
        self.ground(-2048, -1888, -1024, -1632, "gravel")
        self.ground(-1152, -384, -896, 96, "concrete")
        self.ground(-2048, -1632, -1024, -1536, "concrete")
        self.ground(1760, -320, 2528, 320, "cobble")
        self.ground(-1760, 1600, -1180, 1800, "concrete")
        self.ground(1440, 1550, 1700, 1800, "concrete")
        self.ground(-160, 1560, 160, 1880, "cobble")
        xs = sorted({v for r in self.ground_rects for v in (r[0], r[2])})
        ys = sorted({v for r in self.ground_rects for v in (r[1], r[3])})

        def label(cx, cy):
            for x0, y0, x1, y1, mat in reversed(self.ground_rects):
                if x0 < cx < x1 and y0 < cy < y1:
                    return mat
            return None

        for x0, y0, x1, y1, mat in tile_rects(xs, ys, label):
            self.box(x0, y0, -64, x1, y1, 0, NODRAW, detail=False, top=mat)

        # небо: стены утоплены в землю и перекрываются объёмно (без коplanar-контактов),
        # потолок шире стен, снизу — плита-пол на всю оболочку
        self.box(-sx - 64, -sy - 64, -128, -sx, sy + 64, 1088, SKY, detail=False)
        self.box(sx, -sy - 64, -128, sx + 64, sy + 64, 1088, SKY, detail=False)
        self.box(-sx - 64, -sy - 64, -128, sx + 64, -sy, 1088, SKY, detail=False)
        self.box(-sx - 64, sy, -128, sx + 64, sy + 64, 1088, SKY, detail=False)
        self.box(-sx - 64, -sy - 64, 1024, sx + 64, sy + 64, 1088, SKY, detail=False)
        self.box(-sx - 128, -sy - 128, -256, sx + 128, sy + 128, -32, SKY, detail=False)

        # ограждение города и невидимая стена над ним
        bx, by = 2560, 1920
        for x0, y0, x1, y1 in ((-bx - 24, -by - 24, bx + 24, -by),
                               (-bx - 24, by, bx + 24, by + 24),
                               (-bx - 24, -by, -bx, by), (bx, -by, bx + 24, by)):
            self.box(x0, y0, 0, x1, y1, 88, "stone", top="concrete")
            self.box(x0 - 2, y0 - 2, 88, x1 + 2, y1 + 2, 96, "concrete")
            self.box(x0, y0, 96, x1, y1, 1024, CLIP)

        # фонари вдоль улиц и вокруг площади
        for x in range(-2200, 2201, 440):
            self.streetlamp(x, 412)
            self.streetlamp(x, 804)
            self.streetlamp(x, -412)
            self.streetlamp(x, -804)
        for y in range(-1800, 1801, 600):
            self.streetlamp(-540, y)
            self.streetlamp(540, y)
            self.streetlamp(-932, y)
            self.streetlamp(932, y)

    def environment(self):
        # ясный летний день: высокое солнце, тёплый свет, лёгкая голубая дымка
        self.vmf.entity("light_environment", origin="0 0 900", angles="-42 215 0",
                        pitch="-42", _light="255 240 205 520",
                        _ambient="140 175 200 380")
        self.vmf.entity("shadow_control", origin="64 0 900", angles="68 35 0",
                        color="110 125 150", distance="90")
        self.vmf.entity("env_fog_controller", origin="-64 0 900", fogenable="1",
                        fogblend="0", fogcolor="175 205 230",
                        fogcolor2="175 205 230", fogstart="1600", fogend="9500",
                        fogmaxdensity="0.28", farz="-1", spawnflags="1")

    def build(self):
        self.terrain()
        self.police()
        self.city_hall()
        self.hospital()
        self.mchs()
        self.dispatch()
        self.bank()
        self.gun_shop()
        self.cafe()
        self.grocery()
        self.apartments(-2048, 1, "brick_red")
        self.apartments(960, 5, "plaster_rose")
        self.house(1888, -1152, 2208, -832, "wood_blue", 1)
        self.house(2240, -1152, 2528, -832, "wood_red", 2)
        self.house(1888, -1728, 2208, -1408, "wood_logs", 3)
        self.house(2240, -1728, 2528, -1408, "wood_blue", 4)
        self.warehouse()
        self.utility()
        self.farm()
        self.square()
        self.market()
        self.pond()
        self.park()
        self.yards()
        self.lamps()
        self.forest()
        self.environment()


def lua_vector(p):
    return "Vector(%g, %g, %g)" % (p[0], p[1], p[2])


def write_mapdata(town, path):
    out = ["-- Сгенерировано tools/mapgen/build.py. Не редактируйте вручную.",
           "NordgradMapData = {", '    map = "%s",' % MAP_NAME, "    jail = {"]
    for p in town.jail:
        out.append("        %s," % lua_vector(p))
    out.append("    },")
    out.append("    spawns = {")
    for group, points in sorted(town.spawns.items()):
        out.append("        %s = {%s}," % (group, ", ".join(lua_vector(p)
                                                           for p in points)))
    out.append("    },")
    pos, yaw = town.dispatch_console
    out.append("    console = {pos = %s, ang = Angle(0, %d, 0)}," %
               (lua_vector(pos), yaw))
    out.append("    props = {")
    for model, x, y, z, yaw in town.props:
        out.append('        {"%s", %s, %d},' % (model, lua_vector((x, y, z)), yaw))
    out.append("    },")
    out.append("}")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    town = Town()
    town.build()
    materials = os.path.join(root, "map", "materials")
    used = [town.materials[name] for name in sorted(town.materials)]
    textures.write_materials(used, materials)
    town.vmf.write(os.path.join(root, "map", MAP_NAME + ".vmf"))
    srcpath = os.path.join(root, "mapsrc", MAP_NAME, MAP_NAME + ".vmf")
    os.makedirs(os.path.dirname(srcpath), exist_ok=True)
    town.vmf.write(srcpath)
    write_mapdata(town, os.path.join(
        root, "garrysmod", "addons", "darkrpmodification", "lua", "darkrp_modules",
        "nordgrad_map", "sv_mapdata.lua"))
    solids = len(town.vmf.world) + len(town.vmf.detail.solids) + sum(
        len(e.solids) for e in town.vmf.entities)
    print("Готово: брашей %d, энтити %d, дверей prop_door %d, декораций %d, "
          "материалов %d" % (solids, len(town.vmf.entities), town.door_count,
                             len(town.props), len(town.materials)))


if __name__ == "__main__":
    main()
