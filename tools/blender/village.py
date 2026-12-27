"""Mon Village (V2-2) : assets/models/village.glb. Un seul fichier, un objet
nommé par état : <batiment>_<1..5>, baobab_<0..4>_trunk / _crown, ground,
chest, sign, palm. Repère Blender (Z haut, avant = -Y), mètres.

  blender -b --factory-startup -P tools/blender/village.py -- <dossier>
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import common  # noqa: E402
from common import MeshBuilder, hash01, sph, to_object  # noqa: E402

PI = math.pi
WAX = ["wax_orange", "wax_yellow", "wax_green", "wax_red", "indigo_light", "fuchsia", "turquoise"]


# ---------------------------------------------------------------- Briques

def ball(mb, c, r, color, seg=8, rings=5, squash=1.0):
	c = Vector(c)
	mb.lat_long(seg, rings, lambda th, ph: c + Vector((sph(th, ph).x * r, sph(th, ph).y * r, sph(th, ph).z * r * squash)),
		lambda *a: color)


def lumpy(mb, c, r, colors, seed=0, seg=10, rings=6, squash=0.8, amp=0.14):
	"""Boule de feuillage bosselée : clair en haut, sombre dessous."""
	c = Vector(c)

	def pos(th, ph):
		d = sph(th, ph)
		k = 1.0 + amp * math.sin(3 * ph + seed) * math.sin(th) + amp * 0.6 * math.sin(5 * ph + 2.1 * seed + 4 * th) * math.sin(th)
		return c + Vector((d.x * r * k, d.y * r * k, d.z * r * squash * k))

	def col(th, ph, j, i):
		t = math.cos(th)
		return colors[0] if t > 0.45 else (colors[1] if t > -0.35 else colors[2])
	mb.lat_long(seg, rings, pos, col)


LEAVES = ("palm_leaf_light", "palm_leaf", "leaf_dark")


def cyl(mb, x, y, z0, z1, r0, r1, sides, color, cap=None, smooth=False):
	mb.cylinder((x, y, z0), (x, y, z1), r0, r1, sides, color, smooth, cap)


def pole(mb, a, b, r=0.05, color="wood"):
	mb.cylinder(a, b, r, r * 0.9, 6, color)


def cone_roof(mb, x, y, z, r, h, layers=2, colors=("straw", "straw_dark")):
	"""Toit de paille en couches qui se chevauchent + faîte noué."""
	for k in range(layers):
		f = k / layers
		cyl(mb, x, y, z + h * f * 0.72, z + h * (f * 0.72 + (0.6 if k < layers - 1 else 0.62)),
			r * (1 - f * 0.72), r * max(0.92 - (k + 1) / layers, 0.03), 14, colors[k % 2])
	ball(mb, (x, y, z + h * 0.98), r * 0.1, "wood_dark", 6, 4)


def hut(mb, x, y, r, h, wall="wall_ochre", band="terracotta", door="door_blue", roof_h=0.9, layers=2):
	cyl(mb, x, y, 0, h, r, r * 0.97, 14, wall)
	cyl(mb, x, y, 0, h * 0.2, r * 1.03, r * 1.02, 14, band)
	cyl(mb, x, y, h * 0.76, h * 0.84, r * 1.02, r * 1.02, 14, band)
	mb.box((x, y - r * 0.98, h * 0.36), (r * 0.56, r * 0.14, h * 0.72), door)
	mb.box((x, y - r * 1.04, h * 0.36), (r * 0.06, r * 0.08, h * 0.6), "gold")
	cone_roof(mb, x, y, h * 0.92, r * 1.38, roof_h, layers)


def awning(mb, x, y, z, w, d, drop, colors, stripes=8, thick=0.06):
	"""Auvent rayé incliné vers l'avant, avec festons."""
	for k in range(stripes):
		x0 = x - w / 2 + w * k / stripes
		x1 = x0 + w / stripes
		c = colors[k % len(colors)]
		mb.quad((x0, y + d / 2, z), (x1, y + d / 2, z), (x1, y - d / 2, z - drop), (x0, y - d / 2, z - drop), c, (0, -0.4, 1))
		mb.quad((x0, y + d / 2, z - thick), (x1, y + d / 2, z - thick), (x1, y - d / 2, z - drop - thick),
			(x0, y - d / 2, z - drop - thick), "wood_dark", (0, 0.4, -1))
		m = (x0 + x1) / 2
		mb.tri((x0, y - d / 2 - 0.005, z - drop), (x1, y - d / 2 - 0.005, z - drop), (m, y - d / 2 - 0.02, z - drop - 0.2), c)
		mb.tri((x0, y - d / 2 + 0.004, z - drop), (x1, y - d / 2 + 0.004, z - drop), (m, y - d / 2 - 0.01, z - drop - 0.2), c, (0, 1, 0))


def basket(mb, x, y, z, r, fruit, n=5):
	mb.cylinder((x, y, z), (x, y, z + r * 0.7), r * 0.72, r, 10, "calabash", False, "calabash_dark")
	for k in range(n):
		a = 2 * PI * k / n
		ball(mb, (x + math.cos(a) * r * 0.52, y + math.sin(a) * r * 0.52, z + r * 0.8), r * 0.38, fruit, 6, 4)
	ball(mb, (x, y, z + r * 1.05), r * 0.4, fruit, 6, 4)


def bunting(mb, a, b, n, sag=0.25, colors=WAX, size=0.2):
	"""Guirlande de fanions entre deux points."""
	a, b = Vector(a), Vector(b)
	pts = [a.lerp(b, k / n) - Vector((0, 0, sag * math.sin(PI * k / n))) for k in range(n + 1)]
	for k in range(n):
		p, q = pts[k], pts[k + 1]
		mb.cylinder(p, q, 0.014, 0.014, 4, "wood_dark")
		m = (p + q) / 2
		e = (q - p) * 0.36
		c = colors[k % len(colors)]
		for s, f in ((-0.004, (0, -1, 0)), (0.004, (0, 1, 0))):
			o = Vector((0, s, 0))
			mb.tri(m - e + o, m + e + o, m - Vector((0, 0, size)) + o, c, f)


def lamps(mb, a, b, n, sag=0.25, r=0.06):
	a, b = Vector(a), Vector(b)
	prev = a
	for k in range(1, n + 1):
		p = a.lerp(b, k / n) - Vector((0, 0, sag * math.sin(PI * k / n)))
		mb.cylinder(prev, p, 0.012, 0.012, 4, "wood_dark")
		if k < n:
			ball(mb, p - Vector((0, 0, r)), r, "lamp", 6, 4)
		prev = p


