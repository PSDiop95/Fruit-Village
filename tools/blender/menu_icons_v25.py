"""Icônes 3D V2-5 : power-ups (pu_*), nuage, pause, et fruits de saison (season_*).

  blender -b -P tools/blender/menu_icons_v25.py -- <dossier_sortie> [taille_px] [nom…]
"""
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "menu_icons_v23.py"), encoding="utf-8").read()
exec(compile(src[:src.index("\ndef shop():")].replace("__file__", repr(os.path.join(HERE, "menu_icons_v23.py"))),
             "menu_icons_v23.py", "exec"))

FACE = (R(90), 0, 0)


def arrow_head(name, loc, mat, angle, r=0.5):
    """Triangle épais dans le plan XZ, pointe vers `angle` (degrés, 0 = droite)."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=3, radius=r, depth=0.42, location=loc, rotation=(R(90), 0, 0))
    o = bpy.context.object
    o.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    o.rotation_euler = (0, R(90 - angle), 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return finish(o, mat, 0.06, smooth=False)


def arc(name, radius, a0, a1, mat, thick=0.17, y=0.0, n=20):
    """Boudin en arc de cercle dans le plan XZ."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = thick
    cu.bevel_resolution = 5
    cu.use_fill_caps = True
    sp = cu.splines.new("POLY")
    sp.points.add(n)
    for i in range(n + 1):
        a = R(a0 + (a1 - a0) * i / n)
        sp.points[i].co = (math.cos(a) * radius, y, math.sin(a) * radius, 1)
    ob = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return finish(bpy.context.object, mat)


def pu_shake():
    root = begin()
    o = [cone("panier", 0.72, 1.0, 0.86, (0, 0, -0.42), toon("c", "c98242")),
         torus("bord", 1.0, 0.12, (0, 0, 0.02), toon("c2", "8a4b22")),
         torus("bande", 0.87, 0.08, (0, 0, -0.42), toon("y", "f9c22e")),
         sphere("f1", 0.42, (-0.42, 0, 0.42), toon("o", "f28c28")), sphere("f2", 0.4, (0.4, 0.05, 0.5), toon("v", "7cc84a")),
         sphere("f3", 0.32, (0.0, -0.1, 0.95), toon("r", "e8483a"))]
    for s in (-1, 1):
        for k, rad in enumerate((1.4, 1.75)):
            a = 0 if s > 0 else 180
            o.append(arc("w%d%d" % (s, k), rad, a - 24, a + 24, toon("b", "3f9fe0"), 0.1))
    done("pu_shake", o, root, (10, 0, 0))


def pu_pestle():
    root = begin()
    o = [cone("mortier", 0.62, 1.0, 1.2, (0, 0, -0.4), toon("m", "b9743a")),
         cyl("pied", 0.78, 0.26, (0, 0, -1.06), toon("p", "8a4b22")),
         torus("bord", 1.0, 0.13, (0, 0, 0.2), toon("p", "8a4b22")),
         torus("frise", 0.85, 0.07, (0, 0, -0.36), toon("y", "f9c22e")),
         cyl("manche", 0.17, 2.0, (0.42, 0, 1.0), toon("w", "e2b06a"), (0, R(24), 0)),
         sphere("tete", 0.32, (0.86, 0, 1.92), toon("w", "e2b06a")),
         sphere("jus1", 0.26, (-0.5, -0.2, 0.42), toon("r", "e8483a")), sphere("jus2", 0.19, (-0.95, -0.1, 0.86), toon("r", "e8483a")),
         sphere("jus3", 0.14, (-0.42, -0.1, 1.05), toon("r", "e8483a"))]
    done("pu_pestle", o, root, (12, 0, 0))


def pu_swap():
    root = begin()
    a, b = toon("g", "4cb944"), toon("o", "f28c28")
    o = [arc("a", 1.0, 25, 150, a, 0.2), arc("b", 1.0, 205, 330, b, 0.2),
         arrow_head("ha", (1.02, 0, 0.12), a, -75), arrow_head("hb", (-1.02, 0, -0.12), b, 105),
         sphere("f", 0.4, (0, 0, 0), toon("r", "e8483a"))]
    done("pu_swap", o, root, (4, 0, -8))


def pu_grow():
    root = begin()
    y = toon("y", "ffc233")
    o = [cube("tige", (0.56, 0.42, 1.1), (0.5, 0, -0.1), y, 0.07), arrow_head("h", (0.5, 0, 0.72), y, 90, 0.86),
         sphere("petit", 0.34, (-0.85, -0.1, -0.72), toon("r", "e8483a")),
         sphere("grand", 0.56, (-0.62, 0.1, 0.35), toon("o", "f28c28")),
         sphere("feuille", 0.2, (-0.5, 0.05, 0.98), toon("v", "4cb944"), (1.5, 0.5, 0.6))]
    done("pu_grow", o, root, (4, 0, -8))


