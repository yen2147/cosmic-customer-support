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

# ------------------------------------------------------------------ characters

def player():
    c = Canvas(44, 60)
    # legs + shoes
    c.fill(R(14, 46, 20, 54), "D"); c.fill(R(23, 46, 29, 54), "D")
    c.fill(RR(11, 54, 20, 57, 1), "e"); c.fill(RR(23, 54, 32, 57, 1), "e")
    c.flat(R(13, 54, 16, 54), "E"); c.flat(R(25, 54, 28, 54), "E")
    # torso (white shirt)
    c.fill(RR(11, 29, 32, 47, 3), "w")
    c.fill(R(12, 44, 31, 47), "D", light=False)                      # trousers top
    c.flat(R(12, 44, 31, 44), "k")                                    # belt
    c.put(21, 44, "y"); c.put(22, 44, "y")
    # arms
    c.fill(RR(7, 30, 12, 43, 2), "w"); c.fill(E(9.5, 45, 2.6, 2.4), "s")
    c.fill(RR(31, 30, 36, 40, 2), "w"); c.fill(E(33.5, 41, 2.6, 2.4), "s")
    # mug in right hand
    c.fill(RR(33, 36, 39, 43, 1), "r"); c.flat(R(40, 38, 40, 41), "R"); c.put(41, 39, "R"); c.put(41, 40, "R")
    c.flat(R(34, 37, 38, 37), "U")
    c.put(35, 33, "l"); c.put(36, 32, "l"); c.put(37, 33, "l"); c.put(36, 34, "l")
    # collar + tie
    c.fill(P([(16, 29), (21, 29), (19, 33)]), "x", dark=False)
    c.fill(P([(23, 29), (28, 29), (25, 33)]), "x", dark=False)
    c.fill(R(21, 30, 22, 31), "B")
    c.fill(P([(20.5, 32), (23.5, 32), (24, 40), (22, 42), (20, 40)]), "b")
    # lanyard + blank badge (the employee has no name...)
    c.line(17, 31, 25, 37, "c"); c.line(27, 31, 27, 36, "c")
    c.fill(RR(24, 37, 30, 43, 1), "W", dark=True)
    c.flat(R(25, 38, 29, 38), "b")
    c.put(27, 40, "G"); c.put(27, 42, "G"); c.put(26, 40, "G"); c.put(28, 41, "G")
    # neck
    c.fill(R(19, 26, 24, 29), "S", light=False)
    # head
    c.fill(E(22, 16, 12.5, 12), "h")                                   # hair back
    c.fill(E(10, 18.5, 1.6, 2.2), "s"); c.fill(E(34, 18.5, 1.6, 2.2), "s")  # ears
    c.fill(E(22, 18, 11, 10.5), "s")                                   # face
    c.fill(E(22, 9.5, 12.5, 7), "h")                                   # hair cap
    for x0, w in ((11, 4), (16, 4), (22, 5), (28, 4)):                 # fringe
        c.fill(P([(x0, 12), (x0 + w, 12), (x0 + w * 0.6, 15.5)]), "h", light=False)
    c.flat(R(15, 6, 19, 6), "i"); c.flat(R(14, 7, 16, 7), "i")          # hair shine
    # face
    c.flat(R(14, 16, 17, 16), "h"); c.flat(R(26, 16, 29, 16), "h")      # brows
    c.eye(15, 18, 2, 3); c.eye(27, 18, 2, 3)
    c.flat(R(12, 22, 14, 22), "F"); c.flat(R(29, 22, 31, 22), "F")      # blush
    c.put(21, 24, "R"); c.put(22, 25, "R"); c.put(23, 24, "R")          # smile
    return c


