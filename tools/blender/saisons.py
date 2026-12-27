"""Bâtiments souvenirs des saisons (V2-5) : assets/models/saisons.glb.
Un objet par état : <saison>_<1..3>, plus prop_<saison> (décor de partie).
Mêmes briques et même repère que village.py.

  blender -b --factory-startup -P tools/blender/saisons.py -- <dossier>
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import common  # noqa: E402
from common import MeshBuilder, to_object  # noqa: E402

from village import PI, awning, ball, basket, bunting, crate, cyl, fence, flag, lamps, pole, tree  # noqa: E402


def sheep(mb, x, y, s=1.0, side=1, wool="wool"):
	"""Mouton debout, tête du côté `side` (1 = droite), tourné vers nous."""
	for lx in (-0.17, 0.17):
		for ly in (-0.1, 0.1):
			mb.cylinder((x + lx * s, y + ly * s, 0), (x + lx * s, y + ly * s, 0.24 * s), 0.035 * s, 0.045 * s, 5, "skin_dark")
	for k, (dx, dy, dz, r) in enumerate([(0, 0, 0.42, 0.25), (-0.2, 0.02, 0.42, 0.2), (0.2, 0, 0.44, 0.2), (0, -0.1, 0.5, 0.2),
			(-0.1, 0.08, 0.55, 0.18), (0.12, 0.06, 0.56, 0.17)]):
		ball(mb, (x + dx * s, y + dy * s, dz * s), r * s, wool if k % 3 else "wool_shade", 7, 5)
	hx = x + side * 0.4 * s
	ball(mb, (hx, y - 0.1 * s, 0.6 * s), 0.13 * s, "skin_dark", 7, 5, 1.15)
	ball(mb, (hx - side * 0.04 * s, y - 0.06 * s, 0.73 * s), 0.1 * s, wool, 6, 4)
	for e in (-1, 1):
		ball(mb, (hx + e * 0.12 * s, y - 0.08 * s, 0.63 * s), 0.045 * s, "skin", 5, 3)
		ball(mb, (hx + e * 0.05 * s, y - 0.215 * s, 0.64 * s), 0.028 * s, "white", 5, 3)
		ball(mb, (hx + e * 0.05 * s, y - 0.238 * s, 0.64 * s), 0.014 * s, "black", 4, 3)


def mat(mb, x, y, w, d, cols=("wax_red", "wax_yellow", "wax_green")):
	n = 7
	for k in range(n):
		x0 = x - w / 2 + w * k / n
		mb.box((x0 + w / n / 2, y, 0.025), (w / n, d, 0.05), cols[k % len(cols)])


def tabaski(mb, L):
	"""L'enclos en fête : moutons, puis auvent et mangeoire, puis fanions."""
	pts = [(-1.0, -0.62), (-1.0, 0.7), (0.0, 0.78), (1.0, 0.7), (1.0, -0.62)]
	fence(mb, pts, 0.42)
	for k in range(9):
		a = k * 2.4
		ball(mb, (math.cos(a) * 0.62 * (k % 3 + 1) / 3, 0.12 + math.sin(a) * 0.42, 0.02), 0.17, "straw", 6, 3, 0.35)
	sheep(mb, -0.42, -0.1, 0.95, 1)
	if L >= 2:
		sheep(mb, 0.45, 0.28, 0.9, -1)
		for sx in (-1, 1):
			pole(mb, (sx * 1.02, 0.78, 0), (sx * 1.02, 0.78, 1.5), 0.05)
			pole(mb, (sx * 1.02, 0.02, 0), (sx * 1.02, 0.02, 1.25), 0.05)
		awning(mb, 0, 0.38, 1.55, 2.3, 1.1, 0.34, ["wax_green", "cloth_cream"], 10)
		mb.box((0.5, -0.5, 0.14), (0.7, 0.24, 0.2), "wood_light", {"top": "straw"})
	if L >= 3:
		sheep(mb, 0.3, -0.72, 0.7, 1, "boubou_white")
		for sx in (-1, 1):
			flag(mb, sx * 1.12, 0.78, 1.45, 0.75, "wax_red" if sx < 0 else "wax_yellow", 0.4)
		bunting(mb, (-1.15, -0.2, 1.3), (1.15, -0.2, 1.3), 9, 0.16, size=0.17)
		basket(mb, -1.28, -0.7, 0, 0.27, "pasteque")
		basket(mb, 1.3, -0.62, 0, 0.24, "wax_orange")


def teapot(mb, x, y, z, s, color="gold"):
	ball(mb, (x, y, z + 0.13 * s), 0.14 * s, color, 8, 5)
	cyl(mb, x, y, z + 0.22 * s, z + 0.32 * s, 0.06 * s, 0.03 * s, 7, color)
	mb.cylinder((x + 0.1 * s, y, z + 0.12 * s), (x + 0.25 * s, y, z + 0.26 * s), 0.035 * s, 0.02 * s, 5, color)


