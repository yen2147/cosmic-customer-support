#!/usr/bin/env python3
"""Draws the HD character sprites (2x density) from simple shapes + automatic top-left lighting,
and writes them as palette grids to src/art/sprites_hd.gd. All art is original to this project.
Usage: python3 tools/gen_sprites.py [preview_dir]   (preview needs ffmpeg)"""
import math, os, sys, subprocess

# palette: base game palette + HD shading tones. Keep in sync with PAL in pixel_art.gd.
PAL = {
    "w": "f4f1e8", "g": "b8b5c4", "G": "7d7a8c", "d": "4a4658", "D": "2e2a3a",
    "s": "f2c29b", "S": "c98d6b", "h": "2e2638", "H": "5a4a6e",
    "b": "3f6fd8", "B": "2a4596", "c": "5ee3ff", "C": "2a9fc0", "l": "a8d8ff",
    "r": "e8434f", "R": "a52a3a", "y": "ffd166", "Y": "e89b2e", "o": "ff8a3d",
    "p": "9b5de5", "P": "5b3a8c", "m": "ff5ef2", "n": "5bd16b", "N": "2f8a4a",
    "u": "a9734a", "U": "6b4428", "e": "141018", "v": "fff6d6", "V": "e6d6a8",
    "k": "1a1424", "t": "d9a066", "T": "8f5f3a", "z": "c8b8a0", "Z": "8a7a66",
    "q": "ffb3c7", "x": "ffffff",
    # HD extras
    "a": "ffe0c4", "i": "4d4166", "j": "7aa4ff", "K": "1f1a2b", "L": "e2dfee",
    "M": "b8329f", "O": "c4561e", "Q": "e07a98", "W": "fffdf3", "X": "6e1424",
    "F": "f59a9a", "E": "3a3350", "A": "ffb000", "I": "c9a8ff", "J": "1d3b80",
}
# light/dark partner for each base color (for automatic rim lighting)
LIGHT = {"w": "x", "s": "a", "h": "i", "b": "j", "r": "q", "v": "W", "g": "L", "G": "g", "d": "G",
         "D": "d", "p": "I", "P": "p", "y": "v", "u": "t", "U": "u", "z": "v", "c": "l", "e": "E",
         "k": "E", "n": "n", "B": "b", "R": "r", "Y": "y", "o": "y", "q": "x", "Z": "z", "t": "y", "E": "H",
         "J": "B", "m": "q", "M": "m"}
