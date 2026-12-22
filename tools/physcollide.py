#!/usr/bin/env python3
"""Добавляет в скомпилированную карту BSP данные физических столкновений
(LUMP_PHYSCOLLIDE, формат VPHYSICS / IVP compact surface).

Нужен ТОЛЬКО если карта компилировалась вне игры, компилятором без vphysics:
без этих данных игроки ходят нормально, а пропы и выброшенные предметы
проваливаются сквозь мир. Штатный vbsp.exe из Garry's Mod записывает эти
данные сам, после него этот скрипт запускать не нужно.

Использование:
    python3 physcollide.py map.bsp [-m папка_materials] [-o out.bsp] [--force]

Логика выбора брашей повторяет vbsp (utils/vbsp/ivp.cpp из Source SDK 2013):
мир - твёрдые браши, playerclip и monsterclip отдельными solid-ами; модели
brush-энтити - по одному solid со сжатием 0.5 юнита.
"""

import argparse
import math
import os
import re
import struct
import sys

LUMP_PLANES = 1
LUMP_TEXDATA = 2
LUMP_NODES = 5
LUMP_TEXINFO = 6
LUMP_LEAFS = 10
LUMP_MODELS = 14
LUMP_LEAFBRUSHES = 17
LUMP_BRUSHES = 18
LUMP_BRUSHSIDES = 19
LUMP_PHYSCOLLIDE = 29
LUMP_TEXDATA_STRING_DATA = 43
LUMP_TEXDATA_STRING_TABLE = 44

CONTENTS_SOLID = 0x1
CONTENTS_WINDOW = 0x2
CONTENTS_GRATE = 0x8
CONTENTS_SLIME = 0x10
CONTENTS_WATER = 0x20
CONTENTS_MOVEABLE = 0x4000
CONTENTS_PLAYERCLIP = 0x10000
CONTENTS_MONSTERCLIP = 0x20000
CONTENTS_MONSTER = 0x2000000
MASK_SOLID = (CONTENTS_SOLID | CONTENTS_MOVEABLE | CONTENTS_WINDOW |
              CONTENTS_MONSTER | CONTENTS_GRATE)
MASK_WATER = CONTENTS_WATER | CONTENTS_MOVEABLE | CONTENTS_SLIME

METERS_PER_INCH = 0.0254
VPHYSICS_SHRINK = 0.5
MERGE_DIST = 0.01
PLANE_EPS = 0.03

# Плотность (кг/м3) для расчёта массы brush-моделей.
DENSITY = {"default": 2000, "concrete": 2400, "brick": 2000, "wood": 700,
           "metal": 2700, "glass": 2500, "snow": 400, "tile": 2300,
           "plaster": 800, "dirt": 1600, "ice": 900, "carpet": 500,
           "rubber": 1100}


class BSP:
    def __init__(self, path):
        with open(path, "rb") as f:
            self.data = bytearray(f.read())
        if self.data[:4] != b"VBSP":
            raise SystemExit("Это не BSP-файл Source (нет сигнатуры VBSP).")
        self.version = struct.unpack_from("<i", self.data, 4)[0]

    def lump_info(self, index):
        return struct.unpack_from("<iii4s", self.data, 8 + 16 * index)

    def lump(self, index):
        ofs, length, _, fourcc = self.lump_info(index)
        if fourcc != b"\0\0\0\0":
            raise SystemExit("Сжатые (LZMA) lump-ы не поддерживаются.")
        return bytes(self.data[ofs:ofs + length])

    def records(self, index, fmt, size=None):
        blob = self.lump(index)
        size = size or struct.calcsize(fmt)
        return [struct.unpack_from(fmt, blob, i) for i in range(0, len(blob), size)]

    def replace_lump(self, index, blob, version=0):
        # Новые данные дописываются в конец файла: смещения остальных lump-ов
        # (включая абсолютные смещения внутри game lump) не меняются.
        while len(self.data) % 4:
            self.data.append(0)
        ofs = len(self.data)
        self.data += blob
        struct.pack_into("<iii4s", self.data, 8 + 16 * index,
                         ofs, len(blob), version, b"\0\0\0\0")


