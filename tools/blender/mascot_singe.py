"""Mascotte v2 : petit singe à grosse tête, articulé et expressif. Chapeau, gilet
et collier sont des tenues à part (tenues.py). Les autres compagnons
(compagnons.py) reprennent son squelette : toutes les tenues vont à tous.
Repère Blender : Z haut, le singe regarde -Y (Godot : +Z) ; assise en z = 0
(posé sur le bord du cadre ou sur le djembé, jambes pendantes devant).
Pièces animées dans Godot (scripts/visual/mascot.gd) :
  body, head (pivot cou), arm_l / arm_r, leg_l / leg_r, tail ;
  sur la tête : eyes (iris), lids (yeux fermés), brows, et une bouche affichée
  à la fois parmi mouth_smile / mouth_open / mouth_sad.

  blender -b --factory-startup -P tools/blender/mascot_singe.py -- <dossier>
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402
import common  # noqa: E402
from decor_people import _blob  # noqa: E402

FUR = "fur"
SKIN = "face_skin"

NECK = (0.0, 0.0, 0.58)
HC = Vector((0.0, 0.0, 0.98))  # centre de la tête
HR = (0.42, 0.36, 0.375)
EYE = (0.135, 0.035)  # x, z (repère tête)
MUZZLE_C = Vector((0.0, -0.265, 0.82))
MUZZLE_R = (0.215, 0.155, 0.135)
SHOULDER_X = 0.215
HIP = (0.125, -0.07, 0.09)


# ---------------------------------------------------------------- Outils

def tube(mb, pts, radii, color, sides=12, sub=5):
	"""Tube lisse le long d'une courbe de Catmull-Rom, bouts arrondis."""
	pts = [Vector(p) for p in pts]
	ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
	path, rad = [], []
	for i in range(1, len(ext) - 2):
		p0, p1, p2, p3 = ext[i - 1:i + 3]
		for k in range(sub):
			t = k / sub
			path.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
				+ (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
			rad.append(radii[i - 1] + (radii[i] - radii[i - 1]) * t)
	path.append(pts[-1])
	rad.append(radii[-1])
	sides = max(6, round(sides * mb.detail))
	# Bouts arrondis : deux anneaux de plus à chaque extrémité.
	d0 = (path[0] - path[1]).normalized()
	d1 = (path[-1] - path[-2]).normalized()
	path = [path[0] + d0 * rad[0] * 0.9, path[0] + d0 * rad[0] * 0.55] + path \
		+ [path[-1] + d1 * rad[-1] * 0.55, path[-1] + d1 * rad[-1] * 0.9]
	rad = [rad[0] * 0.4, rad[0] * 0.82] + rad + [rad[-1] * 0.82, rad[-1] * 0.4]
	u = None
	rings = []
	for i, p in enumerate(path):
		t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
		if u is None:
			u = t.cross(Vector((0.3, 1, 0.2))).normalized()
		u = (u - t * u.dot(t)).normalized()
		w = t.cross(u)
		rings.append([mb.v(p + (u * math.cos(2 * math.pi * k / sides) + w * math.sin(2 * math.pi * k / sides)) * rad[i])
			for k in range(sides)])
	for a, b in zip(rings, rings[1:]):
		for k in range(sides):
			mb.face([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]], color)
	mb.face(list(reversed(rings[0])), color)
	mb.face(rings[-1], color)


def ell_y(c, r, x, z):
	"""Face avant (-Y) d'un ellipsoïde au point (x, z)."""
	q = 1.0 - ((x - c[0]) / r[0]) ** 2 - ((z - c[2]) / r[2]) ** 2
	return c[1] - r[1] * math.sqrt(max(q, 0.0))


def decal(mb, center, bound, surf, color, seg=40, rings=6, lift=0.02):
	"""Pièce souple posée sur une surface : bord net, léger bombé.
	bound(a) -> rayon (x, z) dans la direction a ; surf(x, z) -> y."""
	c = mb.v((center[0], surf(*center) - lift, center[1]))
	prev = None
	for j in range(1, rings + 1):
		f = j / rings
		row = []
		for k in range(seg):
			a = 2 * math.pi * k / seg
			rx, rz = bound(a)
			x, z = center[0] + rx * f, center[1] + rz * f
			row.append(mb.v((x, surf(x, z) - lift * (1.0 - f ** 4) + 0.012 * f ** 10, z)))
		for k in range(seg):
			k2 = (k + 1) % seg
			idx = [c, row[k], row[k2]] if prev is None else [prev[k], row[k], row[k2], prev[k2]]
			mb.face(idx, color, facing=(0, -1, 0))
		prev = row