DARK = {"w": "g", "s": "S", "h": "K", "b": "B", "r": "R", "v": "V", "g": "G", "G": "d", "d": "D",
        "D": "K", "p": "P", "P": "K", "y": "Y", "u": "U", "U": "K", "z": "Z", "c": "C", "e": "e",
        "k": "k", "n": "N", "B": "J", "R": "X", "Y": "O", "o": "O", "q": "Q", "Z": "d", "t": "T", "E": "e",
        "J": "K", "m": "M", "M": "X", "x": "L"}


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [["." for _ in range(w)] for _ in range(h)]

    def put(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y][x] = c

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[y][x]
        return "."

    # ---- shapes return masks (set of (x,y)); fill() paints them with rim lighting
    @staticmethod
    def ell(cx, cy, rx, ry):
        m = set()
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                    m.add((x, y))
        return m

    @staticmethod
    def rect(x0, y0, x1, y1):
        return {(x, y) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)}

    @staticmethod
    def rrect(x0, y0, x1, y1, r):
        m = set()
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                dx = max(x0 + r - x, 0, x - (x1 - r))
                dy = max(y0 + r - y, 0, y - (y1 - r))
                if dx * dx + dy * dy <= r * r + 0.5:
                    m.add((x, y))
        return m

    @staticmethod
    def poly(pts):
        m = set()
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            yc = y + 0.5
            xs = []
            for i in range(len(pts)):
                (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % len(pts)]
                if (y1 <= yc < y2) or (y2 <= yc < y1):
                    xs.append(x1 + (yc - y1) * (x2 - x1) / (y2 - y1))
            xs.sort()
            for a, b in zip(xs[::2], xs[1::2]):
                for x in range(int(math.ceil(a - 0.5)), int(math.floor(b - 0.5)) + 1):
                    m.add((x, y))
        return m

    def fill(self, mask, c, light=True, dark=True, lc=None, dc=None):
        lc = lc or LIGHT.get(c, c)
        dc = dc or DARK.get(c, c)
        for (x, y) in mask:
            col = c
            if dark and ((x + 1, y) not in mask or (x, y + 1) not in mask):
                col = dc
            if light and ((x - 1, y) not in mask or (x, y - 1) not in mask):
                col = lc
            self.put(x, y, col)

    def ball(self, mask, c, lc=None, dc=None, spec=None):
        """Shade a mask as a rounded surface lit from the top-left: highlight, base, core shadow, rim."""
        if not mask:
            return
        lc = lc or LIGHT.get(c, c)
        dc = dc or DARK.get(c, c)
        ddc = DARK.get(dc, dc)
        xs = [p[0] for p in mask]; ys = [p[1] for p in mask]
        cx = (min(xs) + max(xs) + 1) / 2.0; cy = (min(ys) + max(ys) + 1) / 2.0
        rx = max(1.0, (max(xs) - min(xs) + 1) / 2.0); ry = max(1.0, (max(ys) - min(ys) + 1) / 2.0)
        for (x, y) in mask:
            nx = (x + 0.5 - cx) / rx; ny = (y + 0.5 - cy) / ry
            lit = -(nx * 0.55 + ny * 0.83)
            col = c
            if lit > 0.42:
                col = lc
            elif lit < -0.38:
                col = dc
            if (x + 1, y) not in mask or (x, y + 1) not in mask:
                col = ddc if lit < 0.2 else dc
            elif (x - 1, y) not in mask or (x, y - 1) not in mask:
                col = lc
            if spec and (nx + 0.42) ** 2 + (ny + 0.5) ** 2 < 0.035:
                col = spec
            self.put(x, y, col)

    def flat(self, mask, c):
        for (x, y) in mask:
            self.put(x, y, c)

    def line(self, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n):
            t = i / max(1, n - 1)
            self.put(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c)

    def eye(self, x, y, w=2, h=3, c="e", shine="x"):
        self.flat(self.rect(x, y, x + w - 1, y + h - 1), c)
        self.put(x, y, shine)

    def mirror_x(self):
        for row in self.px:
            row.reverse()

    def rows(self):
        # trim fully empty borders
        rows = ["".join(r) for r in self.px]
        while rows and set(rows[0]) == {"."}:
            rows.pop(0)
        while rows and set(rows[-1]) == {"."}:
            rows.pop()
        left = min((len(r) - len(r.lstrip(".")) for r in rows if r.strip(".")), default=0)
        right = min((len(r) - len(r.rstrip(".")) for r in rows if r.strip(".")), default=0)
        return [r[left:len(r) - right if right else None] for r in rows]


E = Canvas.ell; R = Canvas.rect; RR = Canvas.rrect; P = Canvas.poly

# ------------------------------------------------------------------ characters (v0.9 Dream Warden)
# Volume: ball() shades a mask as a lit 3D surface (light from the top-left), so every body part
# reads as rounded instead of flat.

