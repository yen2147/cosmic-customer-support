#!/usr/bin/env python3
"""Generates the map of 眠城 Somnia (v0.9): a painted ground texture and the 3D city layout.

Outputs
  assets/art/somnia_ground.png   1024x1024 RGBA, covers the 2400x2400 map (transparent past the
                                 island's rounded edge, where the cloud sea shows through)
  src/data/city_layout.gd        buildings / trees / lamps placed on that ground

Layout: the Dream Lighthouse plaza in the middle, eight radial avenues, two ring roads, a
meandering moonlit canal circling the city, town quarters (paved, with houses and towers) and
dream parks (grass, flowers, trees). Everything is pure math on polar coordinates, so the game
and this tool agree exactly. Pure Python, no dependencies. All art is original.
Usage: python3 tools/gen_city.py"""
import math, os, random, struct, zlib

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
W = 2400.0
C = (1200.0, 1200.0)
TEX = 1024
K = TEX / W                      # texels per map unit
PLAZA_R = 300.0
RINGS = (620.0, 1000.0)
RING_HW = 26.0
AVE_HW = 36.0
ISLAND_CORNER = 340.0
EDGE = 56.0


def river_r(th):
    return 815.0 + 52.0 * math.sin(3.0 * th + 0.6) + 18.0 * math.sin(7.0 * th)


RIVER_HW = 40.0


def hsh(*a):
    h = 2166136261
    for v in a:
        h = ((h ^ (int(v) & 0xffffffff)) * 16777619) & 0xffffffff
    return h


def sector(x, y):
    dx, dy = x - C[0], y - C[1]
    r = math.hypot(dx, dy)
    th = math.atan2(dy, dx) % (2 * math.pi)
    ring = 0 if r < RINGS[0] else (1 if r < RINGS[1] else 2)
    ang = int(th / (math.pi / 4)) % 8
    return ring, ang


def sector_kind(ring, ang):
    if ring == 0:
        return "park" if ang in (1, 4, 6) else "town"
    if ring == 1:
        return "park" if ang in (0, 3, 5) else "town"
    return "park" if ang in (2, 7) else "town"


def island_d(x, y):
    """Signed distance inside the rounded-square island (positive = inside)."""
    cx = min(max(x, ISLAND_CORNER), W - ISLAND_CORNER)
    cy = min(max(y, ISLAND_CORNER), W - ISLAND_CORNER)
    if cx != x and cy != y:
        return ISLAND_CORNER - math.hypot(x - cx, y - cy)
    return min(x, y, W - x, W - y)


def classify(x, y):
    """What is on the ground here: void / edge / plaza / river / road / park / town."""
    d = island_d(x, y)
    if d < 0:
        return "void"
    if d < EDGE:
        return "edge"
    dx, dy = x - C[0], y - C[1]
    r = math.hypot(dx, dy)
    if r < PLAZA_R:
        return "plaza"
    th = math.atan2(dy, dx)
    a = (th % (math.pi / 4))
    a = min(a, math.pi / 4 - a)
    if r * math.sin(a) < AVE_HW:
        return "road"
    for R in RINGS:
        if abs(r - R) < RING_HW:
            return "road"
    if abs(r - river_r(th)) < RIVER_HW:
        return "river"
    return sector_kind(*sector(x, y))


def clear_of(x, y, margin):
    """True when (x, y) is in a block and `margin` away from roads / river / plaza / edge."""
    k = classify(x, y)
    if k not in ("park", "town"):
        return False
    for ox, oy in ((margin, 0), (-margin, 0), (0, margin), (0, -margin)):
        if classify(x + ox, y + oy) != k:
            return False
    return True


# ------------------------------------------------------------------ value noise

random.seed(77)
NG = 66
NOISE = [[random.random() for _ in range(NG)] for _ in range(NG)]


def noise(u, v, cell):
    x, y = u / cell, v / cell
    x0, y0 = int(x) % (NG - 1), int(y) % (NG - 1)
    fx, fy = x - int(x), y - int(y)
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    a = NOISE[y0][x0] + (NOISE[y0][x0 + 1] - NOISE[y0][x0]) * fx
    b = NOISE[y0 + 1][x0] + (NOISE[y0 + 1][x0 + 1] - NOISE[y0 + 1][x0]) * fx
    return a + (b - a) * fy