def cheek(dx, dz):
	"""Joues rondes : élargissement de la tête à la hauteur dz (unitaire)."""
	return 1.0 + 0.07 * math.exp(-((dz + 0.35) / 0.35) ** 2) * abs(dx)


def head_y(x, z):
	return ell_y(HC, (HR[0] * cheek(x / HR[0], (z - HC.z) / HR[2]) * 1.004, HR[1] * 1.004, HR[2] * 1.004), x, z)


def muzzle_y(x, z):
	return ell_y(MUZZLE_C, MUZZLE_R, x, z)


# ---------------------------------------------------------------- Pièces

def _body_r(z):
	"""Demi-largeur du corps (poire) à la hauteur z."""
	t = max(0.0, min(1.0, (z + 0.02) / 0.66))
	return 0.275 * math.sqrt(max(1.0 - (2 * t - 0.86) ** 2 / 1.5, 0.0)) * (1.0 - 0.18 * t)


def body(mb):
	c = Vector((0, 0, 0.3))

	def pear(th, ph):
		z = math.cos(th)
		w = 1.0 - 0.2 * z
		return c + Vector((math.sin(th) * math.cos(ph) * 0.262 * w, math.sin(th) * math.sin(ph) * 0.225 * w, z * 0.34))
	mb.lat_long(28, 18, pear, lambda th, ph, j, i: FUR)

	def front(x, z):
		k = max(-0.98, min(0.98, (z - 0.3) / 0.34))
		w = (1.0 - 0.2 * k) * math.sqrt(1.0 - k * k)
		q = 1.0 - (x / (0.262 * w)) ** 2
		return -0.225 * w * math.sqrt(max(q, 0.0))
	decal(mb, (0, 0.27), lambda a: (math.cos(a) * 0.15, math.sin(a) * 0.2), front, SKIN, lift=0.018)


def head(mb):
	def skull(th, ph):
		d = Vector((math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), math.cos(th)))
		return HC + Vector((d.x * HR[0] * cheek(d.x, d.z), d.y * HR[1], d.z * HR[2]))
	mb.lat_long(36, 24, skull, lambda th, ph, j, i: FUR)

	# Masque clair en cœur : deux lobes au-dessus des yeux, joues larges.
	def heart(a):
		c, s = math.cos(a), math.sin(a)
		top = max(s, 0.0)
		r = 0.278 + 0.02 * abs(c) - 0.1 * math.exp(-((a - math.pi / 2) / 0.24) ** 2) - 0.03 * top
		return (c * r, s * r * 0.93)
	decal(mb, (0, HC.z - 0.06), heart, head_y, SKIN, 56, 8, 0.02)

	# Museau, joues, nez.
	mb.lat_long(28, 16, lambda th, ph: MUZZLE_C + Vector((math.sin(th) * math.cos(ph) * MUZZLE_R[0],
		math.sin(th) * math.sin(ph) * MUZZLE_R[1], math.cos(th) * MUZZLE_R[2])), lambda th, ph, j, i: SKIN)
	for sx in (-1, 1):
		x, z = sx * 0.262, 0.845
		_blob(mb, (x, head_y(x, z) + 0.004, z), (0.052, 0.024, 0.036), "goyave_blush", 14, 8)
	_blob(mb, (0, muzzle_y(0, 0.893) + 0.008, 0.9), (0.05, 0.035, 0.034), "nose", 16, 10)
	_blob(mb, (-0.014, muzzle_y(0, 0.9) - 0.026, 0.914), (0.012, 0.006, 0.007), "white", 8, 5)

	# Globes oculaires (les iris sont une pièce à part, qui suit le regard).
	for sx in (-1, 1):
		x, z = sx * EYE[0], HC.z + EYE[1]
		_blob(mb, (x, head_y(x, z) + 0.022, z), (0.094, 0.062, 0.112), "eye_white", 22, 14)

	# Oreilles rondes décollées.
	for sx in (-1, 1):
		_blob(mb, (sx * 0.45, 0.02, HC.z - 0.01), (0.135, 0.062, 0.135), FUR, 20, 12)
		_blob(mb, (sx * 0.458, -0.03, HC.z - 0.012), (0.09, 0.03, 0.092), "face_shade", 16, 8)

	# Mèche qui dépasse du chapeau.
	for x, l, r in ((-0.05, 0.10, 0.034), (0.02, 0.13, 0.036), (0.08, 0.09, 0.03)):
		z = 1.235
		y = head_y(x, z)
		tube(mb, [(x, y + 0.05, z + 0.05), (x + 0.01, y - 0.025, z + 0.01), (x + 0.035, y - 0.03, z - l * 0.45)],
			[r, r * 0.9, r * 0.3], "fur_dark", 8, 4)


