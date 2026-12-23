"""Icônes 3D V2-2 : village, rush, coffre, main (tutoriel), retour, cadenas,
et badges de bonus. Même rendu que menu_icons.py (dont les briques sont reprises).

  blender -b -P tools/blender/menu_icons_v22.py -- <dossier_sortie> [taille_px]
"""
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "menu_icons.py"), encoding="utf-8").read()
exec(compile(src[:src.index("\nICONS = {")], "menu_icons.py", "exec"))

R = math.radians


def cone(name, r0, r1, depth, loc, mat, rot=(0, 0, 0), verts=40, bevel=0.03):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r0, radius2=r1, depth=depth, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    return finish(o, mat, bevel)


def begin():
    _mats.clear()
    reset()
    return new_root()


def done(name, objs, root, tilt):
    parent_to(objs, root)
    frame_camera(root, tilt)
    render(name)


def village():
    root = begin()
    o = [cyl("sol", 1.75, 0.22, (0, 0, -0.98), toon("g", "86c24a")),
         cyl("mur", 0.72, 0.95, (-0.55, -0.25, -0.42), toon("m", "f0cf90")),
         cyl("bande", 0.75, 0.2, (-0.55, -0.25, -0.78), toon("b", "c8643a")),
         cone("toit", 1.12, 0.06, 0.95, (-0.55, -0.25, 0.48), toon("t", "e9b44c")),
         cube("porte", (0.38, 0.12, 0.62), (-0.55, -0.98, -0.55), toon("p", "2f6fb0"), 0.05),
         cone("tronc", 0.42, 0.26, 1.35, (0.85, 0.5, -0.25), toon("tr", "a67c5b")),
         sphere("f1", 0.66, (0.85, 0.5, 0.85), toon("f", "4fae3e"), (1.15, 1, 0.8)),
         sphere("f2", 0.48, (1.4, 0.4, 0.55), toon("f", "4fae3e"), (1.1, 1, 0.8)),
         sphere("f3", 0.5, (0.35, 0.6, 0.72), toon("f3", "7cc84a"), (1.1, 1, 0.8))]
    done("village", o, root, (16, 0, -14))


def rush():
    root = begin()
    face = (R(90), 0, 0)
    o = [cyl("corps", 1.2, 0.5, (0, 0, 0), toon("c", "d6382f"), face, bevel=0.1),
         cyl("cadran", 0.95, 0.56, (0, -0.02, 0), toon("w", "fff3df"), face, bevel=0.03),
         cyl("bouton", 0.24, 0.36, (0, 0, 1.42), toon("y", "f9c22e")),
         cube("tige", (0.2, 0.2, 0.3), (0, 0, 1.22), toon("k", "8b5a2b"), 0.03),
         cube("aig", (0.13, 0.08, 0.74), (0.24, -0.36, 0.26), toon("a", "1f2a5a"), 0.02, (0, R(42), 0)),
         cyl("axe", 0.13, 0.14, (0, -0.36, 0), toon("y", "f9c22e"), face, bevel=0.02)]
    for k in range(4):
        a = k * math.pi / 2
        o.append(cube("m%d" % k, (0.11, 0.06, 0.2), (math.sin(a) * 0.76, -0.32, math.cos(a) * 0.76), toon("k2", "3a2414"), 0.01, (0, a, 0)))
    for k in range(3):
        o.append(cube("v%d" % k, (0.62 - 0.12 * k, 0.12, 0.13), (-1.62 + 0.03 * k, 0, 0.42 - 0.42 * k), toon("o", "f28c28"), 0.05))
    done("rush", o, root, (6, 0, -14))