def flag(mb, x, y, z, h, color, w=0.5):
	pole(mb, (x, y, z), (x, y, z + h), 0.035, "wood_light")
	ball(mb, (x, y, z + h), 0.06, "gold", 6, 4)
	for s, f in ((0, (0, -1, 0)), (0.01, (0, 1, 0))):
		mb.tri((x, y + s, z + h - 0.04), (x, y + s, z + h - 0.42), (x + w, y + s, z + h - 0.2), color, f)


def crate(mb, x, y, z, s, color="wood_light"):
	mb.box((x, y, z + s / 2), (s, s, s), color, {"top": "wood"})
	mb.box((x, y - s / 2, z + s / 2), (s * 1.04, 0.03, s * 0.16), "wood_dark")


def fence(mb, pts, h=0.34, color="wood_light"):
	for p in pts:
		pole(mb, (p[0], p[1], 0), (p[0], p[1], h), 0.04, "wood")
	for p, q in zip(pts, pts[1:]):
		for z in (h * 0.45, h * 0.82):
			mb.cylinder((p[0], p[1], z), (q[0], q[1], z), 0.025, 0.025, 4, color)


def tree(mb, x, y, h, r, fruit, n=5, seed=0):
	mb.cylinder((x, y, 0), (x + 0.05, y, h * 0.62), 0.1 * r + 0.05, 0.07 * r + 0.03, 7, "palm_trunk")
	lumpy(mb, (x + 0.05, y, h), r, LEAVES, seed, 9, 6, 0.86)
	for k in range(n):
		a = -PI / 2 + (k - (n - 1) / 2) * 0.62
		z = h + r * (0.3 * math.sin(k * 2.3 + seed))
		ball(mb, (x + 0.05 + math.cos(a) * r * 0.95, y + math.sin(a) * r * 0.95, z), 0.105, fruit, 6, 4)


def palm(mb, x, y, h=2.6, lean=0.35, seed=0.0, s=1.0):
	pts = [Vector((x + lean * (k / 5) ** 2, y, h * k / 5)) for k in range(6)]
	for k in range(5):
		mb.cylinder(pts[k], pts[k + 1], (0.17 - 0.018 * k) * s, (0.155 - 0.018 * k) * s, 7,
			"palm_trunk" if k % 2 == 0 else "wood_light")
	top = pts[-1]
	for k in range(8):
		a = 2 * PI * k / 8 + seed
		d = Vector((math.cos(a), math.sin(a), 0))
		side = Vector((-d.y, d.x, 0))
		L = 1.15 * s
		prof = [(0, 0.0, 0.05), (0.35, 0.2, 0.2), (0.72, 0.1, 0.17), (1.0, -0.32, 0.0)]
		col = "palm_leaf_light" if k % 2 else "palm_leaf"
		for (t0, z0, w0), (t1, z1, w1) in zip(prof, prof[1:]):
			p0, p1 = top + d * L * t0 + Vector((0, 0, z0 * s)), top + d * L * t1 + Vector((0, 0, z1 * s))
			e0, e1 = side * w0 * s, side * w1 * s
			dz = Vector((0, 0, 0.07 * s))
			for sg in (1, -1):
				q = [p0, p0 + e0 * sg - dz, p1 + e1 * sg - dz, p1]
				if w1 <= 0:
					mb.tri(q[0], q[1], q[3], col, (0, 0, 1))
					mb.tri(q[0], q[1], q[3], "leaf_dark", (0, 0, -1))
				else:
					mb.quad(*q, col, (0, 0, 1))
					mb.quad(*q, "leaf_dark", (0, 0, -1))
	for k in range(3):
		a = 2 * PI * k / 3 + seed
		ball(mb, top + Vector((math.cos(a) * 0.13, math.sin(a) * 0.13, -0.1)) * s, 0.12 * s, "coco", 6, 4)


# ---------------------------------------------------------------- Bâtiments

def marche(mb, L):
	fruits = ["mangue", "papaye", "goyave", "bissap", "ananas", "madd"]

	def table(x, y, w, cloth):
		mb.box((x, y, 0.42), (w, 0.6, 0.08), "wood_light")
		for sx in (-1, 1):
			for sy in (-1, 1):
				mb.box((x + sx * (w / 2 - 0.07), y + sy * 0.22, 0.2), (0.07, 0.07, 0.4), "wood")
		mb.box((x, y - 0.31, 0.33), (w, 0.02, 0.24), cloth)
		n = 6
		for k in range(n):
			cx = x - w / 2 + w * (k + 0.5) / n
			mb.quad((cx, y - 0.325, 0.24), (cx - 0.06, y - 0.325, 0.33), (cx, y - 0.325, 0.42), (cx + 0.06, y - 0.325, 0.33), "wax_yellow")
	if L <= 2:
		table(0, 0, 1.4, "wax_orange")
		basket(mb, -0.38, 0, 0.46, 0.25, "mangue")
		basket(mb, 0.34, 0, 0.46, 0.25, "wax_green")
	if L == 2:
		pole(mb, (0, 0.28, 0), (0, 0.28, 1.75), 0.045, "wood")
		for k in range(10):
			a0, a1 = 2 * PI * k / 10, 2 * PI * (k + 1) / 10
			p0 = (math.cos(a0) * 1.05, 0.28 + math.sin(a0) * 1.05, 1.42)
			p1 = (math.cos(a1) * 1.05, 0.28 + math.sin(a1) * 1.05, 1.42)
			mb.tri((0, 0.28, 1.84), p0, p1, ["wax_red", "cloth_cream"][k % 2], (math.cos(a0), math.sin(a0), 2))
			mb.tri((0, 0.28, 1.78), p0, p1, "wax_orange", (0, 0, -1))
		ball(mb, (0, 0.28, 1.86), 0.07, "gold", 6, 4)
	if L >= 3:
		w = 2.0 if L < 5 else 2.5
		hgt = 1.55 if L < 5 else 1.9
		table(0, -0.1, w, "wax_red" if L < 5 else "indigo")
		for sx in (-1, 1):
			pole(mb, (sx * (w / 2 + 0.05), 0.5, 0), (sx * (w / 2 + 0.05), 0.5, hgt), 0.055)
			pole(mb, (sx * (w / 2 + 0.05), -0.45, 0), (sx * (w / 2 + 0.05), -0.45, hgt - 0.3), 0.055)
		mb.box((0, 0.52, 0.75), (w, 0.06, 1.3), "wall_ochre", {"front": "terracotta"})
		for r in range(2):
			mb.box((0, 0.44, 0.78 + r * 0.38), (w * 0.92, 0.16, 0.05), "wood_light")
			for k in range(6):
				ball(mb, (-w * 0.4 + w * 0.8 * k / 5, 0.4, 0.9 + r * 0.38), 0.1, fruits[(k + r * 2) % 6], 6, 4)
		awning(mb, 0, 0.0, hgt + 0.05, w + 0.4, 1.35, 0.42, ["wax_red", "cloth_cream"] if L < 5 else ["wax_yellow", "wax_green", "wax_red"], 10 if L < 5 else 12)
		n = 3 if L < 5 else 4
		for k in range(n):
			basket(mb, -w * 0.36 + w * 0.72 * k / (n - 1), -0.12, 0.46, 0.24, fruits[k])
	if L >= 4:
		crate(mb, 1.35, -0.55, 0, 0.42)
		crate(mb, 1.42, -0.5, 0.42, 0.32, "wood")
		basket(mb, -1.38, -0.62, 0, 0.32, "papaye")
		basket(mb, 0.9, -0.95, 0, 0.28, "wax_green")
		lamps(mb, (-1.35, -0.72, 1.28), (1.35, -0.72, 1.28), 8, 0.18)
	if L == 5:
		mb.box((0, -0.2, 2.42), (1.7, 0.12, 0.5), "wax_blue", {"front": "wax_blue"})
		mb.box((0, -0.27, 2.42), (1.54, 0.03, 0.36), "gold")
		for k in range(5):
			ball(mb, (-0.56 + 0.28 * k, -0.31, 2.42), 0.09, fruits[k], 6, 4)
		for sx in (-1, 1):
			pole(mb, (sx * 0.72, -0.1, 1.8), (sx * 0.72, -0.1, 2.3), 0.05)
			flag(mb, sx * 1.35, 0.5, 1.85, 0.9, "wax_green" if sx < 0 else "wax_red", 0.42)