def magal(mb, L):
	"""La tente du partage : nattes et grands plats, café, puis lanternes."""
	mat(mb, 0, -0.05, 1.9, 1.2, ("indigo", "cloth_cream", "turquoise"))
	for sx in (-1, 1):
		pole(mb, (sx * 0.95, 0.55, 0), (sx * 0.95, 0.55, 1.35), 0.05)
	awning(mb, 0, 0.42, 1.62, 2.1, 0.75, 0.24, ["boubou_white", "turquoise"], 8)
	cyl(mb, 0, -0.1, 0.05, 0.13, 0.36, 0.42, 14, "metal", "cloth_cream")
	for k in range(6):
		a = 2 * PI * k / 6
		ball(mb, (math.cos(a) * 0.2, -0.1 + math.sin(a) * 0.2, 0.15), 0.09, "datte" if k % 2 else "datte_light", 6, 4, 0.8)
	if L >= 2:
		mb.box((0.72, 0.35, 0.25), (0.62, 0.42, 0.5), "wood_light", {"front": "indigo"})
		teapot(mb, 0.62, 0.3, 0.5, 1.0)
		for k in range(3):
			cyl(mb, 0.86, 0.2 + k * 0.12, 0.5, 0.58, 0.035, 0.05, 7, "boubou_white", "stem_dark")
		for x in (-0.72, -0.38):
			ball(mb, (x, 0.32, 0.15), 0.19, "fuchsia" if x < -0.5 else "wax_yellow", 8, 4, 0.55)
	if L >= 3:
		for sx in (-1, 1):
			pole(mb, (sx * 1.15, -0.65, 0), (sx * 1.15, -0.65, 1.3), 0.05)
			ball(mb, (sx * 1.15, -0.65, 1.42), 0.15, "lamp", 8, 6, 1.2)
			cyl(mb, sx * 1.15, -0.65, 1.56, 1.66, 0.12, 0.03, 8, "gold")
		lamps(mb, (-1.15, -0.65, 1.28), (1.15, -0.65, 1.28), 9, 0.2, 0.07)
		cyl(mb, -0.55, -0.45, 0.05, 0.11, 0.2, 0.24, 12, "metal", "straw")
		cyl(mb, 0.5, -0.5, 0.05, 0.11, 0.2, 0.24, 12, "metal", "wax_orange")


def mangues(mb, L):
	"""La cabane aux mangues : manguier et panier, étal, puis fête."""
	tree(mb, -0.55, 0.45, 1.35 + 0.15 * L, 0.72, "mangue_or", 7, 1)
	basket(mb, 0.35, -0.2, 0, 0.34, "mangue_or")
	crate(mb, 0.92, 0.0, 0, 0.36)
	if L >= 2:
		mb.box((0.5, 0.18, 0.42), (1.3, 0.55, 0.08), "wood_light")
		for sx in (-0.08, 1.08):
			mb.box((sx, 0.18, 0.2), (0.08, 0.45, 0.4), "wood")
			pole(mb, (sx, 0.42, 0), (sx, 0.42, 1.35), 0.045)
		for k in range(5):
			ball(mb, (0.02 + 0.24 * k, 0.16, 0.56), 0.13, "mangue_or" if k % 2 else "mangue", 7, 5)
		awning(mb, 0.5, 0.15, 1.42, 1.55, 0.95, 0.32, ["wax_yellow", "wax_orange"], 7)
		basket(mb, -0.5, -0.55, 0, 0.28, "mangue")
	if L >= 3:
		bunting(mb, (-1.05, -0.5, 1.35), (1.3, -0.5, 1.2), 9, 0.2, size=0.17)
		for sx in (-1.05, 1.3):
			pole(mb, (sx, -0.5, 0), (sx, -0.5, 1.38), 0.045)
		crate(mb, 0.98, -0.75, 0, 0.34, "wood")
		for k in range(4):
			ball(mb, (0.9 + 0.13 * (k % 2), -0.82 + 0.13 * (k // 2), 0.4), 0.1, "mangue_or", 6, 4)
		flag(mb, 1.15, 0.45, 1.5, 0.7, "wax_green", 0.4)


def prop_tabaski(mb):
	sheep(mb, -0.35, 0, 1.0, 1)
	sheep(mb, 0.5, 0.1, 0.85, -1, "boubou_white")


def prop_magal(mb):
	for x, h in ((-0.4, 1.25), (0.4, 1.0)):
		pole(mb, (x, 0, 0), (x, 0, h), 0.05)
		ball(mb, (x, 0, h + 0.13), 0.17, "lamp", 8, 6, 1.2)
		cyl(mb, x, 0, h + 0.28, h + 0.4, 0.14, 0.03, 8, "gold")
	basket(mb, 0, -0.2, 0, 0.3, "datte_light")


def prop_mangues(mb):
	basket(mb, -0.38, 0, 0, 0.42, "mangue_or")
	crate(mb, 0.42, 0.05, 0, 0.5)
	for k in range(5):
		ball(mb, (0.3 + 0.12 * (k % 3), -0.05 + 0.14 * (k // 3), 0.58), 0.13, "mangue", 6, 4)


def objects():
	for name, fn in (("tabaski", tabaski), ("magal", magal), ("mangues", mangues)):
		for L in (1, 2, 3):
			yield "%s_%d" % (name, L), (lambda mb, fn=fn, L=L: fn(mb, L))
	yield "prop_tabaski", prop_tabaski
	yield "prop_magal", prop_magal
	yield "prop_mangues", prop_mangues


def main():
	out = common.out_dir_from_argv()
	common.reset_scene()
	objs, total = [], 0
	for name, fn in objects():
		mb = MeshBuilder()
		fn(mb)
		o = to_object(mb, name)
		tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
		assert tris < 5000, "%s : %d triangles" % (name, tris)
		print("ASSET %s tris=%d" % (name, tris))
		total += tris
		objs.append(o)
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.select_set(True)
	os.makedirs(out, exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(out, "saisons.glb"), export_format="GLB", use_selection=True,
		export_yup=True, export_apply=True, export_texcoords=True, export_normals=True, export_materials="EXPORT",
		export_image_format="NONE", export_animations=False, export_cameras=False, export_lights=False)
	print("ASSET saisons.glb total=%d" % total)


if __name__ == "__main__":
	main()
