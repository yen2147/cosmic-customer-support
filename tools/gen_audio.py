#!/usr/bin/env python3
"""Generates every sound effect and music loop for the game from scratch (no third-party samples).
Usage: python3 tools/gen_audio.py   (needs ffmpeg on PATH to convert music to OGG; falls back to WAV)
All output is original and owned by the project."""
import math, os, random, struct, subprocess, wave, shutil

SR = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
SFX = os.path.join(ROOT, "sfx")
MUS = os.path.join(ROOT, "music")
os.makedirs(SFX, exist_ok=True)
os.makedirs(MUS, exist_ok=True)

def write_wav(path, samples, sr=SR):
    with wave.open(path, "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32000)) for s in samples))

def env(i, n, a=0.005, r=0.1):
    t = i / SR; dur = n / SR
    if t < a: return t / a
    if t > dur - r: return max(0.0, (dur - t) / r)
    return 1.0

def osc(kind, phase):
    p = phase % 1.0
    if kind == "sq": return 1.0 if p < 0.5 else -1.0
    if kind == "sq25": return 1.0 if p < 0.25 else -1.0
    if kind == "tri": return 4 * abs(p - 0.5) - 1
    if kind == "saw": return 2 * p - 1
    return math.sin(2 * math.pi * p)

def tone(freq0, freq1, dur, kind="sq", vol=0.4, a=0.004, r=0.05, vib=0.0):
    n = int(dur * SR); out = []; ph = 0.0
    for i in range(n):
        f = freq0 + (freq1 - freq0) * (i / n)
        if vib: f *= 1 + vib * math.sin(i / SR * 2 * math.pi * 6)
        ph += f / SR
        out.append(osc(kind, ph) * vol * env(i, n, a, r))
    return out

def noise(dur, vol=0.4, decay=8.0, lp=0.0, seed=1):
    rnd = random.Random(seed); n = int(dur * SR); out = []; last = 0.0
    for i in range(n):
        s = rnd.uniform(-1, 1)
        if lp: last = last + (s - last) * lp; s = last
        out.append(s * vol * math.exp(-decay * i / SR))
    return out

def mix(*tracks):
    n = max(len(t) for t in tracks); out = [0.0] * n
    for t in tracks:
        for i, s in enumerate(t): out[i] += s
    return out

def cat(*tracks):
    out = []
    for t in tracks: out += t
    return out

def silence(d): return [0.0] * int(d * SR)

def crush(samples, step=6):
    out = []; hold = 0.0
    for i, s in enumerate(samples):
        if i % step == 0: hold = round(s * 8) / 8
        out.append(hold)
    return out

sfx = {
    "click": tone(1200, 900, 0.04, "sq25", 0.25, r=0.02),
    "card": mix(noise(0.12, 0.35, 30, lp=0.3, seed=2), tone(500, 700, 0.08, "tri", 0.15)),
    "hit": mix(noise(0.16, 0.6, 22, lp=0.5, seed=3), tone(180, 60, 0.14, "sq", 0.35)),
    "hit_player": mix(noise(0.22, 0.6, 14, lp=0.4, seed=4), tone(140, 45, 0.2, "saw", 0.4)),
    "block": mix(tone(880, 860, 0.18, "tri", 0.35, r=0.15), tone(1320, 1300, 0.12, "sin", 0.15)),
    "stamp": mix(noise(0.09, 0.8, 40, lp=0.6, seed=5), tone(120, 50, 0.12, "sq", 0.5), cat(silence(0.07), tone(2400, 2000, 0.03, "sq25", 0.12))),
    "glitch": crush(mix(tone(300, 1600, 0.18, "saw", 0.3), noise(0.2, 0.25, 6, seed=6)), 9),
    "rewrite": crush(cat(*(tone(f, f, 0.06, "sq25", 0.3, r=0.02) for f in (262, 330, 392, 523, 659, 784, 1047))) + noise(0.35, 0.3, 5, seed=7), 4),
    "printer_jam": cat(*(mix(tone(90 + 20 * (k % 3), 80, 0.045, "sq", 0.28, r=0.01), noise(0.045, 0.15, 30, seed=8 + k)) for k in range(6))),
    "phone": cat(mix(tone(440, 440, 0.18, "sin", 0.25), tone(480, 480, 0.18, "sin", 0.25)), silence(0.05), mix(tone(440, 440, 0.18, "sin", 0.25), tone(480, 480, 0.18, "sin", 0.25))),
    "victory": cat(*(tone(f, f, d, "sq25", 0.3, r=0.04) for f, d in ((523, .1), (659, .1), (784, .1), (1047, .3)))),
    "defeat": cat(*(tone(f, f * 0.98, d, "tri", 0.4, r=0.08) for f, d in ((392, .2), (330, .2), (262, .25), (196, .5)))),
    "coin": cat(tone(988, 988, 0.06, "sq25", 0.25, r=0.01), tone(1319, 1319, 0.18, "sq25", 0.25, r=0.12)),
    "heal": cat(*(tone(f, f, 0.07, "tri", 0.3, r=0.03) for f in (523, 659, 784, 1047))),
    "buff": tone(400, 900, 0.16, "sq25", 0.22),
    "debuff": tone(700, 250, 0.2, "sq25", 0.22),
    "death": crush(mix(tone(400, 40, 0.5, "saw", 0.35, r=0.2), noise(0.5, 0.3, 4, seed=9)), 5),
    "complaint": cat(tone(784, 784, 0.08, "sq25", 0.25), tone(1047, 1047, 0.08, "sq25", 0.25), tone(1568, 1568, 0.2, "sq25", 0.25, r=0.15)),
    "draw": noise(0.07, 0.25, 40, lp=0.25, seed=10),
    "error": cat(tone(220, 220, 0.09, "sq", 0.3), silence(0.03), tone(180, 180, 0.14, "sq", 0.3)),
    # Swing-action impacts (v0.7).
    "slash": mix(cat(noise(0.03, 0.15, 20, lp=0.9, seed=21), noise(0.11, 0.7, 34, lp=0.95, seed=22)), tone(1800, 600, 0.09, "saw", 0.18, r=0.05)),
    "shatter": mix(noise(0.25, 0.6, 16, lp=0.8, seed=23), tone(90, 40, 0.18, "sq", 0.45), cat(silence(0.02), *(tone(f, f * 0.97, 0.05, "sin", 0.14, r=0.04) for f in (2637, 3136, 2349, 3520)))),
    "crit": mix(tone(1568, 1568, 0.22, "sin", 0.22, r=0.18), tone(2349, 2349, 0.18, "sin", 0.12, r=0.15), noise(0.06, 0.4, 40, lp=0.9, seed=24)),
    "whoosh": [s * min(1.0, i / (0.05 * SR)) for i, s in enumerate(noise(0.16, 0.35, 14, lp=0.18, seed=25))],
    "topple": mix(noise(0.6, 0.6, 5, lp=0.12, seed=26), tone(70, 30, 0.55, "sq", 0.4, r=0.3), cat(silence(0.12), noise(0.35, 0.4, 8, lp=0.2, seed=27))),
    "turn": mix(tone(660, 660, 0.06, "sq25", 0.2), cat(silence(0.06), tone(880, 880, 0.1, "sq25", 0.2))),
}
for name, s in sfx.items():
    write_wav(os.path.join(SFX, name + ".wav"), s)

# ------------------------------------------------------------------ music
NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
def hz(midi): return 440.0 * 2 ** ((midi - 69) / 12)

def song(bpm, bars, chords, scale, seed, lead_kind="sq25", drum_style="office", glitch=False):
    rnd = random.Random(seed)
    step = 60.0 / bpm / 4  # 16th
    steps = bars * 16
    n = int(steps * step * SR)
    out = [0.0] * n
    def add(start_step, samples, gain=1.0):
        s0 = int(start_step * step * SR)
        for i, v in enumerate(samples):
            j = s0 + i
            if j < n: out[j] += v * gain
    # motif: 2 bars of melody, reused with variation
    motif = []
    for k in range(16):
        motif.append(rnd.choice([0, 0, 1, 2, 2, 3, 4, -1, -1]) if k % 2 == 0 else (rnd.choice([-1, -1, 1, 2, 4]) if rnd.random() < 0.5 else -1))
    for bar in range(bars):
        root, quality = chords[bar % len(chords)]
        triad = [0, 4, 7] if quality == "M" else [0, 3, 7]
        base = 36 + NOTE[root]
        # bass: 8ths, root/fifth
        for e in range(8):
            note = base + (triad[2] if e % 4 == 3 else 0)
            add(bar * 16 + e * 2, tone(hz(note), hz(note), step * 1.8, "tri", 0.33, r=0.03))
        # arpeggio (soft)
        for e in range(16):
            if drum_style == "office" and e % 2: continue
            note = base + 24 + triad[e % 3] + (12 if (e // 3) % 2 else 0)
            add(bar * 16 + e, tone(hz(note), hz(note), step * 0.9, "sq25", 0.06, r=0.02))
        # lead: motif mapped onto current chord + scale
        phrase = bar % 4
        for k in range(16):
            deg = motif[(k + (8 if phrase == 2 else 0)) % 16]
            if deg < 0: continue
            if phrase == 3 and k >= 8: continue
            scale_note = scale[(deg + (2 if phrase == 1 else 0)) % len(scale)]
            note = 60 + NOTE[root] % 12 + scale_note if False else 60 + scale_note + (NOTE[chords[0][0]])
            if k % 4 == 0:
                # snap strong beats to chord tones
                note = base + 24 + triad[deg % 3]
            add(bar * 16 + k, tone(hz(note), hz(note), step * (1.7 if k % 4 == 0 else 0.9), lead_kind, 0.16, r=0.04, vib=0.004))
        # drums
        for e in range(16):
            if drum_style == "office":
                if e in (0, 8): add(bar * 16 + e, tone(110, 45, 0.1, "sin", 0.5))
                if e in (4, 12): add(bar * 16 + e, noise(0.08, 0.25, 30, lp=0.6, seed=e))
                if e % 2 == 0: add(bar * 16 + e, noise(0.03, 0.08, 80, seed=e + 50))
            else:
                if e % 4 == 0 or (drum_style == "boss" and e in (6, 14)): add(bar * 16 + e, tone(130, 40, 0.12, "sin", 0.6))
                if e in (4, 12): add(bar * 16 + e, noise(0.12, 0.35, 20, lp=0.7, seed=e))
                add(bar * 16 + e, noise(0.025, 0.09 if e % 2 else 0.05, 90, seed=e + 90))
        if glitch and bar % 4 == 3:
            add(bar * 16 + 12, crush(noise(step * 4, 0.18, 2, seed=bar), 7))
    peak = max(abs(v) for v in out) or 1
    return [v / peak * 0.85 for v in out]

def save_music(name, samples):
    wav = os.path.join(MUS, name + ".wav")
    write_wav(wav, samples)
    if shutil.which("ffmpeg"):
        ogg = os.path.join(MUS, name + ".ogg")
        r = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "vorbis", "-strict", "-2", "-ac", "2", "-b:a", "64k", ogg])
        if r.returncode == 0:
            os.remove(wav)

MAJ = [0, 2, 4, 5, 7, 9, 11, 12]
MIN = [0, 2, 3, 5, 7, 8, 10, 12]
save_music("office", song(104, 16, [("C", "M"), ("A", "m"), ("F", "M"), ("G", "M")], MAJ, 11, "sq25", "office"))
save_music("battle", song(138, 16, [("A", "m"), ("F", "M"), ("C", "M"), ("G", "M"), ("A", "m"), ("D", "m"), ("E", "M"), ("E", "M")], MIN, 23, "sq", "battle"))
save_music("boss", song(150, 16, [("D", "m"), ("A#", "M"), ("G", "m"), ("A", "M")], MIN, 47, "saw", "boss", glitch=True))
print("audio generated:", len(sfx), "sfx + 3 music loops")
