"""Tenues des compagnons : assets/models/tenues.glb, objets hat_<id> (pivot du
cou) et vest_<id> (pivot du corps), taillés sur le squelette du singe.

  blender -b --factory-startup -P tools/blender/tenues.py -- <dossier>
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
SEG = 28


# ---------------------------------------------------------------- Coiffes

def frame(back=-17.0, side=7.0, base=(0.03, 0.085, 1.225)):
	"""Repère d'une coiffe : at(rayon, hauteur, angle), penchée vers l'arrière."""
	base, t, r = Vector(base), math.radians(back), math.radians(side)

	def at(rad, h, a):
		p = Vector((math.cos(a) * rad, math.sin(a) * rad, h))
		p = Vector((p.x, p.y * math.cos(t) - p.z * math.sin(t), p.y * math.sin(t) + p.z * math.cos(t)))
		return base + Vector((p.x * math.cos(r) + p.z * math.sin(r), p.y, -p.x * math.sin(r) + p.z * math.cos(r)))
	return at


def lathe(mb, at, prof, pick=None, sides=SEG, smooth=True):
	"""Révolution : prof = [(rayon, hauteur, couleur)], pick(j, k) la remplace."""
	rings = [[mb.v(at(r, h, 2 * PI * k / sides)) for k in range(sides)] for r, h, _c in prof]
	for j in range(len(prof) - 1):
		for k in range(sides):
			k2 = (k + 1) % sides
			a = 2 * PI * (k + 0.5) / sides
			up = 1.0 if prof[j + 1][0] < prof[j][0] else -0.2
			col = (pick(j, k) if pick else None) or prof[j][2]
			mb.face([rings[j][k], rings[j][k2], rings[j + 1][k2], rings[j + 1][k]], col, smooth=smooth,
				facing=at(1.0, up, a) - at(0.0, 0.0, a))
	return rings


def close(mb, at, ring, h, color, facing):
	c = mb.v(at(0.0, h, 0))
	for k in range(len(ring)):
		mb.face([ring[k], ring[(k + 1) % len(ring)], c], color, facing=facing)


def hat_berger(mb):
	"""Chapeau peul de paille à cuir rouge."""
	at = frame()
	rings = lathe(mb, at, [(0.445, -0.012, "hat_edge"), (0.455, 0.012, "hat_edge"), (0.43, 0.03, "hat_straw"),
		(0.36, 0.062, "hat_straw"), (0.29, 0.1, "hat_edge"), (0.275, 0.11, "hat_straw"), (0.215, 0.16, "hat_leather"),
		(0.13, 0.235, "wax_yellow"), (0.115, 0.248, "hat_leather"), (0.05, 0.3, "hat_leather")],
		lambda j, k: "hat_leather" if j == 5 and k % 7 < 2 else None)
	close(mb, at, rings[-1], 0.302, "hat_leather", (0, 0, 1))
	close(mb, at, rings[0], 0.05, "hat_edge", (0, 0, -1))
	_blob(mb, at(0, 0.318, 0), (0.045, 0.045, 0.045), "wax_yellow", 12, 8)


def hat_pecheur(mb):
	"""Suroît jaune, bord relevé, ruban marine."""
	at = frame(-12, 4)
	rings = lathe(mb, at, [(0.42, -0.05, "oilskin"), (0.45, -0.03, "oilskin"), (0.44, -0.005, "oilskin"),
		(0.325, 0.035, "cloth_indigo"), (0.32, 0.085, "oilskin"), (0.3, 0.16, "oilskin"), (0.22, 0.235, "oilskin"),
		(0.1, 0.27, "oilskin")])
	close(mb, at, rings[-1], 0.276, "oilskin", (0, 0, 1))
	close(mb, at, rings[0], 0.05, "wax_orange", (0, 0, -1))
	p = at(0.335, 0.06, -PI / 2)
	_blob(mb, p, (0.05, 0.02, 0.05), "royal_gold", 12, 8)


def hat_indigo(mb):
	"""Bonnet brodé indigo et or."""
	at = frame(-14, 5)
	rings = lathe(mb, at, [(0.36, -0.03, "royal_gold"), (0.365, 0.0, "cloth_indigo"), (0.35, 0.05, "cloth_white"),
		(0.342, 0.085, "cloth_indigo"), (0.32, 0.19, "royal_gold"), (0.305, 0.205, "cloth_indigo"), (0.16, 0.235, "cloth_indigo")],
		lambda j, k: "royal_gold" if j == 3 and k % 4 == 0 else ("wax_orange" if j == 2 and k % 2 else None))
	close(mb, at, rings[-1], 0.24, "cloth_indigo", (0, 0, 1))
	close(mb, at, rings[0], 0.05, "cloth_indigo", (0, 0, -1))


def hat_lutteur(mb):
	"""Bandeau de lutteur : cuir rouge, cauris et pompon."""
	at = frame(-13, 0, (0, 0.03, 1.13))
	n = 24
	S.tube(mb, [at(0.375, 0, 2 * PI * k / n) for k in range(n + 1)], [0.036] * (n + 1), "vest_red", 8, 1)
	S.tube(mb, [at(0.372, 0.045, 2 * PI * k / n) for k in range(n + 1)], [0.015] * (n + 1), "royal_gold", 6, 1)
	for k in range(7):
		p = at(0.41, 0, -PI / 2 + (k - 3) * 0.3)
		_blob(mb, p, (0.03, 0.02, 0.04), "white", 10, 6)
	for s in (-1, 1):
		a = at(0.4, 0, PI / 2 + 0.1 * s)
		S.tube(mb, [a, a + Vector((0.09 * s, 0.1, -0.1)), a + Vector((0.14 * s, 0.08, -0.28))], [0.03, 0.032, 0.02], "vest_red", 8, 4)


def hat_griot(mb):
	"""Haute toque verte à losanges d'or."""
	at = frame(-15, 8)
	rings = lathe(mb, at, [(0.345, -0.03, "royal_gold"), (0.35, 0.02, "wax_green"), (0.325, 0.115, "royal_gold"),
		(0.32, 0.135, "wax_red"), (0.29, 0.25, "royal_gold"), (0.28, 0.27, "wax_green"), (0.13, 0.33, "wax_green")],
		lambda j, k: ("royal_gold" if (j == 1 and k % 4 < 2) or (j == 3 and k % 4 >= 2) else None))
	close(mb, at, rings[-1], 0.335, "wax_green", (0, 0, 1))
	close(mb, at, rings[0], 0.05, "wax_green", (0, 0, -1))
	_blob(mb, at(0, 0.36, 0), (0.05, 0.05, 0.05), "royal_gold", 12, 8)