def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


GRASS_A = (34, 62, 78)
GRASS_B = (52, 92, 96)
PAVE = (66, 60, 98)
PAVE_L = (78, 72, 112)
ROAD = (86, 78, 124)
ROAD_EDGE = (120, 110, 160)
RIVER_A = (24, 44, 98)
RIVER_B = (40, 78, 150)
BANK = (106, 96, 120)
PLAZA = (96, 88, 140)
PLAZA_L = (122, 112, 170)
GOLD = (196, 160, 92)
CLIFF = (78, 70, 92)


def ground_color(x, y, kind):
    dx, dy = x - C[0], y - C[1]
    r = math.hypot(dx, dy)
    th = math.atan2(dy, dx)
    n = noise(x, y, 90.0)
    fine = (hsh(int(x / 6), int(y / 6)) % 9 - 4)
    if kind == "edge":
        d = island_d(x, y)
        if d < 14:
            col = mix(CLIFF, (110, 100, 128), noise(x, y, 20.0))
        else:
            col = mix(GRASS_A, GRASS_B, 0.6 + 0.4 * n)
    elif kind == "plaza":
        col = PLAZA
        if r < 220:
            # mosaic: concentric rings + 16 rays + a star rose
            if int(r / 38) % 2 == 0:
                col = mix(PLAZA, PLAZA_L, 0.45)
            a = (th % (math.pi / 8)); a = min(a, math.pi / 8 - a)
            if r * math.sin(a) < 4.0 and r > 60:
                col = PLAZA_L
            if abs(r - 205) < 6 or abs(r - 150) < 3:
                col = GOLD
        elif r > 262:
            # flower bed ring
            h = hsh(int(x / 9), int(y / 9))
            col = mix(GRASS_A, GRASS_B, n)
            if h % 5 == 0:
                col = ((236, 140, 180), (250, 214, 120), (190, 160, 250))[h % 3]
        else:
            if (int((r) / 14) + int((th + math.pi) * r / 14)) % 2 == 0:
                col = mix(PLAZA, PLAZA_L, 0.25)
    elif kind == "river":
        rr = river_r(th)
        dd = abs(r - rr)
        if dd > RIVER_HW - 7:
            col = BANK
        else:
            col = mix(RIVER_A, RIVER_B, 0.5 + 0.5 * math.sin(r * 0.12 + n * 6.0))
            if (hsh(int(x / 10), int(y / 4)) % 37) == 0:
                col = (150, 190, 255)          # moon glints
    elif kind == "road":
        col = ROAD
        # edges and dashed centre lines
        a = (th % (math.pi / 4)); a = min(a, math.pi / 4 - a)
        side = r * math.sin(a)
        on_ring = any(abs(r - R) < RING_HW for R in RINGS)
        if r > PLAZA_R and side < AVE_HW and not on_ring:
            if side > AVE_HW - 5:
                col = ROAD_EDGE
            elif side < 2.0 and int(r / 26) % 2 == 0:
                col = (170, 150, 110)
            if abs(r - river_r(th)) < RIVER_HW + 4 and side > AVE_HW - 9:
                col = (52, 44, 70)                  # bridge railing
        else:
            for R in RINGS:
                d = abs(r - R)
                if d < RING_HW:
                    if d > RING_HW - 5:
                        col = ROAD_EDGE
                    elif d < 2.0 and int(th * R / 26) % 2 == 0:
                        col = (170, 150, 110)
        # cobbles
        col = mix(col, (col[0] - 8, col[1] - 8, col[2] - 8), 0.5 if hsh(int(x / 12), int(y / 12)) % 3 == 0 else 0.0)
    elif kind == "town":
        col = PAVE
        if int(x) % 40 < 3 or int(y) % 40 < 3:
            col = (58, 52, 88)
        elif hsh(int(x / 40), int(y / 40)) % 4 == 0:
            col = PAVE_L
    else:  # park
        col = mix(GRASS_A, GRASS_B, n)
        h = hsh(int(x / 8), int(y / 8))
        if h % 61 == 0:
            col = ((236, 140, 180), (250, 214, 120), (190, 160, 250), (240, 240, 255))[h % 4]
        elif noise(x + 900, y, 60.0) > 0.72:
            col = mix(col, (70, 112, 104), 0.5)     # meadow patches
    return (col[0] + fine, col[1] + fine, col[2] + fine)