def xiaoyin():
    c = Canvas(40, 36)
    c.fill(RR(13, 1, 26, 9, 1), "W")                                    # paper sticking out
    c.flat(R(15, 3, 24, 3), "V"); c.flat(R(15, 5, 22, 5), "V")
    c.fill(RR(3, 7, 36, 28, 5), "w")                                   # body
    c.fill(RR(5, 20, 34, 26, 2), "g")                                  # tray band
    c.flat(R(8, 22, 31, 23), "D")                                      # output slot
    c.fill(R(12, 23, 27, 30), "W")                                     # printed page
    c.flat(R(14, 26, 25, 26), "V"); c.flat(R(14, 28, 22, 28), "V")
    c.fill(E(10, 13.5, 3.2, 3.6), "e", light=False, dark=False)       # big eyes
    c.fill(E(29, 13.5, 3.2, 3.6), "e", light=False, dark=False)
    c.flat(R(8, 11, 9, 12), "x"); c.flat(R(27, 11, 28, 12), "x"); c.put(11, 15, "x"); c.put(30, 15, "x")
    c.flat(R(5, 17, 7, 17), "F"); c.flat(R(32, 17, 34, 17), "F")
    c.put(18, 16, "R"); c.put(19, 17, "R"); c.put(20, 17, "R"); c.put(21, 16, "R")  # :3 mouth
    c.fill(E(31.5, 9.5, 1.5, 1.5), "n", light=False)                   # power led
    c.fill(R(6, 29, 9, 31), "d"); c.fill(R(30, 29, 33, 31), "d")        # feet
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


def wang():
    c = Canvas(44, 60)
    c.fill(R(14, 47, 20, 55), "D"); c.fill(R(23, 47, 29, 55), "D")
    c.fill(RR(11, 55, 20, 58, 1), "e"); c.fill(RR(23, 55, 32, 58, 1), "e")
    c.fill(RR(9, 29, 34, 48, 4), "b")                                  # suit (wide)
    c.fill(P([(17, 29), (26, 29), (21.5, 38)]), "w", dark=False)
    c.fill(P([(20.5, 31), (22.5, 31), (23.5, 40), (21.5, 42), (19.5, 40)]), "r")
    c.fill(P([(12, 30), (17, 30), (21, 40), (15, 35)]), "B", light=False)
    c.fill(P([(31, 30), (26, 30), (22, 40), (28, 35)]), "B", light=False)
    c.put(15, 41, "y"); c.put(15, 44, "y")
    c.fill(RR(5, 31, 11, 45, 2), "b"); c.fill(E(8, 46.5, 2.6, 2.4), "s")
    # clipboard
    c.fill(RR(30, 33, 40, 46, 1), "u"); c.fill(R(31, 35, 39, 45), "W", light=False)
    c.flat(R(33, 32, 37, 34), "G")
    for y in (37, 39, 41, 43):
        c.flat(R(32, y, 38 - (y % 3), y), "G")
    c.put(32, 37, "n"); c.put(32, 39, "r")
    c.fill(E(30.5, 44, 2.6, 2.4), "s")
    c.fill(R(19, 26, 24, 29), "S", light=False)
    c.fill(E(8.5, 17, 2, 2.6), "s"); c.fill(E(35.5, 17, 2, 2.6), "s")
    c.fill(E(22, 17, 12, 11.5), "s")                                   # bald head
    c.fill(P([(9, 20), (10, 12), (14, 10), (13, 19)]), "G", light=False)  # side hair
    c.fill(P([(35, 20), (34, 12), (30, 10), (31, 19)]), "G", light=False)
    c.flat(R(17, 7, 21, 7), "a"); c.flat(R(16, 8, 18, 8), "a")          # scalp shine
    # glasses
    for cx in (16, 28):
        for (x, y) in RR(cx - 4, 15, cx + 3, 20, 1) - RR(cx - 3, 16, cx + 2, 19, 0):
            c.put(x, y, "e")
        c.flat(R(cx - 3, 16, cx + 2, 19), "l")
        c.flat(R(cx - 1, 17, cx, 18), "e")
    c.flat(R(20, 16, 23, 16), "e")
    c.flat(R(12, 13, 18, 13), "G"); c.flat(R(25, 13, 31, 13), "G")      # stern brows
    c.flat(R(18, 23, 25, 24), "G")                                      # moustache
    c.flat(R(19, 26, 24, 26), "R")
    return c