def puits(mb, L):
	r = 0.52 if L < 3 else 0.62
	n = 12
	for ring in range(2 if L < 3 else 3):
		for k in range(n):
			a = 2 * PI * (k + 0.5 * (ring % 2)) / n
			c = Vector((math.cos(a) * r, math.sin(a) * r, 0.13 + ring * 0.22))
			ball(mb, c, 0.17, ["stone", "stone_light", "stone_dark"][(k * 2 + ring) % 3], 6, 4, 0.72)
	top = 0.28 + (0.22 if L >= 3 else 0)
	cyl(mb, 0, 0, 0.02, top, r * 0.92, r * 0.92, 14, "stone_dark", "sea")
	cyl(mb, r + 0.35, -0.3, 0, 0.28, 0.13, 0.18, 9, "wood", "sea_light")
	if L >= 2:
		for sx in (-1, 1):
			pole(mb, (sx * (r + 0.08), 0, 0), (sx * (r + 0.08), 0, 1.5), 0.06)
		mb.cylinder((-r - 0.2, 0, 1.12), (r + 0.2, 0, 1.12), 0.07, 0.07, 8, "wood_light")
		mb.cylinder((0, 0, 1.1), (0, 0, 0.62), 0.018, 0.018, 4, "straw")
		cyl(mb, 0, 0, 0.46, 0.66, 0.1, 0.14, 8, "wood")
		if L < 4:
			cone_roof(mb, 0, 0, 1.42, 0.95, 0.66)
	if L >= 3:
		for k, (x, y) in enumerate([(-1.0, -0.45), (-1.28, -0.1), (1.12, 0.15)]):
			cyl(mb, x, y, 0, 0.3, 0.12, 0.2, 9, "terracotta")
			cyl(mb, x, y, 0.3, 0.44, 0.2, 0.09, 9, "terracotta")
			cyl(mb, x, y, 0.44, 0.52, 0.09, 0.12, 9, "wax_orange", "stone_dark")
	if L >= 4:
		cone_roof(mb, 0, 0, 1.42, 1.05, 0.78, 3)
		hgt = 1.7 if L == 4 else 2.5
		x, y = -1.05, 0.85
		for sx in (-1, 1):
			for sy in (-1, 1):
				pole(mb, (x + sx * 0.4, y + sy * 0.4, 0), (x + sx * 0.3, y + sy * 0.3, hgt), 0.05, "metal")
		cyl(mb, x, y, hgt, hgt + 0.85, 0.58, 0.58, 14, "turquoise" if L == 5 else "sea_light")
		for z in (0.12, 0.62):
			cyl(mb, x, y, hgt + z, hgt + z + 0.08, 0.61, 0.61, 14, "boubou_white")
		cyl(mb, x, y, hgt + 0.85, hgt + 1.2, 0.66, 0.05, 14, "wax_red")
	if L == 5:
		ball(mb, (-1.05, 0.85, 3.76), 0.1, "gold", 7, 5)
		# Bassin et jet d'eau
		cyl(mb, 0.95, -0.55, 0, 0.2, 0.55, 0.6, 16, "stone_light", "sea")
		cyl(mb, 0.95, -0.55, 0.1, 0.62, 0.09, 0.07, 8, "stone")
		cyl(mb, 0.95, -0.55, 0.58, 0.68, 0.16, 0.3, 12, "gold", "sea_light")
		for k in range(8):
			a = 2 * PI * k / 8
			ball(mb, (0.95 + math.cos(a) * 0.2, -0.55 + math.sin(a) * 0.2, 0.86), 0.07, "foam", 5, 4)
		ball(mb, (0.95, -0.55, 0.98), 0.11, "sea_light", 6, 5, 1.5)


