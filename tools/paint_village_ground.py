"""Sol peint de Mon Village : assets/textures/village_ground.png, vu de dessus.
Une seule texture remplace les aplats : herbe nuancée, sable mouillé, chemins,
place pavée, ombres douces. Mêmes formes que ground() dans blender/village.py.
Repère : x de -8 à 8 m, y (Blender) de 11,5 (haut) à -9,5 (bas).

  python tools/paint_village_ground.py
"""
import os

import numpy as np
from PIL import Image, ImageFilter

PPM = 88
X0, X1, Y0, Y1 = -8.0, 8.0, -9.5, 11.5
W, H = int((X1 - X0) * PPM), int((Y1 - Y0) * PPM)
CY = 1.0
PLOTS = [(-3.1, -2.4), (2.9, -3.0), (3.4, 0.9), (-3.5, 1.2), (-3.0, 4.9), (3.2, 4.9)]
PLAZA = (0.0, 1.2)
rng = np.random.default_rng(20)

xs = X0 + (np.arange(W) + 0.5) / PPM
ys = Y1 - (np.arange(H) + 0.5) / PPM
x, y = np.meshgrid(xs, ys)


def rgb(h):
	return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def noise(cell, seed):
	"""Bruit doux de période `cell` mètres, 0..1."""
	r = np.random.default_rng(seed)
	g = Image.fromarray((r.random((int(21 / cell) + 3, int(16 / cell) + 3)) * 255).astype("uint8"))
	return np.asarray(g.resize((W, H), Image.BICUBIC), float) / 255.0


