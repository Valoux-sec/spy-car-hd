#!/usr/bin/env python3
"""Build progressive damage stages for the vehicle sprites.

The original art has two damage overlays per car: _002 (shattered window) and
_003 (full cracks + shattered window); bikes only have _002 (cracks). This script
derives five ordered stages from them, drawn at the same scale as the body:

  s1: clean body + a few cracks near the impact corner (subtle, 14% of the cracks)
  s2: clean body + more cracks (38%, window still intact)
  s3: shattered window + most cracks (70%)
  s4: full original cracks (the _003 file, or _002 for bikes; no new file)
  s5: wreck: full cracks darkened + extra cracks

Output: assets/sprites/vehicles/damage/stages/<name>_s1.webp, _s2, _s3, _s5
Usage: python tools/make_damage_stages.py [--only name1,name2] [--preview dir]
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VEH = os.path.join(ROOT, "assets", "sprites", "vehicles")
DMG = os.path.join(VEH, "damage")
OUT = os.path.join(DMG, "stages")

# Stage names in display order (s4 reuses the original full-crack texture).
NAMES = [
    "spycar_red", "spycar_blue", "spycar_black", "spycar_pink", "spycar_super",
    "lambo", "police", "mustang1", "mustang1a", "mustang2", "humvy1", "humvy2",
    "bike1", "bike2",
]
# Fraction of the original crack pixels shown at stages 1-3 (s4 = all of them).
STAGE_FRACTIONS = (0.14, 0.38, 0.70)
DIFF_THRESHOLD = 24


def load(name):
    return Image.open(os.path.join(VEH, name + ".png")).convert("RGBA")


def load_dmg(base, suffix):
    p = os.path.join(DMG, base + suffix + ".png")
    if not os.path.exists(p):
        return None
    return Image.open(p).convert("RGBA")


def diff_mask(a, b, alpha):
    d = np.abs(a[:, :, :3].astype(int) - b[:, :, :3].astype(int)).max(axis=2)
    return (d > DIFF_THRESHOLD) & (alpha > 0)


def crack_masks(crack_mask, shape, seed):
    """Cracks growing outward from the front impact corner, cut to each fraction."""
    h, w = shape
    ys, xs = np.nonzero(crack_mask)
    masks = []
    if len(xs) == 0:
        return [np.zeros(shape, dtype=bool) for _ in STAGE_FRACTIONS]
    ox = 0.80 * w
    oy = 0.56 * h
    dx = xs - ox
    dy = ys - oy
    dist = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    # Slightly irregular crack front so the edge is not a perfect circle.
    dist = dist * (1.0 + 0.11 * np.sin(ang * 7.0 + seed) + 0.05 * np.sin(ang * 13.0 + seed * 2.3))
    order = np.argsort(dist)
    for frac in STAGE_FRACTIONS:
        n = max(1, int(len(order) * frac))
        m = np.zeros(shape, dtype=bool)
        sel = order[:n]
        m[ys[sel], xs[sel]] = True
        masks.append(m)
    return masks


def compose(base_img, crack_img, mask):
    out = np.array(base_img).copy()
    src = np.array(crack_img)
    out[mask, 0:3] = src[mask, 0:3]
    return Image.fromarray(out, "RGBA")


def draw_extra_cracks(img, body_alpha, crack_mask, glass_mask, seed):
    """Branch extra cracks off the existing network (dark groove + light edge)."""
    rnd = random.Random(seed)
    h, w = body_alpha.shape
    cys, cxs = np.nonzero(crack_mask & (body_alpha > 200))
    if len(cxs) == 0:
        return img
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(layer)
    count = 6
    for _ in range(count):
        idx = rnd.randrange(len(cxs))
        sx, sy = float(cxs[idx]), float(cys[idx])
        pts = [(sx, sy)]
        ang = rnd.uniform(-math.pi, math.pi)
        segs = rnd.randint(2, 4)
        for _s in range(segs):
            ang += rnd.uniform(-0.6, 0.6)
            step = rnd.uniform(20, 42)
            nx = pts[-1][0] + math.cos(ang) * step
            ny = pts[-1][1] + math.sin(ang) * step
            pts.append((nx, ny))
        # Light edge first (offset so a thin sliver shows on the upper side), dark crack on top.
        light = [(px - 1.8, py - 1.8) for px, py in pts]
        dr.line(light, fill=(215, 210, 214, 150), width=7, joint="curve")
        dr.line(pts, fill=(22, 16, 18, 242), width=7, joint="curve")
        if len(pts) >= 3 and rnd.random() < 0.5:
            i = rnd.randint(1, len(pts) - 2)
            bx, by = pts[i]
            ba = ang + rnd.uniform(0.6, 1.2) * rnd.choice((-1, 1))
            bl = rnd.uniform(16, 30)
            bp = [(bx, by), (bx + math.cos(ba) * bl, by + math.sin(ba) * bl)]
            dr.line([(px - 1.6, py - 1.6) for px, py in bp], fill=(215, 210, 214, 140), width=6, joint="curve")
            dr.line(bp, fill=(22, 16, 18, 236), width=6, joint="curve")
    arr = np.array(layer).astype(int)
    # Clip to the car silhouette and keep the extra cracks off the window.
    clip = np.minimum(body_alpha, np.where(glass_mask, 0, 255))
    arr[:, :, 3] = np.minimum(arr[:, :, 3], clip)
    layer = Image.fromarray(arr.astype(np.uint8), "RGBA")
    out = img.copy()
    out.alpha_composite(layer)
    return out


def build(base, preview_dir=None):
    seed = sum(ord(c) for c in base) * 0.37
    body_img = load(base)
    dmg1 = load_dmg(base, "_dmg1")
    dmg2 = load_dmg(base, "_dmg2")
    if dmg1 is None:
        return False
    body = np.array(body_img)
    alpha = body[:, :, 3]
    shape = alpha.shape
    if dmg2 is not None:
        # Cars: _dmg1 = shattered window, _dmg2 = shattered window + all cracks.
        glass_img = dmg1
        glass = np.array(glass_img)
        glass_mask = diff_mask(body, glass, alpha)
        crack_img = dmg2
        crack_src = np.array(crack_img)
        crack_mask = diff_mask(glass, crack_src, alpha)
    else:
        # Bikes: _dmg1 holds all cracks over the clean body.
        glass_img = body_img
        glass_mask = np.zeros(shape, dtype=bool)
        crack_img = dmg1
        crack_src = np.array(crack_img)
        crack_mask = diff_mask(body, crack_src, alpha)
    masks = crack_masks(crack_mask, shape, seed)
    s1 = compose(body_img, crack_img, masks[0])
    s2 = compose(body_img, crack_img, masks[1])
    s3 = compose(glass_img, crack_img, masks[2])
    # s4 = original full-crack texture (no new file).
    # s5 = wreck: darkened full-crack texture + extra cracks.
    wreck = crack_src.copy()
    wreck[:, :, :3] = np.clip(wreck[:, :, :3].astype(float) * 0.72, 0, 255).astype(np.uint8)
    s5 = Image.fromarray(wreck, "RGBA")
    s5 = draw_extra_cracks(s5, alpha, crack_mask, glass_mask, int(seed * 100) + 7)
    os.makedirs(OUT, exist_ok=True)
    stages = {"s1": s1, "s2": s2, "s3": s3, "s5": s5}
    for key, im in stages.items():
        im.save(os.path.join(OUT, "%s_%s.webp" % (base, key)), quality=92, method=6)
    if preview_dir:
        os.makedirs(preview_dir, exist_ok=True)
        full = dmg2 if dmg2 is not None else dmg1
        panels = [body_img, s1, s2, s3, full, s5]
        w, h = body_img.size
        canvas = Image.new("RGBA", (w, h * len(panels) + 6 * (len(panels) - 1)), (236, 236, 242, 255))
        for i, p in enumerate(panels):
            canvas.alpha_composite(p.convert("RGBA"), (0, i * (h + 6)))
        scale = 760 / w
        canvas.convert("RGB").resize((760, int(canvas.height * scale))).save(
            os.path.join(preview_dir, "stages_" + base + ".png"), optimize=True)
    return True


def main():
    args = sys.argv[1:]
    only = None
    preview = None
    i = 0
    while i < len(args):
        if args[i] == "--only" and i + 1 < len(args):
            only = [a.strip() for a in args[i + 1].split(",") if a.strip()]
            i += 1
        elif args[i] == "--preview" and i + 1 < len(args):
            preview = args[i + 1]
            i += 1
        i += 1
    names = only if only else NAMES
    done = 0
    for n in names:
        if build(n, preview):
            done += 1
        else:
            print("skip", n)
    print("damage stages written:", done)


if __name__ == "__main__":
    main()