def hat_roi(mb):
	"""Couronne d'or à pierres, coussin pourpre."""
	at = frame(-14, 6)
	n = 24
	lathe(mb, at, [(0.3, -0.03, "royal_gold"), (0.325, -0.02, "royal_gold"), (0.33, 0.06, "royal_gold")], None, n)
	low = [mb.v(at(0.33, 0.06, 2 * PI * k / n)) for k in range(n)]
	top = [mb.v(at(0.35 if k % 4 == 0 else 0.337, 0.26 if k % 4 == 0 else (0.1 if k % 4 == 2 else 0.17), 2 * PI * k / n)) for k in range(n)]
	ins = [mb.v(at(0.305, 0.05, 2 * PI * k / n)) for k in range(n)]
	for k in range(n):
		k2 = (k + 1) % n
		d = at(1, 0, 2 * PI * (k + 0.5) / n) - at(0, 0, 0)
		mb.face([low[k], low[k2], top[k2], top[k]], "royal_gold", facing=d)
		mb.face([ins[k], ins[k2], top[k2], top[k]], "gold", facing=-d)
	for k in range(6):
		a = 2 * PI * k / 6
		_blob(mb, at(0.352, 0.285, a), (0.032, 0.032, 0.032), "royal_gold", 10, 6)
		_blob(mb, at(0.335, 0.02, a - PI / 2), (0.034, 0.034, 0.034), "wax_red" if k % 2 == 0 else "turquoise", 10, 6)
	c = at(0, 0.08, 0)
	_blob(mb, c, (0.29, 0.29, 0.15), "cloth_purple", 20, 10)


