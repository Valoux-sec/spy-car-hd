#!/usr/bin/env python3
"""Redraw vehicle bodies in crisp HD vector art.

The original HTML5 body sprites were tiny pixel art that prepare_assets.py only
upscaled x3, so they stayed blurry next to the HD wheels and gun modules drawn by
redraw_vehicle_parts.py. This script redraws every car body (Spy Car paints,
racers, enemies, bikes) with cairo, keeping each original design, palette and
on-screen size, and cuts clean wheel arches exactly around the wheel mounts of
CarBase.WHEEL_LAYOUTS so the HD wheels sit centred in the arches.

Output textures use the same pixel density as the HD parts (VEHICLE_HD_PX in
CarBase: 12 texture pixels per on-screen pixel at scale 1, twice the pixel size of
the old body sprites). The wheel arches are not hand-placed: cut_arches() reads
the mounts from CarBase.WHEEL_LAYOUTS (scripts/game/car_base.gd), so the arches
stay centred on the wheels if a mount is ever changed.

With --stages the progressive damage overlays are rebuilt at the same size too
(damage/<name>_dmg1.png, _dmg2.png and damage/stages/<name>_s1/_s2/_s3/_s5.webp).

Usage: python tools/redraw_vehicle_bodies.py [out_dir] [--only name1,name2]
       [--stages] (also rebuild the damage stages) [--stages-only]
"""
import io
import math
import os
import random
import re
import sys

import cairo
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from redraw_vehicle_parts import (  # noqa: E402
    Canvas, circle, rounded_rect, smooth_poly, fill_stroke, lin_grad, rad_grad, rgb, INK, bolt,
)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DEFAULT = os.path.join(ROOT, "assets", "sprites", "vehicles")
# Texture pixels per on-screen pixel at scale 1 (matches the HD wheels / guns).
BODY_SCALE = 12.0

GLASS = [(0.0, rgb("#1a2130")), (0.45, rgb("#4a5a73")), (1.0, rgb("#c3d0e0"))]
CHROME = [(0.0, rgb("#ffffff")), (0.35, rgb("#c8d2d8")), (0.72, rgb("#8b979e")), (1.0, rgb("#4d585f"))]
BLACK_TRIM = [(0.0, rgb("#464c58")), (0.5, rgb("#22252d")), (1.0, rgb("#0d0f14"))]


def _load_wheel_layouts():
    """Read CarBase.WHEEL_LAYOUTS so the arches share the game's wheel mounts."""
    path = os.path.join(ROOT, "scripts", "game", "car_base.gd")
    with open(path, encoding="utf-8") as f:
        text = f.read()
    if "const WHEEL_LAYOUTS := {" not in text:
        raise RuntimeError("WHEEL_LAYOUTS not found in " + path)
    block = text.split("const WHEEL_LAYOUTS := {", 1)[1].split("\n}", 1)[0]
    layouts = {}
    for m in re.finditer(
            r'"(\w+)":\s*\[Vector3\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\),\s*'
            r'Vector3\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\),\s*([-\d.]+)\]', block):
        layouts[m.group(1)] = (
            tuple(float(m.group(i)) for i in (2, 3, 4)),
            tuple(float(m.group(i)) for i in (5, 6, 7)),
            float(m.group(8)))
    if len(layouts) < 9:
        raise RuntimeError("cannot parse WHEEL_LAYOUTS in " + path)
    return layouts


WHEEL_LAYOUTS = _load_wheel_layouts()
# Gap between the tire and the fender lip of the cut wheel arches (design units).
ARCH_GAP = 1.6


def layout_key(name):
    """Layout key of a vehicle body, same grouping as CarBase.layout_for()."""
    if name == "spycar_super":
        return "spycar_super"
    for prefix, key in (("spycar", "spycar"), ("bike", "bike"), ("humvy", "humvy")):
        if name.startswith(prefix):
            return key
    return name if name in WHEEL_LAYOUTS else ""


def ellipse(ctx, cx, cy, rx, ry, rot=0.0):
    ctx.save()
    ctx.translate(cx, cy)
    ctx.rotate(rot)
    ctx.scale(rx, ry)
    circle(ctx, 0, 0, 1)
    ctx.restore()


def arc_stroke(ctx, cx, cy, r, a0, a1, col, width):
    ctx.new_sub_path()
    ctx.arc(cx, cy, r, a0, a1)
    ctx.set_line_width(width)
    ctx.set_source_rgba(*col)
    ctx.stroke()


# Glass polygons recorded while a body is drawn (used by the damage stage builder).
CURRENT_GLASS = []


def glass_pane(ctx, pts, tension=0.28, grad=None, frame=None, line_w=1.25, gloss_pts=None):
    """Car glass pane: gradient fill, inner gloss, ink border and optional chrome trim."""
    CURRENT_GLASS.append(list(pts))
    smooth_poly(ctx, pts, tension)
    ctx.set_source(rad_grad(sum(p[0] for p in pts) / len(pts) - 14, sum(p[1] for p in pts) / len(pts) - 16, 1.0,
                            max(max(p[0] for p in pts) - min(p[0] for p in pts),
                                max(p[1] for p in pts) - min(p[1] for p in pts)) * 0.9, grad or GLASS))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(line_w)
    ctx.stroke()
    if gloss_pts:
        ctx.save()
        smooth_poly(ctx, pts, tension)
        ctx.clip()
        ctx.move_to(*gloss_pts[0])
        for p in gloss_pts[1:]:
            ctx.line_to(*p)
        ctx.set_line_width(1.6)
        ctx.set_source_rgba(1, 1, 1, 0.34)
        ctx.stroke()
        ctx.restore()
    if frame:
        smooth_poly(ctx, pts, tension)
        ctx.set_line_width(line_w + 1.3)
        ctx.set_source_rgba(*frame)
        ctx.stroke_preserve()
        smooth_poly(ctx, pts, tension)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(0.7)
        ctx.stroke()


def cut_arch(ctx, mx, my, r, lip_w=1.4, start=170.0, end=370.0):
    """Punch a circular wheel opening and draw its ink lip (wheels are drawn behind)."""
    ctx.save()
    ctx.set_operator(cairo.OPERATOR_CLEAR)
    circle(ctx, mx, my, r)
    ctx.fill()
    ctx.restore()
    arc_stroke(ctx, mx, my, r, math.radians(start), math.radians(end), INK, lip_w)


def cut_arches(ctx, key, lip_w=1.4):
    """Cut both wheel arches around the mounts of a CarBase.WHEEL_LAYOUTS entry."""
    rear, front, _ground = WHEEL_LAYOUTS[key]
    for mx, my, dia in (rear, front):
        cut_arch(ctx, mx, my, dia * 0.5 + ARCH_GAP, lip_w)


def with_clip(ctx, pts, tension, fn):
    ctx.save()
    smooth_poly(ctx, pts, tension)
    ctx.clip()
    fn()
    ctx.restore()


def gloss_streak(ctx, pts, width, alpha=0.5, col=(1, 1, 1)):
    ctx.new_sub_path()
    ctx.move_to(*pts[0])
    for p in pts[1:]:
        ctx.line_to(*p)
    ctx.set_line_width(width)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    ctx.set_source_rgba(col[0], col[1], col[2], alpha)
    ctx.stroke()


# ---------------------------------------------------------------- Spy Car (red / blue / black / pink)

SPYCAR_BODY = [
    (-80.6, -4.2), (-76.6, -9.6), (-64.0, -12.4), (-48.0, -16.4), (-32.0, -22.0), (-14.0, -23.6),
    (4.0, -22.0), (19.0, -17.2), (32.8, -9.0), (44.0, -9.6), (58.0, -11.2), (69.6, -9.0),
    (77.6, -3.6), (81.4, 3.6), (81.4, 10.8), (75.0, 13.2), (66.8, 14.6), (63.5, 21.0),
    (48.0, 22.6), (30.0, 22.8), (-22.0, 22.8), (-31.0, 22.4), (-37.0, 21.6), (-62.0, 20.8),
    (-66.8, 15.2), (-78.6, 12.6), (-81.0, 8.4),
]


