"""Fruits magiques V2-2 : carambole (étoile dorée) et piment (petit et dodu).
Rayon lu dans data/specials.tres. Même pipeline que les fruits (build_asset).

  blender -b --factory-startup -P tools/blender/fruits_magiques.py -- <dossier>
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

with open(os.path.join(ROOT, "data", "specials.tres"), encoding="utf-8") as _f:
	RADII = {m[0]: float(m[1]) for m in re.findall(r'id = &"([^"]+)"\n.*?radius = ([0-9.]+)', _f.read(), re.S)}


def carambole(mb):
	"""Étoile à 5 branches rebondies, face caméra."""
	def k(ph):
		c = math.cos(5 * (ph - math.pi * 0.5))
		return 0.74 + 0.26 * math.copysign(abs(c) ** 0.8, c)

	def pos(th, ph):
		# Pôles = avant / arrière : l'étoile est dessinée dans le plan XZ.
		r = math.sin(th) ** 0.75 * k(ph)
		return Vector((r * math.cos(ph), -math.cos(th) * 0.46, r * math.sin(ph)))

	def col(th, ph, j, i):
		c = math.cos(5 * (ph - math.pi * 0.5))
		edge = math.sin(th)
		if edge > 0.86 and c > 0.55:
			return "carambole_edge"
		if c < -0.55 and edge > 0.6:
			return "carambole_dark"
		return "carambole"

	mb.lat_long(40, 10, pos, col)
	mb.cylinder((0, 0, 0.92), (0.05, 0, 1.12), 0.06, 0.04, 6, "leaf_dark")
	mb.blade((0.03, 0, 1.03), (0.42, -0.06, 1.16), 0.2, 0.04, (0.1, -1, 0.2), "ramp_crown", 0.3, 1.0)


def piment(mb):
	"""Piment rouge ventru à pointe recourbée, calice vert, mèche de queue."""
	def pos(th, ph):
		d = sph(th, ph)
		low = max(-d.z, 0.0)
		w = 0.8 * (1.0 - 0.45 * low ** 1.5)
		x = d.x * w + 0.34 * low ** 3
		return Vector((x, d.y * w * 0.92, d.z * (0.72 if d.z > 0 else 0.98)))

	def col(th, ph, j, i):
		d = sph(th, ph)
		if d.x < -0.45 and d.z > -0.1 and d.y < 0.2:
			return "piment_light"
		return "piment_dark" if d.z < -0.82 else "piment"

	mb.lat_long(22, 14, pos, col)
	for i in range(6):
		a = 2 * math.pi * i / 6 + 0.2
		mb.blade((0.08 * math.cos(a), 0.08 * math.sin(a), 0.78), (0.52 * math.cos(a), 0.48 * math.sin(a), 0.56),
			0.34, 0.08, (0, 0, 1), "ramp_crown", 0.2, 0.7)
	mb.cylinder((0, 0, 0.7), (-0.05, 0, 0.98), 0.11, 0.07, 7, "leaf_dark")
	mb.cylinder((-0.05, 0, 0.96), (-0.2, 0, 1.12), 0.07, 0.04, 6, "leaf")


ASSETS = [("carambole", carambole, {"height": -0.02, "size": 0.72}), ("piment", piment, {"height": 0.12, "size": 0.86})]

if __name__ == "__main__":
	common.fruit_radius = lambda i: RADII[i]
	for fid, fn, face in ASSETS:
		m = types.SimpleNamespace(FRUIT_ID=fid, build=fn, FACE=face)
		common.build_asset(m, common.out_dir_from_argv())