def printer_enemy():
    c = Canvas(52, 46)
    for i, (x, y) in enumerate(((4, 2), (40, 0), (46, 10), (1, 14))):   # flying pages
        c.fill(R(x, y, x + 4, y + 5), "W", dark=True)
        c.flat(R(x + 1, y + 2, x + 3, y + 2), "V")
    c.fill(RR(12, 0, 39, 9, 1), "W"); c.flat(R(15, 3, 34, 3), "V"); c.flat(R(15, 6, 30, 6), "V")
    c.fill(RR(3, 7, 48, 36, 5), "g")                                   # body
    c.fill(RR(5, 8, 46, 20, 3), "w")                                   # lid
    # angry eyes
    c.fill(P([(11, 12), (21, 15), (21, 19), (11, 19)]), "e", light=False, dark=False)
    c.fill(P([(40, 12), (30, 15), (30, 19), (40, 19)]), "e", light=False, dark=False)
    c.flat(R(15, 16, 17, 18), "r"); c.flat(R(34, 16, 36, 18), "r"); c.put(15, 16, "q"); c.put(34, 16, "q")
    c.line(9, 9, 22, 13, "R"); c.line(42, 9, 29, 13, "R")
    # mouth: paper slot with teeth
    c.fill(RR(8, 23, 43, 33, 2), "D", light=False)
    for x in range(10, 42, 4):
        c.fill(P([(x, 23), (x + 3, 23), (x + 1.5, 27)]), "W", dark=False)
        c.fill(P([(x + 2, 33), (x + 5, 33), (x + 3.5, 29)]), "W", dark=False)
    c.flat(R(16, 28, 35, 29), "r")                                     # tongue (red paper jam)
    c.fill(E(44, 11, 1.6, 1.6), "r", light=False)                       # error led
    c.fill(R(6, 36, 11, 41), "d"); c.fill(R(40, 36, 45, 41), "d")
    c.flat(R(14, 37, 37, 38), "G")
    return c


def late_notice():
    c = Canvas(52, 40)
    # wings
    for side in (0, 1):
        pts = [(13, 18), (2, 6), (1, 12), (4, 18), (1, 22), (6, 26), (13, 26)]
        if side:
            pts = [(51 - x, y) for x, y in pts]
        c.fill(P(pts), "y")
        for k in range(3):
            x = 4 + k * 3 if not side else 47 - k * 3
            c.line(x, 10 + k * 3, x + (5 if not side else -5), 16 + k * 2, "Y")
    c.fill(RR(10, 8, 41, 35, 2), "v")                                  # envelope
    c.fill(P([(10, 9), (41, 9), (25.5, 24)]), "V", light=False)          # flap
    c.line(10, 9, 25, 23, "Z"); c.line(41, 9, 26, 23, "Z")
    c.fill(E(25.5, 22.5, 4.5, 4.2), "r")                                # wax seal
    c.flat(R(24, 21, 27, 21), "R"); c.flat(R(25, 23, 26, 24), "R")
    # angry face on envelope body
    c.eye(16, 26, 3, 3); c.eye(33, 26, 3, 3)
    c.line(14, 24, 19, 25, "e"); c.line(37, 24, 32, 25, "e")
    c.flat(R(21, 31, 30, 32), "e"); c.flat(R(22, 31, 29, 31), "r")
    c.put(13, 32, "F"); c.put(14, 32, "F"); c.put(37, 32, "F"); c.put(38, 32, "F")
    # stamp
    c.fill(R(34, 11, 39, 16), "b", dark=False); c.flat(R(35, 12, 38, 15), "l")
    return c