def _spycar(c, paint):
    ctx = c.ctx
    top, base, dark, deep, hi = paint["top"], paint["base"], paint["dark"], paint["deep"], paint["hi"]
    body = SPYCAR_BODY
    # --- main shell: bright top, deep shadow under the shoulder
    smooth_poly(ctx, body, 0.2)
    ctx.set_source(lin_grad(0, -24, 0, 23, [(0.0, top), (0.3, base), (0.62, base), (1.0, deep)]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.45)
    ctx.stroke()
    # lower body shade band (from the door crease to the rocker)
    with_clip(ctx, body, 0.2, lambda: _spycar_lower_shade(ctx, dark, deep))
    # shoulder gloss and door crease
    with_clip(ctx, body, 0.2, lambda: _spycar_gloss(ctx, hi, paint))
    # --- rear bumper block (dark trim hanging under the tail)
    rb = [(-80.2, 8.0), (-79.6, 15.0), (-77.0, 18.6), (-70.0, 19.6), (-66.0, 18.8), (-64.4, 14.0), (-64.0, 8.4)]
    smooth_poly(ctx, rb, 0.16)
    ctx.set_source(lin_grad(-80, 8, -65, 19, [(0.0, rgb("#4b515e")), (0.45, rgb("#23262f")), (1.0, rgb("#0c0e13"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.25)
    ctx.stroke()
    gloss_streak(ctx, [(-77.4, 10.2), (-75.4, 15.6)], 0.9, 0.35)
    # --- tail marker light
    tail = [(-80.2, -3.6), (-78.6, -4.6), (-77.6, -3.2), (-77.6, 2.6), (-78.8, 3.4), (-80.2, 2.6)]
    smooth_poly(ctx, tail, 0.2)
    fill_stroke(ctx, lin_grad(0, -4.5, 0, 3.5, [(0.0, rgb("#fff27a")), (0.5, rgb("#ffc21c")), (1.0, rgb("#ff7d12"))]), INK, 1.0)
    # --- canopy glass
    glass_pane(ctx, [(-33.6, -17.2), (-31.4, -20.0), (-12.4, -22.2), (0.8, -21.0), (11.0, -18.0), (19.4, -9.8),
                     (16.4, -8.0), (-10.0, -8.8), (-28.6, -9.6), (-33.4, -11.2)], 0.24,
               grad=[(0.0, rgb("#151b28")), (0.4, rgb("#3e4c63")), (1.0, rgb("#c6d3e3"))],
               gloss_pts=[(-28.0, -17.6), (-16.0, -19.8), (-2.0, -19.4)])
    # window pillar + door seam
    ctx.move_to(-17.2, -21.4)
    ctx.curve_to(-16.6, -17.4, -16.4, -13.0, -17.0, -8.8)
    ctx.set_line_width(1.05)
    ctx.set_source_rgba(*INK)
    ctx.stroke()
    ctx.move_to(-17.4, -21.2)
    ctx.curve_to(-16.8, -17.4, -16.6, -13.0, -17.2, -9.0)
    ctx.set_line_width(0.32)
    ctx.set_source_rgba(*rgb("#c9d4dc"))
    ctx.stroke()
    # door shut line from the rear of the glass to the rocker
    ctx.move_to(-33.4, -11.0)
    ctx.curve_to(-34.6, -3.0, -34.4, 6.0, -31.8, 14.6)
    ctx.curve_to(-30.6, 18.0, -24.4, 21.6, -14.0, 22.4)
    ctx.set_line_width(0.55)
    ctx.set_source_rgba(*deep)
    ctx.stroke()
    # --- side vent gills (dark slots with a light lip)
    for i in range(3):
        x0 = -29.0 + i * 3.4
        g = [(x0, 2.4), (x0 + 2.0, 1.8), (x0 + 2.8, 8.6), (x0 + 0.8, 9.2)]
        smooth_poly(ctx, g, 0.18)
        fill_stroke(ctx, rgb("#16090b"), rgb("#050405"), 0.55)
    gloss_streak(ctx, [(-28.4, 1.6), (-24.0, 1.2)], 0.6, 0.28, hi)
    # --- headlight (front, right) glowing teardrop
    hl = [(63.6, -4.8), (70.0, -6.6), (76.2, -3.8), (79.6, 2.2), (76.6, 6.0), (70.2, 4.8), (64.8, 0.4)]
    smooth_poly(ctx, hl, 0.24)
    ctx.set_source(rad_grad(72.0, 0.2, 1.0, 9.0, [(0.0, rgb("#fffbd0")), (0.35, rgb("#ffe02a")), (0.75, rgb("#ff9d12")), (1.0, rgb("#f0430f"))], fx=71.4, fy=-1.2))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.25)
    ctx.stroke()
    gloss_streak(ctx, [(67.6, -4.0), (72.0, -4.8), (76.4, -2.8)], 0.8, 0.75, (1, 1, 0.92))
    gloss_streak(ctx, [(68.2, -1.8), (72.4, -2.2)], 0.45, 0.5, (1, 0.95, 0.6))
    # --- nose lip + indicator + front splitter
    lip = [(65.8, 14.4), (74.6, 12.4), (81.6, 10.6), (81.2, 13.0), (75.6, 15.4), (68.2, 17.4), (64.8, 18.6), (64.6, 16.0)]
    smooth_poly(ctx, lip, 0.16)
    ctx.set_source(lin_grad(65, 11, 70, 18, [(0.0, rgb("#ff3a2c")), (1.0, rgb("#a50d0f"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.2)
    ctx.stroke()
    ind = [(66.4, 12.6), (74.4, 10.6), (74.6, 12.4), (66.6, 14.6)]
    smooth_poly(ctx, ind, 0.15)
    fill_stroke(ctx, lin_grad(66, 11, 75, 14, [(0.0, rgb("#fff06a")), (0.6, rgb("#ffa81a")), (1.0, rgb("#ff6a12"))]), INK, 0.85)
    # --- body shoulder highlights (thin glossy line along the top of both fenders)
    gloss_streak(ctx, [(-68.0, -8.4), (-56.0, -12.2), (-40.0, -14.6), (-35.0, -13.4)], 1.25, 0.5, hi)
    gloss_streak(ctx, [(35.0, -6.4), (47.0, -8.4), (61.0, -8.6), (70.0, -6.2)], 1.15, 0.55, hi)
    gloss_streak(ctx, [(38.0, -7.2), (52.0, -9.2), (64.0, -8.8)], 0.45, 0.8, (1, 1, 1))
    gloss_streak(ctx, [(-2.6, -4.6), (16.0, -4.4), (27.0, -3.8)], 0.8, 0.34, hi)
    # beltline dark seam under the glass
    ctx.move_to(-33.8, -10.2)
    ctx.curve_to(-8.0, -8.2, 12.0, -8.4, 27.0, -8.2)
    ctx.set_line_width(0.5)
    ctx.set_source_rgba(deep[0], deep[1], deep[2], 0.75)
    ctx.stroke()
    # --- wheel arches cut at the real wheel mounts
    cut_arches(ctx, "spycar")


def _spycar_lower_shade(ctx, dark, deep):
    # Shadow sweeping along the door and rocker, darker towards the bottom edge.
    shade = [(-70.0, 8.5), (-34.0, 4.2), (10.0, 0.4), (30.0, 1.6), (30.0, 22.6), (-30.0, 22.6), (-58.0, 21.0), (-70.0, 15.0)]
    smooth_poly(ctx, shade, 0.22)
    ctx.save()
    ctx.rectangle(-90, -26, 180, 52)
    ctx.clip()
    ctx.set_source_rgba(dark[0], dark[1], dark[2], 0.0)
    ctx.fill()
    ctx.restore()
    # dark rocker strip
    rk = [(-32.0, 16.6), (-6.0, 14.6), (28.0, 13.8), (62.0, 13.2), (66.0, 17.0), (62.0, 22.8), (-28.0, 22.8)]
    smooth_poly(ctx, rk, 0.18)
    ctx.set_source(lin_grad(0, 13, 0, 23, [(0.0, (deep[0], deep[1], deep[2], 0.05)), (0.55, (deep[0], deep[1], deep[2], 0.62)), (1.0, (deep[0] * 0.7, deep[1] * 0.7, deep[2] * 0.7, 0.85))]))
    ctx.fill()


def _spycar_gloss(ctx, hi, paint):
    # Soft bright sheen along the upper door (between the glass and the crease).
    ctx.move_to(-34.0, -8.2)
    ctx.curve_to(-16.0, -6.8, 6.0, -6.6, 26.0, -6.4)
    ctx.curve_to(10.0, -3.6, -14.0, -2.8, -34.0, -5.6)
    ctx.close_path()
    ctx.set_source(lin_grad(-34, -8, 26, -3, [(0.0, (hi[0], hi[1], hi[2], 0.0)), (0.45, (hi[0], hi[1], hi[2], 0.42)), (1.0, (hi[0], hi[1], hi[2], 0.0))]))
    ctx.fill()


SPYCAR_PAINTS = {
    "red": dict(top=rgb("#ff4030"), base=rgb("#d8140f"), dark=rgb("#930b0d"), deep=rgb("#5e0709"), hi=rgb("#ff8c74")),
    "blue": dict(top=rgb("#57b9ff"), base=rgb("#1574de"), dark=rgb("#0d4596"), deep=rgb("#07285f"), hi=rgb("#a9dcff")),
    "black": dict(top=rgb("#7c8591"), base=rgb("#454b55"), dark=rgb("#262a31"), deep=rgb("#111318"), hi=rgb("#d5dde6")),
    "pink": dict(top=rgb("#ffe0f2"), base=rgb("#f193c9"), dark=rgb("#bb5f96"), deep=rgb("#7f3c67"), hi=rgb("#ffffff")),
}


def draw_spycar(c, paint_name):
    _spycar(c, SPYCAR_PAINTS[paint_name])


# ---------------------------------------------------------------- shared body helpers

def body_fill(ctx, pts, tension, stops, x0=0.0, y0=-30.0, x1=0.0, y1=30.0, line_w=1.45):
    smooth_poly(ctx, pts, tension)
    ctx.set_source(lin_grad(x0, y0, x1, y1, stops))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(line_w)
    ctx.stroke()


def flame(ctx, pts, stops, tension=0.22, x0=0.0, y0=0.0, x1=1.0, y1=0.0, alpha=1.0):
    smooth_poly(ctx, pts, tension)
    st = [(p, (c[0], c[1], c[2], c[3] * alpha)) for p, c in stops]
    ctx.set_source(lin_grad(x0, y0, x1, y1, st))
    ctx.fill()


def horn(ctx, bl, tip, br, stops, line_w=1.15, tension=0.12):
    smooth_poly(ctx, [bl, tip, br], tension)
    ctx.set_source(lin_grad(tip[0], tip[1], bl[0], bl[1], stops))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(line_w)
    ctx.stroke()


def capsule(ctx, pts, stops, tension=0.2, line_w=1.2, x0=0.0, y0=0.0, x1=0.0, y1=1.0):
    smooth_poly(ctx, pts, tension)
    ctx.set_source(lin_grad(x0, y0, x1, y1, stops))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(line_w)
    ctx.stroke()


ROCKET_RED = [(0.0, rgb("#ff8a6a")), (0.22, rgb("#ff3b2a")), (0.55, rgb("#d90d0c")), (1.0, rgb("#7a0608"))]
CREAM = [(0.0, rgb("#fff6d8")), (0.45, rgb("#e9d6a6")), (1.0, rgb("#a8936a"))]
PURPLE_STOPS = [(0.0, rgb("#cc70f6")), (0.3, rgb("#9836d2")), (0.62, rgb("#741fae")), (1.0, rgb("#3c0e5e"))]


# ---------------------------------------------------------------- Mustang MK1 racer (spiked, 3 rockets)

MUSTANG1A_BODY = [
    (-58, 9), (-54, 1), (-46, -6), (-36, -13), (-24, -19.5), (-10, -22), (3, -21.5), (12, -17.5),
    (19.5, -11.5), (25, -6), (34, -8), (48, -10), (60, -12.2), (68, -10.5), (73.5, -5),
    (75.6, 2), (73.5, 9.5), (69, 15), (66, 21), (63.5, 29.3), (40, 29.5), (0, 29.5), (-30, 29.5),
    (-42, 28.5), (-52, 27.5), (-58, 24), (-60, 18),
]


def draw_mustang1a(c):
    ctx = c.ctx
    # --- rockets strapped on the tail (behind the body)
    _mustang1a_rockets(ctx)
    # --- main shell
    body_fill(ctx, MUSTANG1A_BODY, 0.2, PURPLE_STOPS, 0, -22, 0, 30)
    with_clip(ctx, MUSTANG1A_BODY, 0.2, lambda: _mustang1a_shell(ctx))
    # --- roof / hood spikes
    for bl, tip, br in [((-33.0, -16.0), (-28.6, -25.6), (-23.6, -19.0)), ((-19.6, -19.6), (-15.4, -30.2), (-10.4, -20.9)),
                        ((-6.4, -21.0), (-0.4, -29.8), (3.6, -21.0)),
                        ((29.4, -8.2), (33.2, -19.4), (37.4, -9.0)), ((42.2, -10.2), (46.2, -18.6), (50.4, -10.6)),
                        ((54.8, -12.0), (58.6, -15.6), (61.8, -12.4)), ((63.8, -10.8), (68.8, -9.2), (71.8, -6.6))]:
        horn(ctx, bl, tip, br, CREAM)
    # --- window
    glass_pane(ctx, [(-14.0, -17.0), (-11.0, -19.4), (1.5, -19.6), (10.5, -15.6), (19.6, -7.6), (18.0, -6.2),
                     (-10.5, -6.8), (-14.6, -10.2)], 0.22,
               grad=[(0.0, rgb("#20293a")), (0.45, rgb("#62738e")), (1.0, rgb("#cdd8e6"))],
               frame=rgb("#b9a7c9"), gloss_pts=[(-8.0, -17.2), (2.0, -18.0), (10.0, -14.6)])
    # pillar + door seams
    ctx.move_to(2.4, -19.4)
    ctx.line_to(2.0, -6.8)
    ctx.set_line_width(1.0)
    ctx.set_source_rgba(*INK)
    ctx.stroke()
    ctx.move_to(-24.0, -13.2)
    ctx.curve_to(-26.2, -2.0, -26.0, 14.0, -23.4, 28.8)
    ctx.set_line_width(0.55)
    ctx.set_source_rgba(0.12, 0.03, 0.2, 0.75)
    ctx.stroke()
    ctx.move_to(23.2, -7.0)
    ctx.curve_to(21.6, 4.0, 21.8, 18.0, 22.8, 29.0)
    ctx.set_line_width(0.55)
    ctx.set_source_rgba(0.12, 0.03, 0.2, 0.75)
    ctx.stroke()
    # --- flames sweeping along the door and front fender
    _mustang1a_flames(ctx)
    # --- headlight and nose blade
    capsule(ctx, [(66.4, 6.2), (72.0, 4.8), (73.6, 8.2), (70.4, 11.6), (66.6, 10.4)],
            [(0.0, rgb("#fff36a")), (0.5, rgb("#ffc41c")), (1.0, rgb("#ff7c12"))], 0.2, 0.95, 0, 4.5, 0, 12.5)
    blade = [(61.5, 16.6), (68.5, 13.8), (77.0, 15.2), (90.0, 19.6), (101.5, 24.0), (110.5, 26.4),
             (106.0, 26.2), (104.0, 28.6), (92.0, 28.4), (78.0, 25.2), (67.5, 23.2), (61.5, 22.2)]
    smooth_poly(ctx, blade, 0.22)
    ctx.set_source(lin_grad(62, 14, 92, 29, [(0.0, rgb("#fffdf2")), (0.35, rgb("#e3dcc8")), (0.7, rgb("#b3a98f")), (1.0, rgb("#6f6858"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.3)
    ctx.stroke()
    ellipse(ctx, 68.2, 20.6, 5.0, 3.4, -0.2)
    fill_stroke(ctx, lin_grad(63, 17, 73, 24, [(0.0, rgb("#f4f6f8")), (0.5, rgb("#aeb7c0")), (1.0, rgb("#5c6670"))]), INK, 1.0)
    bolt(ctx, 68.2, 20.6, 1.0, rgb("#5f6b74"))
    # --- wheel arches
    cut_arches(ctx, "mustang1a")


def _mustang1a_rockets(ctx):
    # Upper rocket (tail, top): nose cone, red tube, cream bands, booster drum, cap.
    capsule(ctx, [(-95.0, -17.6), (-87.5, -22.4), (-74.0, -22.8), (-74.0, -11.6), (-87.0, -12.0)], ROCKET_RED, 0.12, 1.15, 0, -23, 0, -11)
    capsule(ctx, [(-75.5, -24.4), (-64.0, -24.6), (-62.6, -18.2), (-64.0, -10.6), (-75.5, -10.4)], ROCKET_RED, 0.16, 1.2, 0, -25, 0, -10)
    capsule(ctx, [(-88.8, -22.6), (-84.6, -22.8), (-84.4, -11.8), (-88.6, -11.9)], CREAM, 0.1, 0.95, 0, -23, 0, -11)
    capsule(ctx, [(-67.6, -25.8), (-64.2, -25.8), (-63.2, -18.0), (-64.2, -9.6), (-67.6, -9.6)], CREAM, 0.12, 1.0, 0, -26, 0, -9)
    gloss_streak(ctx, [(-86.0, -21.0), (-76.0, -21.2)], 0.9, 0.5)
    gloss_streak(ctx, [(-73.0, -22.6), (-65.0, -22.9)], 0.9, 0.5)
    circle(ctx, -93.4, -17.8, 0.9)
    ctx.set_source_rgba(*rgb("#5c0507"))
    ctx.fill()
    # Lower rocket: long nose, tube, big booster with cream cap.
    capsule(ctx, [(-111.6, 9.6), (-104.6, 4.6), (-82.0, 3.4), (-82.0, 15.8), (-104.2, 15.2)], ROCKET_RED, 0.12, 1.2, 0, 4, 0, 16)
    capsule(ctx, [(-83.5, 2.0), (-58.0, 0.8), (-55.0, 10.4), (-58.0, 20.6), (-83.5, 19.6)], ROCKET_RED, 0.16, 1.25, 0, 1, 0, 21)
    capsule(ctx, [(-96.4, 3.5), (-92.0, 3.3), (-92.0, 15.9), (-96.4, 15.7)], CREAM, 0.1, 0.95, 0, 3, 0, 16)
    capsule(ctx, [(-62.6, 0.0), (-58.0, 0.0), (-55.8, 10.4), (-58.0, 20.8), (-62.6, 20.8)], CREAM, 0.12, 1.0, 0, 0, 0, 21)
    gloss_streak(ctx, [(-102.0, 6.4), (-86.0, 5.6)], 1.0, 0.48)
    gloss_streak(ctx, [(-80.0, 4.2), (-62.0, 3.2)], 1.1, 0.5)
    gloss_streak(ctx, [(-76.0, 6.2), (-62.0, 5.6)], 0.45, 0.75)
    circle(ctx, -110.0, 9.6, 0.95)
    ctx.set_source_rgba(*rgb("#5c0507"))
    ctx.fill()
    # bolt stripe on the big booster
    for bx in (-76.0, -66.0):
        ctx.move_to(bx, 1.4)
        ctx.line_to(bx, 20.2)
        ctx.set_line_width(0.6)
        ctx.set_source_rgba(0.1, 0.02, 0.02, 0.45)
        ctx.stroke()


def _mustang1a_shell(ctx):
    ctx.set_source_rgba(0.18, 0.04, 0.28, 0.42)
    rocker = [(-30.0, 20.5), (-8.0, 22.0), (18.0, 22.0), (24.0, 20.0), (64.0, 20.0), (64.0, 30.0), (-30.0, 30.0)]
    smooth_poly(ctx, rocker, 0.16)
    ctx.fill()
    # bright rim along the rear haunch, roof and hood
    gloss_streak(ctx, [(-52.0, 0.0), (-40.0, -10.4), (-26.0, -17.6), (-12.0, -20.6), (4.0, -20.4), (14.0, -15.0)], 1.35, 0.6, rgb("#f0c4ff"))
    gloss_streak(ctx, [(27.0, -6.6), (44.0, -8.6), (60.0, -10.6), (68.0, -9.0), (73.0, -4.2)], 1.25, 0.6, rgb("#f0c4ff"))
    gloss_streak(ctx, [(32.0, -7.2), (48.0, -9.4), (62.0, -11.0)], 0.45, 0.8, (1, 1, 1))
    gloss_streak(ctx, [(-56.0, 16.0), (-52.0, 6.0), (-46.0, -1.0)], 0.9, 0.4, rgb("#e3a8ff"))


def _mustang1a_flames(ctx):
    # Outer red flame reaching the front fender, orange sweep, yellow core.
    red = [(15.0, -4.0), (34.0, -6.4), (50.0, -5.4), (57.0, -2.4), (50.0, -0.6), (57.0, 4.4), (46.0, 3.4),
           (49.5, 9.6), (38.0, 5.4), (41.0, 11.6), (28.0, 6.2), (30.0, 11.2), (18.0, 5.6), (9.0, 8.0), (5.0, 3.4), (13.0, 0.8)]
    flame(ctx, red, [(0.0, rgb("#ff3a10")), (0.5, rgb("#f0280c")), (1.0, rgb("#c8140a"))], 0.2, 8, 4, 56, 0)
    orange = [(-12.0, -3.0), (6.0, -6.0), (24.0, -4.0), (39.0, -2.0), (32.0, 1.4), (40.0, 5.4), (27.0, 4.2),
              (31.0, 9.4), (19.0, 4.6), (20.0, 10.4), (9.0, 4.4), (1.0, 6.6), (-7.0, 3.2), (-18.0, 2.4), (-8.0, 0.4)]
    flame(ctx, orange, [(0.0, rgb("#ffd21c")), (0.45, rgb("#ff9a12")), (1.0, rgb("#ff5a0c"))], 0.2, -18, 0, 38, 4)
    yellow = [(-37.0, -3.6), (-22.0, -6.6), (-4.0, -5.4), (10.0, -2.8), (2.0, -0.2), (9.0, 3.0), (-4.0, 2.0),
              (0.0, 6.2), (-12.0, 2.2), (-26.0, 1.4), (-33.0, 2.2), (-25.0, -0.8)]
    flame(ctx, yellow, [(0.0, rgb("#fff45c")), (0.5, rgb("#ffe11c")), (1.0, rgb("#ffb40e"))], 0.2, -36, 0, 8, 3)


# ---------------------------------------------------------------- Mustang MK1 enemy (purple fastback)

MUSTANG1_BODY = [
    (-84, -8.5), (-80, -11.5), (-66, -12.5), (-56, -11), (-44, -9.5), (-36, -15), (-26, -21.5),
    (-11, -24), (2, -23.5), (11, -20), (20, -13), (28, -10.5), (36, -10.5), (48, -10.5),
    (62, -8.5), (74, -5.5), (81, -0.5), (83, 6.5), (81.5, 13.5), (77, 19.5), (70, 22),
    (64, 26.5), (58, 27.5), (40, 28.3), (10, 28.3), (-18, 28.3), (-26, 22.5), (-50, 22), (-56, 26),
    (-68, 25), (-75, 21), (-79, 15), (-80, 8), (-83, 2), (-84.5, -4),
]


def draw_mustang1(c):
    ctx = c.ctx
    # --- top rocket (behind the body)
    capsule(ctx, [(-86.0, -19.4), (-79.0, -24.6), (-63.0, -26.4), (-63.0, -13.0), (-78.6, -14.6)], ROCKET_RED, 0.12, 1.2, 0, -25, 0, -13)
    capsule(ctx, [(-64.4, -27.4), (-41.0, -27.4), (-38.6, -19.6), (-41.0, -11.8), (-64.4, -11.8)], ROCKET_RED, 0.16, 1.25, 0, -28, 0, -11)
    capsule(ctx, [(-70.0, -26.4), (-66.2, -26.6), (-66.0, -12.8), (-69.8, -13.0)], CREAM, 0.1, 0.95, 0, -27, 0, -12)
    capsule(ctx, [(-46.4, -27.8), (-41.6, -27.8), (-39.6, -19.6), (-41.6, -11.4), (-46.4, -11.4)], CREAM, 0.12, 1.0, 0, -28, 0, -11)
    gloss_streak(ctx, [(-77.0, -23.2), (-66.0, -24.6)], 1.0, 0.48)
    gloss_streak(ctx, [(-62.0, -25.4), (-44.0, -25.6)], 1.05, 0.5)
    gloss_streak(ctx, [(-58.0, -23.2), (-44.0, -23.4)], 0.45, 0.75)
    circle(ctx, -84.2, -19.4, 0.95)
    ctx.set_source_rgba(*rgb("#5c0507"))
    ctx.fill()
    # --- main shell
    body_fill(ctx, MUSTANG1_BODY, 0.2, PURPLE_STOPS, 0, -24, 0, 29)
    with_clip(ctx, MUSTANG1_BODY, 0.2, lambda: _mustang1_shell(ctx))
    # --- rear louvres and glass
    for i in range(4):
        x0 = -37.4 + i * 3.8
        y0 = -16.6 + i * 0.6
        lv = [(x0, y0), (x0 + 2.0, y0 - 0.4), (x0 + 3.4, y0 + 5.2), (x0 + 1.4, y0 + 5.6)]
        smooth_poly(ctx, lv, 0.14)
        fill_stroke(ctx, rgb("#1c0a24"), INK, 0.55)
    glass_pane(ctx, [(-19.6, -17.4), (-16.6, -20.0), (0.6, -20.8), (8.2, -17.6), (17.6, -8.4), (16.4, -6.6),
                     (-17.0, -6.6), (-20.4, -10.4)], 0.22,
               grad=[(0.0, rgb("#1d2635")), (0.45, rgb("#66768f")), (1.0, rgb("#cfd9e6"))],
               frame=rgb("#c9bfd4"), gloss_pts=[(-14.0, -18.2), (-2.0, -19.2), (6.6, -16.4)])
    ctx.move_to(1.6, -20.6)
    ctx.line_to(1.2, -6.8)
    ctx.set_line_width(1.0)
    ctx.set_source_rgba(*INK)
    ctx.stroke()
    # door seams
    ctx.move_to(-21.6, -6.4)
    ctx.curve_to(-23.4, 4.0, -23.2, 16.0, -21.6, 28.2)
    ctx.set_line_width(0.55)
    ctx.set_source_rgba(0.12, 0.03, 0.2, 0.72)
    ctx.stroke()
    ctx.move_to(18.6, -6.6)
    ctx.curve_to(20.8, 2.0, 20.6, 14.0, 19.4, 28.0)
    ctx.set_line_width(0.55)
    ctx.set_source_rgba(0.12, 0.03, 0.2, 0.72)
    ctx.stroke()
    # --- flames (yellow to red)
    red = [(8.0, -4.6), (26.0, -7.2), (44.0, -6.6), (60.0, -4.6), (66.0, -1.0), (56.0, 0.2), (63.0, 4.6), (50.0, 3.6),
           (54.0, 9.6), (41.0, 5.4), (44.0, 11.4), (30.0, 5.4), (33.0, 10.6), (21.0, 4.6), (12.0, 7.4), (6.0, 2.4)]
    flame(ctx, red, [(0.0, rgb("#ff3a10")), (0.5, rgb("#e32c06")), (1.0, rgb("#b81406"))], 0.2, 6, 4, 62, -2)
    orange = [(-16.0, -3.6), (2.0, -6.6), (20.0, -4.6), (35.0, -2.4), (28.0, 1.6), (37.0, 6.0), (24.0, 4.6),
              (28.0, 10.4), (16.0, 5.0), (17.0, 11.4), (6.0, 4.6), (-2.0, 7.0), (-10.0, 3.2), (-21.0, 2.4), (-10.0, 0.2)]
    flame(ctx, orange, [(0.0, rgb("#ffd21c")), (0.45, rgb("#ff9a12")), (1.0, rgb("#ff5a0c"))], 0.2, -20, 0, 36, 5)
    yellow = [(-40.0, -4.0), (-24.0, -7.4), (-6.0, -6.0), (8.0, -3.2), (0.0, -0.4), (8.0, 3.4), (-6.0, 2.2),
              (-2.0, 6.6), (-14.0, 2.2), (-28.0, 1.6), (-36.0, 2.6), (-27.0, -1.0)]
    flame(ctx, yellow, [(0.0, rgb("#fff45c")), (0.5, rgb("#fcef00")), (1.0, rgb("#ffb40e"))], 0.2, -38, 0, 8, 4)
    # --- lights and bumpers
    capsule(ctx, [(-84.2, -5.6), (-79.8, -6.2), (-79.2, 6.4), (-83.6, 6.8)],
            [(0.0, rgb("#fff27a")), (0.5, rgb("#ffc21c")), (1.0, rgb("#ff7d12"))], 0.18, 0.95, 0, -6, 0, 7)
    capsule(ctx, [(-82.0, 11.8), (-73.0, 12.4), (-69.6, 15.2), (-70.4, 19.8), (-78.6, 20.0), (-82.4, 15.8)],
            CHROME, 0.38, 1.15, -82, 12, -72, 20)
    capsule(ctx, [(71.4, 14.0), (80.0, 11.4), (82.4, 14.4), (81.4, 19.0), (76.0, 22.8), (70.8, 22.0), (70.6, 17.4)],
            CHROME, 0.34, 1.15, 72, 12, 82, 23)
    capsule(ctx, [(78.6, 6.8), (83.2, 5.2), (84.6, 8.6), (82.2, 12.6), (78.4, 11.6)],
            [(0.0, rgb("#fff36a")), (0.5, rgb("#ffc41c")), (1.0, rgb("#ff7c12"))], 0.2, 0.9, 0, 5, 0, 13)
    # hood scoop line
    ctx.move_to(46.0, -10.4)
    ctx.curve_to(54.0, -12.6, 64.0, -10.8, 71.0, -6.6)
    ctx.set_line_width(0.8)
    ctx.set_source_rgba(0.14, 0.03, 0.22, 0.8)
    ctx.stroke()
    # --- wheel arches
    cut_arches(ctx, "mustang1")


def _mustang1_shell(ctx):
    ctx.set_source_rgba(0.18, 0.04, 0.28, 0.42)
    rocker = [(-24.0, 19.5), (0.0, 20.6), (18.0, 20.6), (21.0, 19.0), (65.0, 19.0), (65.0, 29.0), (-24.0, 29.0)]
    smooth_poly(ctx, rocker, 0.16)
    ctx.fill()
    gloss_streak(ctx, [(-80.0, -8.8), (-62.0, -10.6), (-46.0, -9.6), (-34.0, -14.6), (-24.0, -20.4), (-10.0, -22.6), (2.0, -22.2), (11.0, -18.6)], 1.35, 0.58, rgb("#f2c8ff"))
    gloss_streak(ctx, [(29.0, -9.6), (46.0, -9.6), (62.0, -8.0), (74.0, -4.8), (80.0, 0.0)], 1.25, 0.58, rgb("#f2c8ff"))
    gloss_streak(ctx, [(35.0, -10.0), (52.0, -10.2), (66.0, -8.2)], 0.45, 0.8, (1, 1, 1))
    gloss_streak(ctx, [(-74.0, 16.4), (-74.0, 2.0), (-78.0, -6.0)], 0.85, 0.35, rgb("#e3a8ff"))


# ---------------------------------------------------------------- Mustang MK2 (green, flames)

MUSTANG2_BODY = [
    (-79, -10.5), (-76, -13), (-62, -14), (-48, -14), (-40, -18), (-30, -22.5), (-16, -25.3), (0, -25.5),
    (8, -23), (17, -17), (24, -10.5), (36, -9.8), (50, -8.5), (62, -6.5), (72, -4.5), (77.5, 0),
    (77, 7), (75, 12), (71, 15.5), (66, 21), (60, 24.6), (40, 25.2), (10, 25.2), (-20, 25.2), (-27, 21),
    (-54, 20.5), (-60, 23), (-72, 20), (-77, 15), (-78.5, 8), (-79, 0), (-79.5, -6),
]


def draw_mustang2(c):
    ctx = c.ctx
    body_fill(ctx, MUSTANG2_BODY, 0.2, [(0.0, rgb("#7be45a")), (0.28, rgb("#3fc22f")), (0.62, rgb("#249d22")), (1.0, rgb("#0a4f16"))], 0, -25, 0, 26)
    with_clip(ctx, MUSTANG2_BODY, 0.2, lambda: _mustang2_shell(ctx))
    # --- rear louvres + glass
    for i in range(4):
        x0 = -42.2 + i * 3.8
        y0 = -21.4 + i * 0.7
        lv = [(x0, y0), (x0 + 2.0, y0 - 0.4), (x0 + 3.4, y0 + 5.0), (x0 + 1.4, y0 + 5.4)]
        smooth_poly(ctx, lv, 0.14)
        fill_stroke(ctx, rgb("#0c2a10"), INK, 0.55)
    glass_pane(ctx, [(-25.4, -21.4), (-22.4, -23.2), (-8.6, -23.2), (-1.0, -21.2), (8.0, -16.6), (17.0, -8.6),
                     (15.4, -7.2), (-22.0, -7.4), (-25.8, -13.4)], 0.22,
               grad=[(0.0, rgb("#1b2532")), (0.45, rgb("#63748c")), (1.0, rgb("#cfd9e6"))],
               frame=rgb("#c4ced4"), gloss_pts=[(-18.0, -20.4), (-6.0, -21.2), (4.0, -17.2)])
    ctx.move_to(-6.8, -23.0)
    ctx.line_to(-7.4, -7.6)
    ctx.set_line_width(1.0)
    ctx.set_source_rgba(*INK)
    ctx.stroke()
    # door seams
    ctx.move_to(-27.4, -6.0)
    ctx.curve_to(-29.6, 4.0, -29.4, 15.0, -27.2, 24.6)
    ctx.set_line_width(0.55)
    ctx.set_source_rgba(0.03, 0.2, 0.07, 0.75)
    ctx.stroke()
    ctx.move_to(19.6, -8.0)
    ctx.curve_to(21.0, 2.0, 20.6, 14.0, 19.6, 24.6)
    ctx.set_line_width(0.55)
    ctx.set_source_rgba(0.03, 0.2, 0.07, 0.75)
    ctx.stroke()
    # --- flames: yellow -> orange -> pink -> magenta
    magenta = [(26.0, 1.6), (36.0, -2.4), (44.0, 1.6), (48.0, -1.0), (46.0, 4.4), (30.0, 12.0), (12.0, 16.4), (22.0, 9.0), (10.0, 10.6), (30.0, 3.0), (20.0, 3.4)]
    flame(ctx, magenta, [(0.0, rgb("#ff7ec2")), (0.45, rgb("#e32ad8")), (1.0, rgb("#a417e8"))], 0.2, 10, 2, 48, 4)
    pink = [(-4.0, 2.0), (14.0, -2.6), (30.0, -0.6), (42.0, 0.4), (34.0, 3.4), (44.0, 5.4), (26.0, 6.2), (30.0, 10.4), (12.0, 6.2), (0.0, 10.0), (-8.0, 6.4)]
    flame(ctx, pink, [(0.0, rgb("#ffd21c")), (0.35, rgb("#ff8a6a")), (0.8, rgb("#ff5a9c")), (1.0, rgb("#ff3ab2"))], 0.2, -8, 2, 40, 6)
    orange = [(-28.0, -3.4), (-10.0, -6.4), (6.0, -4.4), (18.0, -1.4), (10.0, 2.0), (18.0, 5.4), (2.0, 3.6), (6.0, 8.6), (-8.0, 3.6), (-22.0, 2.2), (-16.0, -0.4)]
    flame(ctx, orange, [(0.0, rgb("#fff45c")), (0.45, rgb("#ffb01c")), (1.0, rgb("#ff7a10"))], 0.2, -26, 0, 16, 5)
    yellow = [(-58.0, -6.4), (-42.0, -9.4), (-26.0, -8.4), (-12.0, -6.4), (-20.0, -3.6), (-6.0, -1.4), (-16.0, 0.6), (-26.0, 2.6), (-31.0, 6.6), (-35.0, 1.2), (-48.0, 1.8), (-43.0, -2.2)]
    flame(ctx, yellow, [(0.0, rgb("#fff987")), (0.5, rgb("#f8e81c")), (1.0, rgb("#ffb80e"))], 0.2, -56, -8, -10, 2)
    # hood vent + seams
    ellipse(ctx, 1.4, -5.2, 3.6, 1.3, -0.12)
    fill_stroke(ctx, lin_grad(-6, -7, 4, -4, [(0.0, rgb("#e6edf2")), (0.5, rgb("#98a5b0")), (1.0, rgb("#5e6a74"))]), INK, 0.9)
    ctx.move_to(20.0, -8.4)
    ctx.curve_to(36.0, -11.4, 56.0, -10.4, 72.0, -5.8)
    ctx.set_line_width(0.55)
    ctx.set_source_rgba(0.03, 0.2, 0.07, 0.75)
    ctx.stroke()
    # --- lights and bumpers
    capsule(ctx, [(74.6, 2.0), (78.8, 0.8), (79.6, 6.2), (78.4, 9.4), (74.8, 7.8)],
            [(0.0, rgb("#fff36a")), (0.5, rgb("#ffc41c")), (1.0, rgb("#ff7c12"))], 0.2, 0.9, 0, 1, 0, 10)
    capsule(ctx, [(-79.4, 8.4), (-69.0, 9.4), (-62.0, 13.6), (-61.6, 19.6), (-69.0, 20.8), (-78.4, 15.6)],
            CHROME, 0.24, 1.15, -79, 9, -62, 21)
    capsule(ctx, [(58.8, 18.6), (66.0, 15.2), (75.4, 14.2), (76.6, 19.0), (70.8, 21.6), (60.4, 23.8), (56.6, 22.6)],
            CHROME, 0.24, 1.15, 60, 14, 76, 24)
    cut_arches(ctx, "mustang2")


def _mustang2_shell(ctx):
    ctx.set_source_rgba(0.02, 0.16, 0.05, 0.5)
    rocker = [(-26.0, 18.6), (-4.0, 19.4), (16.0, 19.4), (20.0, 17.6), (62.0, 17.2), (60.0, 26.0), (-26.0, 26.0)]
    smooth_poly(ctx, rocker, 0.16)
    ctx.fill()
    gloss_streak(ctx, [(-76.0, -9.4), (-62.0, -12.4), (-48.0, -12.4), (-38.0, -16.6), (-28.0, -21.0), (-14.0, -23.6), (0.0, -23.8), (8.0, -21.6)], 1.3, 0.55, rgb("#d6ffc0"))
    gloss_streak(ctx, [(25.0, -9.2), (42.0, -8.6), (58.0, -6.8), (71.0, -4.2), (76.0, 0.0)], 1.2, 0.55, rgb("#d6ffc0"))
    gloss_streak(ctx, [(30.0, -9.0), (48.0, -8.8), (64.0, -6.2)], 0.45, 0.78, (1, 1, 1))
    gloss_streak(ctx, [(-74.0, 8.0), (-74.0, -2.0), (-77.0, -8.0)], 0.8, 0.32, rgb("#d6ffc0"))


# ---------------------------------------------------------------- Humvee (humvy1 short cab, humvy2 pickup)

HUMVY_STOPS = [(0.0, rgb("#e6ff62")), (0.24, rgb("#b9ea2a")), (0.6, rgb("#8fc814")), (1.0, rgb("#4c7608"))]
OLIVE = rgb("#2e3521")

HUMVY2_BODY = [
    (-87, -9.5), (-44, -9.5), (-42.5, -19.5), (-22, -23.5), (-14, -21.5), (14, -21.5), (20, -18.5),
    (26, -6.5), (40, -6), (60, -4.5), (74, -2.5), (79, 2.5), (80, 9), (76, 11), (74, 16), (74, 36.5),
    (20, 36.5), (-30, 36.5), (-87, 36.5), (-88, 20), (-88, 0),
]
HUMVY1_BODY = [
    (-87, -9.5), (-44, -9.5), (-35, -27.5), (16, -27.5), (21, -24.5), (26, -8.5), (40, -8), (60, -6.5),
    (74, -4.5), (79, -1), (81, 5), (78, 9), (74, 12), (74, 28.3), (20, 28.3), (-30, 28.3), (-87, 28.3),
    (-88, 14), (-88, 0),
]


def draw_humvee(c, tall):
    ctx = c.ctx
    dy = 0.0 if tall else -8.0
    body = HUMVY2_BODY if tall else HUMVY1_BODY
    bottom = 36.5 if tall else 28.3
    # --- roll cage behind the cab
    cage = [(-86.0, -12.5 + dy), (-36.0, -22.0 + dy)] if tall else [(-86.0, -12.5), (-35.0, -27.0)]
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    for (ax, ay), (bx, by) in [(cage[0], cage[1]), ((-76.0, -18.5 + dy), (-76.0, -9.0 + dy)), ((-80.5, -15.5 + dy), (-80.5, -9.0 + dy))]:
        ctx.move_to(ax, ay)
        ctx.line_to(bx, by)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(3.8)
        ctx.stroke()
        ctx.move_to(ax, ay - 0.7)
        ctx.line_to(bx, by - 0.7)
        ctx.set_source_rgba(0.6, 0.64, 0.7, 0.9)
        ctx.set_line_width(0.95)
        ctx.stroke()
    ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    # --- roof bubble (humvy2 only)
    if tall:
        capsule(ctx, [(-37.5, -21.0), (-34.0, -28.4), (-26.0, -28.4), (-22.5, -21.0)], HUMVY_STOPS, 0.2, 1.3, 0, -28, 0, -21)
        circle(ctx, -30.0, -32.4, 5.6)
        ctx.set_source(lin_grad(-34, -38, -26, -27, [(0.0, rgb("#e9ff6a")), (0.45, rgb("#b4e626")), (1.0, rgb("#5f940c"))]))
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(1.35)
        ctx.stroke()
        circle(ctx, -30.0, -32.4, 2.7)
        ctx.set_source_rgba(0.16, 0.24, 0.04, 0.85)
        ctx.set_line_width(0.9)
        ctx.stroke()
        arc_stroke(ctx, -30.0, -32.4, 4.2, 3.5, 4.9, rgb("#fbffd0"), 0.8)
    # --- main shell
    body_fill(ctx, body, 0.16, HUMVY_STOPS, 0, -24, 0, bottom, 1.5)
    with_clip(ctx, body, 0.16, lambda: _humvee_shell(ctx, dy, tall, bottom))
    # --- windows
    if tall:
        win = (-28.0, -19.5, 13.0, -4.5)
        qwin = [(16.4, -18.4), (21.8, -16.4), (24.4, -7.0), (16.4, -7.0)]
    else:
        win = (-28.0, -24.5, 12.0, -8.5)
        qwin = [(15.0, -23.0), (20.4, -21.2), (23.6, -10.0), (15.0, -10.0)]
    _humvee_window(ctx, win)
    smooth_poly(ctx, qwin, 0.14)
    ctx.set_source(lin_grad(16, -22, 24, -8, [(0.0, rgb("#3a4354")), (0.5, rgb("#8d9bb0")), (1.0, rgb("#d6dfea"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.25)
    ctx.stroke()
    # --- door seams, creases, handle, fuel cap
    ctx.set_line_width(0.6)
    ctx.set_source_rgba(0.1, 0.18, 0.03, 0.8)
    for pts in [[(-44.0, -9.0 + dy), (-44.0, 4.0 + dy)], [(-22.0, -4.0 + dy), (-22.0, bottom - 1.0)],
                [(20.0, -6.0 + dy), (20.0, bottom - 1.0)], [(-44.0, 2.0 + dy), (20.0, 2.0 + dy)],
                [(26.0, -4.0 + dy), (72.0, 1.0 + dy)], [(-86.0, -2.0 + dy), (-44.0, -2.0 + dy)]]:
        ctx.move_to(*pts[0])
        ctx.line_to(*pts[1])
        ctx.stroke()
    capsule(ctx, [(-15.0, -4.4 + dy), (-3.0, -4.4 + dy), (-3.0, -1.0 + dy), (-15.0, -1.0 + dy)], CHROME, 0.3, 0.95, -15, -5 + dy, -3, -1 + dy)
    circle(ctx, -36.5, 16.5 + dy, 4.4)
    ctx.set_source(lin_grad(-41, 12 + dy, -32, 21 + dy, [(0.0, rgb("#f4f6f8")), (0.5, rgb("#aab3bd")), (1.0, rgb("#5c6670"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.1)
    ctx.stroke()
    circle(ctx, -36.5, 16.5 + dy, 2.4)
    ctx.set_source_rgba(0.2, 0.24, 0.3, 0.8)
    ctx.set_line_width(0.7)
    ctx.stroke()
    # --- red flames on the door / front fender
    _humvee_flames(ctx, dy)
    # --- amber indicator
    circle(ctx, 76.6, 4.6 + dy, 2.7)
    ctx.set_source(lin_grad(74, 2 + dy, 79, 8 + dy, [(0.0, rgb("#fff27a")), (0.5, rgb("#ffb41c")), (1.0, rgb("#ff6a0a"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.0)
    ctx.stroke()
    # --- rear bumper
    capsule(ctx, [(-89.5, 17.0 + dy), (-80.5, 17.0 + dy), (-80.0, 27.0 + dy), (-89.0, 27.0 + dy)],
            [(0.0, rgb("#f2f4f6")), (0.45, rgb("#a9b1bb")), (1.0, rgb("#5a636d"))], 0.22, 1.25, -89, 17 + dy, -80, 27 + dy)
    ctx.rectangle(-87.4, 19.6 + dy, 4.6, 4.6)
    ctx.set_source_rgba(0.2, 0.24, 0.28, 0.55)
    ctx.fill()
    # --- front bumper block and brush guard
    capsule(ctx, [(76.0, 21.0 + dy), (84.0, 21.0 + dy), (84.0, 29.0 + dy), (76.0, 29.0 + dy)],
            [(0.0, rgb("#f2f4f6")), (0.45, rgb("#a9b1bb")), (1.0, rgb("#5a636d"))], 0.22, 1.25, 76, 21 + dy, 84, 29 + dy)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    ctx.move_to(79.0, 3.0 + dy)
    ctx.line_to(86.0, 2.4 + dy)
    ctx.curve_to(88.6, 2.6 + dy, 89.0, 5.0 + dy, 89.0, 8.0 + dy)
    ctx.line_to(89.0, 17.0 + dy)
    ctx.curve_to(89.0, 21.0 + dy, 86.0, 25.0 + dy, 80.0, 30.0 + dy)
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(3.8)
    ctx.stroke()
    ctx.move_to(79.0, 2.3 + dy)
    ctx.line_to(86.0, 1.7 + dy)
    ctx.curve_to(88.0, 1.9 + dy, 88.2, 4.4 + dy, 88.2, 7.0 + dy)
    ctx.line_to(88.2, 17.0 + dy)
    ctx.curve_to(88.2, 20.6 + dy, 85.6, 24.2 + dy, 80.2, 28.8 + dy)
    ctx.set_source_rgba(0.58, 0.63, 0.69, 0.9)
    ctx.set_line_width(0.95)
    ctx.stroke()
    capsule(ctx, [(76.6, 9.6 + dy), (81.6, 9.6 + dy), (81.6, 20.6 + dy), (76.6, 20.6 + dy)],
            [(0.0, rgb("#eef1f4")), (0.45, rgb("#a9b1bb")), (1.0, rgb("#5a636d"))], 0.2, 1.1, 76, 9 + dy, 82, 21 + dy)
    ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    # --- wheel arches
    cut_arches(ctx, "humvy")


def _humvee_shell(ctx, dy, tall, bottom):
    # dark olive wheel tubs
    for x0, x1 in [(-90.0, -24.0), (22.0, 78.0)]:
        ctx.rectangle(x0, 6.0 + dy, x1 - x0, bottom - (6.0 + dy) + 2.0)
        ctx.set_source(lin_grad(0, 6 + dy, 0, bottom, [(0.0, rgb("#3a4228")), (0.5, OLIVE), (1.0, rgb("#1c2114"))]))
        ctx.fill()
    # lime sill between the tubs
    ctx.rectangle(-24.0, 4.0 + dy, 46.0, bottom - (4.0 + dy) + 2.0)
    ctx.set_source(lin_grad(0, 4 + dy, 0, bottom, [(0.0, rgb("#a6dc1e")), (0.6, rgb("#7fb60f")), (1.0, rgb("#3f6606"))]))
    ctx.fill()
    # grey step bar under the door
    capsule(ctx, [(-22.0, bottom - 6.0), (12.0, bottom - 6.0), (13.0, bottom - 0.6), (-23.0, bottom - 0.6)],
            [(0.0, rgb("#eef1f4")), (0.45, rgb("#a9b1bb")), (1.0, rgb("#5a636d"))], 0.16, 1.1, 0, bottom - 6, 0, bottom)
    # highlights along the shoulder and hood
    gloss_streak(ctx, [(-84.0, -8.0 + dy), (-46.0, -8.0 + dy)], 1.3, 0.62, rgb("#f6ffc0"))
    gloss_streak(ctx, [(-40.0, -16.0 + dy), (-24.0, -20.4 + dy), (-12.0, -19.6 + dy), (12.0, -19.6 + dy), (18.0, -16.6 + dy)], 1.3, 0.62, rgb("#f6ffc0"))
    gloss_streak(ctx, [(28.0, -5.0 + dy), (46.0, -4.4 + dy), (62.0, -3.0 + dy), (74.0, -1.0 + dy)], 1.25, 0.6, rgb("#f6ffc0"))
    gloss_streak(ctx, [(30.0, -4.4 + dy), (50.0, -3.6 + dy), (66.0, -2.0 + dy)], 0.45, 0.8, (1, 1, 1))
    gloss_streak(ctx, [(-84.0, 4.0 + dy), (-46.0, 4.0 + dy)], 0.5, 0.5, rgb("#e6ff8a"))
    # latch on the rear panel
    ctx.rectangle(-75.0, -5.4 + dy, 6.0, 2.8)
    ctx.set_source_rgba(0.1, 0.16, 0.03, 0.7)
    ctx.fill()


def _humvee_window(ctx, win):
    x0, y0, x1, y1 = win
    rounded_rect(ctx, x0 - 1.1, y0 - 1.1, (x1 - x0) + 2.2, (y1 - y0) + 2.2, 2.4)
    ctx.set_source_rgba(*INK)
    ctx.fill()
    rounded_rect(ctx, x0, y0, x1 - x0, y1 - y0, 1.8)
    ctx.set_source(lin_grad(x0, y0, x1, y1, [(0.0, rgb("#2a3242")), (0.4, rgb("#7c8ba2")), (0.75, rgb("#c3cfdd")), (1.0, rgb("#e9eff5"))]))
    ctx.fill()
    ctx.save()
    rounded_rect(ctx, x0, y0, x1 - x0, y1 - y0, 1.8)
    ctx.clip()
    gloss_streak(ctx, [(x0 + 3.0, y0 + 4.6), (x0 + 20.0, y0 + 2.2)], 1.4, 0.55, (1, 1, 1))
    gloss_streak(ctx, [(x0 + 4.0, y0 + 8.0), (x0 + 12.0, y0 + 6.8)], 0.5, 0.6, (1, 1, 1))
    ctx.restore()


def _humvee_flames(ctx, dy):
    dark = [(47.0, 2.0 + dy), (41.0, 3.6 + dy), (45.0, 6.6 + dy), (36.0, 7.4 + dy), (42.0, 10.6 + dy),
            (31.0, 11.4 + dy), (38.0, 14.6 + dy), (26.0, 15.4 + dy), (34.0, 18.6 + dy), (22.0, 19.6 + dy),
            (31.0, 22.6 + dy), (19.0, 23.6 + dy), (29.0, 26.6 + dy), (18.0, 27.6 + dy), (28.0, 30.6 + dy),
            (17.0, 32.0 + dy), (27.0, 34.4 + dy), (20.0, 37.0 + dy), (48.0, 37.0 + dy), (48.0, 2.0 + dy)]
    flame(ctx, dark, [(0.0, rgb("#e01a12")), (0.5, rgb("#b00c0a")), (1.0, rgb("#6e0406"))], 0.34, 20, 4 + dy, 48, 30 + dy)
    mid = [(46.0, 4.0 + dy), (42.0, 6.0 + dy), (44.0, 8.6 + dy), (37.0, 9.6 + dy), (42.0, 12.6 + dy),
           (33.0, 13.6 + dy), (39.0, 16.6 + dy), (29.0, 17.6 + dy), (36.0, 20.6 + dy), (25.0, 21.6 + dy),
           (33.0, 24.6 + dy), (23.0, 25.6 + dy), (31.0, 28.6 + dy), (22.0, 29.6 + dy), (30.0, 32.6 + dy),
           (24.0, 35.0 + dy), (46.0, 35.0 + dy), (46.0, 4.0 + dy)]
    flame(ctx, mid, [(0.0, rgb("#ff5a2a")), (0.5, rgb("#e8200e")), (1.0, rgb("#a80a08"))], 0.34, 24, 6 + dy, 46, 30 + dy)
    hot = [(44.0, 8.0 + dy), (41.0, 10.6 + dy), (42.0, 12.6 + dy), (37.0, 14.0 + dy), (40.0, 16.6 + dy),
           (33.0, 18.0 + dy), (37.0, 20.6 + dy), (30.0, 22.0 + dy), (35.0, 24.6 + dy), (28.0, 26.0 + dy),
           (34.0, 28.6 + dy), (29.0, 31.0 + dy), (44.0, 31.0 + dy), (44.0, 8.0 + dy)]
    flame(ctx, hot, [(0.0, rgb("#ffb03a")), (0.6, rgb("#ff5a1c")), (1.0, rgb("#d8140c"))], 0.34, 30, 8 + dy, 44, 30 + dy)


# ---------------------------------------------------------------- Police cruiser

POLICE_BODY = [
    (-74, -6.5), (-70, -7.5), (-36, -8.5), (-21, -16.5), (-4, -19.7), (9.5, -19.7), (17, -17.5), (25, -8.5),
    (42, -9.5), (50, -6.5), (72, -4.5), (77, -0.5), (77.5, 6), (76, 11), (77, 14), (72, 22), (66, 25.5),
    (55, 25.5), (40, 25.5), (28, 24.5), (10, 24.5), (-20, 24.5), (-28, 24.5), (-50, 22.5), (-70, 20.5),
    (-75.5, 15), (-77.5, 8), (-75, 2), (-74.5, -3),
]
POLICE_BLUE = [(0.0, rgb("#5aa8ff")), (0.3, rgb("#2a52e0")), (0.65, rgb("#1a1fa8")), (1.0, rgb("#0c0a5e"))]


def draw_police(c):
    ctx = c.ctx
    # --- light bar (behind the roof line)
    rounded_rect(ctx, -7.4, -20.8, 17.6, 2.6, 0.8)
    fill_stroke(ctx, rgb("#1b1d24"), INK, 1.0)
    # --- main shell
    body_fill(ctx, POLICE_BODY, 0.2, [(0.0, rgb("#ffffff")), (0.45, rgb("#e6eaf2")), (1.0, rgb("#9aa3b8"))], 0, -20, 0, 26)
    with_clip(ctx, POLICE_BODY, 0.2, lambda: _police_paint(ctx))
    # --- glass
    glass_pane(ctx, [(-19.6, -15.6), (-6.6, -18.2), (-6.6, -4.4), (-22.0, -4.4)], 0.14,
               grad=[(0.0, rgb("#2a3344")), (0.5, rgb("#7c8ca2")), (1.0, rgb("#d2dce8"))], frame=INK, line_w=1.3,
               gloss_pts=[(-17.0, -13.4), (-9.0, -15.6)])
    glass_pane(ctx, [(-3.4, -18.4), (9.4, -18.6), (16.6, -16.8), (23.4, -8.6), (21.4, -4.4), (-3.4, -4.4)], 0.14,
               grad=[(0.0, rgb("#2a3344")), (0.5, rgb("#7c8ca2")), (1.0, rgb("#d2dce8"))], frame=INK, line_w=1.3,
               gloss_pts=[(-1.0, -16.4), (10.0, -16.8), (17.0, -13.0)])
    ctx.move_to(9.6, -18.4)
    ctx.line_to(9.0, -4.6)
    ctx.set_line_width(1.2)
    ctx.set_source_rgba(*INK)
    ctx.stroke()
    # --- light bar lenses
    rounded_rect(ctx, -5.6, -27.8, 7.0, 7.4, 1.5)
    ctx.set_source(lin_grad(0, -28, 0, -20, [(0.0, rgb("#ffb09a")), (0.35, rgb("#ff3a1c")), (1.0, rgb("#b80c08"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.35)
    ctx.stroke()
    rounded_rect(ctx, 1.4, -27.8, 7.2, 7.4, 1.5)
    ctx.set_source(lin_grad(0, -28, 0, -20, [(0.0, rgb("#9ad0ff")), (0.35, rgb("#1f6cff")), (1.0, rgb("#0a2ab8"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.35)
    ctx.stroke()
    gloss_streak(ctx, [(-4.4, -26.4), (0.2, -26.6)], 0.9, 0.6, (1, 1, 1))
    gloss_streak(ctx, [(2.6, -26.4), (7.2, -26.6)], 0.9, 0.6, (1, 1, 1))
    # --- door seams and handle
    ctx.set_line_width(0.6)
    ctx.set_source_rgba(0.05, 0.06, 0.2, 0.75)
    for pts in [[(-40.0, -7.0), (-40.0, 24.0)], [(25.0, -8.0), (25.0, 24.0)], [(-36.0, -8.2), (-36.0, -2.0)]]:
        ctx.move_to(*pts[0])
        ctx.line_to(*pts[1])
        ctx.stroke()
    capsule(ctx, [(12.4, -2.0), (20.4, -2.0), (20.4, 0.6), (12.4, 0.6)], CHROME, 0.3, 0.85, 12, -2, 20, 1)
    # --- hood creases
    ctx.set_line_width(0.55)
    ctx.set_source_rgba(0.04, 0.05, 0.24, 0.7)
    ctx.move_to(27.0, -6.6)
    ctx.curve_to(42.0, -8.4, 58.0, -6.6, 72.0, -3.4)
    ctx.stroke()
    ctx.move_to(30.0, -3.6)
    ctx.curve_to(44.0, -5.0, 58.0, -3.6, 70.0, -0.6)
    ctx.stroke()
    # --- badge on the white door
    _police_badge(ctx, 2.0, 9.0)
    # --- lettering
    _police_text(ctx, -62.0, -0.6, 5.4, rgb("#f4f7ff"), -0.04)
    _police_text(ctx, 2.0, 1.6, 3.3, rgb("#ffc21a"), 0.0, center=True)
    # --- lamps and bumpers
    capsule(ctx, [(74.6, 2.2), (77.4, 2.0), (77.8, 9.4), (75.0, 9.8)],
            [(0.0, rgb("#fffbd0")), (0.5, rgb("#ffe04a")), (1.0, rgb("#ff9a1c"))], 0.2, 0.9, 0, 2, 0, 10)
    capsule(ctx, [(-77.6, 7.6), (-68.0, 8.6), (-67.0, 19.4), (-70.6, 21.2), (-76.0, 15.6), (-78.2, 9.4)],
            CHROME, 0.3, 1.2, -78, 8, -68, 21)
    capsule(ctx, [(54.6, 25.6), (70.4, 25.8), (77.6, 14.4), (77.2, 10.8), (73.6, 11.4), (69.6, 19.4), (54.6, 22.8)],
            CHROME, 0.26, 1.2, 56, 11, 76, 26)
    # --- wheel arches
    cut_arches(ctx, "police")


def _police_paint(ctx):
    # rear blue fender
    smooth_poly(ctx, [(-82.0, -12.0), (-38.5, -12.0), (-38.5, 26.0), (-82.0, 26.0)], 0.1)
    ctx.set_source(lin_grad(0, -10, 0, 26, POLICE_BLUE))
    ctx.fill()
    # front blue fender, hood and nose
    smooth_poly(ctx, [(25.0, -12.0), (82.0, -12.0), (82.0, 30.0), (25.0, 30.0)], 0.1)
    ctx.set_source(lin_grad(0, -10, 0, 26, POLICE_BLUE))
    ctx.fill()
    # white roof and pillars
    smooth_poly(ctx, [(-36.0, -8.0), (-21.0, -16.5), (-4.0, -19.7), (9.5, -19.7), (17.0, -17.5), (25.0, -8.5), (25.0, -6.0), (-36.0, -6.0)], 0.12)
    ctx.set_source(lin_grad(0, -20, 0, -6, [(0.0, rgb("#ffffff")), (0.6, rgb("#e3e8f0")), (1.0, rgb("#b6bfd0"))]))
    ctx.fill()
    # white door panel with soft edges
    smooth_poly(ctx, [(-39.0, -8.5), (26.0, -8.5), (26.0, 26.0), (-42.0, 26.0), (-40.5, 8.0), (-39.0, -2.0)], 0.1)
    ctx.set_source(lin_grad(0, -8, 0, 26, [(0.0, rgb("#ffffff")), (0.5, rgb("#eef1f6")), (1.0, rgb("#aab3c6"))]))
    ctx.fill()
    # blue belt stripe across the door top
    smooth_poly(ctx, [(-39.0, -8.5), (26.0, -8.5), (26.0, -5.0), (-39.0, -5.0)], 0.05)
    ctx.set_source(lin_grad(0, -8, 0, -4, [(0.0, rgb("#2a52e0")), (1.0, rgb("#1a1fa8"))]))
    ctx.fill()
    # highlights
    gloss_streak(ctx, [(-73.0, -5.4), (-42.0, -6.4)], 1.2, 0.5, rgb("#bfe0ff"))
    gloss_streak(ctx, [(27.0, -7.6), (48.0, -8.2), (70.0, -3.8), (76.0, 0.0)], 1.2, 0.5, rgb("#bfe0ff"))
    gloss_streak(ctx, [(30.0, -6.8), (50.0, -7.0), (68.0, -3.4)], 0.45, 0.7, (1, 1, 1))
    gloss_streak(ctx, [(-70.0, 15.0), (-70.0, 4.0)], 0.8, 0.3, rgb("#bfe0ff"))
    # lower shading on the white door
    ctx.set_source_rgba(0.1, 0.14, 0.3, 0.22)
    smooth_poly(ctx, [(-40.0, 17.0), (26.0, 17.0), (26.0, 26.0), (-42.0, 26.0)], 0.1)
    ctx.fill()


def _police_badge(ctx, cx, cy):
    # gold wreath arcs
    for sgn in (-1, 1):
        ctx.save()
        ctx.translate(cx, cy)
        ctx.scale(sgn, 1)
        ctx.new_sub_path()
        ctx.arc(0, 0, 8.6, 0.3, 1.42)
        ctx.set_source_rgba(*rgb("#e6a012"))
        ctx.set_line_width(1.7)
        ctx.stroke()
        ctx.new_sub_path()
        ctx.arc(0, 0, 8.6, 0.38, 1.34)
        ctx.set_source_rgba(*rgb("#ffe36a"))
        ctx.set_line_width(0.55)
        ctx.stroke()
        ctx.restore()
    # star
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        r = 5.6 if i % 2 == 0 else 2.5
        pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
    smooth_poly(ctx, pts, 0.06)
    ctx.set_source(lin_grad(cx - 4, cy - 5, cx + 4, cy + 5, [(0.0, rgb("#fff6a0")), (0.45, rgb("#ffc61a")), (1.0, rgb("#e07a08"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(0.85)
    ctx.stroke()
    circle(ctx, cx, cy, 1.7)
    fill_stroke(ctx, rgb("#e02414"), INK, 0.6)
    # ribbon
    capsule(ctx, [(cx - 5.0, cy + 6.6), (cx + 5.0, cy + 6.6), (cx + 4.0, cy + 9.2), (cx - 4.0, cy + 9.2)],
            [(0.0, rgb("#ffe36a")), (1.0, rgb("#d88a0a"))], 0.2, 0.75, cx - 5, cy + 6, cx + 5, cy + 9)


def _police_text(ctx, x, y, size, color, rot=0.0, center=False):
    ctx.save()
    ctx.select_font_face("Arial", cairo.FONT_SLANT_ITALIC, cairo.FONT_WEIGHT_BOLD)
    ctx.set_font_size(size)
    ctx.translate(x, y)
    ctx.rotate(rot)
    if center:
        ext = ctx.text_extents("POLICE")
        ctx.move_to(-ext.width / 2.0 - ext.x_bearing, 0)
    else:
        ctx.move_to(0, 0)
    ctx.text_path("POLICE")
    ctx.set_source_rgba(color[0], color[1], color[2], 0.95)
    ctx.fill_preserve()
    ctx.set_source_rgba(0.02, 0.02, 0.1, 0.55)
    ctx.set_line_width(0.35)
    ctx.stroke()
    ctx.restore()


# ---------------------------------------------------------------- Lamborghini (yellow wedge, big wing)

LAMBO_BODY = [
    (-77, -9.5), (-72, -12), (-56, -13.5), (-44, -15.5), (-32, -16.5), (-14, -18.5), (-4, -18.2), (11.5, -18.3),
    (20, -12.5), (34, -9.5), (48, -6.5), (60, -2.5), (66, 2.5), (70, 0.5), (76, 0.5), (79.5, 5), (80.5, 12),
    (80.5, 26), (78, 28.5), (60, 28.5), (54, 28.3), (24, 28.3), (-20, 28.3), (-32, 26.5), (-60, 25.5),
    (-68, 22), (-78, 14), (-81, 8), (-81, 2), (-80, -4),
]
LAMBO_STOPS = [(0.0, rgb("#fff98a")), (0.22, rgb("#ffe20a")), (0.5, rgb("#ffb80a")), (0.78, rgb("#f08a06")), (1.0, rgb("#9a4a04"))]


def draw_lambo(c):
    ctx = c.ctx
    # --- rear wing (behind the body)
    wing = [(-80.5, -28.5), (-57.5, -19.5), (-57.5, -13.2), (-76.0, -13.8), (-80.5, -21.0)]
    smooth_poly(ctx, wing, 0.1)
    ctx.set_source(lin_grad(0, -28, 0, -13, [(0.0, rgb("#fff36a")), (0.4, rgb("#ffc21a")), (1.0, rgb("#e86a06"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.45)
    ctx.stroke()
    gloss_streak(ctx, [(-77.0, -26.0), (-60.0, -18.6)], 1.0, 0.55, rgb("#fffbd0"))
    capsule(ctx, [(-63.5, -14.5), (-57.0, -14.5), (-57.0, -7.5), (-63.5, -7.5)], BLACK_TRIM, 0.14, 1.25, -63, -14, -57, -8)
    # --- main shell
    body_fill(ctx, LAMBO_BODY, 0.18, LAMBO_STOPS, 0, -18, 0, 29)
    with_clip(ctx, LAMBO_BODY, 0.18, lambda: _lambo_shell(ctx))
    # --- glass canopy
    glass_pane(ctx, [(-30.0, -15.2), (-14.0, -17.0), (7.0, -17.2), (14.0, -13.6), (19.6, -8.6), (15.0, -7.6),
                     (-28.0, -8.6), (-32.0, -11.6)], 0.2,
               grad=[(0.0, rgb("#1d2534")), (0.45, rgb("#66768f")), (1.0, rgb("#d2dce8"))], frame=INK, line_w=1.35,
               gloss_pts=[(-24.0, -14.0), (-10.0, -15.4), (4.0, -15.2)])
    ctx.move_to(-6.0, -17.0)
    ctx.line_to(-7.0, -8.2)
    ctx.set_line_width(1.1)
    ctx.set_source_rgba(*INK)
    ctx.stroke()
    # roof scoop
    capsule(ctx, [(-18.5, -18.0), (-15.5, -21.4), (-11.5, -21.0), (-10.0, -18.0)], BLACK_TRIM, 0.16, 1.1, -18, -21, -10, -18)
    # --- door seams
    ctx.set_line_width(0.6)
    ctx.set_source_rgba(0.35, 0.16, 0.02, 0.8)
    for pts in [[(-32.0, -8.4), (-34.0, 24.0)], [(19.0, -8.0), (23.0, 24.0)], [(-2.0, -8.0), (-4.0, 24.0)]]:
        ctx.move_to(*pts[0])
        ctx.line_to(*pts[1])
        ctx.stroke()
    # --- side intake
    smooth_poly(ctx, [(-27.0, -1.4), (-9.0, 0.2), (-11.0, 6.4), (-29.0, 5.2)], 0.12)
    fill_stroke(ctx, lin_grad(0, -1, 0, 6, [(0.0, rgb("#3a3632")), (1.0, rgb("#0e0c0a"))]), INK, 1.15)
    for i in range(2):
        ctx.move_to(-24.0 + i * 5.0, 0.6 + i * 0.3)
        ctx.line_to(-25.4 + i * 5.0, 4.6 + i * 0.3)
        ctx.set_source_rgba(*rgb("#ffc21a"))
        ctx.set_line_width(1.1)
        ctx.stroke()
    # --- front fender vents
    for i in range(3):
        ctx.move_to(52.0 + i * 2.6, 8.6 + i * 0.2)
        ctx.line_to(54.6 + i * 2.6, 12.4 + i * 0.2)
        ctx.set_source_rgba(0.3, 0.14, 0.02, 0.8)
        ctx.set_line_width(0.9)
        ctx.stroke()
    # --- headlight pod
    capsule(ctx, [(70.4, 4.6), (77.4, 3.2), (79.6, 8.4), (74.2, 11.6), (70.0, 9.2)],
            [(0.0, rgb("#ffffff")), (0.45, rgb("#e6ccff")), (1.0, rgb("#8a5cf0"))], 0.2, 1.05, 70, 3, 79, 12)
    gloss_streak(ctx, [(72.0, 5.8), (76.6, 4.8)], 0.7, 0.8, (1, 1, 1))
    circle(ctx, 68.6, 1.8, 1.5)
    fill_stroke(ctx, rgb("#ffb41c"), INK, 0.8)
    # --- front splitter and rear diffuser
    smooth_poly(ctx, [(52.0, 26.2), (60.0, 24.6), (76.0, 22.2), (80.6, 19.6), (80.6, 26.0), (78.0, 28.6), (54.0, 28.6)], 0.12)
    fill_stroke(ctx, lin_grad(0, 20, 0, 29, [(0.0, rgb("#3a3632")), (1.0, rgb("#0c0a08"))]), INK, 1.25)
    gloss_streak(ctx, [(58.0, 26.2), (74.0, 23.6), (79.0, 21.4)], 0.8, 0.4, rgb("#8a8f96"))
    smooth_poly(ctx, [(-81.2, 7.6), (-78.0, 14.0), (-68.0, 22.0), (-60.0, 25.6), (-56.0, 28.6), (-66.0, 28.6), (-75.0, 21.0), (-80.0, 12.0)], 0.12)
    fill_stroke(ctx, lin_grad(0, 8, 0, 29, [(0.0, rgb("#3a3632")), (1.0, rgb("#0c0a08"))]), INK, 1.25)
    # --- wheel arches
    cut_arches(ctx, "lambo")


def _lambo_shell(ctx):
    # black engine cover on the rear quarter
    smooth_poly(ctx, [(-74.0, -6.6), (-40.0, -4.6), (-34.0, 6.0), (-36.0, 25.0), (-64.0, 25.0), (-79.0, 10.0), (-80.0, 2.0)], 0.14)
    ctx.set_source(lin_grad(0, -6, 0, 25, [(0.0, rgb("#3a3530")), (0.45, rgb("#1c1814")), (1.0, rgb("#0a0806"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.3)
    ctx.stroke()
    # yellow rim along the cover top
    ctx.move_to(-72.0, -5.4)
    ctx.curve_to(-62.0, -5.2, -50.0, -4.4, -41.0, -3.4)
    ctx.set_source_rgba(*rgb("#ffd21c"))
    ctx.set_line_width(1.1)
    ctx.stroke()
    # white belt stripe from the tail to the front fender
    smooth_poly(ctx, [(-74.0, -7.6), (-40.0, -6.4), (-8.0, -5.4), (24.0, -4.4), (46.0, -3.6), (56.0, -2.6),
                      (56.0, -0.8), (44.0, -1.4), (24.0, -2.4), (-8.0, -3.4), (-40.0, -4.4), (-74.0, -5.8)], 0.14)
    ctx.set_source(lin_grad(0, -7, 0, -1, [(0.0, rgb("#ffffff")), (1.0, rgb("#d9dde4"))]))
    ctx.fill()
    # white slash over the front arch
    smooth_poly(ctx, [(2.0, -3.4), (16.0, -3.2), (28.0, -1.8), (24.0, -0.4), (12.0, -1.6), (2.0, -1.8)], 0.2)
    ctx.set_source_rgba(1, 1, 1, 0.92)
    ctx.fill()
    # highlights
    gloss_streak(ctx, [(-42.0, -14.6), (-32.0, -15.6), (-16.0, -17.4), (-4.0, -17.2), (10.0, -17.2)], 1.3, 0.6, rgb("#fffbd0"))
    gloss_streak(ctx, [(22.0, -11.4), (36.0, -8.6), (50.0, -5.6), (60.0, -1.8), (66.0, 2.4)], 1.25, 0.6, rgb("#fffbd0"))
    gloss_streak(ctx, [(26.0, -10.6), (40.0, -7.8), (54.0, -4.6)], 0.45, 0.8, (1, 1, 1))
    gloss_streak(ctx, [(-78.0, 2.0), (-76.0, -6.0), (-70.0, -10.6)], 0.8, 0.4, rgb("#fffbd0"))


# ---------------------------------------------------------------- Spy Car Super (gold, red rocket)

SUPER_BODY = [
    (-72, 2), (-73.5, 9.5), (-69.5, 17.2), (-63.8, 19.5), (-58, 19.5), (-56, 12), (-52, 9), (-40, 8.5),
    (-30, 9.5), (-28, 14), (-27.3, 24.3), (-18, 23.5), (30.8, 23.5), (34.3, 20.8), (37.5, 11.0), (45.5, 5.5),
    (51.3, 5.5), (57.3, 9.8), (58.3, 16.2), (57.8, 24.3), (73.3, 23.5), (80.2, 19.8), (80.5, 15.5),
    (89.3, 14.8), (88.2, 10.7), (71.2, -5.5), (54, -8.5), (51.5, -15.8), (46, -15.2), (41, -9.5),
    (27.0, -8.8), (15.5, -16.5), (0.8, -22.3), (-15.2, -22.3), (-37.7, -15.7), (-48, -15.5), (-56, -11.5),
    (-62, -6.5), (-68, -2.5), (-72, 0),
]
SUPER_STOPS = [(0.0, rgb("#ffe86a")), (0.22, rgb("#ffc61a")), (0.52, rgb("#ffa012")), (0.78, rgb("#f07a0a")), (1.0, rgb("#964204"))]


def draw_spycar_super(c):
    ctx = c.ctx
    # --- rear fin (behind the rocket)
    fin = [(-89.0, -24.5), (-70.0, -24.5), (-72.0, -15.5), (-82.0, -12.5), (-89.5, -7.0), (-85.0, -14.0), (-86.5, -20.0)]
    smooth_poly(ctx, fin, 0.12)
    ctx.set_source(lin_grad(0, -24, 0, -7, [(0.0, rgb("#ffe86a")), (0.45, rgb("#ffb41c")), (1.0, rgb("#d85a06"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.45)
    ctx.stroke()
    gloss_streak(ctx, [(-86.0, -22.6), (-73.0, -22.6)], 1.0, 0.55, rgb("#fffbd0"))
    # --- main shell
    body_fill(ctx, SUPER_BODY, 0.18, SUPER_STOPS, 0, -22, 0, 24)
    with_clip(ctx, SUPER_BODY, 0.18, lambda: _super_shell(ctx))
    # --- glass canopy
    glass_pane(ctx, [(-36.0, -16.2), (-30.0, -19.4), (-14.0, -20.8), (0.0, -20.2), (8.0, -15.6), (14.0, -10.4),
                     (10.0, -9.4), (-34.0, -10.4), (-38.0, -13.4)], 0.2,
               grad=[(0.0, rgb("#1d2534")), (0.45, rgb("#66768f")), (1.0, rgb("#d2dce8"))], frame=INK, line_w=1.35,
               gloss_pts=[(-28.0, -17.6), (-12.0, -18.8), (2.0, -17.4)])
    ctx.move_to(-14.0, -20.6)
    ctx.line_to(-15.0, -10.2)
    ctx.set_line_width(1.1)
    ctx.set_source_rgba(*INK)
    ctx.stroke()
    # --- door seams
    ctx.set_line_width(0.6)
    ctx.set_source_rgba(0.35, 0.16, 0.02, 0.8)
    for pts in [[(-38.0, -10.0), (-36.0, 22.0)], [(10.0, -9.4), (14.0, 23.0)], [(-12.0, -9.6), (-14.0, 23.0)]]:
        ctx.move_to(*pts[0])
        ctx.line_to(*pts[1])
        ctx.stroke()
    # --- side scoop
    smooth_poly(ctx, [(-28.0, -1.0), (-10.0, -0.4), (-12.0, 6.6), (-30.0, 5.6)], 0.12)
    fill_stroke(ctx, lin_grad(0, -1, 0, 6, [(0.0, rgb("#3a3632")), (1.0, rgb("#0e0c0a"))]), INK, 1.15)
    for i in range(2):
        ctx.move_to(-25.0 + i * 5.0, 0.8 + i * 0.3)
        ctx.line_to(-26.4 + i * 5.0, 4.8 + i * 0.3)
        ctx.set_source_rgba(*rgb("#ffb41c"))
        ctx.set_line_width(1.1)
        ctx.stroke()
    # --- front fender vents
    for i in range(3):
        ctx.move_to(52.0 + i * 2.4, 8.0 + i * 0.2)
        ctx.line_to(54.4 + i * 2.4, 11.6 + i * 0.2)
        ctx.set_source_rgba(0.3, 0.14, 0.02, 0.8)
        ctx.set_line_width(0.9)
        ctx.stroke()
    # --- headlight and fog lamp (violet)
    capsule(ctx, [(72.0, 4.6), (82.0, 3.4), (86.2, 8.4), (80.0, 12.2), (72.0, 10.2)],
            [(0.0, rgb("#ffffff")), (0.4, rgb("#e2b8ff")), (0.8, rgb("#9a5cf5")), (1.0, rgb("#5a1fb0"))], 0.2, 1.1, 72, 3, 86, 12)
    gloss_streak(ctx, [(74.0, 6.0), (81.0, 5.0)], 0.75, 0.8, (1, 1, 1))
    capsule(ctx, [(72.0, 17.6), (80.0, 16.6), (82.2, 19.6), (76.0, 22.2), (71.0, 21.0)],
            [(0.0, rgb("#f4d8ff")), (0.5, rgb("#b06cf8")), (1.0, rgb("#5a1fb0"))], 0.2, 1.0, 72, 16, 82, 22)
    # --- front splitter and rear bumper
    smooth_poly(ctx, [(58.0, 24.6), (74.0, 24.0), (80.6, 20.4), (80.6, 17.4), (74.0, 21.0), (60.0, 22.6)], 0.12)
    fill_stroke(ctx, lin_grad(0, 17, 0, 25, [(0.0, rgb("#3a3632")), (1.0, rgb("#0c0a08"))]), INK, 1.2)
    smooth_poly(ctx, [(-73.6, 9.4), (-69.6, 17.2), (-63.8, 19.6), (-58.0, 19.6), (-57.0, 16.0), (-64.0, 15.0), (-69.0, 11.0), (-71.0, 6.0)], 0.12)
    fill_stroke(ctx, lin_grad(0, 6, 0, 20, [(0.0, rgb("#3a3632")), (1.0, rgb("#0c0a08"))]), INK, 1.2)
    # --- wheel arches
    cut_arches(ctx, "spycar_super")
    # --- rear rocket engine (mounted on the rear deck, in front of the body)
    capsule(ctx, [(-89.5, -5.0), (-82.0, -12.6), (-60.0, -13.2), (-60.0, 3.6), (-82.0, 3.2)], ROCKET_RED, 0.12, 1.35, 0, -13, 0, 4)
    capsule(ctx, [(-61.5, -14.6), (-44.0, -14.6), (-41.0, -5.0), (-44.0, 4.6), (-61.5, 4.6)], ROCKET_RED, 0.16, 1.4, 0, -15, 0, 5)
    capsule(ctx, [(-46.0, -13.2), (-41.0, -13.2), (-38.0, -5.0), (-41.0, 3.4), (-46.0, 3.4)], CREAM, 0.12, 1.15, 0, -13, 0, 4)
    gloss_streak(ctx, [(-80.0, -10.6), (-64.0, -11.0)], 1.15, 0.5)
    gloss_streak(ctx, [(-59.0, -12.2), (-45.0, -12.2)], 1.2, 0.5)
    gloss_streak(ctx, [(-56.0, -9.8), (-45.0, -9.8)], 0.5, 0.75)
    circle(ctx, -87.8, -5.0, 1.05)
    ctx.set_source_rgba(*rgb("#5c0507"))
    ctx.fill()


def _super_shell(ctx):
    # dark red underside behind the rear wheel
    smooth_poly(ctx, [(-74.0, 0.0), (-60.0, 6.0), (-44.0, 7.0), (-30.0, 9.0), (-27.0, 25.0), (-74.0, 25.0)], 0.12)
    ctx.set_source(lin_grad(0, 0, 0, 25, [(0.0, rgb("#6a0c06")), (0.5, rgb("#3a0604")), (1.0, rgb("#160302"))]))
    ctx.fill()
    # white shoulder stripe along the rear deck
    smooth_poly(ctx, [(-44.0, -13.4), (-38.0, -14.4), (-30.0, -15.8), (-30.0, -14.0), (-38.0, -12.6), (-44.0, -11.6)], 0.14)
    ctx.set_source_rgba(1, 1, 1, 0.92)
    ctx.fill()
    # white crease line along the door and hood
    smooth_poly(ctx, [(-22.0, -5.6), (-4.0, -5.8), (20.0, -5.2), (44.0, -4.4), (58.0, -2.8), (58.0, -1.2), (44.0, -2.8), (20.0, -3.6), (-4.0, -4.2), (-22.0, -4.0)], 0.14)
    ctx.set_source_rgba(1, 1, 1, 0.9)
    ctx.fill()
    # white slash over the front arch
    smooth_poly(ctx, [(30.0, -4.6), (46.0, -3.6), (58.0, -1.6), (56.0, 0.0), (44.0, -1.8), (30.0, -2.8)], 0.2)
    ctx.set_source_rgba(1, 1, 1, 0.92)
    ctx.fill()
    # highlights
    gloss_streak(ctx, [(-38.0, -14.0), (-28.0, -18.6), (-14.0, -20.6), (0.0, -20.2), (8.0, -16.0)], 1.3, 0.6, rgb("#fffbd0"))
    gloss_streak(ctx, [(28.0, -7.6), (44.0, -7.6), (54.0, -7.2), (70.0, -4.4), (86.0, 8.6)], 1.25, 0.6, rgb("#fffbd0"))
    gloss_streak(ctx, [(32.0, -7.0), (46.0, -6.8), (60.0, -4.6)], 0.45, 0.8, (1, 1, 1))
    gloss_streak(ctx, [(-70.0, 0.0), (-64.0, -4.6), (-58.0, -8.6)], 0.8, 0.4, rgb("#fffbd0"))


# ---------------------------------------------------------------- Bikes (bike1 yellow, bike2 purple)

BIKE_PALETTES = {
    "bike1": dict(
        fair=[(0.0, rgb("#fff04a")), (0.3, rgb("#ffc40a")), (0.68, rgb("#ff9a04")), (1.0, rgb("#d85a04"))],
        tail=[(0.0, rgb("#fff04a")), (0.4, rgb("#ffc40a")), (1.0, rgb("#e86a04"))],
        stripe=[(0.0, rgb("#2ad4c4")), (1.0, rgb("#0a8a8a"))],
        suit=[(0.0, rgb("#6aa8bc")), (0.4, rgb("#35758a")), (1.0, rgb("#143848"))],
        suit_hi=rgb("#9fd2e2"),
        helmet=[(0.0, rgb("#ffe25a")), (0.35, rgb("#ffb41c")), (0.75, rgb("#ff8a10")), (1.0, rgb("#c85a06"))],
        boot=rgb("#16323e"),
        lamp=[(0.0, rgb("#fff27a")), (0.45, rgb("#ff9a1c")), (1.0, rgb("#e02a0c"))],
        dash=rgb("#41ecff"),
    ),
    "bike2": dict(
        fair=[(0.0, rgb("#e07af6")), (0.3, rgb("#b02ce0")), (0.68, rgb("#8a14bc")), (1.0, rgb("#4a0a78"))],
        tail=[(0.0, rgb("#e07af6")), (0.4, rgb("#b02ce0")), (1.0, rgb("#5a0a8a"))],
        stripe=[(0.0, rgb("#fff04a")), (1.0, rgb("#ffb80a"))],
        suit=[(0.0, rgb("#7a94b8")), (0.4, rgb("#46608a")), (1.0, rgb("#1c2c48"))],
        suit_hi=rgb("#a9c2e0"),
        helmet=[(0.0, rgb("#e07af6")), (0.35, rgb("#b02ce0")), (0.75, rgb("#8a14bc")), (1.0, rgb("#4a0a78"))],
        boot=rgb("#1c2c48"),
        lamp=[(0.0, rgb("#d8fbff")), (0.45, rgb("#41d8ff")), (1.0, rgb("#1a6ae0"))],
        dash=rgb("#41ecff"),
    ),
}

FAIRING = [(-8.0, -5.5), (4.0, -7.5), (16.0, -7.5), (28.0, -5.5), (37.0, -1.5), (41.0, 3.5), (40.5, 8.5),
           (35.0, 12.5), (22.0, 13.5), (8.0, 13.0), (0.0, 10.5), (-6.0, 6.0), (-9.0, 0.0)]


def draw_bike(c, variant):
    ctx = c.ctx
    p = BIKE_PALETTES[variant]
    # --- swingarm and front fork (behind the body)
    for (ax, ay), (bx, by), w in [((-14.0, 12.0), (-31.33, 14.94), 3.4), ((25.0, 8.5), (33.16, 17.91), 3.6)]:
        ctx.set_line_cap(cairo.LINE_CAP_ROUND)
        ctx.move_to(ax, ay)
        ctx.line_to(bx, by)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(w)
        ctx.stroke()
        ctx.move_to(ax, ay - 0.4)
        ctx.line_to(bx, by - 0.4)
        ctx.set_source_rgba(*rgb("#aab3bd"))
        ctx.set_line_width(w * 0.42)
        ctx.stroke()
        ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    # --- exhaust muffler
    capsule(ctx, [(-41.5, 4.5), (-36.0, 2.5), (-9.5, 13.5), (-12.0, 20.5), (-17.0, 21.5), (-40.5, 10.5)],
            [(0.0, rgb("#f6f9fb")), (0.3, rgb("#c3ccd4")), (0.65, rgb("#7d8892")), (1.0, rgb("#3a434c"))], 0.2, 1.4, 0, 3, 0, 21)
    gloss_streak(ctx, [(-38.0, 6.2), (-14.0, 15.8)], 1.1, 0.65, (1, 1, 1))
    ellipse(ctx, -40.0, 7.6, 2.2, 3.6, 0.42)
    fill_stroke(ctx, lin_grad(-43, 4, -37, 11, [(0.0, rgb("#5a646e")), (1.0, rgb("#1c2228"))]), INK, 1.1)
    # --- tail cowl
    capsule(ctx, [(-41.5, -7.5), (-30.0, -8.0), (-18.0, -5.0), (-12.0, -1.0), (-14.0, 5.0), (-22.0, 9.0), (-34.0, 8.0), (-42.0, 2.0), (-43.5, -3.0)],
            p["tail"], 0.2, 1.45, 0, -8, 0, 9)
    gloss_streak(ctx, [(-39.0, -5.6), (-30.0, -6.2), (-20.0, -3.6)], 1.0, 0.55, rgb("#fffbd0"))
    capsule(ctx, [(-41.4, 1.4), (-36.4, 0.8), (-36.0, 4.4), (-40.8, 5.2)],
            [(0.0, rgb("#ff8a6a")), (0.5, rgb("#f02a14")), (1.0, rgb("#a80a08"))], 0.2, 0.95, -41, 1, -36, 5)
    # --- seat
    capsule(ctx, [(-31.0, -7.0), (-12.0, -6.6), (-5.0, -3.0), (-9.0, 1.0), (-20.0, 0.0), (-31.0, -3.0)],
            [(0.0, rgb("#4a4e5a")), (0.5, rgb("#2a2d36")), (1.0, rgb("#12141a"))], 0.2, 1.35, 0, -7, 0, 1)
    gloss_streak(ctx, [(-28.0, -5.6), (-12.0, -5.2)], 0.8, 0.35, (1, 1, 1))
    # --- engine block
    capsule(ctx, [(-14.0, 2.0), (-4.0, 0.0), (8.0, 4.0), (10.0, 12.0), (-2.0, 16.0), (-14.0, 12.0)],
            [(0.0, rgb("#3a3e48")), (0.5, rgb("#1e2128")), (1.0, rgb("#0c0e12"))], 0.18, 1.35, 0, 0, 0, 16)
    # --- rider torso
    capsule(ctx, [(-13.0, 2.0), (-12.0, -8.0), (-6.0, -16.0), (3.0, -18.0), (8.0, -13.0), (6.0, -5.0), (2.0, 0.0), (-6.0, 3.0)],
            p["suit"], 0.24, 1.5, 0, -18, 0, 3)
    gloss_streak(ctx, [(-10.0, -8.0), (-4.0, -14.4), (3.0, -15.6)], 1.1, 0.5, p["suit_hi"])
    # --- arm to the handlebar
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    for (ax, ay), (bx, by), (cx, cy), w in [((3.0, -15.0), (12.0, -12.0), (21.0, -12.0), 5.2)]:
        ctx.move_to(ax, ay)
        ctx.line_to(bx, by)
        ctx.line_to(cx, cy)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(w)
        ctx.stroke()
        ctx.move_to(ax, ay)
        ctx.line_to(bx, by)
        ctx.line_to(cx, cy)
        ctx.set_source(lin_grad(ax, ay, cx, cy, p["suit"]))
        ctx.set_line_width(w - 2.0)
        ctx.stroke()
    ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    circle(ctx, 21.6, -12.0, 2.9)
    fill_stroke(ctx, rgb("#1c2028"), INK, 1.1)
    # --- fairing
    body_fill(ctx, FAIRING, 0.2, p["fair"], 0, -8, 0, 14, 1.5)
    with_clip(ctx, FAIRING, 0.2, lambda: _bike_fairing(ctx, p))
    # --- rider leg and boot (in front of the fairing)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    for (ax, ay), (bx, by), w in [((-8.0, 1.0), (8.0, 7.0), 6.6), ((8.0, 7.0), (-2.0, 22.0), 5.8)]:
        ctx.move_to(ax, ay)
        ctx.line_to(bx, by)
        ctx.set_source_rgba(*INK)
        ctx.set_line_width(w)
        ctx.stroke()
        ctx.move_to(ax, ay)
        ctx.line_to(bx, by)
        ctx.set_source(lin_grad(ax, ay, bx, by, p["suit"]))
        ctx.set_line_width(w - 2.0)
        ctx.stroke()
    ctx.move_to(-6.0, 0.6)
    ctx.line_to(7.0, 5.6)
    ctx.set_source_rgba(p["suit_hi"][0], p["suit_hi"][1], p["suit_hi"][2], 0.55)
    ctx.set_line_width(1.0)
    ctx.stroke()
    ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    capsule(ctx, [(-8.0, 20.0), (-1.0, 19.0), (3.0, 26.0), (-3.0, 29.6), (-9.0, 28.6), (-7.0, 24.0)],
            [(0.0, rgb("#4a6a80")), (0.5, p["boot"]), (1.0, rgb("#0a1820"))], 0.2, 1.4, 0, 19, 0, 30)
    gloss_streak(ctx, [(-6.0, 21.6), (-2.0, 21.0)], 0.8, 0.4, (1, 1, 1))
    # --- windscreen and mirror
    capsule(ctx, [(25.0, -7.0), (35.0, -3.0), (40.0, 2.0), (38.0, 3.4), (32.0, -0.8), (24.0, -5.0)],
            [(0.0, rgb("#1a2230")), (0.5, rgb("#4a5a73")), (1.0, rgb("#9fb0c8"))], 0.2, 1.1, 24, -7, 40, 3)
    gloss_streak(ctx, [(27.0, -5.4), (36.0, -1.4)], 0.7, 0.5, (1, 1, 1))
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    ctx.move_to(22.0, -6.0)
    ctx.line_to(26.0, -13.0)
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(2.4)
    ctx.stroke()
    ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    capsule(ctx, [(24.0, -16.6), (30.0, -15.6), (31.0, -11.6), (25.0, -11.0)],
            [(0.0, rgb("#f2f6fa")), (0.45, rgb("#a9b8cc")), (1.0, rgb("#5a6a84"))], 0.24, 1.15, 24, -16, 31, -11)
    # --- helmet
    circle(ctx, 13.0, -21.0, 9.2)
    ctx.set_source(lin_grad(4, -30, 20, -12, p["helmet"]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.6)
    ctx.stroke()
    arc_stroke(ctx, 13.0, -21.0, 7.0, math.radians(200), math.radians(255), (1, 1, 1, 0.55), 1.2)
    visor = [(16.0, -25.6), (21.4, -24.2), (23.6, -19.8), (21.0, -16.2), (16.4, -17.2), (14.6, -21.4)]
    smooth_poly(ctx, visor, 0.24)
    ctx.set_source(lin_grad(15, -26, 23, -16, [(0.0, rgb("#1c2a44")), (0.5, rgb("#4a6a98")), (1.0, rgb("#b8d0ec"))]))
    ctx.fill_preserve()
    ctx.set_source_rgba(*INK)
    ctx.set_line_width(1.2)
    ctx.stroke()
    gloss_streak(ctx, [(17.4, -24.0), (21.0, -22.4)], 0.9, 0.55, (1, 1, 1))
    # chin bar line
    ctx.move_to(8.0, -14.6)
    ctx.curve_to(12.0, -13.4, 17.0, -13.6, 20.0, -15.2)
    ctx.set_line_width(0.8)
    ctx.set_source_rgba(0.2, 0.08, 0.02, 0.6)
    ctx.stroke()


def _bike_fairing(ctx, p):
    # lightning stripes
    b1 = [(0.0, 0.5), (10.0, -0.5), (18.0, 2.5), (26.0, 1.5), (34.0, 4.5), (36.0, 6.5), (28.0, 5.5), (20.0, 6.5), (12.0, 4.0), (2.0, 4.5)]
    smooth_poly(ctx, b1, 0.14)
    ctx.set_source(lin_grad(0, 0, 36, 6, p["stripe"]))
    ctx.fill()
    b2 = [(6.0, 7.5), (16.0, 6.5), (24.0, 8.5), (32.0, 8.0), (36.0, 10.0), (30.0, 11.5), (22.0, 10.5), (14.0, 11.5), (6.0, 9.5)]
    smooth_poly(ctx, b2, 0.14)
    ctx.set_source(lin_grad(0, 6, 36, 11, p["stripe"]))
    ctx.fill()
    # headlight
    capsule(ctx, [(28.0, 5.4), (36.0, 4.4), (38.6, 7.6), (34.0, 10.6), (28.0, 9.6)], p["lamp"], 0.2, 0.95, 28, 4, 38, 11)
    # dash light
    ellipse(ctx, 31.0, 1.6, 2.4, 1.3, -0.2)
    ctx.set_source_rgba(p["dash"][0], p["dash"][1], p["dash"][2], 0.95)
    ctx.fill()
    # highlights
    gloss_streak(ctx, [(-4.0, -4.0), (6.0, -6.0), (16.0, -6.0), (26.0, -4.2)], 1.1, 0.6, rgb("#fffbd0"))
    gloss_streak(ctx, [(2.0, -3.4), (12.0, -4.8), (20.0, -4.6)], 0.45, 0.8, (1, 1, 1))
    gloss_streak(ctx, [(-6.0, 4.0), (-2.0, 8.6), (6.0, 11.0)], 0.8, 0.35, rgb("#fffbd0"))


# name -> (on-screen width, on-screen height, draw function)
BODIES = {
    "spycar_red": (163, 47, lambda c: draw_spycar(c, "red")),
    "spycar_blue": (163, 47, lambda c: draw_spycar(c, "blue")),
    "spycar_black": (163, 47, lambda c: draw_spycar(c, "black")),
    "spycar_pink": (163, 47, lambda c: draw_spycar(c, "pink")),
    "mustang1": (171, 57, draw_mustang1),
    "mustang1a": (224, 61, draw_mustang1a),
    "mustang2": (159, 51, draw_mustang2),
    "humvy1": (179, 57, lambda c: draw_humvee(c, False)),
    "humvy2": (179, 74, lambda c: draw_humvee(c, True)),
    "police": (155, 55, draw_police),
    "lambo": (162, 57, draw_lambo),
    "spycar_super": (179, 49, draw_spycar_super),
    "bike1": (90, 59, lambda c: draw_bike(c, "bike1")),
    "bike2": (90, 60, lambda c: draw_bike(c, "bike2")),
}


def render_body(name):
    w, h, fn = BODIES[name]
    CURRENT_GLASS.clear()
    c = Canvas(w, h, scale=BODY_SCALE)
    c.ctx.translate(w / 2.0, h / 2.0)
    fn(c)
    return c


# ---------------------------------------------------------------- progressive damage stages
#
# The damage overlays are full-size copies of the body with cracks painted on, drawn over
# the clean body sprite by CarBase. s1/s2: growing cracks from the front impact corner
# (window intact); s3/s4: shattered glass + most/all cracks; s5: darkened wreck with
# extra cracks. s4 is damage/<name>_dmg2.png (cars) or _dmg1.png (bikes), like before.



def _canvas_to_pil(c):
    buf = io.BytesIO()
    c.surface.write_to_png(buf)
    buf.seek(0)
    return Image.open(buf).convert("RGBA")


def _poly_px(poly, w, h):
    return [(w / 2.0 + x * BODY_SCALE, h / 2.0 + y * BODY_SCALE) for x, y in poly]


def _crack_paths(rng, origin, count, length_range, start_spread, outward_bias=0.55):
    ox, oy = origin
    paths = []
    for _ in range(count):
        a = rng.uniform(0.0, math.tau)
        r0 = rng.uniform(0.0, start_spread)
        x = ox + math.cos(a) * r0
        y = oy + math.sin(a) * r0 * 0.55
        ang = a if rng.random() < outward_bias else rng.uniform(0.55 * math.pi, 1.45 * math.pi)
        pts = [(x, y)]
        for _s in range(rng.randint(2, 5)):
            ang += rng.uniform(-0.75, 0.75)
            step = rng.uniform(*length_range) * 0.42
            x += math.cos(ang) * step
            y += math.sin(ang) * step
            pts.append((x, y))
        paths.append(pts)
    return paths


def _crack_layer(size, alpha_mask, paths, max_dist, origin, width, avoid_mask=None):
    w, h = size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(layer)
    ox, oy = origin
    lw = max(2, int(round(width)))
    for pts in paths:
        sub = [pts[0]]
        for p in pts[1:]:
            if math.hypot(p[0] - ox, p[1] - oy) <= max_dist:
                sub.append(p)
            else:
                break
        if len(sub) < 2:
            continue
        dr.line([(px - width * 0.42, py - width * 0.42) for px, py in sub], fill=(230, 230, 240, 120), width=lw, joint="curve")
        dr.line(sub, fill=(22, 14, 18, 236), width=lw, joint="curve")
    arr = np.array(layer).astype(np.int32)
    clip = np.where(alpha_mask, 255, 0).astype(np.int32)
    if avoid_mask is not None:
        clip[avoid_mask] = 0
    arr[:, :, 3] = arr[:, :, 3] * clip // 255
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def _glass_mask(size, glass_polys):
    w, h = size
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    for poly in glass_polys:
        d.polygon(_poly_px(poly, w, h), fill=255)
    return np.array(m)


def _shatter_layer(size, glass_polys, rng):
    w, h = size
    m = _glass_mask(size, glass_polys)
    arr = np.zeros((h, w, 4), dtype=np.int32)
    arr[:, :, 0] = 225
    arr[:, :, 1] = 236
    arr[:, :, 2] = 246
    arr[:, :, 3] = (m * 0.24).astype(np.int32)
    haze = Image.fromarray(arr.astype(np.uint8), "RGBA")
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(layer)
    for poly in glass_polys:
        pts = _poly_px(poly, w, h)
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        cx = min(xs) + (max(xs) - min(xs)) * 0.62
        cy = min(ys) + (max(ys) - min(ys)) * 0.48
        radius = max(max(xs) - min(xs), max(ys) - min(ys)) * 0.62
        rim = []
        spokes = 11
        for i in range(spokes):
            a = math.tau * i / spokes + rng.uniform(-0.18, 0.18)
            r = radius * rng.uniform(0.8, 1.15)
            x1 = cx + math.cos(a) * r
            y1 = cy + math.sin(a) * r * 0.72
            dr.line([(cx, cy), (x1, y1)], fill=(236, 244, 252, 215), width=3)
            rim.append((x1, y1))
        dr.line(rim + [rim[0]], fill=(236, 244, 252, 170), width=2)
        for k in (0.45, 0.75):
            ring = [(cx + (px - cx) * k, cy + (py - cy) * k) for px, py in rim]
            dr.line(ring + [ring[0]], fill=(236, 244, 252, 120), width=2)
        dr.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=(18, 24, 34, 220))
        dr.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=(150, 180, 205, 255))
    la = np.array(layer).astype(np.int32)
    cut = (m * 0.92).astype(np.int32)
    la[:, :, 3] = la[:, :, 3] * cut // 255
    layer = Image.fromarray(la.astype(np.uint8), "RGBA")
    haze.alpha_composite(layer)
    return haze


def build_damage_stages(name, body_img=None, glass=None, out_root=OUT_DEFAULT):
    """Write the five damage stages of a vehicle (see the comment above)."""
    if body_img is None:
        c = render_body(name)
        body_img = _canvas_to_pil(c)
        glass = list(CURRENT_GLASS)
    glass = glass or []
    w, h = body_img.size
    arr = np.array(body_img)
    alpha_mask = arr[:, :, 3] > 70
    rng = random.Random(sum(ord(ch) * (i + 3) for i, ch in enumerate(name)))
    s = w / 1000.0
    origin = (0.70 * w, 0.64 * h)
    paths = _crack_paths(rng, origin, 20, (55.0 * s, 150.0 * s), 26.0 * s)
    width = max(4.0, w / 250.0)
    gmask = _glass_mask((w, h), glass).astype(bool) if glass else np.zeros((h, w), dtype=bool)

    def compose(base, layer):
        out = base.copy()
        out.alpha_composite(layer)
        return out

    clean = body_img
    cracked1 = compose(clean, _crack_layer((w, h), alpha_mask, paths, 0.14 * w, origin, width, avoid_mask=gmask))
    cracked2 = compose(clean, _crack_layer((w, h), alpha_mask, paths, 0.30 * w, origin, width, avoid_mask=gmask))
    # Cars shatter their windows from stage 3 on; bikes have no glass polygon.
    broken = compose(clean, _shatter_layer((w, h), glass, rng)) if glass else clean
    cracked3 = compose(broken, _crack_layer((w, h), alpha_mask, paths, 0.52 * w, origin, width))
    cracked4 = compose(broken, _crack_layer((w, h), alpha_mask, paths, 12.0 * w, origin, width))
    # Wreck: darkened, sooty body with extra cracks all over.
    wreck_arr = np.array(cracked4).astype(np.float32)
    wreck_arr[:, :, :3] = wreck_arr[:, :, :3] * 0.72 + np.array([26.0, 14.0, 6.0], dtype=np.float32) * 0.28
    wreck = Image.fromarray(np.clip(wreck_arr, 0, 255).astype(np.uint8), "RGBA")
    extra = _crack_paths(rng, (0.45 * w, 0.5 * h), 9, (40.0 * s, 120.0 * s), 0.36 * w, outward_bias=0.5)
    wreck = compose(wreck, _crack_layer((w, h), alpha_mask, extra, 12.0 * w, (0.45 * w, 0.5 * h), width))

    dmg_dir = os.path.join(out_root, "damage")
    stage_dir = os.path.join(dmg_dir, "stages")
    os.makedirs(stage_dir, exist_ok=True)
    for key, im in (("s1", cracked1), ("s2", cracked2), ("s3", cracked3), ("s5", wreck)):
        im.save(os.path.join(stage_dir, "%s_%s.webp" % (name, key)), quality=92, method=6)
    if glass:
        # Cars: _dmg1 = shattered window, _dmg2 = full cracks (stage 4).
        broken.save(os.path.join(dmg_dir, name + "_dmg1.png"))
        cracked4.save(os.path.join(dmg_dir, name + "_dmg2.png"))
    else:
        # Bikes have no window: _dmg1 is the full-crack texture (stage 4, no _dmg2).
        cracked4.save(os.path.join(dmg_dir, name + "_dmg1.png"))
    return cracked4.size


def main():
    args = sys.argv[1:]
    out_dir = OUT_DEFAULT
    only = None
    stages = False
    stages_only = False
    pos = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--only" and i + 1 < len(args):
            only = [n.strip() for n in args[i + 1].split(",") if n.strip()]
            i += 1
        elif a == "--stages":
            stages = True
        elif a == "--stages-only":
            stages = True
            stages_only = True
        else:
            pos.append(a)
        i += 1
    if pos:
        out_dir = pos[0]
    os.makedirs(out_dir, exist_ok=True)
    for name in BODIES:
        if only and name not in only:
            continue
        c = render_body(name)
        if not stages_only:
            c.save(os.path.join(out_dir, name + ".png"))
            print("wrote", name, c.surface.get_width(), "x", c.surface.get_height())
            body_img = _canvas_to_pil(c)
        else:
            body_img = _canvas_to_pil(c)
        if stages:
            size = build_damage_stages(name, body_img, list(CURRENT_GLASS), out_dir)
            print("stages", name, size[0], "x", size[1])


if __name__ == "__main__":
    main()
