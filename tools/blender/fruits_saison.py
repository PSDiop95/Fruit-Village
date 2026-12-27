"""Fruits de saison V2-5 : pasteque (Tabaski), datte (Magal), mangue_or
(mangues). Même rôle et même rayon que la carambole (data/seasons.tres).

  blender -b --factory-startup -P tools/blender/fruits_saison.py -- <dossier>
"""
import math
import os
import re
import sys
import types

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402
import common  # noqa: E402
from common import ROOT, sph  # noqa: E402

with open(os.path.join(ROOT, "data", "seasons.tres"), encoding="utf-8") as _f:
	RADII = {m[0]: float(m[1]) for m in re.findall(r'id = &"([^"]+)"\n.*?radius = ([0-9.]+)', _f.read(), re.S)}


def leaf(mb, base, tip, width=0.3):
	mb.blade(base, tip, width, 0.06, (0.1, -1, 0.3), "ramp_crown", 0.3, 1.0)


def pasteque(mb):
	"""Boule vert vif à larges rayures sombres en zigzag, ventre clair."""
	def pos(th, ph):
		d = sph(th, ph)
		return Vector((d.x * 0.98, d.y * 0.94, d.z * 0.9))

	def col(th, ph, j, i):
		d = sph(th, ph)
		w = math.sin(6 * ph + 0.9 * math.sin(5 * th))
		if w > 0.42:
			return "pasteque_dark"
		if d.z < -0.72:
			return "pasteque_light"
		return "pasteque"

	mb.lat_long(36, 14, pos, col)
	mb.cylinder((0, 0, 0.86), (0.08, 0, 1.08), 0.07, 0.05, 6, "leaf_dark")
	leaf(mb, (0.06, 0, 1.0), (0.52, -0.06, 1.12))


def datte(mb):
	"""Datte dodue : brun brillant, reflet clair, calice doré."""
	def pos(th, ph):
		d = sph(th, ph)
		k = 1.0 + 0.025 * math.sin(7 * ph) * math.sin(th)
		return Vector((d.x * 0.8 * k, d.y * 0.76 * k, d.z * 0.98))

	def col(th, ph, j, i):
		d = sph(th, ph)
		if d.x < -0.42 and d.z > -0.25 and d.y < 0.2:
			return "datte_light"
		return "datte_dark" if d.z < -0.74 else "datte"

	mb.lat_long(24, 14, pos, col)
	for i in range(6):
		a = 2 * math.pi * i / 6 + 0.2
		mb.blade((0.06 * math.cos(a), 0.06 * math.sin(a), 0.96), (0.46 * math.cos(a), 0.44 * math.sin(a), 0.84),
			0.3, 0.07, (0, 0, 1), "", color="gold")
	mb.cylinder((0, 0, 0.92), (0.04, 0, 1.16), 0.08, 0.06, 7, "straw_dark")


def mangue_or(mb):
	"""Mangue dorée : jaune éclatant, joue orange, deux feuilles en couronne."""
	def pos(th, ph):
		d = sph(th, ph)
		lean = 0.1 * d.z
		return Vector((d.x * (0.9 + 0.06 * d.z) + lean, d.y * 0.86, d.z * 0.96))

	def col(th, ph, j, i):
		d = sph(th, ph)
		if d.x > 0.45 and d.z > -0.3:
			return "mangue_or_dark"
		if d.x < -0.4 and d.z > 0.15 and d.y < 0.25:
			return "mangue_or_light"
		return "mangue_or"

	mb.lat_long(28, 14, pos, col)
	mb.cylinder((0.1, 0, 0.9), (0.12, 0, 1.1), 0.07, 0.05, 6, "stem_brown")
	leaf(mb, (0.12, 0, 1.03), (0.62, -0.06, 1.14), 0.28)
	leaf(mb, (0.12, 0, 1.03), (-0.36, -0.06, 1.16), 0.26)


ASSETS = [("pasteque", pasteque, {"height": -0.02, "size": 0.86}), ("datte", datte, {"height": 0.0, "size": 0.8}),
	("mangue_or", mangue_or, {"height": -0.04, "size": 0.84})]

if __name__ == "__main__":
	common.fruit_radius = lambda i: RADII[i]
	for fid, fn, face in ASSETS:
		m = types.SimpleNamespace(FRUIT_ID=fid, build=fn, FACE=face)
		common.build_asset(m, common.out_dir_from_argv())