def monday_clone():
    c = Canvas(36, 42)
    c.fill(RR(4, 4, 31, 36, 2), "w")                                   # page
    c.fill(R(4, 4, 31, 12), "r")                                       # header
    for x in (9, 17, 25):                                              # rings
        c.fill(RR(x, 1, x + 2, 6, 1), "G")
    # "MON"
    m = [(7, 7), (7, 10), (8, 8), (9, 9), (10, 8), (11, 7), (11, 10), (7, 8), (7, 9), (11, 8), (11, 9)]
    for (x, y) in m: c.put(x, y, "W")
    for (x, y) in R(14, 7, 17, 10) - R(15, 8, 16, 9): c.put(x, y, "W")
    for (x, y) in [(20, 7), (20, 8), (20, 9), (20, 10), (21, 8), (22, 9), (23, 7), (23, 8), (23, 9), (23, 10)]: c.put(x, y, "W")
    # grumpy face
    c.line(9, 16, 14, 18, "e"); c.line(26, 16, 21, 18, "e")
    c.eye(10, 19, 3, 3); c.eye(22, 19, 3, 3)
    c.fill(E(17.5, 28, 5, 2.6), "e", light=False, dark=False)
    c.flat(R(14, 29, 21, 29), "R")
    c.put(8, 25, "F"); c.put(9, 25, "F"); c.put(26, 25, "F"); c.put(27, 25, "F")
    c.flat(R(6, 33, 29, 33), "L")                                      # page lines
    c.fill(R(9, 36, 11, 40), "d"); c.fill(R(24, 36, 26, 40), "d")
    c.fill(RR(7, 39, 12, 41, 1), "e"); c.fill(RR(23, 39, 28, 41, 1), "e")
    c.fill(RR(0, 18, 4, 26, 1), "w"); c.fill(RR(31, 18, 35, 26, 1), "w")  # stubby arms
    return c


def intern():
    c = Canvas(40, 54)
    c.fill(R(13, 42, 18, 49), "B"); c.fill(R(21, 42, 26, 49), "B")
    c.fill(RR(10, 49, 18, 52, 1), "r"); c.fill(RR(21, 49, 29, 52, 1), "r")  # sneakers
    c.flat(R(10, 52, 18, 52), "W"); c.flat(R(21, 52, 29, 52), "W")
    c.fill(RR(8, 27, 31, 44, 4), "y")                                  # oversized hoodie
    c.fill(R(18, 27, 21, 29), "S", light=False)
    c.line(17, 28, 20, 38, "c"); c.line(22, 28, 20, 38, "c")
    c.fill(RR(17, 37, 23, 43, 1), "W"); c.flat(R(18, 38, 22, 38), "n")
    c.fill(RR(4, 28, 10, 42, 2), "y"); c.fill(RR(29, 28, 35, 42, 2), "y")
    c.fill(E(7, 43, 2.4, 2.2), "s"); c.fill(E(32, 43, 2.4, 2.2), "s")
    # papers stack in arms
    c.fill(R(25, 34, 36, 40), "W", dark=True); c.flat(R(26, 36, 35, 36), "V"); c.flat(R(26, 38, 33, 38), "V")
    c.fill(E(20, 15, 12.5, 12), "u")                                    # messy hair
    for x0 in (8, 14, 21, 27):
        c.fill(P([(x0, 6), (x0 + 5, 6), (x0 + 3, 1)]), "u", light=False)
    c.fill(E(20, 18, 10, 9), "s")
    c.fill(E(20, 10, 11, 5), "u")
    c.flat(R(12, 7, 15, 7), "t")
    # big round glasses + big eyes (looks younger)
    for cx in (15, 25):
        for (x, y) in E(cx, 18, 4.2, 4.2) - E(cx, 18, 3.2, 3.2):
            c.put(x, y, "e")
        c.eye(cx - 1, 17, 2, 3)
    c.put(20, 17, "e")
    c.flat(R(10, 23, 11, 23), "F"); c.flat(R(28, 23, 29, 23), "F")
    c.flat(R(19, 24, 21, 24), "R"); c.put(20, 25, "R")
    c.fill(E(30, 7, 3, 3), "c", light=False)                            # sweat drop
    return c