def verger(mb, L):
	spots = [(0, 0.1), (-0.85, 0.42), (0.88, 0.36), (-0.52, -0.62), (0.62, -0.62)]
	hs = [[1.0], [1.35, 1.2], [1.6, 1.35, 1.4], [1.75, 1.5, 1.55, 1.2], [2.0, 1.7, 1.75, 1.35, 1.4]][L - 1]
	fr = ["mangue", "mangue", "papaye", "goyave_blush", "madd"]
	cyl(mb, 0, 0, 0, 0.06, 1.05 + 0.1 * L, 1.0 + 0.1 * L, 18, "dirt_dark", "grass_dark")
	for k, h in enumerate(hs):
		tree(mb, spots[k][0], spots[k][1], h, 0.3 + 0.2 * h, "gold" if L == 5 and k < 3 else fr[k], 3 + (L > 2) * 2, k * 1.7)
	R = 1.25 + 0.06 * L
	span = 0.55 + 0.1 * L
	pts = [(math.sin(a) * R, -math.cos(a) * R * 0.95) for a in [(-1 + 2 * k / 6) * PI * span * 0.5 for k in range(7)]]
	if L >= 2:
		fence(mb, pts[:3])
		fence(mb, pts[4:])
	if L >= 3:
		basket(mb, 0.25, -1.05, 0, 0.26, "mangue")
	if L >= 4:
		for sx in (-1, 1):
			mb.cylinder((-0.28 + sx * 0.12, -0.35, 0), (-0.2 + sx * 0.09, 0.05, 1.35), 0.03, 0.03, 5, "wood_light")
		for k in range(5):
			f = (k + 0.6) / 5.5
			mb.cylinder((-0.4 + 0.08 * f, -0.35 + 0.4 * f, 1.35 * f), (-0.16 + 0.05 * f, -0.35 + 0.4 * f, 1.35 * f), 0.022, 0.022, 4, "wood_light")
		basket(mb, -0.25, -1.2, 0, 0.24, "papaye")
	if L == 5:
		for sx in (-1, 1):
			pole(mb, (sx * 0.5, -1.45, 0), (sx * 0.5, -1.45, 1.25), 0.07)
			ball(mb, (sx * 0.5, -1.45, 1.3), 0.11, "gold", 7, 5)
		bunting(mb, (-0.5, -1.45, 1.2), (0.5, -1.45, 1.2), 6, 0.12)


def drum(mb, x, y, h, r, body="wax_red", skin="cloth_cream"):
	cyl(mb, x, y, 0, h * 0.45, r * 0.7, r * 0.55, 10, "wood")
	cyl(mb, x, y, h * 0.45, h, r * 0.55, r, 10, body, skin)
	cyl(mb, x, y, h * 0.9, h * 0.98, r * 1.06, r * 1.08, 10, "wax_yellow", skin)


def sabar(mb, L):
	cyl(mb, 0, -0.1, 0, 0.05 if L < 4 else 0.22, 1.2 if L < 4 else 1.45, 1.15 if L < 4 else 1.4, 18,
		"wax_orange" if L < 4 else "wood", "cloth_cream" if L < 4 else "wood_light")
	base = 0.05 if L < 4 else 0.22
	drums = [(0, -0.4, 0.75, 0.24, "wax_red"), (-0.55, -0.3, 0.55, 0.26, "wax_green"), (0.55, -0.3, 0.95, 0.2, "indigo_light"),
		(-0.95, -0.15, 0.7, 0.2, "fuchsia"), (0.98, -0.12, 0.5, 0.28, "turquoise")][:[1, 3, 3, 5, 5][L - 1]]
	sub = MeshBuilder()
	for x, y, h, r, c in drums:
		drum(sub, x, y, h, r, "gold" if L == 5 and x == 0 else c)
	merge(mb, sub, (0, 0, base))
	if L >= 3:
		H = 1.6 if L < 5 else 1.95
		R = 1.12 if L == 3 else 1.32
		for k in range(6):
			a = 2 * PI * (k + 0.5) / 6
			pole(mb, (math.cos(a) * R, 0.05 + math.sin(a) * R * 0.85, 0), (math.cos(a) * R, 0.05 + math.sin(a) * R * 0.85, H), 0.06, "wood")
		mb.box((0, 0.9, 0.7), (1.5, 0.06, 1.3), "terracotta", {"front": "wax_orange"})
		for k in range(5):
			cx = -0.56 + 0.28 * k
			mb.quad((cx, 0.86, 0.5), (cx - 0.12, 0.86, 0.75), (cx, 0.86, 1.0), (cx + 0.12, 0.86, 0.75), WAX[k + 1])
		cone_roof(mb, 0, 0.05, H - 0.08, R * 1.35, 1.0 + 0.12 * L, 2 if L < 5 else 3)
	if L >= 4:
		z = 1.42 if L < 5 else 1.75
		bunting(mb, (-1.5, -0.85, z), (1.5, -0.85, z), 10, 0.22)
		for sx in (-1, 1):
			pole(mb, (sx * 1.5, -0.85, 0), (sx * 1.5, -0.85, z + 0.1), 0.045)
	if L == 5:
		lamps(mb, (-1.5, -0.88, 2.0), (1.5, -0.88, 2.0), 10, 0.3, 0.07)
		for sx in (-1, 1):
			flag(mb, sx * 1.5, -0.85, 1.85, 0.8, "wax_yellow" if sx < 0 else "wax_green", 0.4)
			mb.box((sx * 1.28, -0.35, 0.62), (0.36, 0.34, 0.8), "black", {"front": "wax_blue"})
			for z2 in (0.45, 0.82):
				mb.cylinder((sx * 1.28, -0.525, z2), (sx * 1.28, -0.545, z2), 0.12, 0.12, 10, "gold", False, "stone_dark")
		ball(mb, (0, 0.05, 3.42), 0.16, "gold", 8, 6)


def car_rapide(mb, painted, rack, L=5):
	"""Car rapide : bas bleu, haut jaune, frises, phares ronds."""
	body, topc = ("wax_blue", "wax_yellow") if painted else ("stone", "stone_light")
	if painted:
		body = "door_blue"
	mb.box((0.1, 0, 0.55), (1.95, 0.92, 0.5), body)
	mb.box((0.18, 0, 1.03), (1.78, 0.9, 0.48), topc)
	mb.box((0.18, 0, 1.31), (1.86, 0.96, 0.08), "boubou_white" if painted else "stone_dark")
	mb.box((-0.98, 0, 0.55), (0.32, 0.8, 0.42), body)
	mb.box((-1.15, 0, 0.36), (0.08, 0.9, 0.14), "metal")
	mb.box((-0.72, 0, 1.05), (0.04, 0.76, 0.34), "sea_light")
	for sy in (-1, 1):
		f = (0, sy, 0)
		y = sy * 0.462
		for k in range(4):
			mb.quad((-0.48 + 0.4 * k, y, 0.9), (-0.16 + 0.4 * k, y, 0.9), (-0.16 + 0.4 * k, y, 1.2), (-0.48 + 0.4 * k, y, 1.2), "sea_light" if painted else "stone_dark", f)
		ys = sy * 0.468
		if painted:
			mb.quad((-0.85, ys, 0.72), (1.06, ys, 0.72), (1.06, ys, 0.79), (-0.85, ys, 0.79), "boubou_white", f)
			for k in range(7):
				cx = -0.68 + 0.27 * k
				mb.quad((cx, ys, 0.42), (cx + 0.1, ys, 0.55), (cx, ys, 0.68), (cx - 0.1, ys, 0.55), ["wax_red", "boubou_white", "wax_yellow"][k % 3], f)
		for x in (-0.62, 0.72):
			mb.cylinder((x, sy * 0.36, 0.24), (x, sy * 0.52, 0.24), 0.24, 0.24, 12, "black")
			mb.cylinder((x, sy * 0.5, 0.24), (x, sy * 0.54, 0.24), 0.12, 0.1, 8, "gold" if painted else "metal")
	for sy in (-1, 1):
		mb.cylinder((-1.13, sy * 0.28, 0.6), (-1.18, sy * 0.28, 0.6), 0.09, 0.09, 8, "lamp")
	if rack:
		mb.box((0.25, 0, 1.4), (1.3, 0.8, 0.05), "wood")
		crate(mb, -0.1, 0.05, 1.42, 0.34)
		basket(mb, 0.35, 0.0, 1.42, 0.22, "mangue")
		mb.box((0.72, 0.05, 1.56), (0.3, 0.5, 0.26), "fuchsia")


