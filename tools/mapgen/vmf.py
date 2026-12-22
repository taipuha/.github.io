"""Построение выпуклых брашей и запись VMF (формат Hammer)."""

NODRAW = "tools/toolsnodraw"


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2],
            a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def normalize(a):
    length = dot(a, a) ** 0.5
    return (a[0] / length, a[1] / length, a[2] / length)


def num(v):
    text = "%.4f" % v
    text = text.rstrip("0").rstrip(".")
    return "0" if text in ("-0", "") else text


class Fit:
    """Растянуть текстуру ровно на всю грань (таблички, плакаты)."""

    def __init__(self, material):
        self.material = material


class Face:
    def __init__(self, points, normal, material):
        self.points = points
        self.normal = normal
        self.material = material


class Solid:
    def __init__(self, faces):
        self.faces = faces

    def bounds(self):
        pts = [p for f in self.faces for p in f.points]
        return (tuple(min(p[a] for p in pts) for a in range(3)),
                tuple(max(p[a] for p in pts) for a in range(3)))


def polyhedron(polys, materials):
    """polys: список граней (списки точек); нормали ориентируются наружу."""
    pts = [p for poly in polys for p in poly]
    centre = tuple(sum(p[a] for p in pts) / len(pts) for a in range(3))
    faces = []
    for poly, material in zip(polys, materials):
        normal = None
        for i in range(1, len(poly) - 1):
            c = cross(sub(poly[i], poly[0]), sub(poly[i + 1], poly[0]))
            if dot(c, c) > 1e-6:
                normal = normalize(c)
                break
        if normal is None:
            raise ValueError("вырожденная грань %r" % (poly,))
        if dot(normal, sub(poly[0], centre)) < 0:
            normal = (-normal[0], -normal[1], -normal[2])
        faces.append(Face(list(poly), normal, material))
    return Solid(faces)


def box(x0, y0, z0, x1, y1, z1, material, **faces):
    """Прямоугольный блок. faces: top, bottom, north, south, east, west."""
    x0, x1 = sorted((x0, x1))
    y0, y1 = sorted((y0, y1))
    z0, z1 = sorted((z0, z1))
    if x1 - x0 < 0.5 or y1 - y0 < 0.5 or z1 - z0 < 0.5:
        raise ValueError("слишком тонкий блок %r" % ((x0, y0, z0, x1, y1, z1),))
    quads = {
        "top": [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],
        "bottom": [(x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)],
        "north": [(x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)],
        "south": [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)],
        "east": [(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)],
        "west": [(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)],
    }
    order = ["top", "bottom", "north", "south", "east", "west"]
    return polyhedron([quads[k] for k in order],
                      [faces.get(k, material) for k in order])


def extrude(base, offset, material, caps=None, sides=None):
    """Призма: многоугольник base, сдвинутый на offset."""
    top = [(p[0] + offset[0], p[1] + offset[1], p[2] + offset[2]) for p in base]
    n = len(base)
    polys = [list(base), top]
    for i in range(n):
        j = (i + 1) % n
        polys.append([base[i], base[j], top[j], top[i]])
    mats = [caps or material, caps or material]
    for i in range(n):
        mats.append(sides[i] if sides else material)
    return polyhedron(polys, mats)


def pyramid(cx, cy, z0, half, z1, material, bottom=None):
    base = [(cx - half, cy - half, z0), (cx + half, cy - half, z0),
            (cx + half, cy + half, z0), (cx - half, cy + half, z0)]
    apex = (cx, cy, z1)
    polys = [base] + [[base[i], base[(i + 1) % 4], apex] for i in range(4)]
    mats = [bottom or material] + [material] * 4
    return polyhedron(polys, mats)


class Entity:
    def __init__(self, classname, solids=None, **keys):
        self.classname = classname
        self.keys = keys
        self.solids = solids or []


