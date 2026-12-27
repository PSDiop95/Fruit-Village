"""Compagnons à acheter : lion, éléphant, perroquet (youyou du Sénégal), tortue
(sillonnée du Sahel). Même squelette, mêmes pièces et même taille de tête que
mascot_singe.py : mascot.gd les anime tous, et toutes les tenues leur vont.

  blender -b --factory-startup -P tools/blender/compagnons.py -- <dossier>
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402
import common  # noqa: E402
import mascot_singe as S  # noqa: E402
from decor_people import _blob  # noqa: E402

PI = math.pi
HC, HR = S.HC, S.HR


def skull(mb, color, pick=None):
	def pos(th, ph):
		d = Vector((math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), math.cos(th)))
		return HC + Vector((d.x * HR[0] * S.cheek(d.x, d.z), d.y * HR[1], d.z * HR[2]))
	mb.lat_long(36, 24, pos, lambda th, ph, j, i: (pick(th, ph) if pick else None) or color)


def globes(mb):
	for sx in (-1, 1):
		x, z = sx * S.EYE[0], HC.z + S.EYE[1]
		_blob(mb, (x, S.head_y(x, z) + 0.022, z), (0.094, 0.062, 0.112), "eye_white", 22, 14)


def blush(mb, color="goyave_blush", x=0.275, z=0.85):
	for sx in (-1, 1):
		_blob(mb, (sx * x, S.head_y(sx * x, z) + 0.004, z), (0.05, 0.022, 0.034), color, 14, 8)


def muzzle(mb, color):
	c, r = S.MUZZLE_C, S.MUZZLE_R
	mb.lat_long(28, 16, lambda th, ph: c + Vector((math.sin(th) * math.cos(ph) * r[0],
		math.sin(th) * math.sin(ph) * r[1], math.cos(th) * r[2])), lambda th, ph, j, i: color)


# ---------------------------------------------------------------- Lion

def lion_head(mb):
	# Crinière : deux couronnes de grosses mèches derrière le visage.
	for ring, (n, rad, y, r, col) in enumerate(((15, 0.44, 0.12, 0.15, "lion_mane"), (13, 0.385, -0.03, 0.12, "lion_mane_light"))):
		for k in range(n):
			a = 2 * PI * (k + 0.5 * ring) / n
			_blob(mb, (math.cos(a) * rad, y, HC.z - 0.03 + math.sin(a) * rad * 0.95), (r, r * 0.85, r), col, 12, 8)
	_blob(mb, (0, 0.2, HC.z), (0.42, 0.26, 0.4), "lion_mane", 20, 12)
	skull(mb, "lion_fur")
	S.decal(mb, (0, HC.z - 0.1), lambda a: (math.cos(a) * 0.25, math.sin(a) * 0.22), S.head_y, "lion_skin", 40, 6, 0.016)
	globes(mb)
	muzzle(mb, "lion_skin")
	blush(mb)
	_blob(mb, (0, S.muzzle_y(0, 0.893) + 0.004, 0.905), (0.066, 0.038, 0.04), "nose", 16, 10)
	_blob(mb, (-0.016, S.muzzle_y(0, 0.9) - 0.03, 0.922), (0.014, 0.006, 0.007), "white", 8, 5)
	for sx in (-1, 1):
		_blob(mb, (sx * 0.36, -0.03, HC.z + 0.29), (0.1, 0.055, 0.1), "lion_fur", 16, 10)
		_blob(mb, (sx * 0.36, -0.075, HC.z + 0.285), (0.06, 0.025, 0.06), "lion_mane", 12, 8)
		for k in range(3):
			x = sx * (0.1 + 0.035 * k)
			z = 0.845 - 0.022 * (k % 2)
			_blob(mb, (x, S.muzzle_y(x, z) - 0.002, z), (0.008, 0.005, 0.008), "lion_mane", 6, 4)


def lion_tail(mb):
	S.tube(mb, [(0, 0.15, 0.08), (0.22, 0.27, 0.0), (0.45, 0.27, 0.1), (0.54, 0.2, 0.32)], [0.045, 0.042, 0.038, 0.034], "lion_fur", 10, 6)
	_blob(mb, (0.55, 0.19, 0.4), (0.09, 0.08, 0.12), "lion_mane", 14, 10)


# ---------------------------------------------------------------- Éléphant

def ele_head(mb):
	skull(mb, "ele_skin")
	for sx in (-1, 1):
		# Grandes oreilles plates, bord ondulé.
		c = Vector((sx * 0.56, 0.06, HC.z - 0.02))
		_blob(mb, c, (0.27, 0.05, 0.31), "ele_skin", 24, 12)
		_blob(mb, c + Vector((0, -0.032, -0.01)), (0.2, 0.034, 0.235), "ele_ear", 22, 10)
		x = sx * 0.13
		S.tube(mb, [(x, -0.27, 0.8), (x * 1.25, -0.42, 0.72), (x * 1.3, -0.5, 0.75)], [0.036, 0.032, 0.014], "white", 10, 5)
	globes(mb)
	blush(mb, "ele_ear", 0.285, 0.85)
	pts = [(0, -0.28, 0.9), (0, -0.43, 0.84), (0.01, -0.5, 0.7), (0.03, -0.5, 0.56), (0.08, -0.56, 0.47), (0.13, -0.63, 0.5)]
	S.tube(mb, pts, [0.115, 0.1, 0.082, 0.068, 0.058, 0.054], "ele_skin", 16, 6)
	for x, y, z, r in ((0, -0.462, 0.785, 0.094), (0.005, -0.5, 0.7, 0.084), (0.018, -0.502, 0.62, 0.076)):
		S.tube(mb, [(x + math.cos(a) * r, y + 0.0 - math.sin(a) * r * 0.75, z + math.sin(a) * 0.03) for a in [PI * (0.1 + 0.8 * k / 6) for k in range(7)]],
			[0.009] * 7, "ele_light", 6, 1)
	_blob(mb, (0.142, -0.655, 0.51), (0.035, 0.03, 0.035), "ele_ear", 10, 6)
	for x, l in ((-0.05, 0.1), (0.01, 0.13), (0.06, 0.09)):
		y = S.head_y(x, 1.25)
		S.tube(mb, [(x, y + 0.05, 1.29), (x + 0.02, y - 0.02, 1.26), (x + 0.04, y - 0.03, 1.25 - l * 0.5)], [0.028, 0.024, 0.01], "nose", 6, 3)


def ele_tail(mb):
	S.tube(mb, [(0, 0.15, 0.08), (0.2, 0.27, 0.02), (0.36, 0.27, 0.1), (0.42, 0.23, 0.22)], [0.034, 0.03, 0.026, 0.022], "ele_skin", 8, 5)
	_blob(mb, (0.43, 0.22, 0.27), (0.045, 0.04, 0.07), "nose", 10, 6)


# ---------------------------------------------------------------- Perroquet

def beak(mb):
	"""Bec crochu : haut large, pointe vers le bas."""
	S.tube(mb, [(0, -0.3, 0.915), (0, -0.42, 0.9), (0, -0.485, 0.83), (0, -0.475, 0.765)], [0.1, 0.088, 0.055, 0.016], "bird_beak", 16, 6)
	for sx in (-1, 1):
		_blob(mb, (sx * 0.045, -0.4, 0.965), (0.012, 0.01, 0.01), "nose", 6, 4)


def bird_head(mb):
	skull(mb, "bird_grey", lambda th, ph: "bird_green" if th > 2.2 else None)
	for sx in (-1, 1):
		# Cercle clair autour des yeux.
		x, z = sx * S.EYE[0], HC.z + S.EYE[1]
		_blob(mb, (x, S.head_y(x, z) + 0.03, z), (0.125, 0.055, 0.142), "ele_light", 20, 12)
	globes(mb)
	beak(mb)
	blush(mb, "bird_belly", 0.29, 0.86)
	for k in range(3):  # huppe
		x = (k - 1) * 0.07
		S.tube(mb, [(x, 0.02, 1.32), (x * 1.6, 0.09, 1.42), (x * 2.2, 0.2, 1.45)], [0.045, 0.036, 0.012], "bird_green", 8, 4)


def bird_mouth(smile):
	def build(mb):
		if smile:
			S.tube(mb, [(0, -0.33, 0.81), (0, -0.405, 0.79), (0, -0.43, 0.775)], [0.06, 0.048, 0.02], "bird_beak", 12, 4)
		else:
			_blob(mb, (0, -0.375, 0.775), (0.062, 0.075, 0.05), "mouth_in", 14, 8)
			_blob(mb, (0, -0.4, 0.755), (0.04, 0.06, 0.02), "tongue", 12, 6)
			S.tube(mb, [(0, -0.31, 0.76), (0, -0.39, 0.715), (0, -0.44, 0.72)], [0.058, 0.046, 0.018], "bird_beak", 12, 4)
	return build


def bird_body(mb):
	S.FUR, S.SKIN = "bird_green", "bird_belly"
	S.body(mb)


def wing(side):
	def build(mb):
		s = S.SHOULDER_X * side
		S.tube(mb, [(s * 0.86, 0.01, 0.49), (s + 0.08 * side, 0.0, 0.38), (s + 0.13 * side, -0.02, 0.24)], [0.07, 0.085, 0.07], "bird_green_dark", 14, 6)
		for k in range(4):  # plumes
			x0 = s + (0.075 + 0.035 * k) * side
			S.tube(mb, [(x0, 0.0, 0.26), (x0 + 0.03 * side * k, -0.02, 0.13), (x0 + 0.045 * side * k, -0.03, 0.03 + 0.018 * k)],
				[0.04, 0.042, 0.016], ("bird_green", "bird_green_dark")[k % 2], 8, 4)
	return build, (S.SHOULDER_X * side * 0.9, 0.0, 0.48)


def bird_leg(side):
	def build(mb):
		x = S.HIP[0] * side
		S.tube(mb, [(x, 0.0, 0.09), (x * 1.15, -0.17, 0.1), (x * 1.3, -0.28, 0.04)], [0.095, 0.09, 0.05], "bird_belly", 12, 5)
		S.tube(mb, [(x * 1.3, -0.28, 0.05), (x * 1.35, -0.31, -0.15)], [0.034, 0.032], "wax_orange", 8, 3)
		for k in range(3):
			S.tube(mb, [(x * 1.35, -0.31, -0.165), (x * 1.35 + (k - 1) * 0.06, -0.42, -0.175), (x * 1.35 + (k - 1) * 0.085, -0.49, -0.2)],
				[0.032, 0.028, 0.016], "wax_orange", 8, 3)
	return build, (S.HIP[0] * side, S.HIP[1], S.HIP[2])


def bird_tail(mb):
	for k in range(5):
		x = (k - 2) * 0.05
		S.tube(mb, [(x, 0.15, 0.1), (x * 1.8 + 0.16, 0.3, 0.0), (x * 2.6 + 0.34, 0.36, -0.14 - 0.03 * (2 - abs(k - 2)))],
			[0.045, 0.05, 0.02], ("bird_green_dark", "bird_green", "bird_belly")[k % 3], 8, 4)


# ---------------------------------------------------------------- Tortue

def tort_head(mb):
	def spots(th, ph):
		return "tort_shell_light" if th < 0.9 and math.sin(5 * ph) * math.sin(9 * th) > 0.45 else None
	skull(mb, "tort_skin", spots)
	S.decal(mb, (0, HC.z - 0.17), lambda a: (math.cos(a) * 0.26, math.sin(a) * 0.17), S.head_y, "tort_light", 40, 6, 0.014)
	globes(mb)
	muzzle(mb, "tort_light")
	blush(mb)
	for sx in (-1, 1):
		_blob(mb, (sx * 0.035, S.muzzle_y(0.035, 0.9) - 0.002, 0.9), (0.012, 0.007, 0.015), "nose", 8, 5)


def tort_body(mb):
	S.FUR, S.SKIN = "tort_skin", "tort_light"
	S.body(mb)
	# Carapace dans le dos : dôme à écailles et bourrelet.
	c, r = Vector((0, 0.17, 0.3)), Vector((0.4, 0.27, 0.41))

	def dome(th, ph):
		return c + Vector((math.sin(th) * math.cos(ph) * r.x, abs(math.cos(th)) * r.y, math.sin(th) * math.sin(ph) * r.z))
	n, rows = 24, 7
	grid = [[mb.v(dome(PI / 2 * j / rows, 2 * PI * i / n)) for i in range(n)] for j in range(1, rows + 1)]
	top = mb.v(dome(0.0, 0.0))
	for i in range(n):
		i2 = (i + 1) % n
		mb.face([top, grid[0][i], grid[0][i2]], "tort_shell_light", facing=(0, 1, 0))
		for j in range(rows - 1):
			seam = i % 4 == 0 or j in (1, 4)
			d = dome(PI / 2 * (j + 1.5) / rows, 2 * PI * (i + 0.5) / n) - c
			mb.face([grid[j][i], grid[j][i2], grid[j + 1][i2], grid[j + 1][i]], "tort_shell" if seam else "tort_shell_light", facing=d)
	ring = [c + Vector((math.cos(2 * PI * k / 20) * r.x, 0.0, math.sin(2 * PI * k / 20) * r.z)) for k in range(21)]
	S.tube(mb, ring, [0.048] * 21, "tort_shell", 8, 1)


def tort_tail(mb):
	S.tube(mb, [(0, 0.2, 0.04), (0.08, 0.34, -0.03), (0.14, 0.42, -0.02)], [0.05, 0.035, 0.012], "tort_skin", 8, 4)


# ---------------------------------------------------------------- Assemblage

def tinted(fn, **names):
	"""Construit une pièce du singe avec d'autres couleurs."""
	def build(mb):
		old = {k: getattr(S, k) for k in ("FUR", "SKIN")}
		for k, v in names.items():
			setattr(S, k, v)
		try:
			fn(mb)
		finally:
			for k, v in old.items():
				setattr(S, k, v)
	return build


