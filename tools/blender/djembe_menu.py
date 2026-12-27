"""Djembé du menu principal : la mascotte est assise sur le bord avant de la peau.
Repère Blender : Z haut, avant = -Y ; dessus de la peau en z = 0, pied en z = -BASE.
Le fût est décalé vers l'arrière : les jambes du singe pendent devant.

  blender -b --factory-startup -P tools/blender/djembe_menu.py -- <dossier>
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402
import common  # noqa: E402
from mascot_singe import tube  # noqa: E402

ASSET_NAME = "djembe_menu"
MAX_TRIS = 9000
CY = 0.42
BASE = 1.42
SIDES = 40
# (rayon, z, couleur de l'anneau vers le suivant)
PROFILE = [(0.0, -0.005, "drum_skin"), (0.52, 0.0, "drum_skin"), (0.64, -0.012, "drum_skin"), (0.675, -0.05, "drum_skin"),
	(0.68, -0.11, "wood"), (0.665, -0.3, "wood"), (0.6, -0.52, "wood"), (0.46, -0.74, "wood_dark"),
	(0.36, -0.86, "wax_yellow"), (0.345, -0.91, "wax_red"), (0.345, -0.98, "wax_yellow"), (0.36, -1.03, "wood"),
	(0.41, -1.2, "wood"), (0.48, -1.36, "wood_dark"), (0.49, -BASE, "wood_dark"), (0.0, -BASE, "wood_dark")]


def build(mb):
	def p(r, z, a):
		return Vector((math.cos(a) * r, CY + math.sin(a) * r, z))
	rings = [[mb.v(p(max(r, 0.001), z, 2 * math.pi * k / SIDES)) for k in range(SIDES)] for r, z, _c in PROFILE]
	for j in range(len(PROFILE) - 1):
		for k in range(SIDES):
			k2 = (k + 1) % SIDES
			a = 2 * math.pi * (k + 0.5) / SIDES
			out = Vector((math.cos(a), math.sin(a), 0))
			if j < 2:
				out = Vector((0, 0, 1))
			elif j == len(PROFILE) - 2:
				out = Vector((0, 0, -1))
			mb.face([rings[j][k], rings[j][k2], rings[j + 1][k2], rings[j + 1][k]], PROFILE[j][2], facing=out)
	# Cercles et cordage en zigzag.
	for r, z, col, w in ((0.7, -0.12, "wax_red", 0.032), (0.7, -0.19, "wax_yellow", 0.02), (0.585, -0.58, "wax_green", 0.03)):
		tube(mb, [p(r, z, 2 * math.pi * k / 24) for k in range(25)], [w] * 25, col, 8, 1)
	n = 20
	zig = []
	for k in range(n * 2 + 1):
		a = 2 * math.pi * k / (n * 2)
		zig.append(p(0.695, -0.2, a) if k % 2 == 0 else p(0.6, -0.56, a))
	for a, b in zip(zig, zig[1:]):
		mb.cylinder(a, b, 0.014, 0.014, 6, "cloth_cream", smooth=True)
	# Losanges wax sur le pied.
	for k in range(12):
		a = 2 * math.pi * k / 12
		z, r = -1.2, 0.425
		q = [p(r - 0.022, z + 0.1, a), p(r, z, a + 0.17), p(r + 0.04, z - 0.1, a), p(r, z, a - 0.17)]
		mb.face([mb.v(v) for v in q], ("wax_yellow", "wax_red", "turquoise")[k % 3], smooth=False,
			facing=(math.cos(a), math.sin(a), 0))


if __name__ == "__main__":
	common.run_prop(sys.modules[__name__])