def yesterday():
    c = Canvas(42, 50)
    body = E(21, 18, 15, 15) | R(6, 18, 36, 38)
    tail = set()
    for x in range(6, 37):
        h = 38 + int(3 * math.sin((x - 6) / 30 * math.pi * 3))
        for y in range(38, h + 1):
            tail.add((x, y))
    c.fill(body | tail, "z")
    c.fill(E(21, 16, 9.5, 9.5), "v")                                    # clock face
    for a in range(12):
        ang = a / 12 * math.tau
        c.put(21 + 8 * math.sin(ang), 16 - 8 * math.cos(ang), "Z")
    c.line(21, 16, 21, 10, "e"); c.line(21, 16, 25, 18, "e")            # hands (running backwards)
    c.put(21, 16, "r")
    # sad face below clock
    c.eye(14, 28, 2, 3, "E"); c.eye(26, 28, 2, 3, "E")
    c.line(13, 26, 16, 27, "Z"); c.line(29, 26, 26, 27, "Z")
    c.flat(R(19, 33, 23, 33), "E"); c.put(18, 34, "E"); c.put(24, 34, "E")
    c.put(14, 31, "l"); c.put(14, 32, "l")                              # tear
    # ghost arms + fading calendar page
    c.fill(P([(6, 22), (0, 30), (2, 32), (7, 27)]), "z")
    c.fill(P([(36, 22), (42, 26), (40, 29), (35, 27)]), "z")
    c.fill(R(34, 23, 41, 31), "v", dark=False); c.flat(R(34, 23, 41, 24), "Q")
    c.put(37, 27, "Z"); c.put(38, 27, "Z"); c.put(37, 29, "Z")
    return c


def shredder():
    c = Canvas(46, 48)
    c.fill(RR(3, 4, 42, 22, 3), "d")                                   # top unit
    c.fill(RR(5, 5, 40, 11, 2), "G")
    c.fill(R(9, 2, 15, 6), "W"); c.fill(R(30, 2, 36, 6), "W")          # papers being eaten
    c.fill(P([(9, 13), (19, 15), (19, 19), (9, 19)]), "e", light=False, dark=False)
    c.fill(P([(36, 13), (26, 15), (26, 19), (36, 19)]), "e", light=False, dark=False)
    c.flat(R(13, 16, 15, 18), "y"); c.flat(R(30, 16, 32, 18), "y")
    c.line(8, 11, 20, 14, "r"); c.line(37, 11, 25, 14, "r")
    c.fill(R(6, 21, 39, 25), "D", light=False)                          # blade mouth
    for x in range(7, 39, 3):
        c.fill(P([(x, 21), (x + 2, 21), (x + 1, 24)]), "L", dark=False)
    c.fill(RR(4, 25, 41, 42, 2), "g")                                  # bin
    c.flat(R(8, 30, 37, 30), "G"); c.flat(R(8, 35, 37, 35), "G")
    for x in range(9, 37, 4):                                          # shreds falling
        c.flat(R(x, 25, x, 29 + (x % 3)), "W")
    c.fill(R(6, 42, 10, 45), "e"); c.fill(R(35, 42, 39, 45), "e")
    return c


def courier():
    c = Canvas(48, 58)
    c.fill(R(15, 45, 21, 53), "P"); c.fill(R(25, 45, 31, 53), "P")
    c.fill(RR(12, 53, 21, 56, 1), "e"); c.fill(RR(25, 53, 34, 56, 1), "e")
    c.fill(RR(11, 28, 35, 46, 4), "p")                                 # uniform
    c.flat(R(12, 36, 34, 37), "y")                                     # sash stripe
    c.fill(RR(6, 29, 12, 43, 2), "p"); c.fill(E(9, 44, 2.6, 2.4), "s")
    # glowing parcel from next week
    c.fill(RR(30, 30, 45, 44, 1), "u"); c.flat(R(37, 30, 38, 44), "y"); c.flat(R(30, 36, 45, 37), "y")
    c.fill(R(32, 32, 35, 34), "c", dark=False)
    for (x, y) in ((29, 28), (46, 29), (44, 46), (31, 46)): c.put(x, y, "m")
    c.fill(R(20, 24, 26, 28), "S", light=False)
    # helmet with wings + visor
    c.fill(E(23, 14, 12, 11.5), "p")
    c.fill(E(23, 21, 8, 4.5), "s")                                      # chin
    c.flat(R(21, 23, 25, 23), "R")
    c.fill(RR(12, 12, 34, 19, 3), "C")                                  # visor
    c.fill(RR(13, 13, 33, 18, 3), "c", dark=False)
    c.flat(R(15, 14, 19, 14), "x"); c.flat(R(15, 15, 16, 15), "x")
    c.eye(17, 15, 3, 2, "e", "e"); c.eye(27, 15, 3, 2, "e", "e")          # eyes through visor
    c.fill(P([(11, 9), (1, 4), (3, 9), (0, 12), (11, 14)]), "W")         # wings
    c.fill(P([(35, 9), (45, 4), (43, 9), (46, 12), (35, 14)]), "W")
    c.flat(R(21, 3, 25, 4), "y"); c.put(23, 2, "y")                      # clock badge
    return c