def star(cx, cy, r1, r2, n=5, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = rot + i * math.pi / n
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return P(pts)


def player():
    """星羽 Wren: apprentice Dream Warden. Hooded starlight cloak, golden scarf, star blade."""
    c = Canvas(48, 60)
    # cloak back (flowing to the left, behind everything)
    c.ball(P([(14, 26), (34, 26), (40, 56), (30, 53), (22, 58), (12, 54), (4, 57)]), "B")
    for (x, y) in ((10, 50), (16, 44), (30, 48), (24, 52), (35, 52)):
        c.put(x, y, "v")
    # legs + boots
    c.ball(RR(17, 44, 22, 53, 2), "D"); c.ball(RR(25, 44, 30, 53, 2), "D")
    c.ball(RR(15, 51, 22, 56, 2), "U"); c.ball(RR(25, 51, 32, 56, 2), "U")
    # tunic
    c.ball(RR(14, 28, 33, 47, 5), "b")
    c.flat(R(15, 42, 32, 43), "U"); c.put(23, 42, "y"); c.put(24, 42, "y"); c.put(23, 43, "Y"); c.put(24, 43, "Y")
    c.flat(star(23.5, 35, 3.4, 1.5), "v")                              # star crest
    # arms
    c.ball(RR(9, 30, 15, 42, 3), "B"); c.ball(E(12, 43, 2.8, 2.6), "s")
    c.ball(RR(32, 30, 38, 40, 3), "B"); c.ball(E(35, 41, 2.8, 2.6), "s")
    # star blade in the right hand
    c.ball(P([(36, 41), (38, 39), (47, 10), (45, 9)]), "c")
    c.line(37, 39, 46, 10, "x")
    c.ball(RR(32, 40, 40, 42, 1), "y")
    c.flat(star(46, 8, 3, 1.3), "v")
    # golden scarf
    c.ball(RR(15, 25, 32, 30, 3), "y")
    c.ball(P([(16, 28), (21, 29), (12, 40), (8, 38)]), "Y")
    # hood + head
    c.ball(E(24, 16, 13.5, 13), "J")                                   # hood
    c.ball(E(24, 18.5, 10, 9.5), "s")                                  # face
    c.ball(E(24, 11, 10.5, 5.5), "c")                                  # hair (starlit blue)
    for x0, w in ((14, 4), (19, 4), (24, 5), (29, 4)):
        c.fill(P([(x0, 13), (x0 + w, 13), (x0 + w * 0.5, 17)]), "c", light=False)
    c.flat(R(17, 8, 21, 8), "l")
    c.flat(star(31, 9, 2.6, 1.1), "y")                                 # star hairclip
    c.eye(18, 18, 2, 3, "J"); c.eye(28, 18, 2, 3, "J")
    c.flat(R(15, 22, 17, 22), "F"); c.flat(R(31, 22, 33, 22), "F")
    c.put(23, 24, "R"); c.put(24, 24, "R")
    return c


def xiaoyin():
    """小燈 Lumi: lantern spirit. A round glass lantern with a little flame for a face."""
    c = Canvas(40, 40)
    c.line(14, 6, 20, 1, "G"); c.line(26, 6, 20, 1, "G")             # handle
    c.ball(RR(11, 5, 29, 9, 2), "d")                                   # cap
    c.ball(E(20, 21, 15, 13), "y", spec="W")                          # glowing glass
    for x in (11, 20, 29):                                             # frame ribs
        for y in range(9, 34):
            if (x, y) in E(20, 21, 15, 13):
                c.put(x, y, "Y" if x != 20 else "o")
    c.ball(E(20, 22, 8, 8), "v")                                       # inner glow
    c.flat(P([(20, 12), (24, 19), (16, 19)]), "o")                    # flame tip
    c.eye(16, 20, 2, 3, "e"); c.eye(23, 20, 2, 3, "e")
    c.flat(R(13, 24, 14, 24), "F"); c.flat(R(26, 24, 27, 24), "F")
    c.put(19, 25, "O"); c.put(20, 26, "O"); c.put(21, 25, "O")
    c.ball(RR(13, 33, 27, 37, 2), "d")                                 # base
    c.put(4, 10, "v"); c.put(36, 13, "v"); c.put(3, 30, "y"); c.put(37, 28, "y")
    return c


def wang():
    """守塔人老月 Keeper Old Moon: ancient lighthouse keeper with a crescent hat and lantern staff."""
    c = Canvas(48, 62)
    c.ball(RR(39, 14, 41, 60, 1), "u")                                 # staff
    c.ball(E(40, 11, 4.5, 5), "y", spec="W"); c.ball(RR(37, 5, 43, 7, 1), "d")
    c.ball(P([(14, 28), (34, 28), (38, 60), (10, 60)]), "P")           # robe
    c.flat(R(22, 30, 25, 60), "p")
    for y in (36, 44, 52):
        c.flat(star(23.5, y, 2.4, 1.0), "y")
    c.ball(RR(7, 31, 14, 46, 3), "P"); c.ball(E(10.5, 47, 2.8, 2.6), "s")
    c.ball(RR(33, 31, 40, 42, 3), "P"); c.ball(E(39, 42, 3, 2.8), "s")
    c.ball(E(24, 18, 9.5, 9), "s")                                     # face
    c.ball(P([(15, 21), (33, 21), (30, 37), (24, 42), (18, 37)]), "w") # beard
    c.flat(R(19, 18, 22, 18), "w"); c.flat(R(26, 18, 29, 18), "w")    # bushy brows
    c.flat(R(19, 20, 21, 20), "e"); c.flat(R(27, 20, 29, 20), "e")    # kind closed eyes
    c.ball(E(24, 23, 2, 1.8), "S")                                     # nose
    c.ball(P([(10, 12), (38, 12), (34, 8), (26, 0), (20, 2), (14, 8)]), "J")  # hat
    c.flat(R(10, 11, 38, 12), "B")
    for (x, y) in E(28, 5, 3.4, 3.4) - E(29.5, 4, 3.0, 3.0):          # crescent moon
        c.put(x, y, "y")
    return c


def monday_clone():
    """失眠羊 Sleepless Sheep: a fluffy wool cloud that cannot sleep."""
    c = Canvas(40, 42)
    c.ball(RR(9, 32, 13, 41, 2), "D"); c.ball(RR(27, 32, 31, 41, 2), "D")
    for (x, y, r) in ((10, 18, 8), (20, 13, 9), (30, 18, 8), (8, 27, 7), (20, 27, 11), (32, 27, 7), (20, 34, 8)):
        c.ball(E(x, y, r, r * 0.9), "w")
    c.ball(E(20, 24, 8, 8.5), "E")                                     # face
    c.ball(E(11, 18, 3, 4), "g"); c.ball(E(29, 18, 3, 4), "g")        # ears
    c.ball(P([(13, 15), (9, 9), (8, 14), (11, 18)]), "z"); c.ball(P([(27, 15), (31, 9), (32, 14), (29, 18)]), "z")
    c.flat(R(15, 22, 18, 23), "y"); c.flat(R(22, 22, 25, 23), "y")    # wide-awake eyes
    c.put(17, 22, "e"); c.put(23, 22, "e")
    c.flat(R(15, 25, 18, 25), "P"); c.flat(R(22, 25, 25, 25), "P")    # eye bags
    c.flat(R(18, 29, 22, 29), "q")
    for (x, y) in ((33, 4), (36, 2), (35, 7)):                         # floating "z"s
        c.put(x, y, "l")
    return c


def late_notice():
    """遲到鬧鐘 Late Alarm: an alarm clock sprinting on spindly legs, bells ringing."""
    c = Canvas(52, 44)
    c.ball(E(13, 7, 6, 5), "y"); c.ball(E(39, 7, 6, 5), "y")          # bells
    c.line(16, 10, 36, 10, "G"); c.ball(RR(24, 3, 28, 7, 1), "G")
    c.ball(E(26, 24, 17, 15.5), "r", spec="q")                         # body
    c.ball(E(26, 24, 13, 12), "W")                                     # face
    for i in range(12):
        a = i * math.pi / 6
        c.put(26 + math.cos(a) * 11, 24 + math.sin(a) * 10.2, "G")
    c.line(26, 24, 26, 15, "e"); c.line(26, 24, 33, 26, "e")
    c.ball(E(20, 21, 2.4, 3), "e"); c.ball(E(32, 21, 2.4, 3), "e")
    c.line(16, 16, 22, 18, "R"); c.line(36, 16, 30, 18, "R")
    c.ball(RR(21, 29, 31, 32, 1), "X")
    c.line(17, 38, 12, 43, "d"); c.line(35, 38, 41, 43, "d")
    c.ball(RR(8, 41, 14, 43, 1), "e"); c.ball(RR(39, 41, 45, 43, 1), "e")
    for (x0, y0) in ((3, 16), (1, 22), (46, 14), (49, 21)):            # ringing marks
        c.line(x0, y0, x0 + 2, y0 + 1, "v")
    return c


def intern():
    """煩惱泡泡 Worry Bubble: a cluster of shimmering bubbles that grows when ignored."""
    c = Canvas(44, 54)
    for (x, y, r, col) in ((14, 40, 8, "p"), (30, 42, 7, "m"), (22, 30, 12, "I"), (11, 22, 6, "q"), (33, 22, 7, "p"), (22, 12, 7, "I")):
        c.ball(E(x, y, r, r), col, spec="x")
    c.eye(17, 29, 2, 4, "P"); c.eye(26, 29, 2, 4, "P")
    c.line(15, 26, 19, 27, "P"); c.line(30, 26, 26, 27, "P")
    for i in range(6):                                                 # wobbly worried mouth
        c.put(19 + i, 36 + (i % 2), "P")
    c.ball(E(38, 6, 2.5, 2.5), "I", spec="x"); c.ball(E(5, 10, 2, 2), "q", spec="x")
    return c


def printer_enemy():
    """考卷魔像 Exam Golem: a hulking golem of stacked exam papers and textbooks."""
    c = Canvas(54, 48)
    c.ball(RR(7, 26, 15, 40, 3), "u"); c.ball(RR(39, 26, 47, 40, 3), "u")    # book arms
    c.ball(RR(4, 38, 16, 45, 2), "R"); c.ball(RR(38, 38, 50, 45, 2), "b")    # book fists
    c.ball(RR(14, 20, 40, 46, 3), "w")                                   # paper torso
    for y in range(24, 45, 4):
        c.flat(R(17, y, 37, y), "L")
    c.flat(R(20, 30, 23, 30), "r"); c.line(29, 33, 35, 39, "r"); c.line(35, 33, 29, 39, "r")   # red marks
    c.ball(E(27, 12, 13, 10), "V")                                       # head: crumpled paper
    c.ball(RR(16, 2, 38, 6, 1), "B")                                     # textbook cap
    c.ball(E(22, 12, 3, 2.6), "r"); c.ball(E(32, 12, 3, 2.6), "r")      # glowing eyes
    c.put(21, 11, "y"); c.put(31, 11, "y")
    c.ball(RR(21, 16, 33, 18, 1), "D")
    c.ball(RR(16, 44, 23, 47, 1), "D"); c.ball(RR(31, 44, 38, 47, 1), "D")
    return c


def yesterday():
    """昨日殘影 Yesterday's Echo: a translucent hooded shade with a stopped clock for a heart."""
    c = Canvas(42, 52)
    c.ball(P([(10, 14), (32, 14), (38, 46), (32, 42), (27, 50), (21, 44), (15, 50), (10, 42), (4, 46)]), "l")
    c.ball(E(21, 13, 11, 11), "l")
    c.ball(E(21, 15, 7.5, 7), "J")                                     # dark hood opening
    c.ball(E(18, 15, 1.6, 2), "c"); c.ball(E(24, 15, 1.6, 2), "c")    # glowing eyes
    c.ball(E(21, 31, 6, 6), "W")                                       # clock heart
    c.line(21, 31, 21, 27, "B"); c.line(21, 31, 24, 32, "B")
    for i in range(4):
        a = i * math.pi / 2
        c.put(21 + math.cos(a) * 4.6, 31 + math.sin(a) * 4.6, "G")
    c.ball(RR(4, 22, 10, 34, 3), "l"); c.ball(RR(32, 22, 38, 34, 3), "l")
    return c


def shredder():
    """鏽甲騎士 Rusted Knight: an old suit of armour animated by a forgotten nightmare."""
    c = Canvas(48, 50)
    c.ball(RR(15, 38, 22, 49, 2), "Z"); c.ball(RR(26, 38, 33, 49, 2), "Z")
    c.ball(RR(11, 20, 37, 41, 5), "z")                                  # breastplate
    c.flat(R(23, 22, 24, 40), "Z")
    for (x, y) in ((14, 25), (33, 30), (18, 36), (30, 37), (16, 31)):  # rust patches
        c.ball(E(x, y, 2.2, 1.7), "O")
    c.ball(E(9, 22, 6, 5), "z"); c.ball(E(39, 22, 6, 5), "z")          # pauldrons
    c.ball(RR(4, 25, 10, 38, 3), "Z"); c.ball(RR(38, 25, 44, 38, 3), "Z")
    c.ball(P([(42, 38), (46, 38), (45, 4), (43, 4)]), "L")             # rusty sword
    c.ball(RR(39, 36, 48, 38, 1), "u")
    c.ball(RR(14, 2, 34, 21, 7), "z")                                  # helmet
    c.flat(R(16, 10, 32, 12), "e")                                     # visor slit
    c.flat(R(19, 11, 21, 11), "c"); c.flat(R(27, 11, 29, 11), "c")
    c.ball(P([(23, 2), (25, 2), (27, -2), (21, -2)]), "r")
    c.ball(E(31, 17, 2, 1.5), "O")
    return c


def courier():
    """星座巨鯨 Constellation Whale: a great sky-whale whose spots form a constellation."""
    c = Canvas(64, 44)
    c.ball(P([(50, 20), (62, 8), (63, 14), (57, 22), (63, 30), (61, 34), (50, 26)]), "J")   # tail
    c.ball(E(28, 24, 26, 16), "B", spec="j")                            # body
    c.ball(P([(6, 28), (50, 28), (44, 38), (12, 38)]), "l")             # pale belly
    for y in range(31, 38, 3):
        c.line(10, y, 46, y, "j")
    c.ball(P([(24, 34), (34, 34), (30, 43), (22, 40)]), "J")           # fin
    pts = [(14, 14), (22, 10), (31, 13), (38, 9), (45, 16)]
    for a, b in zip(pts, pts[1:]):
        c.line(a[0], a[1], b[0], b[1], "j")
    for (x, y) in pts:
        c.flat(star(x, y, 2.2, 0.9), "v")
    c.ball(E(10, 22, 2.6, 2.8), "e"); c.put(9, 21, "x")
    c.line(4, 28, 10, 30, "J")
    c.ball(E(28, 3, 2, 2), "l"); c.ball(E(31, 0.5, 1.4, 1.4), "l")    # spout
    return c


def eternal_monday():
    """永夜之王 King of Endless Night: a towering cloaked monarch crowned with crescent moons."""
    c = Canvas(78, 64)
    # night cloak
    c.ball(P([(22, 18), (56, 18), (76, 62), (2, 62)]), "i", lc="H", dc="E")
    for (x, y) in ((10, 56), (18, 46), (30, 58), (48, 52), (60, 44), (66, 58), (40, 40), (24, 34), (56, 32)):
        c.flat(star(x, y, 1.6, 0.6), "v" if (x + y) % 3 else "I")
    # arms reaching out
    c.ball(P([(20, 26), (4, 40), (8, 44), (24, 34)]), "H", lc="I", dc="i")
    c.ball(P([(58, 26), (74, 40), (70, 44), (54, 34)]), "H", lc="I", dc="i")
    c.ball(E(5, 43, 4, 3.5), "P"); c.ball(E(73, 43, 4, 3.5), "P")
    # chest with a void moon
    c.ball(RR(24, 22, 54, 48, 6), "P")
    for (x, y) in E(39, 35, 7, 7) - E(42, 33, 6, 6):
        c.put(x, y, "I")
    # head
    c.ball(E(39, 16, 12, 11), "E")
    c.ball(P([(31, 15), (37, 17), (37, 19), (31, 19)]), "y"); c.ball(P([(47, 15), (41, 17), (41, 19), (47, 19)]), "y")
    c.put(34, 17, "x"); c.put(44, 17, "x")
    c.ball(RR(33, 22, 45, 24, 1), "e")
    # crown of crescent moons
    c.ball(RR(26, 4, 52, 8, 2), "Y")
    for cx in (28, 39, 50):
        for (x, y) in E(cx, 1, 4, 4) - E(cx + 1.6, -0.4, 3.6, 3.6):
            c.put(x, y, "y")
    c.ball(E(39, 6, 1.8, 1.8), "m")
    return c


def meow():
    c = Canvas(40, 50)
    c.fill(P([(31, 44), (37, 38), (38, 30), (36, 29), (35, 37), (30, 42)]), "h")  # tail
    c.fill(RR(9, 24, 31, 45, 6), "D")                                  # suit body
    c.fill(P([(16, 24), (24, 24), (20, 38)]), "w", dark=False)          # shirt
    c.fill(P([(19, 26), (21, 26), (22, 34), (20, 37), (18, 34)]), "r")  # red tie
    c.fill(P([(13, 25), (17, 25), (20, 38), (15, 31)]), "d", light=False)  # lapels
    c.fill(P([(27, 25), (23, 25), (20, 38), (25, 31)]), "d", light=False)
    c.fill(RR(10, 44, 16, 47, 2), "h"); c.fill(RR(24, 44, 30, 47, 2), "h")  # paws
    c.fill(RR(2, 34, 11, 43, 1), "u"); c.flat(R(5, 32, 8, 33), "U")     # briefcase
    c.flat(R(3, 38, 10, 38), "U"); c.put(6, 38, "y"); c.put(7, 38, "y")
    c.fill(E(20, 15, 12, 10.5), "h")                                    # head
    c.fill(P([(9, 12), (10, 1), (17, 7)]), "h"); c.fill(P([(31, 12), (30, 1), (23, 7)]), "h")  # ears
    c.flat(P([(11, 9), (11.5, 4), (15, 7.5)]), "Q"); c.flat(P([(29, 9), (28.5, 4), (25, 7.5)]), "Q")
    c.fill(E(14.5, 15, 3, 3.2), "y", light=False); c.fill(E(25.5, 15, 3, 3.2), "y", light=False)
    c.flat(R(14, 13, 15, 17), "e"); c.flat(R(25, 13, 26, 17), "e")       # slit pupils
    c.put(13, 13, "x"); c.put(24, 13, "x")
    c.put(20, 19, "q"); c.put(19, 21, "E"); c.put(20, 20, "E"); c.put(21, 21, "E")
    for y in (19, 21):                                                  # whiskers
        c.line(4, y, 10, y + (0 if y == 19 else 1), "G"); c.line(30, y + (0 if y == 19 else 1), 36, y, "G")
    # tiny monocle
    for (x, y) in E(25.5, 15, 4.3, 4.5) - E(25.5, 15, 3.4, 3.6):
        c.put(x, y, "y")
    c.line(29, 18, 30, 24, "y")
    return c



# ------------------------------------------------------------------ specialty icons (流派)

def t_blade():
    """流星劍士: a star blade with a meteor trail."""
    c = Canvas(28, 28)
    for i, col in enumerate(("o", "y", "v")):
        c.line(2 + i, 25 - i * 3, 9 + i, 19 - i * 3, col)
    c.ball(P([(6, 22), (9, 25), (25, 6), (22, 3)]), "c")
    c.line(8, 22, 23, 5, "x")
    c.ball(P([(4, 20), (11, 27), (13, 25), (6, 18)]), "y")
    c.ball(RR(2, 24, 6, 27, 1), "u")
    c.flat(star(24, 4, 3.5, 1.5), "v")
    return c


def t_lullaby():
    """搖籃歌者: a crescent moon cradling a music note."""
    c = Canvas(28, 28)
    moon = E(13, 14, 11, 11) - E(17, 11, 9.5, 9.5)
    c.ball(moon, "y")
    c.ball(E(15, 21, 3.4, 2.8), "I")
    c.ball(RR(17, 6, 18, 21, 0), "I")
    c.ball(P([(18, 6), (25, 9), (25, 12), (18, 9)]), "I")
    c.put(23, 20, "v"); c.put(6, 4, "v"); c.put(26, 24, "y")
    return c


def t_lucid():
    """清醒夢者: an open dream eye with a spiral iris."""
    c = Canvas(28, 28)
    c.ball(P([(1, 14), (8, 6), (20, 6), (27, 14), (20, 22), (8, 22)]), "W")
    c.ball(E(14, 14, 6.5, 6.5), "p")
    for i in range(40):
        a = i * 0.45
        r = 0.6 + i * 0.13
        c.put(14 + math.cos(a) * r, 14 + math.sin(a) * r, "m")
    c.ball(E(14, 14, 1.6, 1.6), "e")
    c.put(11, 11, "x")
    c.line(3, 4, 6, 7, "c"); c.line(25, 4, 22, 7, "c"); c.line(14, 1, 14, 4, "c")
    return c


def t_puppet():
    """星偶師: a little star puppet on strings."""
    c = Canvas(28, 28)
    c.ball(RR(4, 1, 24, 3, 1), "u")
    for x0, x1 in ((6, 8), (14, 14), (22, 20)):
        c.line(x0, 3, x1, 12, "L")
    c.ball(star(14, 17, 10, 4.5), "y")
    c.eye(11, 15, 1, 2, "e"); c.eye(16, 15, 1, 2, "e")
    c.put(13, 19, "R"); c.put(14, 19, "R")
    c.flat(R(9, 18, 10, 18), "F"); c.flat(R(18, 18, 19, 18), "F")
    return c


SPRITES = {
    "player": player, "xiaoyin": xiaoyin, "meow": meow, "wang": wang,
    "printer": printer_enemy, "late_notice": late_notice, "monday_clone": monday_clone,
    "intern": intern, "yesterday": yesterday, "shredder": shredder, "courier": courier,
    "eternal_monday": eternal_monday,
    "t_blade": t_blade, "t_lullaby": t_lullaby, "t_lucid": t_lucid, "t_puppet": t_puppet,
}


def main():
    out = {}
    for name, fn in SPRITES.items():
        out[name] = fn().rows()
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    lines = ["extends RefCounted",
             "## HD character sprites (2 texels per logical pixel). Generated by tools/gen_sprites.py — edit that, not this.",
             "", "const EXTRA_PAL := {"]
    base = set("wgGdDsShHbBcClrRyYopPmnNuUevVktTzZqx")
    for k, v in PAL.items():
        if k not in base:
            lines.append('\t"%s": "%s",' % (k, v))
    lines.append("}")
    lines.append("")
    lines.append("const SPRITES := {")
    for name, rows in out.items():
        lines.append('\t"%s": [' % name)
        for r in rows:
            lines.append('\t\t"%s",' % r)
        lines.append("\t],")
    lines.append("}")
    with open(os.path.join(root, "src", "art", "sprites_hd.gd"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", len(out), "sprites:", {k: (len(v[0]), len(v)) for k, v in out.items()})
    if len(sys.argv) > 1:
        preview(out, sys.argv[1])


def preview(out, d):
    os.makedirs(d, exist_ok=True)
    sc = 6
    names = list(out.keys())
    cellw = max(len(v[0]) for v in out.values()) + 4
    cellh = max(len(v) for v in out.values()) + 4
    cols = 4
    rows = (len(names) + cols - 1) // cols
    W, H = cellw * cols * sc, cellh * rows * sc
    img = bytearray([40, 34, 60] * (W * H))
    def hexrgb(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    for n, name in enumerate(names):
        grid = out[name]
        ox, oy = (n % cols) * cellw + 2, (n // cols) * cellh + 2
        h, w = len(grid), max(len(r) for r in grid)
        solid = {(x, y) for y in range(h) for x in range(len(grid[y])) if grid[y][x] != "."}
        outline = {(x + dx, y + dy) for (x, y) in solid for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))} - solid
        for (x, y) in list(solid) + list(outline):
            col = hexrgb("1a1424") if (x, y) in outline else hexrgb(PAL.get(grid[y][x], "ff00ff"))
            for yy in range(sc):
                for xx in range(sc):
                    px = ((oy + y) * sc + yy) * W + (ox + x) * sc + xx
                    if 0 <= px < W * H:
                        img[px * 3:px * 3 + 3] = bytes(col)
    ppm = os.path.join(d, "sprites.ppm")
    with open(ppm, "wb") as f:
        f.write(b"P6 %d %d 255\n" % (W, H)); f.write(img)
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", ppm, os.path.join(d, "sprites.png")])
    print("preview", os.path.join(d, "sprites.png"))


if __name__ == "__main__":
    main()