def merge(mb, sub, offset=(0, 0, 0), rot=0.0, scale=1.0):
	"""Ajoute `sub` déplacé / tourné (autour de Z) dans `mb`."""
	base, fb = len(mb.verts), len(mb.faces)
	c, s = math.cos(rot), math.sin(rot)
	o = Vector(offset)
	for v in sub.verts:
		mb.verts.append(Vector((v.x * c - v.y * s, v.x * s + v.y * c, v.z)) * scale + o)
	for idx, uvs, sm in sub.faces:
		mb.faces.append(([i + base for i in idx], uvs, sm))
	for k, f in sub.facing.items():
		mb.facing[k + fb] = Vector((f.x * c - f.y * s, f.x * s + f.y * c, f.z))
	for k in sub.outward:
		mb.outward.add(k + fb)


def atelier(mb, L):
	def tyres(x, y, n):
		for k in range(n):
			cyl(mb, x, y, k * 0.16, k * 0.16 + 0.15, 0.25, 0.25, 12, "black", "stone_dark")
	tyres(1.25, -0.55, 1 + min(L, 3))
	tyres(0.8, -0.85, 1)
	mb.box((-1.25, -0.65, 0.42), (0.06, 0.06, 0.84), "wood")
	mb.box((-1.25, -0.7, 0.82), (0.6, 0.05, 0.34), "wax_yellow")
	mb.cylinder((-1.25, -0.74, 0.82), (-1.25, -0.76, 0.82), 0.11, 0.11, 10, "wax_red")
	car = MeshBuilder()
	if L == 1:
		car.box((0, 0, 0.32), (1.9, 0.7, 0.1), "metal")
		car.box((-0.8, 0, 0.5), (0.4, 0.6, 0.3), "stone_dark")
		for x in (-0.62, 0.72):
			for sy in (-1, 1):
				car.cylinder((x, sy * 0.36, 0.24), (x, sy * 0.52, 0.24), 0.24, 0.24, 12, "black")
	else:
		car_rapide(car, L >= 3, L >= 4)
	merge(mb, car, (0, -0.25 if L >= 4 else 0, 0), 0.28)
	if L >= 4:
		H = 1.95
		for sx in (-1, 1):
			for y in (0.75, -0.15):
				pole(mb, (sx * 1.35, y, 0), (sx * 1.35, y, H + (0.2 if y > 0 else 0)), 0.06, "metal")
		mb.box((0, 0.8, 0.95), (2.7, 0.06, 1.8), "wall_ochre", {"front": "wall_ochre"})
		mb.box((0, 0.76, 0.35), (2.7, 0.04, 0.6), "door_blue")
		awning(mb, 0, 0.3, H + 0.32, 3.0, 1.25, 0.3, ["metal", "stone_light"] if L == 4 else ["wax_yellow", "door_blue"], 12)
	if L == 5:
		lamps(mb, (-1.45, -0.35, 1.98), (1.45, -0.35, 1.98), 10, 0.16, 0.06)
		flag(mb, -1.4, 0.75, 2.25, 0.8, "wax_red", 0.45)
		flag(mb, 1.35, 0.75, 2.25, 0.8, "wax_green", 0.45)
		mb.box((0, 0.32, 2.52), (1.2, 0.1, 0.42), "wax_red")
		for k in range(3):
			ball(mb, (-0.36 + 0.36 * k, 0.24, 2.52), 0.12, "gold", 7, 5)


def boat(mb, length, painted, cols=("wax_red", "wax_yellow", "wax_green"), flags=0):
	"""Pirogue : coque effilée aux deux bouts relevés, bandes peintes."""
	n = 10
	rows = []
	for k in range(n + 1):
		t = -1 + 2 * k / n
		w = 0.36 * (1 - abs(t) ** 2.4) + 0.015
		lift = 0.55 * abs(t) ** 3
		x = t * length / 2
		rows.append([(x, -w * 0.35, 0.06 + lift), (x, -w * 0.85, 0.22 + lift), (x, -w, 0.38 + lift), (x, -w * 0.86, 0.38 + lift), (x, 0, 0.16 + lift),
			(x, w * 0.86, 0.38 + lift), (x, w, 0.38 + lift), (x, w * 0.85, 0.22 + lift), (x, w * 0.35, 0.06 + lift)])
	cs = [cols[0], cols[1], cols[2], "wood_dark", "wood_dark", cols[2], cols[1], cols[0]] if painted else ["wood", "wood_light", "wood", "wood_dark", "wood_dark", "wood", "wood_light", "wood"]
	fs = [(0, -1, -0.4), (0, -1, 0), (0, 0, 1), (0, 0.6, 1), (0, -0.6, 1), (0, 0, 1), (0, 1, 0), (0, 1, -0.4)]
	for k in range(n):
		for j in range(8):
			a, b = rows[k], rows[k + 1]
			mb.quad(a[j], a[j + 1], b[j + 1], b[j], cs[j], fs[j])
	for t in (-0.45, 0.0, 0.45):
		mb.box((t * length / 2, 0, 0.36), (0.14, 0.62 * (1 - abs(t) ** 2.4), 0.04), "wood_light")
	if flags:
		for t in ([-0.75, 0.75] if flags == 2 else [0.75]):
			flag(mb, t * length / 2, 0, 0.5, 0.85, cols[0] if t < 0 else cols[2], 0.36)