def eyes(mb):
	for sx in (-1, 1):
		x, z = sx * (EYE[0] - 0.012), HC.z + EYE[1] - 0.004
		y = head_y(x, z) - 0.033
		_blob(mb, (x, y, z), (0.066, 0.014, 0.079), "iris", 20, 10)
		_blob(mb, (x, y - 0.003, z - 0.03), (0.046, 0.013, 0.036), "iris_light", 16, 8)
		_blob(mb, (x, y - 0.006, z + 0.004), (0.043, 0.013, 0.053), "black", 18, 10)
		_blob(mb, (x - 0.021, y - 0.016, z + 0.03), (0.019, 0.007, 0.022), "white", 12, 7)
		_blob(mb, (x + 0.022, y - 0.015, z - 0.028), (0.009, 0.005, 0.010), "white", 8, 5)


def lids(mb):
	for sx in (-1, 1):
		x, z = sx * EYE[0], HC.z + EYE[1]
		y = head_y(x, z) + 0.022
		_blob(mb, (x, y, z), (0.102, 0.071, 0.119), SKIN, 22, 14)
		arc = []
		for k in range(7):
			a = math.pi * (0.12 + 0.76 * k / 6)
			px, pz = x + math.cos(a) * 0.075, z - 0.022 + math.sin(a) * 0.05
			arc.append((px, ell_y((x, y, z), (0.102, 0.071, 0.119), px, pz) - 0.004, pz))
		tube(mb, arc, [0.007, 0.012, 0.014, 0.0145, 0.014, 0.012, 0.007], "nose", 8, 2)


def brows(mb):
	for sx in (-1, 1):
		pts = []
		for k in range(4):
			x = sx * (0.075 + 0.045 * k)
			z = HC.z + 0.178 + 0.02 * math.sin(math.pi * k / 3)
			pts.append((x, head_y(x, z) - 0.014, z))
		tube(mb, pts, [0.013, 0.02, 0.019, 0.01], "fur_dark", 8, 3)


def _mouth_arc(mb, width, z, curve, r):
	pts = []
	for k in range(9):
		t = k / 4 - 1
		x = t * width
		pz = z + curve * t * t
		pts.append((x, muzzle_y(x, pz) - 0.003, pz))
	tube(mb, pts, [r * 0.6] + [r] * 7 + [r * 0.6], "nose", 8, 2)


def mouth_smile(mb):
	_mouth_arc(mb, 0.115, 0.778, 0.042, 0.0105)


def mouth_sad(mb):
	_mouth_arc(mb, 0.07, 0.81, -0.034, 0.0105)


def mouth_open(mb):
	def grin(a):
		c, s = math.cos(a), math.sin(a)
		return (c * 0.125, s * (0.022 if s > 0 else 0.082))
	z = 0.822
	decal(mb, (0, z), lambda a: tuple(v * 1.1 for v in grin(a)), muzzle_y, "nose", 32, 4, 0.010)
	decal(mb, (0, z), grin, muzzle_y, "mouth_in", 32, 4, 0.015)
	decal(mb, (0, z - 0.05), lambda a: (math.cos(a) * 0.062, math.sin(a) * 0.024), muzzle_y, "tongue", 24, 3, 0.021)
	decal(mb, (0, z + 0.006), lambda a: (math.cos(a) * 0.1, math.sin(a) * 0.013), muzzle_y, "white", 24, 3, 0.021)