def animal(fur, skin, head, tail, body=None, tail_pivot=(0.0, 0.15, 0.08), **over):
	parts = {"body": (body or S.body, (0, 0, 0)), "head": (head, S.NECK), "eyes": (S.eyes, S.NECK), "lids": (S.lids, S.NECK),
		"brows": (S.brows, S.NECK), "mouth_smile": (S.mouth_smile, S.NECK), "mouth_open": (S.mouth_open, S.NECK),
		"mouth_sad": (S.mouth_sad, S.NECK), "arm_l": S.arm(-1), "arm_r": S.arm(1), "leg_l": S.leg(-1), "leg_r": S.leg(1),
		"tail": (tail, tail_pivot)}
	parts.update(over)
	return {k: (S._light(tinted(fn, FUR=fur, SKIN=skin)), pv) for k, (fn, pv) in parts.items()}


ANIMALS = {
	"lion": lambda: animal("lion_fur", "lion_skin", lion_head, lion_tail),
	"elephant": lambda: animal("ele_skin", "ele_light", ele_head, ele_tail),
	"perroquet": lambda: animal("bird_green", "bird_grey", bird_head, bird_tail, bird_body, arm_l=wing(-1), arm_r=wing(1),
		leg_l=bird_leg(-1), leg_r=bird_leg(1), mouth_smile=(bird_mouth(True), S.NECK), mouth_open=(bird_mouth(False), S.NECK),
		mouth_sad=(bird_mouth(True), S.NECK)),
	"tortue": lambda: animal("tort_skin", "tort_light", tort_head, tort_tail, tort_body),
}

if __name__ == "__main__":
	for name, parts in ANIMALS.items():
		common.build_character("compagnon_" + name, parts(), common.out_dir_from_argv())