def pirogue(mb, L):
	b = MeshBuilder()
	boat(b, 2.2 if L < 5 else 2.9, L >= 2, flags=[0, 0, 1, 1, 2][L - 1])
	merge(mb, b, (0, -0.25, 0.02), 0.22)
	cyl(mb, -1.2, 0.5, 0, 0.5, 0.05, 0.05, 6, "wood")
	mb.cylinder((-1.45, 0.62, 0.12), (0.4, 0.86, 0.12), 0.03, 0.03, 5, "wood_light")
	if L >= 3:
		for k in range(8):
			mb.box((-1.35 + 0.3 * k, 0.72, 0.3), (0.26, 0.7, 0.06), "wood_light" if k % 2 else "wood")
		for x in (-1.4, -0.4, 0.7):
			for y in (0.42, 1.02):
				pole(mb, (x, y, 0), (x, y, 0.55), 0.05, "wood_dark")
		cyl(mb, 0.55, 0.75, 0.33, 0.55, 0.16, 0.22, 9, "calabash", "sea_light")
		for k in range(3):
			ball(mb, (0.48 + 0.08 * k, 0.72, 0.6), 0.08, "metal", 6, 4, 0.6)
	if L >= 4:
		b2 = MeshBuilder()
		boat(b2, 1.7, True, ("turquoise", "boubou_white", "wax_orange"))
		merge(mb, b2, (0.35, -1.05, 0.02), -0.12)
		for x in (-0.95, 0.0):
			pole(mb, (x, 1.0, 0.3), (x, 1.0, 1.25), 0.04)
		for k in range(6):
			mb.cylinder((-0.95 + 0.19 * k, 1.0, 1.2), (-0.85 + 0.17 * k, 1.0, 0.55), 0.012, 0.012, 4, "straw")
			mb.cylinder((-0.95 + 0.19 * (k + 0.0), 1.0, 0.6), (-0.76 + 0.17 * k, 1.0, 1.2), 0.012, 0.012, 4, "straw")
	if L == 5:
		# Phare des Mamelles : blanc, base ocre, lanterne.
		x, y = 1.2, 0.95
		cyl(mb, x, y, 0, 0.5, 0.56, 0.52, 12, "stone_light")
		cyl(mb, x, y, 0.5, 2.2, 0.38, 0.29, 12, "boubou_white")
		cyl(mb, x, y, 1.0, 1.25, 0.365, 0.35, 12, "wax_red")
		cyl(mb, x, y, 1.65, 1.9, 0.335, 0.32, 12, "wax_red")
		cyl(mb, x, y, 2.2, 2.28, 0.44, 0.44, 12, "stone_dark")
		cyl(mb, x, y, 2.28, 2.62, 0.22, 0.22, 10, "lamp")
		cyl(mb, x, y, 2.62, 2.92, 0.34, 0.03, 12, "wax_red")
		ball(mb, (x, y, 2.94), 0.06, "gold", 6, 4)


# ---------------------------------------------------------------- Baobab

BAOBAB = [  # hauteur du tronc, rayon base, rayon des boules, branches
	(0.75, 0.16, 0.34, 3), (1.45, 0.42, 0.55, 5), (2.1, 0.68, 0.78, 6), (2.7, 0.92, 0.98, 7), (3.25, 1.12, 1.16, 8)]


def baobab_trunk(mb, s):
	H, R, B, n = BAOBAB[s]
	seg, rows = 18, 9

	def rad(t, a):
		base = R * (0.62 + 0.5 * (1 - t) ** 3 + 0.16 * math.sin(PI * min(t * 1.15, 1.0)))
		if t > 0.8:
			base *= 1.0 - 0.35 * (t - 0.8) / 0.2
		return base * (1.0 + 0.13 * math.cos(5 * a + 0.6) * (1.15 - 0.7 * t) + 0.05 * math.cos(9 * a + 2 * t))
	grid = []
	for j in range(rows + 1):
		t = j / rows
		grid.append([mb.v((math.cos(2 * PI * i / seg) * rad(t, 2 * PI * i / seg), math.sin(2 * PI * i / seg) * rad(t, 2 * PI * i / seg), H * t)) for i in range(seg)])
	for j in range(rows):
		for i in range(seg):
			i2 = (i + 1) % seg
			k = math.cos(5 * 2 * PI * (i + 0.5) / seg + 0.6)
			mb.face([grid[j][i], grid[j][i2], grid[j + 1][i2], grid[j + 1][i]], "bark_light" if k > 0.45 else ("bark_dark" if k < -0.6 else "bark"))
	mb.face(list(grid[-1]), "bark_dark")
	mb.face(list(reversed(grid[0])), "bark_dark")
	for (x, y, z, r) in crown_spots(s):
		if z < H * 0.9 + B * 0.2:
			pass
		p1 = Vector((x, y, 0)) * 0.12 + Vector((0, 0, H * 0.88))
		mid = Vector((x * 0.6, y * 0.6, H + (z - H) * 0.35))
		tip = Vector((x * 0.92, y * 0.92, z - r * 0.2))
		mb.cylinder(p1, mid, R * 0.34, R * 0.2, 7, "bark")
		mb.cylinder(mid, tip, R * 0.2, R * 0.09, 6, "bark_light")


def crown_spots(s):
	H, R, B, n = BAOBAB[s]
	out = []
	for k in range(n):
		a = 2 * PI * k / n + 0.35
		d = (1.0 + 0.12 * (k % 2)) * (B * 1.35 + R * 0.3)
		out.append((math.cos(a) * d, math.sin(a) * d * 0.9, H + B * (0.55 + 0.28 * (k % 2)), B * (0.86 + 0.12 * ((k * 3) % 2))))
	out.append((0, 0.05, H + B * 1.35, B * 1.12))
	return out


def baobab_crown(mb, s):
	H, R, B, n = BAOBAB[s]
	for k, (x, y, z, r) in enumerate(crown_spots(s)):
		lumpy(mb, (x, y, z), r, LEAVES, k * 1.9, 12, 7, 0.68, 0.1)
	if s >= 1:
		m = 4 + 3 * s
		for k in range(m):
			x, y, z, r = crown_spots(s)[k % n]
			a = -PI / 2 + 0.9 * math.sin(k * 2.7)
			px, py, pz = x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.6, z - r * 0.55
			L = 0.22 + 0.16 * hash01(k, s)
			mb.cylinder((px, py, pz), (px, py, pz - L), 0.018, 0.018, 4, "wood_dark")
			ball(mb, (px, py, pz - L - 0.12), 0.09 + 0.02 * s, "gold" if s == 4 else "pds_light", 7, 5, 1.45)
	if s >= 3:
		for k in range(n):
			p, q = crown_spots(s)[k], crown_spots(s)[(k + 1) % n]
			lamps(mb, (p[0] * 1.02, p[1] * 1.02 - 0.05, p[2] - p[3] * 0.62), (q[0] * 1.02, q[1] * 1.02 - 0.05, q[2] - q[3] * 0.62), 4, 0.24, 0.07)


