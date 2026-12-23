"""Habillages de panier dérivés de assets/ui/hud/basket_frame.png (V2-3).

Indigo : le bois du bord devient indigo (motifs colorés gardés), le fond reste
un bois clair, à peine bleuté, pour la lisibilité des fruits.

  python tools/make_basket_skins.py
"""
import os

import numpy as np
from PIL import Image, ImageFilter

HUD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui", "hud")
src = Image.open(os.path.join(HUD, "basket_frame.png")).convert("RGBA")
a = np.asarray(src).astype(np.float32) / 255.0
rgb, alpha = a[..., :3], a[..., 3:]
hsv = np.asarray(src.convert("RGB").convert("HSV")).astype(np.float32) / 255.0
h, s = hsv[..., 0], hsv[..., 1]
lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)

# Bois du bord : brun (teinte orangée) assez sombre. Les triangles vifs du
# motif (saturés ET clairs, ou d'une autre teinte) sont laissés tels quels.
H, W = lum.shape
yy, xx = np.mgrid[0:H, 0:W]
# Fond : zone claire au centre, délimitée par la moulure sombre.
box = (xx > W * 0.075) & (xx < W * 0.925) & (yy > H * 0.05) & (yy < H * 0.955)
inner = box & (lum > 0.52)
brown = (h > 0.02) & (h < 0.115) & ~((s > 0.8) & (hsv[..., 2] > 0.75))
mask = Image.fromarray(((brown & ~inner) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
m = (np.asarray(mask).astype(np.float32) / 255.0)[..., None]

stops = np.array([[0.05, 0.06, 0.18], [0.16, 0.22, 0.55], [0.36, 0.47, 0.88], [0.72, 0.82, 1.0]], np.float32)
t = np.clip(lum * 1.25, 0, 1) * 3.0
i = np.clip(t.astype(int), 0, 2)
f = (t - i)[..., None]
indigo = stops[i] * (1 - f) + stops[i + 1] * f
out = rgb * (1 - m) + indigo * m
out = np.concatenate([out, alpha], -1)
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(os.path.join(HUD, "basket_frame_indigo.png"), optimize=True)