# ------------------------------------------------------------------ layout

def gen_layout():
    rnd = random.Random(2026)
    buildings, trees, lamps = [], [], []
    # Lamps along avenues (both sides) and ring roads.
    for i in range(8):
        th = i * math.pi / 4
        r = PLAZA_R + 70
        while r < 1500:
            for sgn in (-1, 1):
                nx, ny = math.cos(th), math.sin(th)
                px = C[0] + nx * r - ny * (AVE_HW + 10) * sgn
                py = C[1] + ny * r + nx * (AVE_HW + 10) * sgn
                if island_d(px, py) > EDGE + 10 and classify(px, py) not in ("river", "road"):
                    lamps.append((round(px), round(py)))
            r += 170
    for R in RINGS:
        n = int(2 * math.pi * R / 230)
        for i in range(n):
            th = (i + 0.5) * 2 * math.pi / n
            px, py = C[0] + math.cos(th) * (R + RING_HW + 10), C[1] + math.sin(th) * (R + RING_HW + 10)
            if classify(px, py) in ("park", "town"):
                lamps.append((round(px), round(py)))
    # Buildings in town quarters.
    taken = []
    def free(x0, y0, x1, y1):
        for (a, b, c, d) in taken:
            if x0 < c + 14 and x1 > a - 14 and y0 < d + 14 and y1 > b - 14:
                return False
        return True
    step = 40
    for gy in range(0, int(W), step):
        for gx in range(0, int(W), step):
            x = gx + rnd.uniform(0, step); y = gy + rnd.uniform(0, step)
            if classify(x, y) != "town" or rnd.random() < 0.1:
                continue
            kind = rnd.choice(("house", "house", "house", "tower", "hall"))
            if kind == "tower":
                w = d = rnd.uniform(60, 84)
            elif kind == "hall":
                w, d = rnd.uniform(100, 150), rnd.uniform(80, 110)
            else:
                w, d = rnd.uniform(64, 104), rnd.uniform(56, 90)
            x0, y0 = x - w / 2, y - d / 2
            corners = ((x0, y0), (x0 + w, y0), (x0, y0 + d), (x0 + w, y0 + d))
            if not all(clear_of(px, py, 10) and classify(px, py) == "town" for px, py in corners):
                continue
            if not free(x0, y0, x0 + w, y0 + d):
                continue
            taken.append((x0, y0, x0 + w, y0 + d))
            dist = math.hypot(x - C[0], y - C[1])
            hmul = 1.25 if dist < 700 else 1.0
            h = {"house": rnd.uniform(46, 74), "tower": rnd.uniform(96, 136), "hall": rnd.uniform(56, 84)}[kind] * hmul
            buildings.append((round(x0), round(y0), round(w), round(d), round(min(h, 150)), kind,
                              rnd.randrange(6), rnd.randrange(5), rnd.randrange(1 << 16)))
    # Trees in parks (clusters), plus a ring around the plaza.
    for gy in range(0, int(W), 46):
        for gx in range(0, int(W), 46):
            x = gx + rnd.uniform(0, 46); y = gy + rnd.uniform(0, 46)
            if classify(x, y) != "park" or not clear_of(x, y, 26):
                continue
            if noise(x + 300, y + 700, 160.0) < 0.3 or rnd.random() < 0.2:
                continue
            trees.append((round(x), round(y), round(rnd.uniform(0.8, 1.3), 2), rnd.randrange(3)))
    for i in range(18):
        th = i * 2 * math.pi / 18 + math.pi / 18
        trees.append((round(C[0] + math.cos(th) * (PLAZA_R + 40)), round(C[1] + math.sin(th) * (PLAZA_R + 40)), 0.9, 1))
    trees = [t for t in trees if classify(t[0], t[1]) in ("park", "town")]
    return buildings, trees, lamps