def coffre():
    root = begin()
    bpy.ops.mesh.primitive_uv_sphere_add(segments=36, ring_count=18, radius=1.2, location=(0, 0, 0))
    bowl = bpy.context.object
    for v in bowl.data.vertices:
        v.co.z = min(v.co.z, 0.22)
    finish(bowl, toon("cal", "d9a35b"))
    o = [bowl, torus("bord", 1.18, 0.12, (0, 0, 0.24), toon("bo", "a8743a"))]
    spots = [(0, 0), (0.55, -0.1), (-0.55, -0.05), (0.2, -0.55), (-0.3, -0.5), (0.3, 0.45), (-0.25, 0.45)]
    for k, (x, y) in enumerate(spots):
        o.append(cyl("p%d" % k, 0.42, 0.14, (x, y, 0.42 + 0.12 * (k % 3)), toon("or", "f9c22e"), (R(12 * ((k % 3) - 1)), R(14 * ((k % 2) * 2 - 1)), 0), bevel=0.03))
    o.append(cyl("top", 0.46, 0.15, (0.02, -0.3, 0.86), toon("or2", "ffd84a"), (R(62), R(8), 0), bevel=0.03))
    done("coffre", o, root, (24, 0, 0))


def main_doigt():
    root = begin()
    sk = toon("sk", "8a5634")
    o = [cube("paume", (1.05, 0.5, 0.95), (0, 0, -0.35), sk, 0.24),
         cyl("index", 0.21, 1.25, (-0.3, 0, 0.62), sk, bevel=0.06), sphere("bout", 0.215, (-0.3, 0, 1.24), sk),
         cyl("manche", 0.6, 0.5, (0.02, 0, -1.08), toon("mn", "f28c28"), bevel=0.08),
         torus("br", 0.58, 0.09, (0.02, 0, -0.86), toon("or", "f9c22e"))]
    for k in range(3):
        o.append(sphere("d%d" % k, 0.235, (0.02 + 0.28 * k, -0.1, 0.14 - 0.05 * k), sk, (0.8, 1.1, 1.15)))
    o.append(sphere("pouce", 0.24, (-0.6, -0.12, -0.2), sk, (0.85, 1, 1.5)))
    done("main", o, root, (0, 18, 0))


def retour():
    root = begin()
    m = toon("o", "f28c28")
    o = [cube("barre", (1.5, 0.4, 0.5), (0.45, 0, 0), m, 0.1)]
    bpy.ops.mesh.primitive_cylinder_add(vertices=3, radius=1.0, depth=0.4, location=(-0.6, 0, 0), rotation=(R(90), R(-90), 0))
    o.append(finish(bpy.context.object, m, 0.12))
    done("retour", o, root, (0, 0, 0))


def cadenas():
    root = begin()
    o = [cube("corps", (1.5, 0.7, 1.2), (0, 0, -0.4), toon("y", "f9c22e"), 0.18),
         torus("anse", 0.5, 0.14, (0, 0, 0.3), toon("m", "a9b8c2"), (R(90), 0, 0)),
         cyl("trou", 0.17, 0.1, (0, -0.36, -0.3), toon("k", "3a2414"), (R(90), 0, 0), bevel=0.01),
         cube("fente", (0.13, 0.1, 0.36), (0, -0.36, -0.52), toon("k", "3a2414"), 0.01)]
    done("cadenas", o, root, (4, 0, -12))


def tambour():
    root = begin()
    o = [cone("haut", 0.55, 1.0, 1.1, (0, 0, 0.35), toon("r", "d6382f")), cone("bas", 0.7, 0.5, 0.75, (0, 0, -0.6), toon("w", "8b5a2b")),
         cyl("peau", 1.04, 0.16, (0, 0, 0.94), toon("p", "fff3df")), torus("cercle", 1.0, 0.09, (0, 0, 0.78), toon("y", "f9c22e")),
         torus("taille", 0.56, 0.08, (0, 0, -0.2), toon("y", "f9c22e"))]
    for k in range(9):
        a = 2 * math.pi * k / 9
        o.append(cone("t%d" % k, 0.11, 0.01, 0.5, (math.cos(a) * 0.86, math.sin(a) * 0.86, 0.45), toon("g", "2e8b57"), (R(180), 0, 0), 12, 0.0))
    done("tambour", o, root, (22, 0, 0))


for fn in (village, rush, coffre, main_doigt, retour, cadenas, tambour):
    fn()
