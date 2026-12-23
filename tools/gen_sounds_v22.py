"""Sons V2-2 (Fièvre, fruits magiques, Rush, village) : kora, balafon et sabar
de synthèse, mêmes briques que gen_sounds.py. Graine fixe : reproductible.

Usage : python tools/gen_sounds_v22.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_sounds as g  # noqa: E402

g.rng.seed(2222)


def save(name, buf, peak=0.85, out=0.03):
    g.write(os.path.join(g.SFX_DIR, name + ".wav"), g.fade(g.normalize(buf, peak), 0.002, out))


def fever_start():
    """Roulement de sabar qui accélère, puis envolée de kora."""
    b = []
    t = 0.0
    for k in range(9):
        g.mix_into(b, g.drum(150 + 14 * k), t, 0.45 + 0.06 * k)
        t += 0.085 - 0.006 * k
    for k, s in enumerate([0, 4, 7, 12, 16, 19, 24]):
        g.mix_into(b, g.pluck(g.hz(s + 5), 0.9), t + k * 0.05, 0.75)
    g.mix_into(b, g.drum(90), t, 1.3)
    for s in (5, 9, 12, 17):
        g.mix_into(b, g.balafon(g.hz(s), 0.8), t + 0.36, 0.5)
    save("fever_start", b)


def fever_end():
    b = []
    for k, s in enumerate([17, 12, 9, 5]):
        g.mix_into(b, g.pluck(g.hz(s), 0.7), k * 0.09, 0.7)
    g.mix_into(b, g.drum(100), 0.36, 0.8)
    save("fever_end", b, 0.6)


def gold():
    b = []
    for k, s in enumerate([24, 28, 31, 36]):
        g.mix_into(b, g.tone(g.hz(s), 0.5, 0.12), k * 0.045, 0.5)
        g.mix_into(b, g.pluck(g.hz(s), 0.5), k * 0.045, 0.5)
    save("gold", b, 0.7)


def special():
    """Fruit magique gagné : arpège montant scintillant."""
    b = []
    for k, s in enumerate([12, 16, 19, 24, 28]):
        g.mix_into(b, g.pluck(g.hz(s), 0.6), k * 0.06, 0.8)
    g.mix_into(b, g.tone(g.hz(36), 0.6, 0.2), 0.3, 0.25)
    save("special", b, 0.75)


def explosion():
    b = []
    g.mix_into(b, g.noise(0.7, 0.16, 0.25), 0.0, 1.1)
    g.mix_into(b, g.tone(120, 0.7, 0.2, 38), 0.0, 1.3)
    g.mix_into(b, g.drum(70), 0.0, 1.0)
    g.mix_into(b, g.noise(0.4, 0.09, 0.7), 0.05, 0.4)
    save("explosion", b, 0.9, 0.08)


def build():
    """Trois coups de marteau, puis accord de balafon."""
    b = []
    for k in range(3):
        g.mix_into(b, g.noise(0.07, 0.015, 0.7), k * 0.12, 0.8)
        g.mix_into(b, g.tone(520 - 40 * k, 0.12, 0.03, 260), k * 0.12, 0.7)
    for k, s in enumerate([0, 7, 12, 16]):
        g.mix_into(b, g.balafon(g.hz(s + 3), 0.9), 0.4 + 0.03 * k, 0.7)
    g.mix_into(b, g.drum(110), 0.4, 0.9)
    save("build", b)


def milestone():
    """Palier du village : fanfare kora + sabar."""
    b = []
    for k, (s, t) in enumerate([(5, 0.0), (9, 0.14), (12, 0.28), (17, 0.42), (12, 0.6), (17, 0.72), (21, 0.86), (24, 1.02)]):
        g.mix_into(b, g.pluck(g.hz(s), 1.0), t, 0.8)
        g.mix_into(b, g.balafon(g.hz(s), 0.6), t, 0.4)
        g.mix_into(b, g.drum(150 if k % 2 else 105), t, 0.55)
    for s in (5, 9, 12, 17, 24):
        g.mix_into(b, g.pluck(g.hz(s), 1.4), 1.2, 0.55)
    g.mix_into(b, g.drum(85), 1.2, 1.2)
    save("milestone", b, 0.88, 0.2)


def time_bonus():
    b = []
    g.mix_into(b, g.tone(g.hz(19), 0.12, 0.05), 0.0, 0.7)
    g.mix_into(b, g.tone(g.hz(24), 0.18, 0.07), 0.06, 0.8)
    save("time_bonus", b, 0.5)


def tick():
    b = []
    g.mix_into(b, g.tone(1500, 0.06, 0.012, 900), 0.0, 1.0)
    g.mix_into(b, g.noise(0.03, 0.006, 0.8), 0.0, 0.4)
    save("tick", b, 0.55, 0.01)


if __name__ == "__main__":
    for fn in (fever_start, fever_end, gold, special, explosion, build, milestone, time_bonus, tick):
        fn()