# ------------------------------------------------------------------ output

def write_png(path, w, h, rgba):
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(rgba[y * w * 4:(y + 1) * w * 4])
    def chunk(t, data):
        c = struct.pack(">I", len(data)) + t + data
        return c + struct.pack(">I", zlib.crc32(t + data) & 0xffffffff)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def main():
    buildings, trees, lamps = gen_layout()
    img = bytearray(TEX * TEX * 4)
    for ty in range(TEX):
        y = (ty + 0.5) / K
        for tx in range(TEX):
            x = (tx + 0.5) / K
            kind = classify(x, y)
            i = (ty * TEX + tx) * 4
            if kind == "void":
                continue
            col = ground_color(x, y, kind)
            img[i] = max(0, min(255, int(col[0]))); img[i + 1] = max(0, min(255, int(col[1])))
            img[i + 2] = max(0, min(255, int(col[2]))); img[i + 3] = 255
    def stamp(cx, cy, rad, col, a):
        r = int(rad * K) + 1
        tx0, ty0 = int(cx * K), int(cy * K)
        for ty in range(ty0 - r, ty0 + r + 1):
            for tx in range(tx0 - r, tx0 + r + 1):
                if 0 <= tx < TEX and 0 <= ty < TEX:
                    d = math.hypot(tx - cx * K, ty - cy * K) / (rad * K)
                    if d < 1.0:
                        i = (ty * TEX + tx) * 4
                        if img[i + 3] == 0:
                            continue
                        k = a * (1.0 - d) ** 2
                        for j in range(3):
                            img[i + j] = min(255, int(img[i + j] + (col[j] - img[i + j]) * k))
    # Building foundations (a darker footprint + soft contact shadow), lamp glows.
    for (x0, y0, w, d, h, kind, *_rest) in buildings:
        for ty in range(int((y0 - 6) * K), int((y0 + d + 10) * K) + 1):
            for tx in range(int((x0 - 6) * K), int((x0 + w + 12) * K) + 1):
                if 0 <= tx < TEX and 0 <= ty < TEX:
                    i = (ty * TEX + tx) * 4
                    for j in range(3):
                        img[i + j] = int(img[i + j] * 0.78)
    for (x, y) in lamps:
        stamp(x, y, 64, (255, 214, 140), 0.55)
    for (x, y, s, v) in trees:
        stamp(x + 10, y + 8, 26 * s, (10, 20, 30), 0.5)
    os.makedirs(os.path.join(ROOT, "assets", "art"), exist_ok=True)
    write_png(os.path.join(ROOT, "assets", "art", "somnia_ground.png"), TEX, TEX, img)
    lines = ["extends RefCounted",
             "## City layout of 眠城 Somnia (v0.9). Generated by tools/gen_city.py together with",
             "## assets/art/somnia_ground.png — edit that tool, not this file.",
             "## BUILDINGS: [x, y, w, d, h, kind, wall, roof, seed]; TREES: [x, y, size, variant]; LAMPS: [x, y].",
             "",
             "const PLAZA_R := %.1f" % PLAZA_R,
             "const ISLAND_CORNER := %.1f" % ISLAND_CORNER,
             "", "const BUILDINGS := ["]
    for b in buildings:
        lines.append('\t[%d, %d, %d, %d, %d, "%s", %d, %d, %d],' % b)
    lines.append("]")
    lines.append("")
    lines.append("const TREES := [")
    for t in trees:
        lines.append("\t[%d, %d, %.2f, %d]," % t)
    lines.append("]")
    lines.append("")
    lines.append("const LAMPS := [")
    for l in lamps:
        lines.append("\t[%d, %d]," % l)
    lines.append("]")
    with open(os.path.join(ROOT, "src", "data", "city_layout.gd"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("ground %dx%d, %d buildings, %d trees, %d lamps" % (TEX, TEX, len(buildings), len(trees), len(lamps)))


if __name__ == "__main__":
    main()