# ---------------------------------------------------------------- Gilets

def shell(u, v, off=0.0, gap=0.62, z0=0.13, z1=0.55):
	z = z0 + (z1 - z0) * v
	op = gap + 0.28 * v
	a = -PI / 2 + op + (2 * PI - 2 * op) * u
	k = (z - 0.3) / 0.34
	w = (1.0 - 0.2 * k) * math.sqrt(max(1.0 - k * k, 0.05))
	return Vector((math.cos(a) * (0.262 * w + 0.028 + off), math.sin(a) * (0.225 * w + 0.028 + off), z))


def vest(mb, color, edge, pick=None, gap=0.62, z0=0.13, seg=30, rows=8):
	at = lambda u, v, off=0.0: shell(u, v, off, gap, z0)
	grid = [[mb.v(at(i / seg, j / rows)) for i in range(seg + 1)] for j in range(rows + 1)]
	for j in range(rows):
		for i in range(seg):
			m = at((i + 0.5) / seg, (j + 0.5) / rows)
			mb.face([grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]],
				(pick(i, j) if pick else None) or color, facing=(m.x, m.y, 0))
	for v in (0, 1):
		S.tube(mb, [at(i / 14, v) for i in range(15)], [0.021] * 15, edge, 6, 2)
	if gap > 0.1:
		for u in (0.0, 1.0):
			S.tube(mb, [at(u, v / 5) for v in range(6)], [0.021] * 6, edge, 6, 2)
	return at


def diamonds(mb, at, big, small, us=(0.06, 0.17, 0.28, 0.39, 0.5, 0.61, 0.72, 0.83, 0.94)):
	for i, u in enumerate(us):
		for du, dv, col, off in ((0.036, 0.25, big, 0.008), (0.019, 0.13, small[i % len(small)], 0.014)):
			q = [at(u, 0.5 - dv, off), at(u + du, 0.5, off), at(u, 0.5 + dv, off), at(u - du, 0.5, off)]
			m = at(u, 0.5)
			mb.face([mb.v(p) for p in q], col, smooth=False, facing=(m.x, m.y, 0))


def necklace(mb, beads, r=0.03, pendant=None):
	for k in range(9):
		a = -PI / 2 + (k - 4) * 0.27
		p = Vector((math.cos(a) * 0.19, math.sin(a) * 0.205 - 0.01, 0.52 - 0.05 * math.cos((k - 4) * 0.36)))
		c = beads[k % len(beads)]
		if c == "white":
			_blob(mb, p, (0.029, 0.024, 0.037), c, 10, 6)
			_blob(mb, p + Vector((0, -0.021, 0)), (0.006, 0.006, 0.024), "nose", 6, 4)
		else:
			_blob(mb, p, (r * 0.85, r * 0.85, r * 0.85), c, 8, 6)
	if pendant:
		_blob(mb, (0, -0.245, 0.42), (0.05, 0.02, 0.05), pendant, 14, 8)


def vest_berger(mb):
	diamonds(mb, vest(mb, "vest_red", "wax_yellow"), "wax_yellow", ("wax_blue", "wax_green"))
	necklace(mb, ("white", "turquoise"))