def eternal_monday():
    c = Canvas(76, 62)
    # horns
    c.fill(P([(12, 18), (2, 2), (6, 1), (18, 13)]), "y")
    c.fill(P([(64, 18), (74, 2), (70, 1), (58, 13)]), "y")
    # giant calendar body
    c.fill(RR(8, 10, 67, 54, 4), "w")
    c.fill(R(8, 10, 67, 22), "r")
    for x in range(14, 66, 9):                                          # rings
        c.fill(RR(x, 6, x + 3, 13, 1), "G")
    # big "MON" in header (3x scale glyphs)
    def glyph(rows, ox, oy):
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch == "#":
                    c.flat(R(ox + i * 2, oy + j * 2, ox + i * 2 + 1, oy + j * 2 + 1), "W")
    glyph(["#...#", "##.##", "#.#.#", "#...#", "#...#"], 19, 12)
    glyph(["####", "#..#", "#..#", "#..#", "####"], 32, 12)
    glyph(["#..#", "##.#", "#.##", "#..#", "#..#"], 43, 12)
    # furious eyes
    c.fill(P([(16, 25), (31, 29), (31, 35), (16, 35)]), "e", light=False, dark=False)
    c.fill(P([(60, 25), (45, 29), (45, 35), (60, 35)]), "e", light=False, dark=False)
    c.fill(E(24, 31.5, 3, 3), "r", light=False); c.fill(E(52, 31.5, 3, 3), "r", light=False)
    c.flat(R(23, 30, 24, 31), "y"); c.flat(R(51, 30, 52, 31), "y")
    c.line(13, 23, 32, 28, "R"); c.line(63, 23, 44, 28, "R")
    # roaring mouth with teeth
    c.fill(RR(20, 39, 56, 51, 4), "X", light=False)
    c.fill(RR(28, 46, 48, 51, 3), "r", light=False)                     # tongue
    for x in range(22, 55, 4):
        c.fill(P([(x, 39), (x + 3, 39), (x + 1.5, 43)]), "W", dark=False)
    for x in range(24, 53, 4):
        c.fill(P([(x, 51), (x + 3, 51), (x + 1.5, 48)]), "W", dark=False)
    # calendar grid on the cheeks
    for (x0, x1) in ((10, 18), (58, 66)):
        for y in (38, 42, 46, 50):
            c.flat(R(x0, y, x1, y), "L")
        for x in range(x0, x1 + 1, 4):
            c.flat(R(x, 37, x, 51), "L")
    c.put(14, 44, "r"); c.put(15, 44, "r"); c.put(14, 45, "r"); c.put(15, 45, "r")
    # clock-hand arms
    c.fill(P([(8, 34), (0, 44), (2, 46), (9, 39)]), "d")
    c.fill(P([(67, 34), (76, 41), (74, 44), (66, 39)]), "d")
    c.fill(P([(0, 44), (-1, 50), (4, 46)]), "y"); c.fill(P([(76, 41), (76, 47), (72, 44)]), "y")
    # legs
    c.fill(RR(18, 54, 28, 60, 2), "D"); c.fill(RR(48, 54, 58, 60, 2), "D")
    return c


SPRITES = {
    "player": player, "xiaoyin": xiaoyin, "meow": meow, "wang": wang,
    "printer": printer_enemy, "late_notice": late_notice, "monday_clone": monday_clone,
    "intern": intern, "yesterday": yesterday, "shredder": shredder, "courier": courier,
    "eternal_monday": eternal_monday,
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