def arm(side):
	"""Bras qui pend, doigts dans son prolongement : levé, la main salue."""
	def build(mb):
		s = SHOULDER_X * side
		tube(mb, [(s * 0.86, 0.01, 0.49), (s + 0.07 * side, -0.02, 0.4), (s + 0.115 * side, -0.06, 0.28),
			(s + 0.12 * side, -0.1, 0.18)], [0.07, 0.066, 0.058, 0.052], FUR, 14, 6)
		h = Vector((s + 0.122 * side, -0.112, 0.118))
		tube(mb, [(s + 0.12 * side, -0.092, 0.19), (s + 0.121 * side, -0.1, 0.172)], [0.06, 0.06], "wax_yellow", 14, 2)
		_blob(mb, h, (0.068, 0.046, 0.066), SKIN, 16, 10)
		for k in range(3):  # doigts
			x = h.x + (k - 1) * 0.044
			tube(mb, [(x, h.y - 0.004, h.z - 0.035), (x + (k - 1) * 0.014, h.y - 0.014, h.z - 0.092)],
				[0.027, 0.023], SKIN, 8, 3)
		tube(mb, [(h.x - 0.04 * side, h.y - 0.012, h.z + 0.005), (h.x - 0.092 * side, h.y - 0.022, h.z - 0.028)],
			[0.026, 0.021], SKIN, 8, 3)  # pouce
	return build, (SHOULDER_X * side * 0.9, 0.0, 0.48)


def leg(side):
	def build(mb):
		x = HIP[0] * side
		tube(mb, [(x, 0.0, HIP[2]), (x * 1.25, -0.2, 0.105), (x * 1.42, -0.33, 0.03), (x * 1.42, -0.345, -0.15)],
			[0.105, 0.092, 0.08, 0.062], FUR, 14, 6)
		f = Vector((x * 1.45, -0.4, -0.215))
		_blob(mb, f, (0.088, 0.125, 0.058), SKIN, 18, 10)
		for k in range(4):
			_blob(mb, (f.x + (k - 1.5) * 0.044, f.y - 0.105 - (0.012 if k in (1, 2) else 0.0), f.z + 0.005),
				(0.027, 0.036, 0.03), SKIN, 10, 7)
	return build, HIP if side > 0 else (-HIP[0], HIP[1], HIP[2])


def tail(mb):
	pts = [(0.0, 0.15, 0.08), (0.2, 0.27, 0.0), (0.42, 0.28, 0.06), (0.57, 0.22, 0.24),
		(0.53, 0.17, 0.44), (0.38, 0.16, 0.47), (0.33, 0.165, 0.35), (0.42, 0.165, 0.31)]
	tube(mb, pts, [0.05, 0.05, 0.047, 0.044, 0.041, 0.038, 0.034, 0.028], FUR, 12, 6)


DETAIL = 0.72


def _light(fn):
	"""Un cran de détail de moins : le singe reste un seul personnage à l'écran."""
	def build(mb):
		mb.detail = DETAIL
		fn(mb)
	return build


PARTS = {
	"body": (body, (0, 0, 0)),
	"head": (head, NECK),
	"eyes": (eyes, NECK),
	"lids": (lids, NECK),
	"brows": (brows, NECK),
	"mouth_smile": (mouth_smile, NECK),
	"mouth_open": (mouth_open, NECK),
	"mouth_sad": (mouth_sad, NECK),
	"arm_l": arm(-1),
	"arm_r": arm(1),
	"leg_l": leg(-1),
	"leg_r": leg(1),
	"tail": (tail, (0.0, 0.15, 0.08)),
}
PARTS = {k: (_light(fn), pivot) for k, (fn, pivot) in PARTS.items()}

MASCOTS = [("mascot_singe", PARTS)]


if __name__ == "__main__":
	common.build_character("mascot_singe", PARTS, common.out_dir_from_argv())