def step(a, b, v):
	t = np.clip((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


def over(img, color, a):
	return img * (1 - a[..., None]) + color * a[..., None]


def island(rx, ry, wob, seed):
	"""< 1 dedans, > 1 dehors : même contour que le modèle."""
	a = np.arctan2((y - CY) / ry, x / rx)
	k = 1 + wob * (np.sin(3 * a + seed) * 0.5 + np.sin(7 * a + seed * 2) * 0.3 + np.sin(11 * a) * 0.2)
	return np.hypot(x / rx, (y - CY) / ry) / k


n1, n2, n3, n4 = noise(2.4, 1), noise(0.8, 2), noise(0.25, 3), noise(0.09, 4)

# Sable : clair et chaud près de l'herbe, mouillé au bord de l'eau.
s = island(6.6, 8.9, 0.05, 1.0)
img = np.zeros((H, W, 3)) + rgb("f9e3ae")
img = over(img, rgb("f1cd8a"), step(0.35, 0.8, n2) * 0.6)
img = over(img, rgb("d9a869"), step(0.955, 1.0, s + (n2 - 0.5) * 0.03) * 0.85)
img += (n4[..., None] - 0.5) * 16
for _ in range(260):  # coquillages
	px, py = rng.uniform(X0, X1), rng.uniform(Y0, Y1)
	d = np.hypot
	i, j = int((Y1 - py) * PPM), int((px - X0) * PPM)
	r = int(rng.integers(2, 5))
	if 6 < i < H - 6 and 6 < j < W - 6:
		img[i - r:i + r, j - r:j + r] = rgb(rng.choice(["ffffff", "f7b3a0", "fff3d6"]))

# Herbe : grandes nappes de lumière, touffes, liseré clair au bord.
g = island(5.7, 7.9, 0.045, 1.4)
grass = np.zeros((H, W, 3)) + rgb("7ec544")
grass = over(grass, rgb("a5df58"), step(0.42, 0.82, n1) * 0.75)
grass = over(grass, rgb("57a63a"), step(0.55, 0.9, 1 - n1) * 0.6)
grass = over(grass, rgb("b9ea68"), step(0.62, 0.8, n2) * 0.35)
grass = over(grass, rgb("4f9a38"), step(0.66, 0.86, 1 - n2) * 0.35)
grass += (n3[..., None] - 0.5) * 20 + (n4[..., None] - 0.5) * 12
grass = over(grass, rgb("4b9436"), step(0.86, 1.0, g) * 0.55)
grass = over(grass, rgb("cdf07c"), step(0.972, 0.982, g) * (1 - step(0.99, 1.0, g)) * 0.8)
inside = 1 - step(0.996, 1.002, g)
shade = step(1.0, 1.05, g) * 0 + (1 - step(1.0, 1.05, g)) * 0.45
img = over(img, rgb("8a6236"), shade * (1 - inside))
img = img * (1 - inside[..., None]) + grass * inside[..., None]


# Chemins et parcelles : un seul champ de distance, bords irréguliers.
def seg(p, q):
	p, q = np.array(p), np.array(q)
	d = q - p
	t = np.clip(((x - p[0]) * d[0] + (y - p[1]) * d[1]) / (d @ d), 0, 1)
	return np.hypot(x - p[0] - t * d[0], y - p[1] - t * d[1])


path = np.full((H, W), 9.0)
for p in PLOTS:
	path = np.minimum(path, seg(PLAZA, p) - 0.36)
path = np.minimum(path, seg(PLAZA, (0.0, -7.6)) - 0.5)
for p in PLOTS:
	path = np.minimum(path, np.hypot(x - p[0], y - p[1]) - 1.42)
path = np.minimum(path, np.hypot(x - PLAZA[0], y - PLAZA[1]) - 2.2)
path += (n2 - 0.5) * 0.16 + (n3 - 0.5) * 0.08
a = (1 - step(-0.02, 0.05, path)) * step(-9.4, -7.4, y)
img = over(img, rgb("4c8a32"), (1 - step(0.0, 0.26, path)) * 0.5 * inside)
dirt = np.zeros((H, W, 3)) + rgb("eec287")
dirt = over(dirt, rgb("f8d9a4"), step(0.4, 0.8, n1) * 0.7)
dirt = over(dirt, rgb("d39c5c"), step(-0.32, 0.0, path) * 0.7)
dirt = over(dirt, rgb("c98f52"), step(0.68, 0.84, n2) * 0.4)
dirt += (n3[..., None] - 0.5) * 16 + (n4[..., None] - 0.5) * 14
img = img * (1 - a[..., None]) + dirt * a[..., None]

# Pas japonais sur le chemin de la plage et vers les parcelles.
from PIL import ImageDraw  # noqa: E402


def px(p):
	return ((p[0] - X0) * PPM, (Y1 - p[1]) * PPM)


im = Image.fromarray(np.clip(img, 0, 255).astype("uint8"))
dr = ImageDraw.Draw(im, "RGBA")


def slab(cx, cy, r, squash=0.8):
	ang = np.sort(rng.uniform(0, 2 * np.pi, 9))
	pts = [(cx + np.cos(t) * r * rng.uniform(0.85, 1.05), cy + np.sin(t) * r * squash * rng.uniform(0.85, 1.05)) for t in ang]
	dr.polygon([px((p[0] + 0.03, p[1] - 0.05)) for p in pts], fill=(120, 78, 40, 130))
	c = rgb(rng.choice(["d8cfbf", "c9bfae", "e6dece"])).astype(int)
	dr.polygon([px(p) for p in pts], fill=tuple(c) + (255,))
	dr.polygon([px((cx + (p[0] - cx) * 0.72 - 0.02, cy + (p[1] - cy) * 0.68 + 0.03)) for p in pts], fill=(255, 250, 238, 90))


for k in range(15):
	slab(0.16 * (-1) ** k + rng.uniform(-0.05, 0.05), -1.3 - k * 0.4, rng.uniform(0.17, 0.23))
for p in PLOTS:
	v = np.array(p) - PLAZA
	L = np.hypot(*v)
	for t in np.arange(2.45, L - 1.4, 0.4):
		q = np.array(PLAZA) + v / L * t
		slab(q[0], q[1], rng.uniform(0.13, 0.18))


# Place : rosace de tissu wax pavée autour de la calebasse.
def ring(r0, r1, cols, n, off=0.0):
	for k in range(n):
		t0, t1 = 2 * np.pi * (k + off) / n, 2 * np.pi * (k + 1 + off) / n
		ts = np.linspace(t0 + 0.012, t1 - 0.012, 7)
		pts = [(np.cos(t) * r0, np.sin(t) * r0) for t in ts] + [(np.cos(t) * r1, np.sin(t) * r1) for t in ts[::-1]]
		dr.polygon([px((PLAZA[0] + a_, PLAZA[1] + b_)) for a_, b_ in pts], fill=tuple(rgb(cols[k % len(cols)]).astype(int)) + (255,))


def disc(r, col):
	c = px(PLAZA)
	dr.ellipse([c[0] - r * PPM, c[1] - r * PPM, c[0] + r * PPM, c[1] + r * PPM], fill=tuple(rgb(col).astype(int)) + (255,))


disc(1.98, "a8713c")
ring(1.68, 1.94, ["e9ddc6", "d9c9ab"], 34)
disc(1.64, "8f4a26")
ring(1.3, 1.6, ["e2572f", "f6ead0", "f5b52e", "f6ead0", "2f7f86", "f6ead0"], 36)
disc(1.26, "a8713c")
ring(0.86, 1.22, ["f3d9a5", "e9c88c"], 18, 0.5)
for k in range(12):
	t = 2 * np.pi * k / 12
	c = np.array([np.cos(t), np.sin(t)])
	n = np.array([-c[1], c[0]])
	o = np.array(PLAZA)
	dr.polygon([px(o + c * 0.9), px(o + c * 1.04 + n * 0.1), px(o + c * 1.18), px(o + c * 1.04 - n * 0.1)],
		fill=tuple(rgb(["c8412c", "2f6fa0"][k % 2]).astype(int)) + (255,))
disc(0.82, "d99a55")

# Fleurs et trèfles semés dans l'herbe.
free = (inside > 0.9) & (path > 0.3) & (g < 0.93)
cand = np.argwhere(free)
for i, j in cand[rng.integers(0, len(cand), 900)]:
	c = rgb(rng.choice(["4d9a36", "c4ee74", "69b43f"])).astype(int)
	h = int(rng.integers(5, 12))
	for t in (-3, 0, 3):
		dr.line([(j, i), (j + t, i - h)], fill=tuple(c) + (200,), width=2)
for i, j in cand[rng.integers(0, len(cand), 190)]:
	c = rgb(rng.choice(["ffffff", "ffd23a", "ff7fb0", "ff6a4a"])).astype(int)
	r = float(rng.uniform(2.2, 3.6))
	for t in np.arange(5) * 2 * np.pi / 5:
		u, v = j + np.cos(t) * r * 1.2, i + np.sin(t) * r * 1.2
		dr.ellipse([u - r, v - r, u + r, v + r], fill=tuple(c) + (255,))
	dr.ellipse([j - r * 0.7, i - r * 0.7, j + r * 0.7, i + r * 0.7], fill=(255, 190, 40, 255))

# Ombres de contact peintes : arbre, place.
arr = np.asarray(im, float)
ao = np.exp(-((x / 2.2) ** 2 + ((y - 6.2) / 1.5) ** 2)) * 0.45
arr = over(arr, rgb("2f5a2a"), ao)
Image.fromarray(np.clip(arr, 0, 255).astype("uint8")).filter(ImageFilter.UnsharpMask(1.2, 60, 2)).save(
	os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures", "village_ground.png"))
print("sol", W, H)
