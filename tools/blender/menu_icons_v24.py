"""Icône 3D V2-4 : ranking (podium).

  blender -b -P tools/blender/menu_icons_v24.py -- <dossier_sortie> [taille_px]
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "menu_icons_v23.py"), encoding="utf-8").read()
exec(compile(src[:src.index("\ndef shop():")].replace("__file__", repr(os.path.join(HERE, "menu_icons_v23.py"))),
             "menu_icons_v23.py", "exec"))


def ranking():
    root = begin()
    o = [cube("p1", (0.86, 0.9, 1.35), (0, 0, -0.42), toon("or", "f9c22e"), 0.07),
         cube("p2", (0.82, 0.86, 0.95), (-0.84, 0, -0.62), toon("bl", "2f6fb0"), 0.07),
         cube("p3", (0.82, 0.86, 0.68), (0.84, 0, -0.755), toon("ro", "d6382f"), 0.07),
         sphere("orange", 0.42, (0, 0, 0.66), toon("o", "f28c28")),
         sphere("goyave", 0.36, (-0.84, 0, 0.2), toon("v", "7cc84a")),
         sphere("mangue", 0.34, (0.84, 0, -0.09), toon("m", "e8543a")),
         cone("couronne", 0.3, 0.38, 0.26, (0, 0, 1.12), toon("y", "ffd84a"))]
    for k in range(5):
        a = R(72 * k)
        import math
        o.append(sphere("c%d" % k, 0.09, (0.36 * math.cos(a), 0.36 * math.sin(a), 1.32), toon("y", "ffd84a")))
    done("ranking", o, root, (12, 0, -10))


ranking()