# ---------------------------------------------------------------- Terrain et divers

def ground(mb):
	"""Île : écume, sable, herbe. Le reste est peint (tools/paint_village_ground.py)."""
	seg = 56

	def ring(rx, ry, z, cy, wob, seed):
		out = []
		for i in range(seg):
			a = 2 * PI * i / seg
			k = 1 + wob * (math.sin(3 * a + seed) * 0.5 + math.sin(7 * a + seed * 2) * 0.3 + math.sin(11 * a) * 0.2)
			out.append(mb.v((math.cos(a) * rx * k, cy + math.sin(a) * ry * k, z)))
		return out

	def disc(rx, ry, z, cy, wob, seed, color, skirt=None, depth=0.0):
		r = ring(rx, ry, z, cy, wob, seed)
		c = mb.v((0, cy, z))
		for i in range(seg):
			mb.face([c, r[i], r[(i + 1) % seg]], color, smooth=False, facing=(0, 0, 1))
		if skirt:
			low = [mb.v((mb.verts[v].x * 1.03, cy + (mb.verts[v].y - cy) * 1.03, z - depth)) for v in r]
			for i in range(seg):
				m = (mb.verts[r[i]] + mb.verts[r[(i + 1) % seg]]) / 2
				mb.face([r[i], r[(i + 1) % seg], low[(i + 1) % seg], low[i]], skirt, smooth=False, facing=(m.x, m.y - cy, 0.2))
	cy = 1.0
	disc(7.0, 9.3, -0.34, cy, 0.05, 1.0, "foam")
	disc(6.6, 8.9, -0.24, cy, 0.05, 1.0, "sand", "sand", 0.2)
	disc(5.7, 7.9, 0.0, cy, 0.045, 1.4, "grass", "grass_dark", 0.26)


PLOTS = [(-3.1, -2.4), (2.9, -3.0), (3.4, 0.9), (-3.5, 1.2), (-3.0, 4.9), (3.2, 4.9)]


def bush(mb, x, y, r, k=0, flower=None):
	lumpy(mb, (x, y, r * 0.55), r, LEAVES, k, 9, 5, 0.75)
	if r > 0.24:
		lumpy(mb, (x + r * 0.8, y - 0.05, r * 0.36), r * 0.62, LEAVES, k + 1, 8, 5, 0.75)
	if flower:
		for j in range(5):
			a = 2 * PI * j / 5 + k
			ball(mb, (x + math.cos(a) * r * 0.62, y + math.sin(a) * r * 0.5 - 0.06, r * 0.95), r * 0.17, flower, 6, 4)


def rock(mb, x, y, r, k=0):
	for j, (dx, dy, f) in enumerate(((0, 0, 1.0), (0.9, 0.2, 0.6), (-0.6, -0.5, 0.45))):
		lumpy(mb, (x + dx * r, y + dy * r, r * f * 0.3), r * f, ("stone_light", "stone", "stone_dark"), k + j, 8, 5, 0.7, 0.2)


def decor(mb):
	"""Tout ce qui habille l'île, en un seul objet (un seul appel de dessin)."""
	for k, (x, y, h) in enumerate([(-5.0, 6.9, 2.8), (4.9, 7.2, 3.1), (-5.2, -4.9, 2.3), (5.2, -4.7, 2.2), (0.9, 8.3, 2.7), (-5.5, 3.0, 2.4), (5.6, 2.7, 2.3)]):
		palm(mb, x, y, h, 0.4 if x < 0 else -0.4, k * 0.7)
	fl = ("fuchsia", "wax_yellow", "white", "wax_red", None)
	for k, (x, y, r) in enumerate([(-4.9, -0.9, 0.34), (-5.0, 4.0, 0.36), (4.9, -1.2, 0.36), (5.1, 4.0, 0.3), (-1.5, 6.9, 0.42),
			(1.6, 7.0, 0.4), (-2.6, 7.4, 0.34), (2.8, 7.4, 0.36), (-1.1, 3.4, 0.24), (1.35, 3.5, 0.24), (-1.5, -1.9, 0.22),
			(1.3, -2.1, 0.24), (-4.7, -3.7, 0.3), (4.6, -4.2, 0.3), (-0.95, -4.4, 0.22), (0.95, -4.5, 0.22), (4.9, 2.4, 0.26), (-4.8, 2.7, 0.26)]):
		bush(mb, x, y, r, k, fl[k % 5])
	for k, (x, y, r) in enumerate([(-5.9, -2.3, 0.3), (6.0, 0.4, 0.34), (-6.1, 5.4, 0.3), (3.9, 8.6, 0.32), (-3.4, 8.7, 0.3), (5.0, -6.0, 0.28)]):
		rock(mb, x, y, r, k)
	# Rochers dans l'eau.
	for k, (x, y, r) in enumerate([(-7.6, 1.2, 0.42), (7.5, 6.6, 0.5), (-6.9, 9.4, 0.46), (7.3, -3.2, 0.36)]):
		before = len(mb.verts)
		rock(mb, x, y, r, k)
		for i in range(before, len(mb.verts)):
			mb.verts[i] = mb.verts[i] - Vector((0, 0, 0.45))
	# Lampions entre les poteaux de la place.
	post = [(-2.15, -0.75), (2.15, -0.75), (2.3, 3.1), (-2.3, 3.1)]
	for x, y in post:
		pole(mb, (x, y, 0), (x, y, 1.75), 0.055, "wood")
		ball(mb, (x, y, 1.8), 0.09, "gold", 8, 5)
	for a, b in ((0, 3), (1, 2), (3, 2)):
		pa, pb = (*post[a], 1.7), (*post[b], 1.7)
		bunting(mb, pa, pb, 9, 0.38)
	# Pirogue échouée et filets sur la plage.
	b = MeshBuilder()
	boat(b, 1.7, True)
	merge(mb, b, (4.4, -6.9, -0.12), 0.7)
	crate(mb, -4.2, -6.6, -0.22, 0.34)
	crate(mb, -4.6, -6.4, -0.22, 0.28, "wood")
	basket(mb, -3.8, -6.9, -0.22, 0.24, "wax_orange")