def load_geometry(bsp):
    g = {}
    g["planes"] = [p[:4] for p in bsp.records(LUMP_PLANES, "<4fi")]
    g["brushes"] = bsp.records(LUMP_BRUSHES, "<iii")
    g["sides"] = bsp.records(LUMP_BRUSHSIDES, "<Hhhh")
    g["models"] = bsp.records(LUMP_MODELS, "<9f3i")
    g["nodes"] = bsp.records(LUMP_NODES, "<3i", 32)
    leaf_size = 56 if bsp.lump_info(LUMP_LEAFS)[2] == 0 and bsp.version < 20 else 32
    blob = bsp.lump(LUMP_LEAFS)
    g["leafs"] = []
    for i in range(0, len(blob), leaf_size):
        contents = struct.unpack_from("<i", blob, i)[0]
        first, num = struct.unpack_from("<HH", blob, i + 24)
        g["leafs"].append((contents, first, num))
    blob = bsp.lump(LUMP_LEAFBRUSHES)
    g["leafbrushes"] = struct.unpack("<%dH" % (len(blob) // 2), blob)
    g["texinfo"] = bsp.records(LUMP_TEXINFO, "<8f8fii")
    g["texdata"] = bsp.records(LUMP_TEXDATA, "<3f5i")
    table = bsp.records(LUMP_TEXDATA_STRING_TABLE, "<i")
    strings = bsp.lump(LUMP_TEXDATA_STRING_DATA)
    g["texnames"] = []
    for (ofs,) in table:
        end = strings.index(b"\0", ofs)
        g["texnames"].append(strings[ofs:end].decode("latin-1").lower())
    return g


def model_brushes(g, model_index, mask):
    """Номера брашей модели (через листья её BSP-дерева), как VisitLeaves_r."""
    head = g["models"][model_index][9]
    found = set()
    stack = [head]
    while stack:
        n = stack.pop()
        if n < 0:
            _, first, num = g["leafs"][-1 - n]
            for k in range(num):
                bi = g["leafbrushes"][first + k]
                if g["brushes"][bi][2] & mask:
                    found.add(bi)
        else:
            _, c0, c1 = g["nodes"][n]
            stack.append(c0)
            stack.append(c1)
    return sorted(found)


# ---------------------------------------------------------------------------
# Геометрия выпуклых тел
# ---------------------------------------------------------------------------

def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2],
            a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def normalize(a):
    length = math.sqrt(dot(a, a))
    if length < 1e-12:
        return (0.0, 0.0, 0.0)
    return (a[0] / length, a[1] / length, a[2] / length)


def is_closed_hull(faces):
    edges = set()
    for poly, _ in faces:
        for i in range(len(poly)):
            e = (poly[i], poly[(i + 1) % len(poly)])
            if e in edges:
                return False
            edges.add(e)
    return all((b, a) in edges for (a, b) in edges)


def convex_from_planes(planes, eps=PLANE_EPS):
    """planes: [(nx, ny, nz, d)], внутри тела dot(n, p) <= d.

    Возвращает (точки, грани) или None. Грани - выпуклые многоугольники,
    обход против часовой стрелки снаружи."""
    pts = []
    count = len(planes)
    for i in range(count):
        n1 = planes[i]
        for j in range(i + 1, count):
            n2 = planes[j]
            c12 = cross(n1[:3], n2[:3])
            if dot(c12, c12) < 1e-10:
                continue
            for k in range(j + 1, count):
                n3 = planes[k]
                den = dot(n3[:3], c12)
                if abs(den) < 1e-6:
                    continue
                c23 = cross(n2[:3], n3[:3])
                c31 = cross(n3[:3], n1[:3])
                p = tuple((n1[3] * c23[a] + n2[3] * c31[a] + n3[3] * c12[a]) / den
                          for a in range(3))
                if any(dot(q[:3], p) - q[3] > eps for q in planes):
                    continue
                if any(math.dist(p, q) <= max(MERGE_DIST, eps) for q in pts):
                    continue
                pts.append(p)
    if len(pts) < 4:
        return None

    faces = []
    seen = []
    for pl in planes:
        n = pl[:3]
        on = [i for i, p in enumerate(pts) if abs(dot(n, p) - pl[3]) <= eps]
        if len(on) < 3:
            continue
        key = frozenset(on)
        if key in seen:
            continue
        seen.append(key)
        poly = face_polygon(pts, on, n)
        if len(poly) >= 3:
            faces.append((poly, n))
    return pts, faces


def face_polygon(pts, on, n):
    """2D-выпуклая оболочка точек грани (обход против часовой вокруг n)."""
    u = normalize(sub(pts[on[1]], pts[on[0]]))
    v = cross(n, u)
    flat = sorted((dot(pts[i], u), dot(pts[i], v), i) for i in on)

    def half(seq):
        out = []
        for p in seq:
            while len(out) >= 2:
                o, a = out[-2], out[-1]
                turn = ((a[0] - o[0]) * (p[1] - o[1]) -
                        (a[1] - o[1]) * (p[0] - o[0]))
                if turn > 1e-4:
                    break
                out.pop()
            out.append(p)
        return out

    ring = half(flat)[:-1] + half(flat[::-1])[:-1]
    return [p[2] for p in ring]


def brush_planes(g, brush_index, shrink):
    first, num, _ = g["brushes"][brush_index]
    planes = []
    for i in range(num):
        planenum, _, _, bevel = g["sides"][first + i]
        if bevel:
            continue
        p = g["planes"][planenum]
        planes.append((p[0], p[1], p[2], p[3] - shrink))
    return planes


def robust_convex(planes):
    """Оболочка; у почти вырожденных тел увеличивает допуск до замыкания."""
    for eps in (PLANE_EPS, 0.1, 0.25):
        result = convex_from_planes(planes, eps)
        if result is None or is_closed_hull(result[1]):
            return result
    return result


def brush_convex(g, brush_index, shrink):
    if shrink:
        # Как в vbsp: грань не сжимается, если тело стало бы тоньше 3*shrink.
        full = robust_convex(brush_planes(g, brush_index, 0.0))
        if full is None:
            return None
        planes = []
        for p in brush_planes(g, brush_index, 0.0):
            proj = [dot(p[:3], q) for q in full[0]]
            thick = max(proj) - min(proj)
            s = shrink if thick >= shrink * 3 else 0.0
            planes.append((p[0], p[1], p[2], p[3] - s))
        shrunk = robust_convex(planes)
        return shrunk or full
    return robust_convex(brush_planes(g, brush_index, 0.0))


def convex_volume(pts, faces):
    c = tuple(sum(p[a] for p in pts) / len(pts) for a in range(3))
    vol = 0.0
    for poly, _ in faces:
        for i in range(1, len(poly) - 1):
            a, b, d = (sub(pts[poly[0]], c), sub(pts[poly[i]], c),
                       sub(pts[poly[i + 1]], c))
            vol += abs(dot(a, cross(b, d))) / 6.0
    return vol


class Ledge:
    """Одно выпуклое тело в координатах IVP (метры, y вниз)."""

    def __init__(self, client, pts, faces, materials):
        self.client = client
        self.points = [(p[0] * METERS_PER_INCH, -p[2] * METERS_PER_INCH,
                        p[1] * METERS_PER_INCH) for p in pts]
        self.tris = []
        self.mats = []
        for (poly, _), mat in zip(faces, materials):
            for i in range(1, len(poly) - 1):
                self.tris.append((poly[0], poly[i], poly[i + 1]))
                self.mats.append(mat)

    def is_closed(self):
        return is_closed_hull([(t, None) for t in self.tris])

    def pierce_indices(self):
        normals, centres = [], []
        for t in self.tris:
            v0, v1, v2 = (self.points[i] for i in t)
            normals.append(normalize(cross(sub(v1, v0), sub(v2, v0))))
            centres.append(tuple((v0[a] + v1[a] + v2[a]) / 3 for a in range(3)))
        result = []
        for i, t in enumerate(self.tris):
            direction = tuple(-x for x in normals[i])
            best = None
            for j, t2 in enumerate(self.tris):
                den = dot(normals[j], direction)
                if j == i or den < 1e-6:
                    continue
                v = [self.points[k] for k in t2]
                dist = dot(normals[j], sub(v[0], centres[i])) / den
                q = tuple(centres[i][a] + direction[a] * dist for a in range(3))
                inside = all(dot(cross(sub(v[(k + 1) % 3], v[k]), sub(q, v[k])),
                                 normals[j]) >= -1e-9 for k in range(3))
                if inside and dist > 0:
                    best = j
                    break
            if best is None:
                best = min(range(len(self.tris)),
                           key=lambda j: dot(normals[j], normals[i]))
            result.append(best)
        return result


# ---------------------------------------------------------------------------
# Сериализация IVP compact surface
# ---------------------------------------------------------------------------

def aabb(points):
    mins = tuple(min(p[a] for p in points) for a in range(3))
    maxs = tuple(max(p[a] for p in points) for a in range(3))
    return mins, maxs


def build_tree(ledges, order):
    """Бинарное дерево объёмов; order - индексы ledge-ов."""
    pts = [p for i in order for p in ledges[i].points]
    mins, maxs = aabb(pts)
    centre = tuple((mins[a] + maxs[a]) / 2 for a in range(3))
    half = tuple((maxs[a] - mins[a]) / 2 for a in range(3))
    radius = math.sqrt(dot(half, half))
    node = {"centre": centre, "radius": radius,
            "box": tuple(min(255, int(math.ceil(half[a] / radius * 250 - 1e-4)))
                         for a in range(3))}
    if len(order) == 1:
        node["ledge"] = order[0]
        return node
    centres = []
    for i in order:
        lo, hi = aabb(ledges[i].points)
        centres.append(tuple((lo[a] + hi[a]) / 2 for a in range(3)))
    lo, hi = aabb(centres)
    axis = max(range(3), key=lambda a: hi[a] - lo[a])
    ranked = [i for _, i in sorted(zip((c[axis] for c in centres), order))]
    half_count = len(ranked) // 2
    node["left"] = build_tree(ledges, ranked[:half_count])
    node["right"] = build_tree(ledges, ranked[half_count:])
    return node


def tree_size(node):
    if "ledge" in node:
        return 1
    return 1 + tree_size(node["left"]) + tree_size(node["right"])


def build_solid(ledges):
    # Общий массив точек (как в данных настоящего vphysics).
    point_index = {}
    points = []
    local = []
    for ledge in ledges:
        mapping = []
        for p in ledge.points:
            key = struct.pack("<3f", *p)
            if key not in point_index:
                point_index[key] = len(points)
                points.append(key)
            mapping.append(point_index[key])
        local.append(mapping)
    if len(points) > 0xFFFF:
        raise SystemExit("Слишком много точек для одного solid (%d)." % len(points))

    header_size = 48
    ledge_ofs = []
    pos = header_size
    for ledge in ledges:
        ledge_ofs.append(pos)
        pos += 16 + 16 * len(ledge.tris)
    points_ofs = pos
    nodes_ofs = points_ofs + 16 * len(points)

    body = bytearray()
    for li, ledge in enumerate(ledges):
        ntri = len(ledge.tris)
        used = {local[li][i] for t in ledge.tris for i in t}
        size16 = 1 + ntri + len(used)
        body += struct.pack("<iiIhh", points_ofs - ledge_ofs[li], ledge.client,
                            (1 << 2) | (size16 << 8), ntri, 0)
        edges = {}
        for ti, t in enumerate(ledge.tris):
            for k in range(3):
                edges[(t[k], t[(k + 1) % 3])] = 4 * ti + k
        pierce = ledge.pierce_indices()
        for ti, t in enumerate(ledge.tris):
            word = ti | (pierce[ti] << 12) | ((ledge.mats[ti] & 0x7F) << 24)
            body += struct.pack("<I", word)
            for k in range(3):
                a, b = t[k], t[(k + 1) % 3]
                # Смещение до парного ребра в 4-байтовых словах; между
                # треугольниками лежит 4-байтовый заголовок.
                opp = edges[(b, a)] - (4 * ti + k)
                body += struct.pack("<I", local[li][a] | ((opp & 0x7FFF) << 16))
    for key in points:
        body += key + struct.pack("<f", 0.0)

    root = build_tree(ledges, list(range(len(ledges))))
    nodes = bytearray()

    def emit(node, ofs):
        if "ledge" in node:
            right, ledge_rel = 0, ledge_ofs[node["ledge"]] - ofs
        else:
            left_count = tree_size(node["left"])
            right, ledge_rel = 28 * (1 + left_count), 0
        nodes.extend(struct.pack("<ii3ff3BB", right, ledge_rel, *node["centre"],
                                 node["radius"], *node["box"], 0))
        if "ledge" not in node:
            emit(node["left"], ofs + 28)
            emit(node["right"], ofs + right)

    emit(root, nodes_ofs)
    body += nodes

    all_points = [p for ledge in ledges for p in ledge.points]
    mins, maxs = aabb(all_points)
    centre = tuple((mins[a] + maxs[a]) / 2 for a in range(3))
    ext = tuple(maxs[a] - mins[a] for a in range(3))
    inertia = ((ext[1] ** 2 + ext[2] ** 2) / 12, (ext[0] ** 2 + ext[2] ** 2) / 12,
               (ext[0] ** 2 + ext[1] ** 2) / 12)
    radius = max(math.dist(centre, p) for p in all_points)
    byte_size = header_size + len(body)
    surface = struct.pack("<3f3ffIi3i", *centre, *inertia, radius,
                          250 | (byte_size << 8), nodes_ofs, 0, 0,
                          struct.unpack("<i", b"IVPS")[0]) + bytes(body)
    assert len(surface) == byte_size
    header = struct.pack("<4shhi3fi", b"VPHY", 0x100, 0, byte_size, 1.0, 1.0, 1.0, 0)
    return header + surface


# ---------------------------------------------------------------------------

def surfaceprops_from_materials(names, material_dirs):
    result = {}
    for name in names:
        prop = "default"
        for base in material_dirs:
            path = os.path.join(base, name + ".vmt")
            if os.path.isfile(path):
                with open(path, encoding="utf-8", errors="replace") as f:
                    m = re.search(r'\$surfaceprop"?\s+"?([A-Za-z0-9_]+)', f.read())
                if m:
                    prop = m.group(1).lower()
                break
        result[name] = prop
    return result


def texinfo_material(g, texinfo_index):
    if texinfo_index < 0:
        return None
    texdata = g["texinfo"][texinfo_index][-1]
    return g["texnames"][g["texdata"][texdata][3]]


def side_material(g, brush_index, normal_hl):
    first, num, _ = g["brushes"][brush_index]
    best, chosen = -2.0, None
    for i in range(num):
        planenum, texinfo, _, bevel = g["sides"][first + i]
        if bevel:
            continue
        d = dot(normal_hl, g["planes"][planenum][:3])
        if d > best:
            best, chosen = d, texinfo
    return texinfo_material(g, chosen) if chosen is not None else None


def build_collision(bsp, material_dirs):
    g = load_geometry(bsp)
    props = surfaceprops_from_materials(set(g["texnames"]), material_dirs)
    world_props = []

    def world_prop_index(name):
        if name not in world_props:
            if len(world_props) >= 126:
                return 0
            world_props.append(name)
        return world_props.index(name) + 1

    problems = []
    stats = {"solids": 0, "ledges": 0}

    def make_ledges(brush_ids, shrink, world):
        ledges, volume, areas = [], 0.0, {}
        for bi in brush_ids:
            convex = brush_convex(g, bi, shrink)
            if convex is None:
                problems.append("brush %d: вырожденный" % bi)
                continue
            pts, faces = convex
            materials = []
            for poly, n in faces:
                mat = side_material(g, bi, n)
                prop = props.get(mat, "default") if mat else "default"
                materials.append(world_prop_index(prop) if world else 0)
                area = 0.0
                for i in range(1, len(poly) - 1):
                    c = cross(sub(pts[poly[i]], pts[poly[0]]),
                              sub(pts[poly[i + 1]], pts[poly[0]]))
                    area += math.sqrt(dot(c, c)) / 2
                areas[prop] = areas.get(prop, 0.0) + area
            ledge = Ledge(bi, pts, faces, materials)
            if not ledge.is_closed():
                problems.append("brush %d: незамкнутая оболочка" % bi)
                continue
            ledges.append(ledge)
            volume += convex_volume(pts, faces)
        return ledges, volume, areas

    models = []
    for mi in range(len(g["models"])):
        solids, key = [], []
        if mi == 0:
            for mask in (MASK_SOLID, CONTENTS_PLAYERCLIP, CONTENTS_MONSTERCLIP):
                ledges, _, _ = make_ledges(model_brushes(g, 0, mask), 0.0, True)
                if not ledges:
                    continue
                key.append('staticsolid {\n"index" "%d"\n"contents" "%d"\n}\n'
                           % (len(solids), mask))
                solids.append(build_solid(ledges))
                stats["ledges"] += len(ledges)
            if world_props:
                key.append("materialtable {\n" + "".join(
                    '"%s" "%d"\n' % (p, i + 1) for i, p in enumerate(world_props))
                    + "}\n")
        else:
            mask = MASK_SOLID | CONTENTS_PLAYERCLIP | CONTENTS_MONSTERCLIP | MASK_WATER
            ledges, volume, areas = make_ledges(model_brushes(g, mi, mask),
                                                VPHYSICS_SHRINK, False)
            if ledges:
                prop = max(areas, key=areas.get) if areas else "default"
                mass = min(50000.0, max(1.0, volume * METERS_PER_INCH ** 3 *
                                        DENSITY.get(prop, 2000)))
                key.append('solid {\n"index" "0"\n"mass" "%f"\n"surfaceprop" "%s"\n'
                           '"volume" "%f"\n}\n' % (mass, prop, volume))
                solids.append(build_solid(ledges))
                stats["ledges"] += len(ledges)
        if solids:
            models.append((mi, solids, "".join(key).encode("latin-1") + b"\0"))
            stats["solids"] += len(solids)

    blob = bytearray()
    for mi, solids, key in models:
        data_size = sum(4 + len(s) for s in solids)
        blob += struct.pack("<4i", mi, data_size, len(key), len(solids))
        for s in solids:
            blob += struct.pack("<i", len(s)) + s
        blob += key
    blob += struct.pack("<4i", -1, -1, 0, 0)
    stats["models"] = len(models)
    return bytes(blob), stats, problems


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("bsp")
    ap.add_argument("-m", "--materials", action="append", default=[],
                    help="папка materials (для $surfaceprop), можно несколько")
    ap.add_argument("-o", "--output", help="куда записать (по умолчанию - поверх)")
    ap.add_argument("--force", action="store_true",
                    help="заменить уже существующие данные столкновений")
    args = ap.parse_args()

    bsp = BSP(args.bsp)
    if bsp.lump_info(LUMP_PHYSCOLLIDE)[1] > 0 and not args.force:
        print("physcollide: в карте уже есть данные столкновений, ничего не меняю.")
        return 0
    blob, stats, problems = build_collision(bsp, args.materials)
    for p in problems[:20]:
        print("physcollide: ПРЕДУПРЕЖДЕНИЕ:", p)
    bsp.replace_lump(LUMP_PHYSCOLLIDE, blob)
    with open(args.output or args.bsp, "wb") as f:
        f.write(bsp.data)
    print("physcollide: моделей %d, solid-ов %d, выпуклых тел %d, %d байт, проблем %d"
          % (stats["models"], stats["solids"], stats["ledges"], len(blob), len(problems)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
