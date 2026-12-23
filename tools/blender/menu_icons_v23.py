"""Icônes 3D V2-3 (boutique) : shop, no_ads, starter, coins_s, coins_m, coins_l.

  blender -b -P tools/blender/menu_icons_v23.py -- <dossier_sortie> [taille_px]
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "menu_icons_v22.py"), encoding="utf-8").read()
exec(compile(src[:src.index("\nfor fn in (")].replace("__file__", repr(os.path.join(HERE, "menu_icons_v22.py"))),
             "menu_icons_v22.py", "exec"))


def coin(name, loc, r=0.42, rot=(0, 0, 0)):
    return [cyl(name, r, 0.16, loc, toon("or", "f9c22e"), rot, bevel=0.035),
            cyl(name + "c", r * 0.66, 0.18, loc, toon("or2", "e59a12"), rot, bevel=0.02)]


def pile(x, y, n, base=-0.95, r=0.42):
    out = []
    for k in range(n):
        out += coin("c%.1f%.1f%d" % (x, y, k), (x + 0.03 * ((k % 3) - 1), y, base + 0.17 * k), r)
    return out


def shop():
    root = begin()
    o = [cube("comptoir", (2.3, 1.0, 0.85), (0, 0, -0.75), toon("bois", "b9743a"), 0.08),
         cube("bande", (2.36, 1.06, 0.2), (0, 0, -0.42), toon("bl", "2f6fb0"), 0.04)]
    for x in (-1.05, 1.05):
        o.append(cyl("p%.0f" % x, 0.08, 1.5, (x, 0.3, 0.3), toon("pied", "8b5a2b")))
    for k in range(5):
        c = "d6382f" if k % 2 == 0 else "fff3df"
        o.append(cube("t%d" % k, (0.54, 1.5, 0.16), (-1.08 + 0.54 * k, -0.1, 1.02), toon("t" + c, c), 0.05, (R(22), 0, 0)))
        o.append(cyl("f%d" % k, 0.27, 0.14, (-1.08 + 0.54 * k, -0.78, 0.7), toon("t" + c, c), (R(90), 0, 0), bevel=0.03))
    o += coin("a", (0, -0.72, -0.72), 0.36, (R(90), 0, 0))
    o += [sphere("m1", 0.3, (-0.6, -0.1, -0.12), toon("or", "f28c28")), sphere("m2", 0.32, (0.02, -0.05, -0.1), toon("v", "7cc84a")),
          sphere("m3", 0.3, (0.62, -0.1, -0.12), toon("r", "d6382f"))]
    done("shop", o, root, (10, 0, -12))


def no_ads():
    root = begin()
    face = (R(90), 0, 0)
    o = [cube("ecran", (2.0, 0.3, 1.35), (0, 0.1, 0), toon("n", "1f2a5a"), 0.12),
         cube("image", (1.7, 0.34, 1.05), (0, 0.06, 0), toon("b", "5cb8ec"), 0.05)]
    bpy.ops.mesh.primitive_cylinder_add(vertices=3, radius=0.42, depth=0.2, location=(0.02, -0.16, 0), rotation=(R(90), R(90), 0))
    o.append(finish(bpy.context.object, toon("w", "fff3df"), 0.04))
    o += [torus("rond", 1.32, 0.17, (0, -0.42, 0), toon("r", "d6382f"), face),
          cube("barre", (0.3, 0.24, 2.5), (0, -0.42, 0), toon("r", "d6382f"), 0.05, (0, R(45), 0))]
    done("no_ads", o, root, (4, 0, -10))


def starter():
    root = begin()
    o = [cone("panier", 0.95, 1.25, 1.0, (0, 0, -0.55), toon("in", "4d6fd0")),
         torus("bord", 1.24, 0.13, (0, 0, -0.03), toon("in2", "2b3f8f")),
         torus("liseré", 1.12, 0.07, (0, 0, -0.5), toon("y", "f9c22e")),
         sphere("mg", 0.52, (-0.52, 0.05, 0.3), toon("o", "f28c28")), sphere("gv", 0.5, (0.5, 0.1, 0.28), toon("v", "7cc84a")),
         cyl("tige", 0.05, 0.25, (-0.52, 0.05, 0.86), toon("br", "8b5a2b"))]
    o += coin("a", (0.05, -0.62, 0.32), 0.46, (R(68), 0, 0))
    o += coin("b", (0.62, -0.72, 0.16), 0.36, (R(60), R(18), 0))
    done("starter", o, root, (18, 0, 0))


def coins_s():
    root = begin()
    done("coins_s", pile(-0.35, 0.1, 3, -0.4, 0.62) + coin("d", (0.62, -0.35, -0.02), 0.6, (R(68), R(12), 0)), root, (22, 0, 0))


def coins_m():
    root = begin()
    done("coins_m", pile(-0.75, 0.1, 5, r=0.52) + pile(0.35, 0.2, 8, r=0.52) + pile(-0.15, -0.75, 3, r=0.52)
         + coin("d", (0.95, -0.7, -0.6), 0.5, (R(70), R(14), 0)), root, (20, 0, 0))


def coins_l():
    root = begin()
    o = [cube("bas", (2.3, 1.4, 1.0), (0, 0, -0.65), toon("bois", "b9743a"), 0.1),
         cube("fer", (0.3, 1.46, 1.04), (-0.75, 0, -0.65), toon("y", "e59a12"), 0.04), cube("fer2", (0.3, 1.46, 1.04), (0.75, 0, -0.65), toon("y", "e59a12"), 0.04),
         cube("couv", (2.3, 0.3, 1.2), (0, 0.85, 0.45), toon("bois2", "8b5a2b"), 0.1, (R(-14), 0, 0))]
    for i, (x, y, z) in enumerate([(-0.75, 0, 0), (0, 0.1, 0.05), (0.75, 0, 0), (-0.4, -0.3, 0.16), (0.4, -0.3, 0.16), (0, 0, 0.32), (-0.45, 0.3, 0.3), (0.5, 0.3, 0.3)]):
        o += coin("g%d" % i, (x, y, z), 0.44, (R(18 * ((i % 3) - 1)), R(16 * ((i % 2) * 2 - 1)), 0))
    o += coin("dv", (0.05, -0.95, -0.55), 0.42, (R(72), 0, 0))
    done("coins_l", o, root, (18, 0, 0))


ALL = {f.__name__: f for f in (shop, no_ads, starter, coins_s, coins_m, coins_l)}
only = os.environ.get("FV_ICON")
for name, fn in ALL.items():
    if not only or name in only.split(","):
        fn()