def cloud():
    root = begin()
    w = toon("w", "f4f8ff")
    g = toon("g", "4cb944")
    o = [sphere("a", 0.72, (-0.7, 0, -0.1), w), sphere("b", 0.95, (0.12, 0, 0.3), w), sphere("c", 0.68, (0.95, 0, -0.08), w),
         cube("bas", (2.3, 1.0, 0.7), (0.1, 0, -0.42), w, 0.3),
         cube("t", (0.32, 0.4, 0.72), (0.1, -0.9, -0.42), g, 0.05), arrow_head("h", (0.1, -0.9, 0.12), g, 90, 0.52)]
    done("cloud", o, root, (6, 0, -6))


def season_tabaski():
    """Pastèque entamée."""
    root = begin()
    o = [sphere("p", 1.1, (0, 0.2, 0), toon("v", "3f9a3f"), (1.1, 0.95, 0.95))]
    for k in range(-2, 3):
        o.append(torus("r%d" % k, 1.06, 0.055, (0, 0.2, 0), toon("vf", "1f6b34"), (0, R(90), R(24 * k + 90))))
    o += [cyl("ecorce", 0.88, 0.3, (0.62, -1.05, -0.42), toon("v2", "3f9a3f"), FACE), cyl("blanc", 0.8, 0.34, (0.62, -1.06, -0.42), toon("b", "e9f5c8"), FACE, bevel=0.01),
          cyl("chair", 0.7, 0.38, (0.62, -1.07, -0.42), toon("r", "ee4d4a"), FACE, bevel=0.01)]
    for k in range(6):
        a = R(60 * k + 15)
        o.append(sphere("g%d" % k, 0.075, (0.62 + 0.42 * math.cos(a), -1.28, -0.42 + 0.42 * math.sin(a)), toon("n", "3a2414"), (0.7, 0.5, 1.2)))
    done("season_tabaski", o, root, (10, 0, 0))


def season_magal():
    """Dattes sur leur branche."""
    root = begin()
    d, d2 = toon("d", "9a4a22"), toon("d2", "b8632c")
    o = [arc("br", 1.5, 40, 140, toon("t", "d9a441"), 0.09)]
    for i, (x, z, r) in enumerate([(-0.85, 0.35, 12), (-0.3, 0.1, 5), (0.3, 0.1, -5), (0.85, 0.35, -12), (-0.55, -0.65, 6), (0.05, -0.85, 0), (0.62, -0.65, -6)]):
        s = sphere("dt%d" % i, 0.38, (x, -0.12 * (i % 3), z), d if i % 2 else d2, (0.86, 0.86, 1.35))
        c = sphere("cp%d" % i, 0.17, (x, -0.12 * (i % 3), z + 0.5), toon("c", "e9c46a"), (1, 1, 0.6))
        o += [s, c]
        if i < 4:
            o.append(cyl("q%d" % i, 0.045, 0.7, (x, 0, z + 0.82), toon("t", "d9a441")))
    done("season_magal", o, root, (6, 0, 0))


def season_mangues():
    root = begin()
    o = [sphere("a", 1.0, (0, 0, 0), toon("m", "ff9a2e"), (1.02, 0.95, 1.12)), sphere("b", 0.8, (0.34, -0.28, 0.24), toon("r", "ef4f3a"), (0.9, 0.9, 1.0)),
         cyl("q", 0.09, 0.42, (0.05, 0, 1.22), toon("br", "8b5a2b")), sphere("f1", 0.42, (0.55, 0, 1.3), toon("v", "4cb944"), (1.5, 0.35, 0.5)),
         sphere("f2", 0.34, (-0.42, 0, 1.3), toon("v2", "7cc84a"), (1.4, 0.35, 0.5))]
    for k in range(3):
        a = R(100 + 40 * k)
        o.append(star_disc("s%d" % k, 0.26, 0.11, 4, (1.35 * math.cos(a) - 0.1, -0.6, 1.35 * math.sin(a) - 0.2), FACE, 0.12, toon("y", "ffe27a"), outline=0.03))
    done("season_mangues", o, root, (4, 0, -6))


for fn in (pu_shake, pu_pestle, pu_swap, pu_grow, cloud, season_tabaski, season_magal, season_mangues):
    if len(ARGS) < 3 or fn.__name__ in ARGS[2:]:
        fn()