class VMF:
    def __init__(self, materials, skyname, **world_keys):
        """materials: {имя: Material} - для размеров и масштабов текстур."""
        self.materials = materials
        self.skyname = skyname
        self.world_keys = world_keys
        self.world = []
        self.entities = []
        self.detail = Entity("func_detail")

    def add(self, solid, detail=False):
        (self.detail.solids if detail else self.world).append(solid)
        return solid

    def entity(self, classname, solids=None, **keys):
        ent = Entity(classname, solids, **keys)
        self.entities.append(ent)
        return ent

    # ------------------------------------------------------------ запись --

    def _axes(self, face):
        material = face.material
        fit = isinstance(material, Fit)
        name = material.material if fit else material
        info = self.materials.get(name)
        n = face.normal
        ax, ay, az = abs(n[0]), abs(n[1]), abs(n[2])
        if fit:
            u = normalize(cross((0, 0, 1), n)) if az < 0.9 else (1, 0, 0)
            v = (0, 0, -1) if az < 0.9 else (0, -1, 0)
            width, height = info.size
            us = [dot(p, u) for p in face.points]
            vs = [dot(p, v) for p in face.points]
            su = (max(us) - min(us)) / width
            sv = (max(vs) - min(vs)) / height
            return (name, u, -min(us) / su % width, su,
                    v, -min(vs) / sv % height, sv)
        if az >= ax - 1e-6 and az >= ay - 1e-6:
            u, v = (1, 0, 0), (0, -1, 0)
        elif ax >= ay:
            u, v = (0, 1, 0), (0, 0, -1)
        else:
            u, v = (1, 0, 0), (0, 0, -1)
        scale = info.scale if info else 0.25
        return name, u, 0.0, scale, v, 0.0, scale

    def _solid(self, out, solid, ids, indent="\t"):
        out.append(indent + "solid")
        out.append(indent + "{")
        out.append(indent + '\t"id" "%d"' % next(ids))
        for face in solid.faces:
            p = face.points
            p0, p1 = p[0], p[1]
            p2 = None
            for q in p[2:]:
                c = cross(sub(p0, p1), sub(q, p1))
                if dot(c, c) > 1.0:
                    p2 = q
                    break
            if p2 is None:
                raise ValueError("не найдены 3 неколлинеарные точки %r" % (p,))
            if dot(cross(sub(p0, p1), sub(p2, p1)), face.normal) < 0:
                p0, p2 = p2, p0
            name, u, su_shift, su, v, sv_shift, sv = self._axes(face)
            lm = 32 if name.startswith("nordgrad/snow") else 16
            if name.startswith("tools/"):
                lm = 16
            out.append(indent + "\tside")
            out.append(indent + "\t{")
            out.append(indent + '\t\t"id" "%d"' % next(ids))
            out.append(indent + '\t\t"plane" "%s"' % " ".join(
                "(%s %s %s)" % tuple(num(c) for c in q) for q in (p0, p1, p2)))
            out.append(indent + '\t\t"material" "%s"' % name.upper())
            out.append(indent + '\t\t"uaxis" "[%s %s %s %s] %s"' % (
                num(u[0]), num(u[1]), num(u[2]), num(su_shift), num(su)))
            out.append(indent + '\t\t"vaxis" "[%s %s %s %s] %s"' % (
                num(v[0]), num(v[1]), num(v[2]), num(sv_shift), num(sv)))
            out.append(indent + '\t\t"rotation" "0"')
            out.append(indent + '\t\t"lightmapscale" "%d"' % lm)
            out.append(indent + '\t\t"smoothing_groups" "0"')
            out.append(indent + "\t}")
        out.append(indent + "}")

    def write(self, path):
        ids = iter(range(1, 10 ** 7))
        out = ["versioninfo", "{", '\t"editorversion" "400"',
               '\t"editorbuild" "8864"', '\t"mapversion" "1"',
               '\t"formatversion" "100"', '\t"prefab" "0"', "}",
               "viewsettings", "{", '\t"bSnapToGrid" "1"', '\t"bShowGrid" "1"',
               '\t"nGridSpacing" "16"', "}",
               "world", "{", '\t"id" "%d"' % next(ids), '\t"mapversion" "1"',
               '\t"classname" "worldspawn"', '\t"skyname" "%s"' % self.skyname,
               '\t"maxpropscreenwidth" "-1"',
               '\t"detailvbsp" "detail.vbsp"',
               '\t"detailmaterial" "detail/detailsprites"']
        for key, value in self.world_keys.items():
            out.append('\t"%s" "%s"' % (key, value))
        for solid in self.world:
            self._solid(out, solid, ids)
        out.append("}")
        entities = self.entities + ([self.detail] if self.detail.solids else [])
        for ent in entities:
            out.append("entity")
            out.append("{")
            out.append('\t"id" "%d"' % next(ids))
            out.append('\t"classname" "%s"' % ent.classname)
            for key, value in ent.keys.items():
                if '"' in str(value) or "\n" in str(value):
                    raise ValueError("недопустимое значение ключа %s" % key)
                out.append('\t"%s" "%s"' % (key, value))
            for solid in ent.solids:
                self._solid(out, solid, ids)
            out.append("}")
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(out) + "\n")