def vest_pecheur(mb):
	"""Marinière et foulard."""
	vest(mb, "cloth_white", "cloth_indigo", lambda i, j: "cloth_indigo" if j % 2 else None, gap=0.0)
	necklace(mb, ("wax_red",), 0.05)
	_blob(mb, (0, -0.23, 0.44), (0.05, 0.03, 0.045), "wax_red", 12, 8)
	for s in (-1, 1):
		S.tube(mb, [(0, -0.235, 0.43), (0.05 * s, -0.25, 0.36), (0.075 * s, -0.255, 0.3)], [0.028, 0.03, 0.012], "wax_red", 8, 3)


def vest_indigo(mb):
	at = vest(mb, "cloth_indigo", "royal_gold", lambda i, j: "indigo_light" if (i + j) % 5 == 0 else None, gap=0.3, z0=0.06)
	for v in (0.75, 0.5, 0.25):
		for u in (0.03, 0.97):
			_blob(mb, at(u, v, 0.015), (0.02, 0.02, 0.02), "royal_gold", 8, 6)
	necklace(mb, ("royal_gold", "white"))


def vest_lutteur(mb):
	"""Pagne noué, ceinture et gris-gris en bandoulière."""
	at = lambda u, v, off=0.0: shell(u, v, off, 0.0, 0.02, 0.2)
	seg, rows = 28, 3
	g = [[mb.v(at(i / seg, j / rows, 0.012)) for i in range(seg + 1)] for j in range(rows + 1)]
	for j in range(rows):
		for i in range(seg):
			m = at((i + 0.5) / seg, 0.5)
			mb.face([g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]], "wax_blue" if (i // 2) % 2 else "cloth_white", facing=(m.x, m.y, 0))
	S.tube(mb, [at(i / 16, 1.0, 0.012) for i in range(17)], [0.03] * 17, "vest_red", 8, 2)
	pts = []
	for k in range(9):
		t = k / 8
		x = -0.17 + 0.37 * t
		z = 0.52 - 0.3 * t
		kz = (z - 0.3) / 0.34
		w = (1.0 - 0.2 * kz) * math.sqrt(max(1.0 - kz * kz, 0.05))
		pts.append((x, -0.235 * w * math.sqrt(max(1.0 - (x / (0.275 * w)) ** 2, 0.02)) - 0.012, z))
	S.tube(mb, pts, [0.02] * 9, "hat_leather", 8, 2)
	for k in (2, 4, 6):
		mb.box((pts[k][0], pts[k][1] - 0.02, pts[k][2]), (0.06, 0.03, 0.06), "wax_red" if k != 4 else "royal_gold")
	necklace(mb, ("white", "wax_red"))


def vest_griot(mb):
	diamonds(mb, vest(mb, "wax_green", "royal_gold", None, 0.45, 0.06), "royal_gold", ("wax_red", "cloth_purple"))
	necklace(mb, ("royal_gold", "wax_orange"), 0.034, "royal_gold")


def vest_roi(mb):
	"""Manteau pourpre bordé d'hermine et lourd collier d'or."""
	at = vest(mb, "cloth_purple", "cloth_white", None, 0.5, 0.0)
	for i in range(12):
		_blob(mb, at((i + 0.5) / 12, 0.0, 0.02), (0.012, 0.012, 0.02), "nose", 6, 4)
	for u in (0.12, 0.28, 0.44, 0.56, 0.72, 0.88):
		_blob(mb, at(u, 0.45, 0.004), (0.026, 0.026, 0.026), "royal_gold", 8, 6)
	S.tube(mb, [at(i / 14, 1.0, 0.012) for i in range(15)], [0.045] * 15, "cloth_white", 8, 2)
	necklace(mb, ("royal_gold",), 0.04, "wax_red")


IDS = ("berger", "pecheur", "indigo", "lutteur", "griot", "roi")
PARTS = {}
for _i in IDS:
	PARTS["hat_" + _i] = (S._light(globals()["hat_" + _i]), S.NECK)
	PARTS["vest_" + _i] = (S._light(globals()["vest_" + _i]), (0, 0, 0))

if __name__ == "__main__":
	common.build_character("tenues", PARTS, common.out_dir_from_argv())