def wild(mb):
	"""Parcelle encore fermée : friche fleurie, pas un disque vide."""
	bush(mb, -0.5, 0.25, 0.42, 1, "wax_yellow")
	bush(mb, 0.55, 0.45, 0.36, 4)
	bush(mb, 0.15, -0.35, 0.26, 7, "fuchsia")
	rock(mb, 0.75, -0.3, 0.24, 3)
	rock(mb, -0.85, -0.45, 0.18, 5)


def socle(mb, rank):
	"""Pourtour d'une parcelle bâtie : pierres, puis massifs, puis fanions."""
	n = 20
	for k in range(n):
		a = 2 * PI * (k + 0.5) / n
		if -2.0 < a - PI * 1.5 + 0.0 < 0.35 and abs(a - PI * 1.5) < 0.42:
			continue  # l'entrée, devant
		ball(mb, (math.cos(a) * 1.5, math.sin(a) * 1.5, 0.05), 0.15 + 0.03 * hash01(k, 5), ("stone_light", "stone")[k % 2], 7, 4, 0.75)
	if rank >= 2:
		for k, a in enumerate((0.35, 1.1, 2.05, 2.8, 3.75, 5.65)):
			bush(mb, math.cos(a) * 1.62, math.sin(a) * 1.62, 0.2, k, ("fuchsia", "wax_yellow", "white")[k % 3])
	if rank >= 3:
		for sx in (-1, 1):
			flag(mb, sx * 0.72, -1.42, 0, 1.15, "wax_red" if sx < 0 else "wax_yellow", 0.34)
			ball(mb, (sx * 0.72, -1.42, 0.07), 0.13, "gold", 8, 5)


def bird(mb):
	"""Mouette : corps et ailes ouvertes (battement : échelle verticale)."""
	ball(mb, (0, 0, 0), 0.1, "white", 8, 5, 0.8)
	ball(mb, (0, -0.13, 0.02), 0.06, "white", 6, 4)
	mb.cylinder((0, -0.18, 0.02), (0, -0.25, 0.01), 0.02, 0.004, 5, "wax_orange")
	for s in (-1, 1):
		for z, f in ((0.0, 1), (-0.004, -1)):
			mb.quad((0.05 * s, 0.08, 0.03 + z), (0.05 * s, -0.08, 0.03 + z), (0.3 * s, -0.05, 0.16 + z), (0.3 * s, 0.07, 0.16 + z), "white", (0, 0, f))
			mb.tri((0.3 * s, -0.05, 0.16 + z), (0.3 * s, 0.07, 0.16 + z), (0.58 * s, 0.08, 0.1 + z), "stone_dark", (0, 0, f))


def chest(mb):
	"""Coffre du village : grande calebasse pleine de pièces."""
	n = 16

	def bowl(th, ph):
		d = sph(th, ph)
		z = min(d.z, 0.12)
		k = math.sqrt(max(1 - z * z, 0)) / max(math.sqrt(d.x ** 2 + d.y ** 2), 1e-5) if d.z > 0.12 else 1.0
		return Vector((d.x * k * (0.9 if d.z > 0.3 else 1), d.y * k * (0.9 if d.z > 0.3 else 1), 0.62 + z)) * 0.6
	mb.lat_long(n, 10, bowl, lambda th, ph, j, i: "calabash_inner" if th < 1.2 else ("calabash" if (i // 2) % 2 else "calabash_dark"))
	for k in range(16):
		a = 2 * PI * k / 16
		r = 0.38 if k % 2 else 0.2
		mb.cylinder((math.cos(a) * r, math.sin(a) * r, 0.43), (math.cos(a) * r + 0.03, math.sin(a) * r, 0.5 + 0.1 * (0.5 - r)), 0.13, 0.13, 9, "gold")
	mb.cylinder((0, -0.1, 0.5), (0.05, -0.12, 0.58), 0.16, 0.16, 10, "carambole_edge")


def sign(mb):
	"""Parcelle libre : panneau de chantier, piquets et corde."""
	for sx in (-1, 1):
		for sy in (-1, 1):
			pole(mb, (sx * 0.95, sy * 0.8, 0), (sx * 0.95, sy * 0.8, 0.42), 0.05, "wood_light")
	c = [(-0.95, -0.8), (0.95, -0.8), (0.95, 0.8), (-0.95, 0.8), (-0.95, -0.8)]
	for p, q in zip(c, c[1:]):
		mb.cylinder((*p, 0.34), (*q, 0.34), 0.022, 0.022, 4, "rope_red")
	pole(mb, (0, 0, 0), (0, 0, 0.9), 0.06)
	mb.box((0, -0.05, 0.95), (0.95, 0.08, 0.5), "wood_light")
	mb.box((0, -0.095, 0.95), (0.12, 0.02, 0.34), "wax_green")
	mb.box((0, -0.097, 0.95), (0.34, 0.02, 0.12), "wax_green")
	for k in range(5):
		mb.box((0.55 + 0.02 * k, 0.4, 0.05 + 0.08 * k), (0.6, 0.14, 0.07), "wood" if k % 2 else "wood_light")


def objects():
	for name, fn in [("marche", marche), ("puits", puits), ("verger", verger), ("sabar", sabar), ("atelier", atelier), ("pirogue", pirogue)]:
		for L in range(1, 6):
			yield "%s_%d" % (name, L), (lambda mb, fn=fn, L=L: fn(mb, L))
	for s in range(5):
		yield "baobab_%d_trunk" % s, (lambda mb, s=s: baobab_trunk(mb, s))
		yield "baobab_%d_crown" % s, (lambda mb, s=s: baobab_crown(mb, s))
	yield "ground", ground
	yield "decor", decor
	yield "wild", wild
	for r in (1, 2, 3):
		yield "socle_%d" % r, (lambda mb, r=r: socle(mb, r))
	yield "bird", bird
	yield "chest", chest
	yield "sign", sign


def main():
	out = common.out_dir_from_argv()
	common.reset_scene()
	objs, total = [], 0
	for name, fn in objects():
		mb = MeshBuilder()
		fn(mb)
		o = to_object(mb, name)
		tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
		assert tris < 12000, "%s : %d triangles" % (name, tris)
		print("ASSET %s tris=%d" % (name, tris))
		total += tris
		objs.append(o)
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.select_set(True)
	os.makedirs(out, exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(out, "village.glb"), export_format="GLB", use_selection=True,
		export_yup=True, export_apply=True, export_texcoords=True, export_normals=True, export_materials="EXPORT",
		export_image_format="NONE", export_animations=False, export_cameras=False, export_lights=False)
	print("ASSET village.glb total=%d" % total)


if __name__ == "__main__":
	main()
