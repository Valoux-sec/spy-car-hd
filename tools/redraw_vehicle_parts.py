#!/usr/bin/env python3
"""Redraw vehicle wheels and weapon modules in crisp HD vector art.

The original HTML5 sprites were tiny pixel art (a 31 px wheel on screen). They were
only upscaled x3 in prepare_assets.py, so they stayed blurry next to the rest of the
game. This script redraws every wheel and gun module (Spy Car + enemies) with cairo,
keeping the original designs, palette and on-screen size.

Output textures are twice the pixel size of the old vehicle sprites; CarBase and
CarPreview draw wheels/guns at half scale so the size on screen does not change.
"""
import math
import os
import sys
import cairo
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DEFAULT = os.path.join(ROOT, "assets", "sprites", "vehicles")
OUT_SCALE = 2.0

# Palette (matches the arcade car sprites: thick near-black outline, flat colours,
# one light and one dark tone per material).
INK = (0.025, 0.028, 0.045)
TIRE_DARK = (0.04, 0.043, 0.06)

# Colours as (r, g, b, a) tuples in 0..1.
def rgb(hexstr, a=1.0):
    hexstr = hexstr.lstrip("#")
    return (int(hexstr[0:2], 16) / 255.0, int(hexstr[2:4], 16) / 255.0, int(hexstr[4:6], 16) / 255.0, a)


class Canvas:
    def __init__(self, w, h, scale=OUT_SCALE):
        self.base_w, self.base_h = w, h
        self.scale = scale
        self.surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, int(round(w * scale)), int(round(h * scale)))
        self.ctx = cairo.Context(self.surface)
        self.ctx.scale(scale, scale)
        self.ctx.set_line_join(cairo.LINE_JOIN_ROUND)
        self.ctx.set_line_cap(cairo.LINE_CAP_ROUND)

    def save(self, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        self.surface.write_to_png(path)


# ---------------------------------------------------------------- path helpers
def circle(ctx, cx, cy, r):
    ctx.new_sub_path()
    ctx.arc(cx, cy, r, 0, math.tau)
    ctx.close_path()


def rounded_rect(ctx, x, y, w, h, r):
    r = min(r, w * 0.5, h * 0.5)
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, math.pi * 1.5)
    ctx.close_path()


def poly(ctx, pts):
    ctx.new_sub_path()
    ctx.move_to(*pts[0])
    for p in pts[1:]:
        ctx.line_to(*p)
    ctx.close_path()


def smooth_poly(ctx, pts, tension=0.5):
    """Closed Catmull-Rom spline through pts, as cubic beziers."""
    n = len(pts)
    ctx.new_sub_path()
    ctx.move_to(*pts[0])
    for i in range(n):
        p0 = pts[(i - 1) % n]
        p1 = pts[i]
        p2 = pts[(i + 1) % n]
        p3 = pts[(i + 2) % n]
        c1 = (p1[0] + (p2[0] - p0[0]) * tension / 3.0, p1[1] + (p2[1] - p0[1]) * tension / 3.0)
        c2 = (p2[0] - (p3[0] - p1[0]) * tension / 3.0, p2[1] - (p3[1] - p1[1]) * tension / 3.0)
        ctx.curve_to(c1[0], c1[1], c2[0], c2[1], p2[0], p2[1])
    ctx.close_path()


def fill_stroke(ctx, fill, stroke=None, line_w=6.0):
    if isinstance(fill, cairo.Pattern):
        ctx.set_source(fill)
    elif fill is not None:
        ctx.set_source_rgba(*fill)
    if stroke is not None:
        ctx.set_line_width(line_w)
        ctx.fill_preserve()
        ctx.set_source_rgba(*stroke)
        ctx.stroke()
    else:
        ctx.fill()


def lin_grad(x0, y0, x1, y1, stops):
    g = cairo.LinearGradient(x0, y0, x1, y1)
    for pos, col in stops:
        g.add_color_stop_rgba(pos, *col)
    return g


def rad_grad(cx, cy, r0, r1, stops, fx=None, fy=None):
    g = cairo.RadialGradient(cx if fx is None else fx, cy if fy is None else fy, r0, cx, cy, r1)
    for pos, col in stops:
        g.add_color_stop_rgba(pos, *col)
    return g


# ---------------------------------------------------------------- shared parts
METAL = [(0.0, rgb("#f6fbfc")), (0.28, rgb("#c8d3d8")), (0.62, rgb("#89979d")), (1.0, rgb("#4f5c63"))]
METAL_DARK = [(0.0, rgb("#9aa8ad")), (0.5, rgb("#6a787d")), (1.0, rgb("#3a454a"))]
STEEL = [(0.0, rgb("#d8dfe1")), (0.45, rgb("#9aa5a8")), (1.0, rgb("#596367"))]
RED = [(0.0, rgb("#ff5040")), (0.25, rgb("#ea0d16")), (0.78, rgb("#c20710")), (1.0, rgb("#7e040a"))]
CYAN_GLOW = rgb("#41ecff")
CYAN_CORE = rgb("#d7fdff")


# ---------------------------------------------------------------- wheels
def draw_spycar_wheel(c):
    ctx = c.ctx
    cx = cy = 93.0
    R = 89.0
    # tyre silhouette + sidewall
    circle(ctx, cx, cy, R)
    fill_stroke(ctx, rad_grad(cx, cy, R * 0.55, R, [(0, rgb("#242633")), (0.65, rgb("#15161e")), (1, rgb("#0b0c12"))], fx=cx - 28, fy=cy - 32), INK, 7.0)
    # tread notches on the sidewall edge
    for i in range(36):
        a = math.tau * i / 36.0
        x0, y0 = cx + math.cos(a) * (R - 13), cy + math.sin(a) * (R - 13)
        x1, y1 = cx + math.cos(a) * (R - 3), cy + math.sin(a) * (R - 3)
        ctx.move_to(x0, y0); ctx.line_to(x1, y1)
        ctx.set_line_width(3.0); ctx.set_source_rgba(*TIRE_DARK); ctx.stroke()
    # glossy arc on top-left of tyre
    ctx.new_sub_path()
    ctx.arc(cx, cy, R - 7.5, math.radians(200), math.radians(262))
    ctx.set_line_width(4.2); ctx.set_source_rgba(1, 1, 1, 0.13); ctx.stroke()
    ctx.new_sub_path()
    ctx.arc(cx, cy, R - 7.5, math.radians(282), math.radians(305))
    ctx.set_line_width(4.2); ctx.set_source_rgba(1, 1, 1, 0.09); ctx.stroke()

    # silver rim barrel
    circle(ctx, cx, cy, 70.0)
    fill_stroke(ctx, lin_grad(cx - 50, cy - 56, cx + 52, cy + 58, METAL), INK, 6.0)
    circle(ctx, cx, cy, 61.5)
    fill_stroke(ctx, rgb("#0d0e15"), INK, 4.0)

    # dark brake disc
    circle(ctx, cx, cy, 56.0)
    fill_stroke(ctx, rad_grad(cx, cy, 8, 56, [(0, rgb("#2e3340")), (0.7, rgb("#1c1f2a")), (1, rgb("#101119"))]), None)
    # red brake calipers: five arcs behind the spokes
    for i in range(5):
        a = -math.pi / 2 + math.tau * i / 5.0
        ctx.new_sub_path()
        ctx.arc(cx, cy, 41.0, a - 0.42 + math.tau / 10.0, a + 0.42 + math.tau / 10.0)
        ctx.set_line_width(11.0)
        ctx.set_source_rgba(*rgb("#c40810"))
        ctx.stroke()
        ctx.new_sub_path()
        ctx.arc(cx, cy, 41.0, a - 0.36 + math.tau / 10.0, a + 0.36 + math.tau / 10.0)
        ctx.set_line_width(6.0)
        ctx.set_source_rgba(*rgb("#f21a1f"))
        ctx.stroke()
        ctx.new_sub_path()
        ctx.arc(cx, cy, 43.0, a - 0.24 + math.tau / 10.0, a + 0.1 + math.tau / 10.0)
        ctx.set_line_width(2.4)
        ctx.set_source_rgba(*rgb("#ff7a58"))
        ctx.stroke()
    # thin inner ring around the brake disc
    circle(ctx, cx, cy, 54.0)
    ctx.set_line_width(2.0); ctx.set_source_rgba(1, 1, 1, 0.10); ctx.stroke()

    # five silver spokes
    for i in range(5):
        a = -math.pi / 2 + math.tau * i / 5.0
        def P(r, da): return (cx + math.cos(a + da) * r, cy + math.sin(a + da) * r)
        pts = [P(10, -0.20), P(29, -0.13), P(60, -0.16), P(63, 0.0), P(60, 0.16), P(29, 0.13), P(10, 0.20)]
        poly(ctx, pts)
        fill_stroke(ctx, lin_grad(P(12, -0.15)[0], P(12, -0.15)[1], P(60, 0.15)[0], P(60, 0.15)[1], [(0, rgb("#eef5f7")), (0.35, rgb("#c2cdd2")), (1, rgb("#7c8a90"))]), INK, 5.0)
        # crisp highlight on the upper edge of each spoke
        ctx.move_to(*P(16, -0.08)); ctx.line_to(*P(56, -0.10))
        ctx.set_line_width(2.8); ctx.set_source_rgba(1, 1, 1, 0.72); ctx.stroke()
        # shade on the lower edge
        ctx.move_to(*P(18, 0.11)); ctx.line_to(*P(54, 0.12))
        ctx.set_line_width(2.2); ctx.set_source_rgba(*rgb("#4e5a60")); ctx.stroke()

    # hub
    circle(ctx, cx, cy, 15.5)
    fill_stroke(ctx, rad_grad(cx, cy, 2, 16, [(0, rgb("#f7fcfd")), (0.55, rgb("#b9c5ca")), (1, rgb("#6f7d83"))], fx=cx - 5, fy=cy - 6), INK, 4.5)
    circle(ctx, cx, cy, 6.2)
    fill_stroke(ctx, lin_grad(cx - 5, cy - 5, cx + 5, cy + 5, [(0, rgb("#96a3a8")), (1, rgb("#4a565b"))]), INK, 2.6)
    circle(ctx, cx - 2.2, cy - 2.4, 2.0)
    ctx.set_source_rgba(1, 1, 1, 0.8); ctx.fill()


def draw_rim_spokes(ctx, cx, cy, count, r_in, r_out, half_in, half_out, fill, outline=5.0, highlight=True, phase=-math.pi / 2, taper_mid=None):
    for i in range(count):
        a = phase + math.tau * i / count
        def P(r, da): return (cx + math.cos(a + da) * r, cy + math.sin(a + da) * r)
        if taper_mid is None:
            pts = [P(r_in, -half_in), P(r_out, -half_out), P(r_out, half_out), P(r_in, half_in)]
        else:
            rm, hm = taper_mid
            pts = [P(r_in, -half_in), P(rm, -hm), P(r_out, -half_out), P(r_out, half_out), P(rm, hm), P(r_in, half_in)]
        poly(ctx, pts)
        ctx.set_source(fill)
        ctx.fill_preserve()
        ctx.set_source_rgba(*INK); ctx.set_line_width(outline); ctx.stroke()
        if highlight:
            ctx.move_to(*P(r_in + 4, -half_in * 0.55)); ctx.line_to(*P(r_out - 6, -half_out * 0.55))
            ctx.set_line_width(max(2.0, half_out * 0.35)); ctx.set_source_rgba(1, 1, 1, 0.68); ctx.stroke()


def draw_lambo_wheel(c):
    ctx = c.ctx
    cx = cy = 108.0
    R = 98.5
    circle(ctx, cx, cy, R)
    fill_stroke(ctx, rad_grad(cx, cy, R * 0.55, R, [(0, rgb("#252733")), (0.65, rgb("#15161e")), (1, rgb("#0a0b11"))], fx=cx - 32, fy=cy - 36), INK, 7.5)
    for i in range(40):
        a = math.tau * i / 40.0
        ctx.move_to(cx + math.cos(a) * (R - 14), cy + math.sin(a) * (R - 14))
        ctx.line_to(cx + math.cos(a) * (R - 3), cy + math.sin(a) * (R - 3))
        ctx.set_line_width(3.2); ctx.set_source_rgba(*TIRE_DARK); ctx.stroke()
    ctx.new_sub_path(); ctx.arc(cx, cy, R - 8, math.radians(198), math.radians(262))
    ctx.set_line_width(4.4); ctx.set_source_rgba(1, 1, 1, 0.14); ctx.stroke()

    # rim outer barrel + red pinstripe
    circle(ctx, cx, cy, 82.0)
    fill_stroke(ctx, lin_grad(cx - 58, cy - 64, cx + 60, cy + 68, METAL), INK, 6.5)
    circle(ctx, cx, cy, 74.0)
    fill_stroke(ctx, lin_grad(cx - 50, cy - 54, cx + 52, cy + 58, RED), INK, 3.5)
    circle(ctx, cx, cy, 63.0)
    fill_stroke(ctx, rgb("#0c0d14"), INK, 4.5)

    # inner disc
    circle(ctx, cx, cy, 58.5)
    fill_stroke(ctx, rad_grad(cx, cy, 10, 58, [(0, rgb("#303542")), (0.7, rgb("#1b1e28")), (1, rgb("#0f1018"))]), None)
    # red caliper arcs
    for i in range(5):
        a = -math.pi / 2 + math.tau * i / 5.0 + math.tau / 10.0
        ctx.new_sub_path(); ctx.arc(cx, cy, 43.5, a - 0.40, a + 0.40)
        ctx.set_line_width(11.5); ctx.set_source_rgba(*rgb("#c90810")); ctx.stroke()
        ctx.new_sub_path(); ctx.arc(cx, cy, 43.5, a - 0.33, a + 0.33)
        ctx.set_line_width(6.2); ctx.set_source_rgba(*rgb("#f61a1f")); ctx.stroke()
        ctx.new_sub_path(); ctx.arc(cx, cy, 45.5, a - 0.20, a + 0.10)
        ctx.set_line_width(2.4); ctx.set_source_rgba(*rgb("#ff8062")); ctx.stroke()

    # five broad silver spokes, slightly split at the outer end (Lambo style)
    draw_rim_spokes(ctx, cx, cy, 5, 12.0, 62.0, 0.17, 0.17, lin_grad(cx - 60, cy - 60, cx + 60, cy + 60, [(0, rgb("#f7fcfd")), (0.35, rgb("#c8d3d8")), (1, rgb("#7d8a90"))]), outline=5.0, highlight=True, taper_mid=(38.0, 0.115))
    # small red inserts near the hub on each spoke
    for i in range(5):
        a = -math.pi / 2 + math.tau * i / 5.0
        x, y = cx + math.cos(a) * 25.0, cy + math.sin(a) * 25.0
        ctx.save(); ctx.translate(x, y); ctx.rotate(a + math.pi / 2)
        rounded_rect(ctx, -3.2, -6.5, 6.4, 13.0, 2.5)
        fill_stroke(ctx, lin_grad(-3, -6, 3, 6, RED), INK, 2.2)
        ctx.restore()

    # hub with 5 lug nuts
    circle(ctx, cx, cy, 17.0)
    fill_stroke(ctx, rad_grad(cx, cy, 2, 17.5, [(0, rgb("#f7fcfd")), (0.55, rgb("#bdc9ce")), (1, rgb("#6b797f"))], fx=cx - 5, fy=cy - 6), INK, 4.5)
    for i in range(5):
        a = -math.pi / 2 + math.tau * i / 5.0
        circle(ctx, cx + math.cos(a) * 10.5, cy + math.sin(a) * 10.5, 2.7)
        fill_stroke(ctx, rgb("#566368"), INK, 1.6)
    circle(ctx, cx, cy, 5.6)
    fill_stroke(ctx, lin_grad(cx - 4, cy - 4, cx + 4, cy + 4, [(0, rgb("#9aa7ac")), (1, rgb("#465257"))]), INK, 2.4)


def draw_mustang_wheel(c):
    ctx = c.ctx
    cx = cy = 108.0
    R = 98.5
    circle(ctx, cx, cy, R)
    fill_stroke(ctx, rad_grad(cx, cy, R * 0.55, R, [(0, rgb("#232532")), (0.65, rgb("#14151d")), (1, rgb("#0a0b11"))], fx=cx - 32, fy=cy - 36), INK, 7.5)
    for i in range(40):
        a = math.tau * i / 40.0
        ctx.move_to(cx + math.cos(a) * (R - 14), cy + math.sin(a) * (R - 14))
        ctx.line_to(cx + math.cos(a) * (R - 3), cy + math.sin(a) * (R - 3))
        ctx.set_line_width(3.2); ctx.set_source_rgba(*TIRE_DARK); ctx.stroke()
    ctx.new_sub_path(); ctx.arc(cx, cy, R - 8, math.radians(198), math.radians(262))
    ctx.set_line_width(4.4); ctx.set_source_rgba(1, 1, 1, 0.14); ctx.stroke()

    # white/silver rim barrel
    circle(ctx, cx, cy, 82.0)
    fill_stroke(ctx, lin_grad(cx - 58, cy - 64, cx + 60, cy + 68, [(0, rgb("#ffffff")), (0.45, rgb("#dfe6ea")), (1, rgb("#8f9ba1"))]), INK, 6.5)
    # bright magenta inner ring
    circle(ctx, cx, cy, 72.0)
    fill_stroke(ctx, rad_grad(cx, cy, 40, 72, [(0, rgb("#ff5cf0")), (0.7, rgb("#d21fdb")), (1, rgb("#8a0f99"))]), INK, 4.5)
    # black openings between spokes
    circle(ctx, cx, cy, 62.0)
    fill_stroke(ctx, rgb("#100e17"), INK, 4.0)
    # magenta glow wedges inside the openings
    for i in range(8):
        a = math.tau * (i + 0.5) / 8.0
        pts = [(cx + math.cos(a - 0.24) * 28, cy + math.sin(a - 0.24) * 28),
               (cx + math.cos(a - 0.13) * 58, cy + math.sin(a - 0.13) * 58),
               (cx + math.cos(a + 0.13) * 58, cy + math.sin(a + 0.13) * 58),
               (cx + math.cos(a + 0.24) * 28, cy + math.sin(a + 0.24) * 28)]
        smooth_poly(ctx, pts, 0.35)
        fill_stroke(ctx, lin_grad(pts[0][0], pts[0][1], pts[2][0], pts[2][1], [(0, rgb("#f04bff")), (1, rgb("#9b12b3"))]), None)
    # eight thin silver spokes
    draw_rim_spokes(ctx, cx, cy, 8, 11.0, 61.5, 0.075, 0.105, lin_grad(cx - 56, cy - 56, cx + 56, cy + 56, [(0, rgb("#ffffff")), (0.45, rgb("#d3dde2")), (1, rgb("#7f8d93"))]), outline=4.0, highlight=True)
    # thin outer highlight ring
    circle(ctx, cx, cy, 77.0)
    ctx.set_line_width(2.2); ctx.set_source_rgba(1, 1, 1, 0.65); ctx.stroke()

    # hub
    circle(ctx, cx, cy, 16.0)
    fill_stroke(ctx, rad_grad(cx, cy, 2, 16.5, [(0, rgb("#ffffff")), (0.55, rgb("#c5d0d5")), (1, rgb("#6d7b81"))], fx=cx - 5, fy=cy - 6), INK, 4.5)
    circle(ctx, cx, cy, 6.4)
    fill_stroke(ctx, lin_grad(cx - 5, cy - 5, cx + 5, cy + 5, [(0, rgb("#9aa7ac")), (1, rgb("#465257"))]), INK, 2.6)
    circle(ctx, cx - 2.0, cy - 2.2, 2.0)
    ctx.set_source_rgba(1, 1, 1, 0.85); ctx.fill()


def draw_humvy_wheel(c):
    ctx = c.ctx
    cx = cy = 132.0
    # chunky off-road tyre: gear-like tread blocks around the rim
    blocks = 18
    outer_r, root_r = 124.5, 110.0
    pts = []
    for i in range(blocks):
        a0 = math.tau * i / blocks
        step = math.tau / blocks
        # block: wide at outer edge, narrower at root, rounded shoulders
        a_center = a0 + step * 0.5
        half_out = step * 0.30
        half_root = step * 0.39
        pts.extend([
            (cx + math.cos(a0 + step * 0.10) * root_r, cy + math.sin(a0 + step * 0.10) * root_r),
            (cx + math.cos(a_center - half_out) * (outer_r - 4), cy + math.sin(a_center - half_out) * (outer_r - 4)),
            (cx + math.cos(a_center - half_out * 0.75) * outer_r, cy + math.sin(a_center - half_out * 0.75) * outer_r),
            (cx + math.cos(a_center + half_out * 0.75) * outer_r, cy + math.sin(a_center + half_out * 0.75) * outer_r),
            (cx + math.cos(a_center + half_out) * (outer_r - 4), cy + math.sin(a_center + half_out) * (outer_r - 4)),
            (cx + math.cos(a0 + step * 0.90) * root_r, cy + math.sin(a0 + step * 0.90) * root_r),
            (cx + math.cos(a0 + step * 0.82) * 103, cy + math.sin(a0 + step * 0.82) * 103),
            (cx + math.cos(a0 + step * 0.18) * 103, cy + math.sin(a0 + step * 0.18) * 103),
        ])
    smooth_poly(ctx, pts, 0.18)
    fill_stroke(ctx, rad_grad(cx, cy, 96, outer_r, [(0, rgb("#3a3d46")), (0.6, rgb("#25272f")), (1, rgb("#14151b"))], fx=cx - 34, fy=cy - 38), INK, 7.0)

    # tread grooves (dark lines) and top-left highlights
    for i in range(blocks):
        a = math.tau * (i + 0.5) / blocks
        ctx.move_to(cx + math.cos(a) * 106, cy + math.sin(a) * 106)
        ctx.line_to(cx + math.cos(a) * 120.5, cy + math.sin(a) * 120.5)
        ctx.set_line_width(4.0); ctx.set_source_rgba(*rgb("#0c0d12")); ctx.stroke()
        # highlight stroke on each block, stronger on the top-left
        lit = max(0.0, math.cos(a - math.radians(225)))
        if lit > 0.15:
            ctx.new_sub_path()
            ctx.arc(cx, cy, 118.5, a - 0.10, a + 0.10)
            ctx.set_line_width(3.2)
            ctx.set_source_rgba(0.72, 0.76, 0.82, 0.16 + 0.34 * lit)
            ctx.stroke()

    # sidewall rings
    circle(ctx, cx, cy, 100.0)
    fill_stroke(ctx, rad_grad(cx, cy, 60, 102, [(0, rgb("#1c1d24")), (0.6, rgb("#333640")), (1, rgb("#1b1c23"))], fx=cx - 28, fy=cy - 32), INK, 5.5)
    circle(ctx, cx, cy, 90.0)
    ctx.set_line_width(2.5); ctx.set_source_rgba(1, 1, 1, 0.10); ctx.stroke()

    # steel rim
    circle(ctx, cx, cy, 82.0)
    fill_stroke(ctx, lin_grad(cx - 56, cy - 62, cx + 58, cy + 64, [(0, rgb("#dfe5e0")), (0.35, rgb("#aab3ad")), (0.72, rgb("#7c8680")), (1, rgb("#4c5450"))]), INK, 6.0)
    circle(ctx, cx, cy, 70.0)
    fill_stroke(ctx, rgb("#1a1c20"), INK, 4.5)

    # six steel spokes (wide military rim)
    draw_rim_spokes(ctx, cx, cy, 6, 15.0, 70.5, 0.20, 0.24, lin_grad(cx - 56, cy - 58, cx + 56, cy + 60, STEEL), outline=5.0, highlight=True, phase=-math.pi / 2 + math.pi / 6)
    # rim bolts around the hub
    circle(ctx, cx, cy, 27.0)
    fill_stroke(ctx, lin_grad(cx - 24, cy - 24, cx + 24, cy + 24, [(0, rgb("#c8d0cb")), (0.5, rgb("#8d9791")), (1, rgb("#59625d"))]), INK, 4.5)
    for i in range(6):
        a = math.tau * i / 6.0
        circle(ctx, cx + math.cos(a) * 19.0, cy + math.sin(a) * 19.0, 3.0)
        fill_stroke(ctx, rgb("#4e5651"), INK, 1.8)
    circle(ctx, cx, cy, 12.5)
    fill_stroke(ctx, rad_grad(cx, cy, 2, 13, [(0, rgb("#eef2ee")), (0.55, rgb("#aeb8b1")), (1, rgb("#616b65"))], fx=cx - 4, fy=cy - 5), INK, 3.5)
    circle(ctx, cx, cy, 5.0)
    fill_stroke(ctx, rgb("#4a524d"), INK, 2.0)


def draw_bike_wheel(c):
    ctx = c.ctx
    cx = cy = 96.0
    R = 92.0
    # tyre with chevron tread blocks around the edge
    circle(ctx, cx, cy, R)
    fill_stroke(ctx, rad_grad(cx, cy, R * 0.6, R, [(0, rgb("#30333f")), (0.55, rgb("#1c1e26")), (1, rgb("#0c0d12"))], fx=cx - 26, fy=cy - 30), INK, 7.0)
    # visible grey tread blocks around the tyre crown
    for i in range(28):
        a = math.tau * i / 28.0
        for k, da in enumerate((-0.075, 0.075)):
            ctx.save()
            ctx.translate(cx + math.cos(a + da) * (R - 9), cy + math.sin(a + da) * (R - 9))
            ctx.rotate(a + math.pi / 2 + da * 1.8)
            rounded_rect(ctx, -3.6, -9.5, 7.2, 19.0, 3.0)
            fill_stroke(ctx, lin_grad(0, -9, 0, 9, [(0, rgb("#4a4f5e")), (1, rgb("#282b36"))]), INK, 2.6)
            ctx.restore()
    # small tread dots along the sidewall
    for i in range(14):
        a = math.tau * (i + 0.5) / 14.0
        ctx.save()
        ctx.translate(cx + math.cos(a) * (R - 22), cy + math.sin(a) * (R - 22))
        ctx.rotate(a)
        rounded_rect(ctx, -5.0, -2.8, 10.0, 5.6, 2.6)
        ctx.set_source_rgba(*rgb("#3c404e")); ctx.fill()
        ctx.restore()
    ctx.new_sub_path(); ctx.arc(cx, cy, R - 12, math.radians(198), math.radians(260))
    ctx.set_line_width(3.6); ctx.set_source_rgba(1, 1, 1, 0.13); ctx.stroke()

    # steel rim
    circle(ctx, cx, cy, 68.0)
    fill_stroke(ctx, lin_grad(cx - 46, cy - 50, cx + 48, cy + 52, [(0, rgb("#b9c5c9")), (0.5, rgb("#7e8b90")), (1, rgb("#465156"))]), INK, 5.5)
    # neon yellow-green ring
    circle(ctx, cx, cy, 57.0)
    fill_stroke(ctx, lin_grad(cx - 40, cy - 44, cx + 42, cy + 46, [(0, rgb("#eaff6a")), (0.35, rgb("#d2ff1e")), (0.75, rgb("#9fd40a")), (1, rgb("#6c9c05"))]), INK, 4.5)
    circle(ctx, cx, cy, 43.0)
    fill_stroke(ctx, rgb("#11131a"), INK, 4.0)
    # subtle glow inside the yellow ring
    ctx.new_sub_path(); ctx.arc(cx, cy, 50.0, math.radians(200), math.radians(250))
    ctx.set_line_width(3.0); ctx.set_source_rgba(1, 1, 0.7, 0.55); ctx.stroke()

    # hub
    circle(ctx, cx, cy, 22.0)
    fill_stroke(ctx, rad_grad(cx, cy, 2, 23, [(0, rgb("#f6fbfc")), (0.5, rgb("#b9c5ca")), (1, rgb("#68767c"))], fx=cx - 6, fy=cy - 7), INK, 4.5)
    for i in range(5):
        a = -math.pi / 2 + math.tau * i / 5.0
        circle(ctx, cx + math.cos(a) * 14.0, cy + math.sin(a) * 14.0, 2.6)
        fill_stroke(ctx, rgb("#4c585d"), INK, 1.6)
    circle(ctx, cx, cy, 7.5)
    fill_stroke(ctx, lin_grad(cx - 6, cy - 6, cx + 6, cy + 6, [(0, rgb("#a5b1b6")), (1, rgb("#4c585d"))]), INK, 2.8)


def draw_police_wheel(c):
    ctx = c.ctx
    cx = cy = 84.0
    R = 80.5
    circle(ctx, cx, cy, R)
    fill_stroke(ctx, rad_grad(cx, cy, R * 0.55, R, [(0, rgb("#252733")), (0.65, rgb("#15161e")), (1, rgb("#0a0b11"))], fx=cx - 26, fy=cy - 30), INK, 7.0)
    for i in range(32):
        a = math.tau * i / 32.0
        ctx.move_to(cx + math.cos(a) * (R - 11), cy + math.sin(a) * (R - 11))
        ctx.line_to(cx + math.cos(a) * (R - 3), cy + math.sin(a) * (R - 3))
        ctx.set_line_width(2.8); ctx.set_source_rgba(*TIRE_DARK); ctx.stroke()
    ctx.new_sub_path(); ctx.arc(cx, cy, R - 6.5, math.radians(198), math.radians(262))
    ctx.set_line_width(3.8); ctx.set_source_rgba(1, 1, 1, 0.14); ctx.stroke()

    # chrome hubcap dish
    circle(ctx, cx, cy, 63.0)
    fill_stroke(ctx, lin_grad(cx - 46, cy - 50, cx + 48, cy + 52, [(0, rgb("#ffffff")), (0.3, rgb("#e3eaee")), (0.65, rgb("#aab7bd")), (1, rgb("#66747b"))]), INK, 6.0)
    circle(ctx, cx, cy, 55.0)
    fill_stroke(ctx, rad_grad(cx, cy, 10, 56, [(0, rgb("#eef4f7")), (0.55, rgb("#c2ced4")), (1, rgb("#7c8b92"))], fx=cx - 14, fy=cy - 16), INK, 3.0)

    # blue ring
    circle(ctx, cx, cy, 45.0)
    ctx.set_line_width(8.0); ctx.set_source_rgba(*rgb("#1a6fd0")); ctx.stroke()
    circle(ctx, cx, cy, 45.0)
    ctx.set_line_width(4.6); ctx.set_source_rgba(*rgb("#4fc3ff")); ctx.stroke()
    ctx.new_sub_path(); ctx.arc(cx, cy, 45.0, math.radians(200), math.radians(260))
    ctx.set_line_width(2.2); ctx.set_source_rgba(1, 1, 1, 0.75); ctx.stroke()

    # five dark slots around the hub
    for i in range(5):
        a = -math.pi / 2 + math.tau * i / 5.0
        ctx.save()
        ctx.translate(cx + math.cos(a) * 30.0, cy + math.sin(a) * 30.0)
        ctx.rotate(a)
        rounded_rect(ctx, -8.5, -5.2, 17.0, 10.4, 5.2)
        fill_stroke(ctx, lin_grad(-8, -5, 8, 5, [(0, rgb("#11131b")), (1, rgb("#2a2e3b"))]), INK, 3.2)
        ctx.restore()

    # centre cap
    circle(ctx, cx, cy, 18.0)
    fill_stroke(ctx, rad_grad(cx, cy, 2, 19, [(0, rgb("#ffffff")), (0.5, rgb("#c3cfd5")), (1, rgb("#6c7a81"))], fx=cx - 5, fy=cy - 6), INK, 4.5)
    circle(ctx, cx, cy, 7.0)
    fill_stroke(ctx, lin_grad(cx - 5, cy - 5, cx + 5, cy + 5, [(0, rgb("#87959b")), (1, rgb("#3e494e"))]), INK, 2.6)
    circle(ctx, cx - 2.0, cy - 2.2, 2.0)
    ctx.set_source_rgba(1, 1, 1, 0.8); ctx.fill()


# ---------------------------------------------------------------- weapon helpers
def gloss(ctx, x0, y0, x1, y1, w=3.6, alpha=0.6):
    ctx.move_to(x0, y0); ctx.line_to(x1, y1)
    ctx.set_line_width(w); ctx.set_source_rgba(1, 1, 1, alpha); ctx.stroke()


def bolt(ctx, x, y, r=3.2, fill=rgb("#55646a")):
    circle(ctx, x, y, r)
    fill_stroke(ctx, fill, INK, 2.2)
    circle(ctx, x - r * 0.28, y - r * 0.3, r * 0.3)
    ctx.set_source_rgba(1, 1, 1, 0.55); ctx.fill()


def glow_circle(ctx, x, y, r, col=CYAN_GLOW, core=CYAN_CORE):
    circle(ctx, x, y, r)
    fill_stroke(ctx, rad_grad(x, y, 0, r, [(0, core), (0.55, col), (1, rgb("#0d7d9a"))], fx=x - r * 0.25, fy=y - r * 0.25), INK, 3.2)


def red_drum(ctx, cx, cy, r, hole_x=None, hole_y=None, hole_r=None):
    if hole_x is None:
        hole_x, hole_y, hole_r = cx + r * 0.42, cy - r * 0.32, r * 0.34
    circle(ctx, cx, cy, r)
    fill_stroke(ctx, rad_grad(cx, cy, r * 0.15, r * 1.05, [(0, rgb("#ff5c48")), (0.38, rgb("#ef1119")), (0.78, rgb("#bf0710")), (1, rgb("#76040a"))], fx=cx - r * 0.35, fy=cy - r * 0.4), INK, 8.0)
    # inner hub / hole in teal
    circle(ctx, hole_x, hole_y, hole_r)
    fill_stroke(ctx, rad_grad(hole_x, hole_y, 0, hole_r, [(0, rgb("#3c6c6e")), (0.6, rgb("#1d3638")), (1, rgb("#0d1b1d"))]), INK, 4.0)
    circle(ctx, hole_x - hole_r * 0.2, hole_y - hole_r * 0.25, hole_r * 0.32)
    ctx.set_source_rgba(1, 1, 1, 0.42); ctx.fill()
    # glossy arc on the drum
    ctx.new_sub_path()
    ctx.arc(cx, cy, r * 0.72, math.radians(200), math.radians(250))
    ctx.set_line_width(max(2.6, r * 0.14)); ctx.set_source_rgba(1, 1, 1, 0.5); ctx.stroke()
    ctx.new_sub_path()
    ctx.arc(cx, cy, r * 0.72, math.radians(258), math.radians(268))
    ctx.set_line_width(max(2.2, r * 0.10)); ctx.set_source_rgba(1, 1, 1, 0.35); ctx.stroke()


def vent_slot(ctx, x, y, w, h, fill=rgb("#0e1017"), r=3.0, outline=4.0):
    rounded_rect(ctx, x, y, w, h, r)
    fill_stroke(ctx, fill, INK, outline)
    ctx.move_to(x + 3, y + h * 0.28); ctx.line_to(x + w - 3, y + h * 0.28)
    ctx.set_line_width(1.8); ctx.set_source_rgba(1, 1, 1, 0.14); ctx.stroke()


def glow_panel(ctx, x, y, w, h, r=4.0, outline=4.0, col=CYAN_GLOW, core=CYAN_CORE):
    rounded_rect(ctx, x, y, w, h, r)
    fill_stroke(ctx, lin_grad(x, y, x + w, y + h, [(0, core), (0.45, col), (1, rgb("#0e8ba8"))]), INK, outline)
    rounded_rect(ctx, x + w * 0.16, y + h * 0.16, w * 0.68, h * 0.28, r * 0.5)
    ctx.set_source_rgba(1, 1, 1, 0.6); ctx.fill()


# ---------------------------------------------------------------- spy car guns
def draw_spycar_gun1(c):
    ctx = c.ctx
    # barrel (behind the gas block)
    rounded_rect(ctx, 196, 39, 104, 19, 8.5)
    fill_stroke(ctx, lin_grad(196, 39, 280, 60, [(0, rgb("#e7eef1")), (0.4, rgb("#bcc9ce")), (1, rgb("#6d7c82"))]), INK, 8.5)
    rounded_rect(ctx, 278, 35, 22, 27, 7)
    fill_stroke(ctx, lin_grad(278, 35, 300, 62, METAL), INK, 7.5)
    ellipse_bore(ctx, 297, 48.5, 3.6, 6.2)
    gloss(ctx, 208, 43.5, 272, 43.5, 3.2, 0.65)

    # front gas block / barrel shroud
    pts = [(166, 30), (196, 28), (220, 40), (224, 58), (216, 76), (202, 88), (176, 92), (158, 84), (150, 66), (154, 44)]
    smooth_poly(ctx, pts, 0.32)
    fill_stroke(ctx, lin_grad(160, 28, 205, 92, [(0, rgb("#bfe9eb")), (0.35, rgb("#8dc1c3")), (0.78, rgb("#568a8c")), (1, rgb("#355b5d"))]), INK, 8.5)
    # light metal side plate on the gas block
    rounded_rect(ctx, 168, 42, 34, 27, 7)
    fill_stroke(ctx, lin_grad(168, 42, 202, 69, [(0, rgb("#f3fafb")), (0.55, rgb("#c2d2d6")), (1, rgb("#7d9095"))]), INK, 5.0)
    gloss(ctx, 175, 48, 193, 48, 2.6, 0.75)
    vent_slot(ctx, 176, 76, 18, 6, rgb("#243e40"), 2.5, 3.0)

    # main teal receiver
    body = [(19, 58), (48, 51), (96, 48), (142, 50), (176, 56), (190, 68), (188, 82), (170, 90), (138, 94), (102, 91), (70, 86), (43, 80), (21, 73)]
    smooth_poly(ctx, body, 0.34)
    fill_stroke(ctx, lin_grad(30, 48, 150, 96, [(0, rgb("#c6eef0")), (0.3, rgb("#93c8ca")), (0.72, rgb("#5c8f91")), (1, rgb("#355a5c"))]), INK, 9.0)
    # dark teal shadow along the bottom and panel seam
    ctx.save(); smooth_poly(ctx, body, 0.34); ctx.clip()
    ctx.rectangle(0, 80, 210, 20); ctx.set_source_rgba(0.08, 0.16, 0.18, 0.42); ctx.fill()
    ctx.restore()
    gloss(ctx, 34, 56, 118, 53, 3.4, 0.58)
    vent_slot(ctx, 40, 61, 28, 8, rgb("#1c3335"), 3.0, 3.6)
    gloss(ctx, 42, 64.5, 62, 64.5, 1.8, 0.25)
    bolt(ctx, 152, 68, 3.0)

    # trigger guard below the receiver
    guard = [(58, 84), (66, 98), (82, 108), (102, 110), (116, 100), (120, 86), (104, 90), (88, 92), (72, 90)]
    smooth_poly(ctx, guard, 0.3)
    fill_stroke(ctx, lin_grad(70, 84, 110, 112, [(0, rgb("#7fb3b5")), (1, rgb("#396365"))]), INK, 7.5)
    ellipse_bore(ctx, 90, 97, 11.0, 7.2, rgb("#0d181a"), 3.6)

    # round red drum magazine
    red_drum(ctx, 133, 99.5, 21.0, 143, 93, 7.0)

    # red top cowling
    cowl = [(9, 47), (26, 36), (62, 25), (98, 19), (140, 19), (164, 24), (172, 35), (164, 48), (146, 55), (128, 61), (102, 64), (72, 61), (44, 56), (20, 53)]
    smooth_poly(ctx, cowl, 0.28)
    fill_stroke(ctx, lin_grad(40, 18, 130, 68, [(0, rgb("#ff6650")), (0.22, rgb("#f21a20")), (0.62, rgb("#d00811")), (1, rgb("#8b040b"))]), INK, 9.0)
    ctx.save(); smooth_poly(ctx, cowl, 0.28); ctx.clip()
    ctx.rectangle(0, 48, 190, 24); ctx.set_source_rgba(0.25, 0.0, 0.02, 0.35); ctx.fill()
    ctx.restore()
    # glossy highlight along the top ridge
    ctx.move_to(38, 36); ctx.curve_to(68, 26, 110, 22, 148, 24)
    ctx.set_line_width(4.0); ctx.set_source_rgba(1, 0.78, 0.68, 0.62); ctx.stroke()
    ctx.move_to(140, 30); ctx.curve_to(152, 30, 160, 33, 164, 38)
    ctx.set_line_width(2.8); ctx.set_source_rgba(1, 0.85, 0.75, 0.42); ctx.stroke()
    # dark red intake slot
    vent_slot(ctx, 112, 38, 28, 7, rgb("#5e0308"), 3.0, 3.4)
    bolt(ctx, 76, 48, 2.6, rgb("#8f050b"))


def ellipse_bore(ctx, cx, cy, rx, ry, fill=rgb("#10151d"), outline=4.0):
    ctx.save(); ctx.translate(cx, cy); ctx.scale(rx, ry); circle(ctx, 0, 0, 1); ctx.restore()
    fill_stroke(ctx, fill, INK, outline)


def draw_spycar_gun2(c):
    ctx = c.ctx
    # top carry handle behind the housing
    handle = [(198, 58), (202, 28), (214, 16), (242, 14), (254, 24), (258, 54)]
    ctx.move_to(*handle[0])
    ctx.curve_to(200, 34, 206, 20, 220, 18)
    ctx.curve_to(234, 16, 248, 18, 252, 30)
    ctx.line_to(256, 56)
    ctx.set_line_width(15.0); ctx.set_source_rgba(*INK); ctx.stroke_preserve()
    ctx.set_line_width(7.5); ctx.set_source_rgba(*rgb("#b9c9ce")); ctx.stroke()

    # muzzle behind the front housing
    rounded_rect(ctx, 326, 76, 28, 30, 9)
    fill_stroke(ctx, lin_grad(326, 76, 354, 106, METAL_DARK), INK, 8.0)
    ellipse_bore(ctx, 350, 91, 4.5, 8.5, rgb("#0b1b22"), 3.5)
    glow_circle(ctx, 350, 91, 3.2, rgb("#58e9ff"), rgb("#e5feff"))

    # big red cowling on top
    cowl = [(18, 78), (40, 58), (86, 40), (140, 31), (200, 33), (242, 44), (258, 62), (252, 80), (230, 90), (196, 96), (150, 94), (104, 88), (60, 88), (30, 86)]
    smooth_poly(ctx, cowl, 0.3)
    fill_stroke(ctx, lin_grad(60, 28, 190, 100, [(0, rgb("#ff6b52")), (0.22, rgb("#f31c22")), (0.62, rgb("#cf0912")), (1, rgb("#85040b"))]), INK, 9.5)
    ctx.save(); smooth_poly(ctx, cowl, 0.3); ctx.clip()
    ctx.rectangle(0, 72, 280, 32); ctx.set_source_rgba(0.25, 0.0, 0.02, 0.34); ctx.fill()
    ctx.restore()
    ctx.move_to(46, 62); ctx.curve_to(82, 42, 130, 32, 186, 34)
    ctx.set_line_width(5.0); ctx.set_source_rgba(1, 0.8, 0.7, 0.66); ctx.stroke()
    ctx.move_to(188, 40); ctx.curve_to(214, 42, 236, 49, 246, 60)
    ctx.set_line_width(3.4); ctx.set_source_rgba(1, 0.86, 0.76, 0.45); ctx.stroke()
    vent_slot(ctx, 164, 54, 46, 11, rgb("#5c0308"), 4.0, 4.2)
    vent_slot(ctx, 78, 62, 26, 8, rgb("#5c0308"), 3.2, 3.6)
    bolt(ctx, 122, 55, 3.0, rgb("#8e050c"))

    # main teal body
    body = [(25, 86), (60, 78), (120, 76), (185, 82), (225, 94), (246, 110), (246, 138), (224, 152), (186, 158), (142, 154), (100, 148), (64, 138), (34, 126), (22, 108)]
    smooth_poly(ctx, body, 0.34)
    fill_stroke(ctx, lin_grad(40, 76, 190, 158, [(0, rgb("#c6eef0")), (0.28, rgb("#95c9cb")), (0.66, rgb("#5d9092")), (1, rgb("#33585a"))]), INK, 9.5)
    ctx.save(); smooth_poly(ctx, body, 0.34); ctx.clip()
    ctx.rectangle(0, 132, 260, 34); ctx.set_source_rgba(0.07, 0.15, 0.17, 0.42); ctx.fill()
    ctx.restore()
    gloss(ctx, 44, 88, 128, 84, 3.8, 0.58)
    vent_slot(ctx, 46, 100, 46, 11, rgb("#1b3234"), 4.0, 4.2)
    gloss(ctx, 50, 104.5, 88, 104.5, 1.8, 0.22)
    vent_slot(ctx, 108, 104, 38, 10, rgb("#1b3234"), 4.0, 4.0)
    bolt(ctx, 190, 110, 3.4)
    bolt(ctx, 208, 124, 3.4)

    # trigger guard under the body
    guard = [(104, 140), (112, 164), (130, 180), (152, 178), (166, 160), (168, 140), (148, 148), (128, 150), (114, 144)]
    smooth_poly(ctx, guard, 0.3)
    fill_stroke(ctx, lin_grad(115, 140, 155, 182, [(0, rgb("#7fb3b5")), (1, rgb("#365f61"))]), INK, 8.0)
    ellipse_bore(ctx, 138, 160, 14.0, 9.0, rgb("#0d181a"), 4.0)

    # round red drum
    red_drum(ctx, 178, 177, 28.0, 192, 167, 9.8)

    # front mechanical housing (light teal / steel)
    front = [(212, 66), (244, 52), (286, 54), (322, 66), (340, 86), (342, 104), (328, 124), (302, 142), (270, 150), (244, 146), (224, 132), (210, 110), (205, 86)]
    smooth_poly(ctx, front, 0.26)
    fill_stroke(ctx, lin_grad(240, 52, 300, 150, [(0, rgb("#d4f3f4")), (0.3, rgb("#a3d2d4")), (0.65, rgb("#6fa2a4")), (1, rgb("#3e686a"))]), INK, 9.0)
    # panel seam separating body and housing
    ctx.move_to(226, 70); ctx.line_to(218, 98); ctx.line_to(228, 126); ctx.line_to(250, 140)
    ctx.set_line_width(5.0); ctx.set_source_rgba(*INK); ctx.stroke()
    ctx.move_to(232, 76); ctx.line_to(226, 98); ctx.line_to(234, 120)
    ctx.set_line_width(2.4); ctx.set_source_rgba(1, 1, 1, 0.32); ctx.stroke()
    # upper barrel shroud
    rounded_rect(ctx, 258, 58, 68, 24, 9)
    fill_stroke(ctx, lin_grad(258, 58, 326, 82, [(0, rgb("#f5fbfc")), (0.45, rgb("#c8d8dc")), (1, rgb("#7c9398"))]), INK, 6.0)
    gloss(ctx, 268, 64, 316, 64, 3.0, 0.72)
    vent_slot(ctx, 300, 68, 20, 6, rgb("#1c383a"), 2.6, 3.0)
    # side details: recessed dark panel with one energy slot, steel breech block
    recess = [(242, 94), (272, 86), (292, 96), (288, 114), (264, 122), (244, 114)]
    smooth_poly(ctx, recess, 0.24)
    fill_stroke(ctx, lin_grad(244, 86, 288, 120, [(0, rgb("#3a6062")), (1, rgb("#152c2e"))]), INK, 5.5)
    glow_panel(ctx, 254, 98, 26, 10, 4.0, 3.8)
    bolt(ctx, 279, 108, 2.6, rgb("#6f9294"))
    rounded_rect(ctx, 308, 90, 24, 32, 8)
    fill_stroke(ctx, lin_grad(308, 90, 332, 122, [(0, rgb("#d7e4e7")), (0.5, rgb("#98acb0")), (1, rgb("#566b70"))]), INK, 6.0)
    rounded_rect(ctx, 313, 97, 14, 5, 2.2)
    fill_stroke(ctx, rgb("#17292b"), None)
    rounded_rect(ctx, 313, 110, 14, 5, 2.2)
    fill_stroke(ctx, rgb("#17292b"), None)
    gloss(ctx, 313, 94, 327, 94, 1.8, 0.55)
    rounded_rect(ctx, 246, 128, 50, 14, 6)
    fill_stroke(ctx, lin_grad(246, 128, 296, 142, [(0, rgb("#c2d3d7")), (1, rgb("#63777c"))]), INK, 5.0)
    # pivot bolt
    circle(ctx, 238, 108, 11.0)
    fill_stroke(ctx, rad_grad(238, 108, 1, 11.5, [(0, rgb("#f6fbfc")), (0.55, rgb("#aebbc0")), (1, rgb("#5c6a70"))]), INK, 5.0)
    circle(ctx, 238, 108, 4.6)
    fill_stroke(ctx, rgb("#3c494e"), INK, 2.4)
    bolt(ctx, 268, 74, 3.0)
    bolt(ctx, 310, 130, 2.8)
    bolt(ctx, 326, 76, 2.8)


def spline_path(ctx, pts):
    ctx.new_path()
    ctx.move_to(*pts[0])
    n = len(pts)
    for i in range(n - 1):
        p0 = pts[max(i - 1, 0)]; p1 = pts[i]; p2 = pts[i + 1]; p3 = pts[min(i + 2, n - 1)]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6.0, p1[1] + (p2[1] - p0[1]) / 6.0)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6.0, p2[1] - (p3[1] - p1[1]) / 6.0)
        ctx.curve_to(c1[0], c1[1], c2[0], c2[1], p2[0], p2[1])


def draw_spycar_gun3(c):
    ctx = c.ctx
    # blue perforated ammo box on top-left
    box = [(64, 44), (60, 20), (72, 8), (108, 6), (114, 18), (108, 46), (94, 54), (72, 52)]
    smooth_poly(ctx, box, 0.22)
    fill_stroke(ctx, lin_grad(64, 8, 108, 54, [(0, rgb("#eef8fb")), (0.35, rgb("#a9d3e0")), (0.75, rgb("#5f93a8")), (1, rgb("#345c6f"))]), INK, 8.0)
    for row in range(3):
        for col in range(4):
            x = 72 + col * 9 + (row % 2) * 2
            y = 18 + row * 9
            circle(ctx, x, y, 2.2)
            ctx.set_source_rgba(0.12, 0.26, 0.34, 0.65); ctx.fill()
    gloss(ctx, 70, 14, 102, 12, 2.8, 0.6)

    # rear teal motor housing
    rear = [(26, 68), (56, 58), (96, 60), (112, 74), (112, 104), (96, 118), (58, 122), (30, 110), (22, 88)]
    smooth_poly(ctx, rear, 0.34)
    fill_stroke(ctx, lin_grad(34, 58, 105, 120, [(0, rgb("#c6eef0")), (0.3, rgb("#93c8ca")), (0.72, rgb("#5c8f91")), (1, rgb("#33585a"))]), INK, 8.5)
    circle(ctx, 58, 90, 22.0)
    fill_stroke(ctx, rad_grad(58, 90, 2, 22, [(0, rgb("#315b5d")), (0.65, rgb("#172e30")), (1, rgb("#0b191b"))]), INK, 5.5)
    for i in range(6):
        a = math.tau * i / 6.0
        ctx.move_to(58 + math.cos(a) * 6, 90 + math.sin(a) * 6)
        ctx.line_to(58 + math.cos(a) * 16, 90 + math.sin(a) * 16)
        ctx.set_line_width(3.0); ctx.set_source_rgba(*rgb("#5f9294")); ctx.stroke()
    circle(ctx, 58, 90, 6.5)
    fill_stroke(ctx, rad_grad(58, 90, 1, 7, [(0, rgb("#d9f5f6")), (1, rgb("#5c8f91"))]), INK, 3.0)
    gloss(ctx, 36, 68, 86, 64, 3.0, 0.55)

    # yellow ammo belt hanging under the gun
    belt_pts = [(86, 92), (70, 112), (70, 136), (86, 158), (112, 176), (142, 187), (172, 190)]
    spline_path(ctx, belt_pts)
    ctx.set_line_width(27.0); ctx.set_source_rgba(*INK); ctx.stroke()
    spline_path(ctx, belt_pts)
    ctx.set_line_width(17.0); ctx.set_source_rgba(*rgb("#ffd21a")); ctx.stroke()
    spline_path(ctx, belt_pts)
    ctx.set_line_width(8.0); ctx.set_source_rgba(*rgb("#ffe76a")); ctx.stroke()
    spline_path(ctx, [(76, 108), (74, 130), (88, 150), (110, 166)])
    ctx.set_line_width(2.4); ctx.set_source_rgba(1, 1, 1, 0.45); ctx.stroke()
    # belt segment marks
    def belt_pt(t):
        # sample the polyline for segment ticks
        seg = [(86, 92), (70, 112), (70, 136), (86, 158), (112, 176), (142, 187), (172, 190)]
        idx = min(int(t * (len(seg) - 1)), len(seg) - 2)
        f = t * (len(seg) - 1) - idx
        return (seg[idx][0] + (seg[idx + 1][0] - seg[idx][0]) * f, seg[idx][1] + (seg[idx + 1][1] - seg[idx][1]) * f)
    for i in range(1, 13):
        t = i / 13.0
        x, y = belt_pt(t)
        x2, y2 = belt_pt(min(1.0, t + 0.01))
        dx, dy = x2 - x, y2 - y
        L = max(0.001, math.hypot(dx, dy)); nx, ny = -dy / L, dx / L
        ctx.move_to(x - nx * 8, y - ny * 8); ctx.line_to(x + nx * 8, y + ny * 8)
        ctx.set_line_width(2.6); ctx.set_source_rgba(0.48, 0.30, 0.02, 0.85); ctx.stroke()

    # main teal receiver
    body = [(94, 82), (132, 76), (184, 80), (218, 90), (232, 108), (228, 130), (204, 144), (164, 148), (126, 144), (100, 130), (90, 108)]
    smooth_poly(ctx, body, 0.32)
    fill_stroke(ctx, lin_grad(100, 76, 200, 148, [(0, rgb("#c6eef0")), (0.3, rgb("#93c8ca")), (0.72, rgb("#5c8f91")), (1, rgb("#33585a"))]), INK, 9.0)
    gloss(ctx, 108, 88, 180, 86, 3.6, 0.6)
    vent_slot(ctx, 110, 100, 34, 9, rgb("#1b3234"), 3.6, 3.8)
    vent_slot(ctx, 156, 98, 26, 8, rgb("#1b3234"), 3.2, 3.6)
    bolt(ctx, 204, 112, 3.2)

    # trigger guard and red trigger
    guard = [(132, 138), (140, 158), (160, 172), (184, 170), (198, 152), (200, 132), (180, 142), (158, 146), (142, 142)]
    smooth_poly(ctx, guard, 0.3)
    fill_stroke(ctx, lin_grad(145, 136, 185, 174, [(0, rgb("#7fb3b5")), (1, rgb("#355d5f"))]), INK, 7.5)
    ellipse_bore(ctx, 168, 154, 14.0, 8.5, rgb("#0d181a"), 4.0)
    ctx.move_to(176, 146); ctx.curve_to(184, 148, 184, 158, 176, 162)
    ctx.set_line_width(4.5); ctx.set_source_rgba(*rgb("#e4141c")); ctx.stroke_preserve()
    ctx.set_line_width(1.8); ctx.set_source_rgba(*INK); ctx.stroke()

    # red top cowling
    cowl = [(98, 74), (114, 54), (140, 38), (170, 32), (198, 34), (214, 46), (216, 64), (204, 80), (180, 92), (150, 90), (122, 84)]
    smooth_poly(ctx, cowl, 0.3)
    fill_stroke(ctx, lin_grad(120, 30, 190, 94, [(0, rgb("#ff6650")), (0.25, rgb("#f21a20")), (0.65, rgb("#cf0811")), (1, rgb("#87040b"))]), INK, 9.0)
    ctx.save(); smooth_poly(ctx, cowl, 0.3); ctx.clip()
    ctx.rectangle(0, 68, 230, 30); ctx.set_source_rgba(0.25, 0.0, 0.02, 0.34); ctx.fill()
    ctx.restore()
    ctx.move_to(120, 56); ctx.curve_to(140, 42, 166, 36, 194, 38)
    ctx.set_line_width(4.2); ctx.set_source_rgba(1, 0.8, 0.7, 0.64); ctx.stroke()
    vent_slot(ctx, 152, 56, 32, 8, rgb("#5c0308"), 3.2, 3.6)
    bolt(ctx, 124, 68, 2.6, rgb("#8e050c"))

    # rotary barrel housing: light metal block, red band, steel ring
    rounded_rect(ctx, 208, 44, 44, 58, 10)
    fill_stroke(ctx, lin_grad(208, 44, 252, 102, [(0, rgb("#eef6f8")), (0.45, rgb("#bccad0")), (1, rgb("#6d7e84"))]), INK, 8.0)
    gloss(ctx, 216, 52, 244, 52, 3.0, 0.72)
    bolt(ctx, 228, 88, 3.0)
    rounded_rect(ctx, 244, 42, 40, 62, 10)
    fill_stroke(ctx, lin_grad(244, 42, 284, 104, [(0, rgb("#ff6250")), (0.3, rgb("#ee141c")), (0.75, rgb("#bd0710")), (1, rgb("#7c040a"))]), INK, 8.5)
    gloss(ctx, 252, 52, 276, 52, 3.2, 0.66)
    rounded_rect(ctx, 280, 48, 24, 50, 9)
    fill_stroke(ctx, lin_grad(280, 48, 304, 98, METAL), INK, 7.5)
    gloss(ctx, 286, 56, 298, 56, 2.6, 0.7)

    # triple rotary barrels
    for i, y in enumerate((55, 72, 88)):
        rounded_rect(ctx, 300, y, 66, 11, 5.5)
        fill_stroke(ctx, lin_grad(300, y, 366, y + 11, [(0, rgb("#e7eef1")), (0.45, rgb("#b9c7cc")), (1, rgb("#5f6f75"))]), INK, 6.0)
        gloss(ctx, 310, y + 3.2, 350, y + 3.2, 2.0, 0.68)
        rounded_rect(ctx, 358, y - 0.5, 10, 12, 4)
        fill_stroke(ctx, rgb("#3c4a50"), INK, 4.0)


def draw_spycar_gun4(c):
    ctx = c.ctx
    # two cyan energy capsules at the rear
    for (x, y, w, h) in ((26, 60, 24, 42), (54, 56, 30, 50)):
        rounded_rect(ctx, x, y, w, h, w * 0.45)
        fill_stroke(ctx, lin_grad(x, y, x + w, y + h, [(0, rgb("#e5feff")), (0.35, rgb("#52e8ff")), (0.8, rgb("#0fa2c4")), (1, rgb("#086079"))]), INK, 7.0)
        gloss(ctx, x + w * 0.3, y + 7, x + w * 0.3, y + h - 8, 3.0, 0.75)
        rounded_rect(ctx, x + 2, y - 4, w - 4, 9, 4)
        fill_stroke(ctx, lin_grad(x, y - 4, x + w, y + 5, METAL), INK, 4.5)

    # main teal receiver
    body = [(42, 62), (78, 52), (126, 50), (176, 52), (208, 60), (218, 74), (214, 88), (192, 96), (150, 98), (104, 96), (66, 92), (42, 84), (36, 72)]
    smooth_poly(ctx, body, 0.32)
    fill_stroke(ctx, lin_grad(50, 50, 190, 98, [(0, rgb("#c6eef0")), (0.3, rgb("#93c8ca")), (0.72, rgb("#5c8f91")), (1, rgb("#33585a"))]), INK, 9.0)
    gloss(ctx, 62, 60, 130, 57, 3.4, 0.58)
    vent_slot(ctx, 74, 70, 34, 9, rgb("#1b3234"), 3.6, 3.8)
    bolt(ctx, 140, 82, 3.2)

    # red cover block on top
    cowl = [(126, 18), (150, 12), (190, 12), (204, 22), (206, 46), (196, 58), (164, 62), (134, 60), (122, 48), (120, 30)]
    smooth_poly(ctx, cowl, 0.3)
    fill_stroke(ctx, lin_grad(130, 12, 190, 62, [(0, rgb("#ff6650")), (0.25, rgb("#f21a20")), (0.65, rgb("#cf0811")), (1, rgb("#87040b"))]), INK, 9.0)
    ctx.move_to(136, 26); ctx.curve_to(150, 18, 176, 17, 194, 20)
    ctx.set_line_width(4.0); ctx.set_source_rgba(1, 0.8, 0.7, 0.64); ctx.stroke()
    vent_slot(ctx, 146, 34, 28, 8, rgb("#5c0308"), 3.2, 3.6)

    # small teal grip under the body
    grip = [(88, 88), (130, 88), (134, 104), (122, 114), (100, 112), (88, 102)]
    smooth_poly(ctx, grip, 0.3)
    fill_stroke(ctx, lin_grad(92, 88, 128, 114, [(0, rgb("#7fb3b5")), (1, rgb("#355d5f"))]), INK, 7.5)

    # red drum
    red_drum(ctx, 176, 104, 22.0, 186, 97, 7.5)

    # front glowing vent block
    rounded_rect(ctx, 202, 36, 52, 62, 11)
    fill_stroke(ctx, lin_grad(202, 36, 254, 98, [(0, rgb("#f2fafb")), (0.45, rgb("#bbcfd5")), (1, rgb("#61767c"))]), INK, 8.5)
    for gy in (43, 68):
        for gx in (209, 228):
            glow_panel(ctx, gx, gy, 16, 17, 4.0, 3.8)
    gloss(ctx, 210, 40, 240, 40, 2.4, 0.55)

    # steel collar
    rounded_rect(ctx, 250, 34, 26, 64, 9)
    fill_stroke(ctx, lin_grad(250, 34, 276, 98, METAL), INK, 8.0)
    gloss(ctx, 257, 44, 257, 78, 3.0, 0.55)
    bolt(ctx, 263, 84, 2.8)

    # orange-red muzzle ring
    rounded_rect(ctx, 272, 32, 24, 68, 9)
    fill_stroke(ctx, lin_grad(272, 32, 296, 100, [(0, rgb("#ff8a2a")), (0.25, rgb("#ff4b2a")), (0.7, rgb("#d1121a")), (1, rgb("#7e040a"))]), INK, 8.5)
    gloss(ctx, 280, 42, 280, 82, 3.0, 0.58)

    # muzzle tip
    rounded_rect(ctx, 294, 50, 34, 26, 9)
    fill_stroke(ctx, lin_grad(294, 50, 328, 76, [(0, rgb("#c6eef0")), (0.45, rgb("#7fb0b2")), (1, rgb("#355d5f"))]), INK, 8.0)
    gloss(ctx, 302, 55, 318, 55, 2.6, 0.66)
    ellipse_bore(ctx, 325, 63, 3.5, 7.8, rgb("#0e1c20"), 3.4)
    glow_circle(ctx, 325, 63, 2.4, rgb("#58e9ff"), rgb("#e5feff"))


def draw_spycar_gun5(c):
    ctx = c.ctx
    # central teal body
    body = [(86, 98), (128, 84), (188, 82), (246, 88), (286, 104), (300, 128), (292, 158), (260, 180), (218, 190), (170, 186), (130, 170), (100, 146), (82, 122)]
    smooth_poly(ctx, body, 0.32)
    fill_stroke(ctx, lin_grad(110, 82, 250, 190, [(0, rgb("#c6eef0")), (0.3, rgb("#93c8ca")), (0.7, rgb("#5c8f91")), (1, rgb("#33585a"))]), INK, 9.5)
    ctx.save(); smooth_poly(ctx, body, 0.32); ctx.clip()
    ctx.rectangle(0, 156, 320, 44); ctx.set_source_rgba(0.07, 0.15, 0.17, 0.4); ctx.fill()
    ctx.restore()
    gloss(ctx, 136, 94, 232, 94, 3.8, 0.58)
    vent_slot(ctx, 146, 108, 38, 10, rgb("#1b3234"), 4.0, 4.2)
    vent_slot(ctx, 194, 106, 30, 9, rgb("#1b3234"), 3.6, 3.8)
    bolt(ctx, 248, 122, 3.4)

    # left red wing / cowling
    wing_l = [(20, 112), (42, 98), (86, 88), (134, 90), (158, 102), (160, 126), (140, 144), (100, 150), (58, 144), (30, 130)]
    smooth_poly(ctx, wing_l, 0.3)
    fill_stroke(ctx, lin_grad(50, 88, 130, 150, [(0, rgb("#ff6650")), (0.25, rgb("#f21a20")), (0.65, rgb("#cf0811")), (1, rgb("#87040b"))]), INK, 9.0)
    ctx.move_to(42, 110); ctx.curve_to(68, 96, 108, 92, 144, 100)
    ctx.set_line_width(4.0); ctx.set_source_rgba(1, 0.8, 0.7, 0.62); ctx.stroke()
    vent_slot(ctx, 74, 112, 34, 8, rgb("#5c0308"), 3.2, 3.6)
    bolt(ctx, 126, 122, 2.6, rgb("#8e050c"))

    # right red cowling
    wing_r = [(206, 84), (238, 72), (278, 74), (304, 88), (308, 108), (292, 122), (258, 128), (224, 118), (206, 102)]
    smooth_poly(ctx, wing_r, 0.3)
    fill_stroke(ctx, lin_grad(230, 72, 290, 128, [(0, rgb("#ff6650")), (0.25, rgb("#f21a20")), (0.65, rgb("#cf0811")), (1, rgb("#87040b"))]), INK, 9.0)
    ctx.move_to(224, 88); ctx.curve_to(244, 78, 274, 80, 292, 90)
    ctx.set_line_width(3.8); ctx.set_source_rgba(1, 0.8, 0.7, 0.62); ctx.stroke()
    vent_slot(ctx, 238, 96, 26, 7, rgb("#5c0308"), 3.0, 3.4)

    # twin glowing plasma coils on top
    for x0 in (112, 194):
        w = 54.0
        # dark housing body
        rounded_rect(ctx, x0 - 4, 16, w + 8, 80, 14)
        fill_stroke(ctx, lin_grad(x0, 16, x0 + w, 96, [(0, rgb("#a9b8bd")), (0.35, rgb("#637479")), (1, rgb("#2b3a3e"))]), INK, 8.5)
        # top cap
        rounded_rect(ctx, x0 - 2, 8, w + 4, 18, 8)
        fill_stroke(ctx, lin_grad(x0, 8, x0 + w, 26, [(0, rgb("#f2fafb")), (0.5, rgb("#b7c8cd")), (1, rgb("#62757a"))]), INK, 6.5)
        gloss(ctx, x0 + 8, 14, x0 + w - 10, 14, 2.4, 0.7)
        # three cyan energy rings
        for y in (34, 52, 70):
            rounded_rect(ctx, x0 + 2, y, w - 4, 12, 5)
            fill_stroke(ctx, lin_grad(x0, y, x0 + w, y + 12, [(0, rgb("#e5feff")), (0.35, rgb("#52e8ff")), (0.8, rgb("#0fa2c4")), (1, rgb("#086079"))]), INK, 4.6)
            ctx.move_to(x0 + 9, y + 3.2); ctx.line_to(x0 + w - 12, y + 3.2)
            ctx.set_line_width(2.2); ctx.set_source_rgba(1, 1, 1, 0.72); ctx.stroke()

    # teal lower frame / trigger guard
    frame = [(132, 160), (146, 190), (170, 208), (202, 204), (224, 184), (232, 158), (206, 168), (180, 172), (154, 168)]
    smooth_poly(ctx, frame, 0.3)
    fill_stroke(ctx, lin_grad(150, 158, 210, 208, [(0, rgb("#4f8082")), (1, rgb("#27494b"))]), INK, 8.0)
    ellipse_bore(ctx, 184, 186, 22.0, 12.0, rgb("#0c181a"), 4.5)

    # orange hose from the body to the front box
    hose_pts = [(112, 124), (96, 152), (96, 188), (118, 214), (152, 226), (194, 198)]
    spline_path(ctx, hose_pts)
    ctx.set_line_width(23.0); ctx.set_source_rgba(*INK); ctx.stroke()
    spline_path(ctx, hose_pts)
    ctx.set_line_width(14.0); ctx.set_source_rgba(*rgb("#ff7a16")); ctx.stroke()
    spline_path(ctx, hose_pts)
    ctx.set_line_width(7.0); ctx.set_source_rgba(*rgb("#ffb347")); ctx.stroke()
    spline_path(ctx, [(108, 132), (99, 154), (99, 186), (120, 208), (150, 218)])
    ctx.set_line_width(2.6); ctx.set_source_rgba(1, 1, 0.9, 0.55); ctx.stroke()

    # orange junction box on the lower body
    box = [(190, 146), (222, 144), (238, 158), (238, 184), (222, 196), (190, 192), (178, 178), (178, 160)]
    smooth_poly(ctx, box, 0.26)
    fill_stroke(ctx, lin_grad(184, 144, 232, 196, [(0, rgb("#ffb03a")), (0.35, rgb("#ff7a16")), (0.8, rgb("#cc4a04")), (1, rgb("#7d2a02"))]), INK, 8.0)
    gloss(ctx, 194, 154, 220, 152, 3.2, 0.62)
    bolt(ctx, 210, 176, 3.4, rgb("#8a3905"))

    # front cannon assembly
    # rear light teal coupling
    rounded_rect(ctx, 284, 82, 58, 58, 12)
    fill_stroke(ctx, lin_grad(284, 82, 342, 140, [(0, rgb("#d4f3f4")), (0.35, rgb("#9bcacc")), (0.75, rgb("#5d9092")), (1, rgb("#33585a"))]), INK, 9.0)
    gloss(ctx, 296, 92, 330, 92, 3.2, 0.6)
    bolt(ctx, 320, 126, 3.2)
    # main dark teal barrel housing
    rounded_rect(ctx, 334, 84, 118, 62, 14)
    fill_stroke(ctx, lin_grad(334, 84, 452, 146, [(0, rgb("#7cafb1")), (0.35, rgb("#4f8082")), (0.78, rgb("#2e5456")), (1, rgb("#1d3a3c"))]), INK, 9.0)
    # top rail
    rounded_rect(ctx, 330, 72, 126, 18, 8)
    fill_stroke(ctx, lin_grad(330, 72, 456, 90, [(0, rgb("#f2fafb")), (0.45, rgb("#bacbd0")), (1, rgb("#6a7d82"))]), INK, 7.0)
    gloss(ctx, 344, 78, 438, 78, 2.8, 0.7)
    # three cyan vents along the side
    for x in (344, 382, 420):
        glow_panel(ctx, x, 110, 22, 22, 5.0, 4.2)
    # panel seam and bolts
    ctx.move_to(374, 92); ctx.line_to(374, 142)
    ctx.set_line_width(3.0); ctx.set_source_rgba(*INK); ctx.stroke()
    ctx.move_to(412, 92); ctx.line_to(412, 142)
    ctx.set_line_width(3.0); ctx.set_source_rgba(*INK); ctx.stroke()
    bolt(ctx, 352, 98, 2.8)
    # muzzle
    rounded_rect(ctx, 450, 86, 30, 30, 10)
    fill_stroke(ctx, lin_grad(450, 86, 480, 116, [(0, rgb("#e5feff")), (0.35, rgb("#7fe9f5")), (0.75, rgb("#2a9fb8")), (1, rgb("#146174"))]), INK, 8.0)
    gloss(ctx, 457, 93, 470, 93, 2.6, 0.7)
    ellipse_bore(ctx, 478, 101, 3.4, 8.2, rgb("#0c2128"), 3.4)
    glow_circle(ctx, 478, 101, 2.6, rgb("#58e9ff"), rgb("#e5feff"))


# ---------------------------------------------------------------- enemy guns
def draw_lambo_gun(c):
    ctx = c.ctx
    # muzzle nub behind the front block
    rounded_rect(ctx, 258, 36, 18, 20, 6)
    fill_stroke(ctx, lin_grad(258, 36, 276, 56, METAL_DARK), INK, 7.5)
    # glowing cyan energy cell on the top right
    rounded_rect(ctx, 238, 8, 26, 46, 12)
    fill_stroke(ctx, lin_grad(238, 8, 264, 54, [(0, rgb("#e5feff")), (0.3, rgb("#52e8ff")), (0.78, rgb("#10a6c9")), (1, rgb("#08627b"))]), INK, 8.0)
    ctx.move_to(246, 17); ctx.line_to(246, 40)
    ctx.set_line_width(3.0); ctx.set_source_rgba(1, 1, 1, 0.75); ctx.stroke()
    rounded_rect(ctx, 238, 46, 26, 12, 5)
    fill_stroke(ctx, lin_grad(238, 46, 264, 58, METAL), INK, 6.0)

    # front steel block
    rounded_rect(ctx, 196, 42, 48, 48, 10)
    fill_stroke(ctx, lin_grad(196, 42, 244, 90, [(0, rgb("#f4f9fa")), (0.45, rgb("#c4d0d4")), (1, rgb("#6f7f85"))]), INK, 8.5)
    gloss(ctx, 204, 50, 232, 50, 3.0, 0.72)
    bolt(ctx, 230, 78, 3.0)
    rounded_rect(ctx, 190, 76, 40, 20, 8)
    fill_stroke(ctx, lin_grad(190, 76, 230, 96, [(0, rgb("#d7e1e4")), (0.5, rgb("#9fadb1")), (1, rgb("#5c6a70"))]), INK, 7.5)
    gloss(ctx, 198, 82, 218, 82, 2.4, 0.6)

    # rear teal grip / stock
    grip = [(12, 72), (30, 64), (64, 64), (80, 74), (82, 98), (76, 128), (62, 144), (36, 144), (16, 132), (10, 104)]
    smooth_poly(ctx, grip, 0.3)
    fill_stroke(ctx, lin_grad(20, 64, 74, 144, [(0, rgb("#b4e0e2")), (0.35, rgb("#7db1b3")), (0.75, rgb("#4a7a7c")), (1, rgb("#2b4c4e"))]), INK, 9.0)
    gloss(ctx, 24, 76, 24, 110, 3.2, 0.5)
    bolt(ctx, 44, 122, 3.0)

    # main teal receiver
    body = [(12, 58), (24, 38), (60, 32), (110, 32), (156, 34), (184, 42), (204, 54), (208, 66), (192, 74), (166, 78), (154, 94), (126, 100), (96, 96), (76, 88), (48, 86), (26, 80)]
    smooth_poly(ctx, body, 0.32)
    fill_stroke(ctx, lin_grad(40, 32, 170, 100, [(0, rgb("#c6eef0")), (0.28, rgb("#93c8ca")), (0.7, rgb("#5c8f91")), (1, rgb("#33585a"))]), INK, 9.0)
    ctx.save(); smooth_poly(ctx, body, 0.32); ctx.clip()
    ctx.rectangle(0, 80, 230, 24); ctx.set_source_rgba(0.07, 0.15, 0.17, 0.4); ctx.fill()
    ctx.restore()
    gloss(ctx, 42, 42, 138, 40, 3.6, 0.6)
    vent_slot(ctx, 142, 38, 26, 8, rgb("#1b3234"), 3.2, 3.6)
    vent_slot(ctx, 24, 52, 26, 8, rgb("#1b3234"), 3.2, 3.6)
    bolt(ctx, 176, 58, 3.0)
    gloss(ctx, 80, 58, 128, 58, 2.2, 0.25)

    # trigger guard opening and trigger
    ellipse_bore(ctx, 72, 104, 15.0, 12.0, rgb("#0d181a"), 5.0)
    ctx.move_to(54, 108); ctx.curve_to(62, 124, 88, 122, 98, 102)
    ctx.set_line_width(16.0); ctx.set_source_rgba(*INK); ctx.stroke_preserve()
    ctx.set_line_width(9.0); ctx.set_source_rgba(*rgb("#5c8f91")); ctx.stroke()
    ctx.move_to(70, 97); ctx.curve_to(64, 104, 66, 112, 74, 114)
    ctx.set_line_width(7.0); ctx.set_source_rgba(*INK); ctx.stroke_preserve()
    ctx.set_line_width(3.4); ctx.set_source_rgba(*rgb("#c4d0d4")); ctx.stroke()

    # top-left sight
    rounded_rect(ctx, 24, 12, 34, 16, 6)
    fill_stroke(ctx, lin_grad(24, 12, 58, 28, [(0, rgb("#ffffff")), (0.5, rgb("#d2dee2")), (1, rgb("#8a9a9f"))]), INK, 6.5)
    gloss(ctx, 30, 17, 50, 17, 2.4, 0.8)


def draw_mustang_gun(c):
    ctx = c.ctx
    # upper barrel with green energy strip and green muzzle
    rounded_rect(ctx, 128, 12, 84, 20, 9)
    fill_stroke(ctx, lin_grad(128, 12, 212, 32, [(0, rgb("#f6f7fd")), (0.45, rgb("#c7cadb")), (1, rgb("#757a92"))]), INK, 8.0)
    gloss(ctx, 138, 18, 190, 18, 2.8, 0.75)
    rounded_rect(ctx, 134, 9, 58, 9, 4.5)
    fill_stroke(ctx, lin_grad(134, 9, 192, 18, [(0, rgb("#c6ff9a")), (0.4, rgb("#48e34c")), (1, rgb("#149a2a"))]), INK, 4.5)
    rounded_rect(ctx, 210, 13, 20, 22, 8)
    fill_stroke(ctx, lin_grad(210, 13, 230, 35, [(0, rgb("#d6ffb0")), (0.35, rgb("#47e34c")), (0.8, rgb("#18a62e")), (1, rgb("#0b6a1c"))]), INK, 7.0)
    gloss(ctx, 215, 18, 224, 18, 2.2, 0.72)
    # lower barrel
    rounded_rect(ctx, 126, 38, 82, 22, 9)
    fill_stroke(ctx, lin_grad(126, 38, 208, 60, [(0, rgb("#eef0fa")), (0.45, rgb("#b8bdd2")), (1, rgb("#6b7088"))]), INK, 8.0)
    gloss(ctx, 136, 45, 192, 45, 2.8, 0.7)
    rounded_rect(ctx, 206, 42, 18, 18, 7)
    fill_stroke(ctx, lin_grad(206, 42, 224, 60, [(0, rgb("#7b8199")), (1, rgb("#3c4055"))]), INK, 6.0)

    # main lavender-grey body
    body = [(18, 86), (18, 66), (30, 58), (42, 42), (62, 26), (92, 16), (124, 19), (132, 30), (132, 58), (118, 74), (108, 92), (94, 100), (72, 102), (62, 112), (58, 126), (30, 128), (18, 116)]
    smooth_poly(ctx, body, 0.32)
    fill_stroke(ctx, lin_grad(30, 16, 110, 128, [(0, rgb("#f4f5fc")), (0.28, rgb("#d3d6e6")), (0.68, rgb("#a3a9c0")), (1, rgb("#676d86"))]), INK, 9.0)
    ctx.save(); smooth_poly(ctx, body, 0.32); ctx.clip()
    ctx.rectangle(0, 106, 150, 30); ctx.set_source_rgba(0.16, 0.17, 0.28, 0.35); ctx.fill()
    ctx.restore()
    ctx.move_to(30, 62); ctx.curve_to(38, 44, 62, 24, 94, 21)
    ctx.set_line_width(3.8); ctx.set_source_rgba(1, 1, 1, 0.68); ctx.stroke()
    gloss(ctx, 24, 76, 24, 104, 3.0, 0.52)
    # panel seam
    ctx.move_to(44, 58); ctx.line_to(84, 58); ctx.line_to(100, 68)
    ctx.set_line_width(3.4); ctx.set_source_rgba(*INK); ctx.stroke()
    bolt(ctx, 48, 74, 3.0, rgb("#5f647b"))
    bolt(ctx, 114, 62, 3.0, rgb("#5f647b"))

    # dark cutouts (trigger guard and gap under the receiver)
    ellipse_bore(ctx, 68, 94, 14.5, 11.5, rgb("#11121c"), 5.0)
    ctx.move_to(67, 85); ctx.curve_to(59, 92, 61, 101, 70, 103)
    ctx.set_line_width(7.0); ctx.set_source_rgba(*INK); ctx.stroke_preserve()
    ctx.set_line_width(3.4); ctx.set_source_rgba(*rgb("#b8bdd2")); ctx.stroke()
    ellipse_bore(ctx, 93, 67, 11.5, 14.0, rgb("#11121c"), 5.0)
    # dark shadow line under the body near the grip
    ctx.move_to(60, 118); ctx.curve_to(66, 112, 72, 108, 80, 104)
    ctx.set_line_width(3.0); ctx.set_source_rgba(*INK); ctx.stroke()


def draw_humvy_gun1(c):
    ctx = c.ctx
    # brown butt plate
    butt = [(34, 78), (44, 92), (42, 140), (30, 162), (12, 158), (8, 132), (10, 100)]
    smooth_poly(ctx, butt, 0.28)
    fill_stroke(ctx, lin_grad(12, 78, 42, 160, [(0, rgb("#8a623c")), (0.45, rgb("#5d3f24")), (1, rgb("#2f1d0f"))]), INK, 8.5)
    gloss(ctx, 20, 92, 20, 128, 3.0, 0.4)

    # folding carry handle above the receiver
    rounded_rect(ctx, 122, 20, 106, 12, 6)
    fill_stroke(ctx, lin_grad(122, 20, 228, 32, [(0, rgb("#f2f8f9")), (0.5, rgb("#bcc9cd")), (1, rgb("#6d7e83"))]), INK, 6.5)
    gloss(ctx, 134, 25, 214, 25, 2.4, 0.72)
    rounded_rect(ctx, 116, 28, 18, 22, 5)
    fill_stroke(ctx, lin_grad(116, 28, 134, 50, [(0, rgb("#dfe8ea")), (1, rgb("#6f8085"))]), INK, 6.0)
    rounded_rect(ctx, 214, 26, 18, 22, 5)
    fill_stroke(ctx, lin_grad(214, 26, 232, 48, [(0, rgb("#dfe8ea")), (1, rgb("#6f8085"))]), INK, 6.0)

    # barrels
    rounded_rect(ctx, 352, 34, 102, 24, 10)
    fill_stroke(ctx, lin_grad(352, 34, 454, 58, [(0, rgb("#f2f8f9")), (0.45, rgb("#c0cdd1")), (1, rgb("#6b7c81"))]), INK, 7.5)
    gloss(ctx, 364, 41, 436, 41, 2.8, 0.7)
    rounded_rect(ctx, 352, 82, 110, 22, 10)
    fill_stroke(ctx, lin_grad(352, 82, 462, 104, [(0, rgb("#b8c5c8")), (0.45, rgb("#7e8d91")), (1, rgb("#46545a"))]), INK, 8.0)
    gloss(ctx, 364, 89, 440, 89, 2.4, 0.48)

    # glowing cyan energy strip and muzzle brake
    rounded_rect(ctx, 180, 64, 184, 20, 8)
    fill_stroke(ctx, lin_grad(180, 64, 360, 84, [(0, rgb("#e5feff")), (0.3, rgb("#52e8ff")), (0.78, rgb("#10a6c9")), (1, rgb("#08627b"))]), INK, 7.0)
    gloss(ctx, 192, 69, 348, 69, 2.8, 0.72)
    rounded_rect(ctx, 360, 68, 94, 12, 5)
    fill_stroke(ctx, lin_grad(360, 68, 454, 80, [(0, rgb("#e5feff")), (0.35, rgb("#52e8ff")), (0.8, rgb("#10a6c9")), (1, rgb("#08627b"))]), INK, 5.5)
    gloss(ctx, 368, 71.5, 444, 71.5, 1.8, 0.65)
    rounded_rect(ctx, 452, 36, 14, 66, 6)
    fill_stroke(ctx, lin_grad(452, 36, 466, 102, [(0, rgb("#e5feff")), (0.35, rgb("#52e8ff")), (0.8, rgb("#10a6c9")), (1, rgb("#08627b"))]), INK, 6.0)
    rounded_rect(ctx, 442, 62, 26, 14, 6)
    fill_stroke(ctx, lin_grad(442, 62, 468, 76, [(0, rgb("#e5feff")), (0.35, rgb("#52e8ff")), (0.8, rgb("#10a6c9")), (1, rgb("#08627b"))]), INK, 5.5)

    # bracket over the energy strip
    rounded_rect(ctx, 328, 56, 24, 34, 6)
    fill_stroke(ctx, lin_grad(328, 56, 352, 90, [(0, rgb("#e4ecee")), (0.5, rgb("#a7b5b9")), (1, rgb("#5e6e73"))]), INK, 6.5)
    bolt(ctx, 340, 73, 2.8)

    # upper barrel shroud blocks
    rounded_rect(ctx, 188, 32, 48, 38, 9)
    fill_stroke(ctx, lin_grad(188, 32, 236, 70, [(0, rgb("#f2f8f9")), (0.45, rgb("#c0cdd1")), (1, rgb("#6b7c81"))]), INK, 7.5)
    gloss(ctx, 198, 40, 226, 40, 2.6, 0.72)
    bolt(ctx, 212, 58, 2.8)
    rounded_rect(ctx, 240, 34, 62, 36, 9)
    fill_stroke(ctx, lin_grad(240, 34, 302, 70, [(0, rgb("#dfe8ea")), (0.45, rgb("#a9b7bb")), (1, rgb("#5d6d72"))]), INK, 7.5)
    gloss(ctx, 250, 41, 290, 41, 2.6, 0.68)
    bolt(ctx, 272, 56, 2.8)

    # main grey receiver
    body = [(34, 48), (84, 42), (140, 44), (178, 58), (182, 84), (172, 110), (184, 136), (178, 166), (150, 178), (112, 172), (84, 164), (52, 152), (36, 130), (30, 98)]
    smooth_poly(ctx, body, 0.3)
    fill_stroke(ctx, lin_grad(40, 42, 150, 178, [(0, rgb("#eef3f3")), (0.25, rgb("#c6d0cf")), (0.62, rgb("#8b9796")), (1, rgb("#515c5b"))]), INK, 9.5)
    ctx.save(); smooth_poly(ctx, body, 0.3); ctx.clip()
    ctx.rectangle(0, 138, 200, 46); ctx.set_source_rgba(0.08, 0.12, 0.14, 0.38); ctx.fill()
    ctx.restore()
    ctx.move_to(48, 54); ctx.curve_to(86, 46, 132, 48, 166, 62)
    ctx.set_line_width(4.0); ctx.set_source_rgba(1, 1, 1, 0.66); ctx.stroke()
    # panel seams and bolts
    ctx.move_to(52, 116); ctx.curve_to(76, 130, 96, 140, 118, 142)
    ctx.set_line_width(3.4); ctx.set_source_rgba(*INK); ctx.stroke()
    bolt(ctx, 62, 120, 3.2, rgb("#4f5a59"))
    bolt(ctx, 168, 152, 3.4, rgb("#4f5a59"))
    bolt(ctx, 100, 156, 3.0, rgb("#4f5a59"))

    # trigger guard opening
    ellipse_bore(ctx, 144, 108, 19.0, 15.0, rgb("#11171a"), 5.0)
    ctx.move_to(140, 98); ctx.curve_to(128, 110, 130, 122, 144, 125)
    ctx.set_line_width(8.0); ctx.set_source_rgba(*INK); ctx.stroke_preserve()
    ctx.set_line_width(4.0); ctx.set_source_rgba(*rgb("#b9c5c6")); ctx.stroke()

    # orange controls on the receiver
    rounded_rect(ctx, 146, 48, 34, 16, 6)
    fill_stroke(ctx, lin_grad(146, 48, 180, 64, [(0, rgb("#ffc04a")), (0.4, rgb("#ff7a16")), (1, rgb("#a83c03"))]), INK, 5.5)
    gloss(ctx, 154, 53, 172, 53, 2.2, 0.62)
    ctx.save(); ctx.translate(104, 63); ctx.rotate(-0.35)
    rounded_rect(ctx, -11, -7, 22, 14, 6)
    fill_stroke(ctx, lin_grad(-11, -7, 11, 7, [(0, rgb("#ffc04a")), (0.4, rgb("#ff7a16")), (1, rgb("#a83c03"))]), INK, 5.0)
    ctx.restore()


def draw_humvy_gun2(c):
    ctx = c.ctx
    # small silver cylinder on the rear top
    rounded_rect(ctx, 18, 34, 32, 26, 10)
    fill_stroke(ctx, lin_grad(18, 34, 50, 60, [(0, rgb("#f4f9fa")), (0.45, rgb("#c0cdd1")), (1, rgb("#6b7c81"))]), INK, 6.5)
    gloss(ctx, 26, 40, 42, 40, 2.4, 0.72)

    # rear grey-teal body
    body = [(18, 50), (44, 40), (96, 40), (150, 42), (162, 58), (160, 92), (144, 112), (112, 118), (96, 108), (72, 116), (44, 114), (24, 100), (16, 76)]
    smooth_poly(ctx, body, 0.3)
    fill_stroke(ctx, lin_grad(30, 40, 130, 118, [(0, rgb("#e2eeee")), (0.28, rgb("#b4c9c9")), (0.68, rgb("#7e9c9c")), (1, rgb("#476666"))]), INK, 9.0)
    ctx.save(); smooth_poly(ctx, body, 0.3); ctx.clip()
    ctx.rectangle(0, 96, 180, 30); ctx.set_source_rgba(0.08, 0.14, 0.15, 0.36); ctx.fill()
    ctx.restore()
    gloss(ctx, 40, 48, 122, 48, 3.6, 0.6)
    bolt(ctx, 54, 62, 3.2, rgb("#536b6b"))
    bolt(ctx, 146, 62, 3.2, rgb("#536b6b"))
    ellipse_bore(ctx, 120, 90, 18.0, 12.0, rgb("#111a1d"), 4.5)
    ctx.move_to(116, 82); ctx.curve_to(106, 88, 108, 96, 120, 99)
    ctx.set_line_width(7.0); ctx.set_source_rgba(*INK); ctx.stroke_preserve()
    ctx.set_line_width(3.4); ctx.set_source_rgba(*rgb("#c4d2d2")); ctx.stroke()
    rounded_rect(ctx, 76, 96, 22, 18, 6)
    fill_stroke(ctx, lin_grad(76, 96, 98, 114, [(0, rgb("#9fc0c0")), (1, rgb("#4d6e6e"))]), INK, 6.0)

    # striped cooling cylinder
    rounded_rect(ctx, 176, 32, 88, 96, 22)
    fill_stroke(ctx, lin_grad(176, 32, 264, 128, [(0, rgb("#d6eded")), (0.35, rgb("#a2c4c4")), (0.75, rgb("#678c8c")), (1, rgb("#3a5c5c"))]), INK, 8.5)
    for y in (44, 68, 92):
        rounded_rect(ctx, 181, y, 78, 16, 8)
        fill_stroke(ctx, lin_grad(181, y, 259, y + 16, [(0, rgb("#ffffff")), (0.45, rgb("#dbe7e9")), (1, rgb("#93a8ac"))]), INK, 5.0)
        gloss(ctx, 192, y + 5, 246, y + 5, 2.4, 0.7)

    # connector block
    rounded_rect(ctx, 266, 40, 40, 86, 10)
    fill_stroke(ctx, lin_grad(266, 40, 306, 126, [(0, rgb("#cfe8e8")), (0.35, rgb("#98bdbd")), (0.75, rgb("#5d8585")), (1, rgb("#355757"))]), INK, 8.5)
    gloss(ctx, 278, 52, 278, 96, 3.0, 0.55)
    bolt(ctx, 290, 104, 3.0)
    rounded_rect(ctx, 286, 18, 14, 28, 6)
    fill_stroke(ctx, lin_grad(286, 18, 300, 46, RED), INK, 5.5)
    gloss(ctx, 291, 24, 291, 38, 2.2, 0.6)

    # long barrel shroud
    rounded_rect(ctx, 310, 48, 250, 56, 14)
    fill_stroke(ctx, lin_grad(310, 48, 560, 104, [(0, rgb("#eef5f6")), (0.3, rgb("#c8d8da")), (0.7, rgb("#93acae")), (1, rgb("#5c7779"))]), INK, 9.0)
    rounded_rect(ctx, 310, 38, 250, 16, 7)
    fill_stroke(ctx, lin_grad(310, 38, 560, 54, [(0, rgb("#f8fcfc")), (0.5, rgb("#cddbdd")), (1, rgb("#7d9496"))]), INK, 6.5)
    gloss(ctx, 326, 44, 544, 44, 2.6, 0.72)
    # cooling slots
    for x, w in ((328, 22), (366, 22), (404, 22), (442, 22), (480, 22), (518, 22), (556, 14)):
        vent_slot(ctx, x, 70, w, 14, rgb("#0f1c20"), 4.0, 4.0)
    # muzzle block and red marker
    rounded_rect(ctx, 586, 42, 28, 66, 10)
    fill_stroke(ctx, lin_grad(586, 42, 614, 108, [(0, rgb("#f2fbfb")), (0.3, rgb("#b6dddd")), (0.72, rgb("#6fa2a2")), (1, rgb("#396060"))]), INK, 8.0)
    gloss(ctx, 595, 54, 595, 92, 3.0, 0.62)
    rounded_rect(ctx, 592, 10, 13, 32, 6)
    fill_stroke(ctx, lin_grad(592, 10, 605, 42, RED), INK, 5.5)
    gloss(ctx, 597, 16, 597, 30, 2.2, 0.6)
    bolt(ctx, 336, 60, 2.8)
    bolt(ctx, 560, 60, 2.8)


def draw_bike_gun1(c):
    ctx = c.ctx
    # teal muzzle tip
    rounded_rect(ctx, 164, 26, 20, 26, 8)
    fill_stroke(ctx, lin_grad(164, 26, 184, 52, [(0, rgb("#b9e4e6")), (0.45, rgb("#6fa9ab")), (1, rgb("#2b5f61"))]), INK, 7.0)
    gloss(ctx, 170, 33, 176, 33, 2.2, 0.6)

    # main yellow body
    body = [(10, 42), (24, 27), (52, 21), (92, 19), (132, 23), (156, 23), (166, 33), (166, 47), (156, 58), (126, 62), (96, 60), (82, 68), (78, 78), (54, 80), (32, 78), (18, 70), (10, 56)]
    smooth_poly(ctx, body, 0.32)
    fill_stroke(ctx, lin_grad(24, 18, 140, 82, [(0, rgb("#fff6a0")), (0.28, rgb("#ffd83a")), (0.68, rgb("#f0a60c")), (1, rgb("#a86604"))]), INK, 9.0)
    ctx.save(); smooth_poly(ctx, body, 0.32); ctx.clip()
    ctx.rectangle(0, 64, 180, 20); ctx.set_source_rgba(0.35, 0.2, 0.0, 0.32); ctx.fill()
    ctx.restore()
    gloss(ctx, 58, 26, 144, 28, 3.4, 0.55)
    # darker gold front lower panel
    rounded_rect(ctx, 88, 45, 64, 15, 7)
    fill_stroke(ctx, lin_grad(88, 45, 152, 60, [(0, rgb("#ffe372")), (0.45, rgb("#f1b21a")), (1, rgb("#b87306"))]), INK, 5.0)
    gloss(ctx, 96, 49.5, 138, 49.5, 2.0, 0.55)

    # teal top panel
    rounded_rect(ctx, 98, 18, 54, 12, 5.5)
    fill_stroke(ctx, lin_grad(98, 18, 152, 30, [(0, rgb("#c6eef0")), (0.4, rgb("#6fa9ab")), (1, rgb("#2f6062"))]), INK, 5.5)
    gloss(ctx, 108, 22.2, 138, 22.2, 2.2, 0.62)

    # white glossy highlight block on the rear top
    blob = [(24, 25), (42, 18), (51, 23), (47, 33), (28, 36), (20, 30)]
    smooth_poly(ctx, blob, 0.32)
    fill_stroke(ctx, lin_grad(24, 18, 44, 36, [(0, rgb("#ffffff")), (0.6, rgb("#fff8d6")), (1, rgb("#e8c86a"))]), INK, 4.5)

    # rear grip block
    rounded_rect(ctx, 56, 42, 28, 34, 9)
    fill_stroke(ctx, lin_grad(56, 42, 84, 76, [(0, rgb("#ffe066")), (0.4, rgb("#f4b51a")), (1, rgb("#b06a04"))]), INK, 7.5)
    gloss(ctx, 64, 50, 64, 68, 2.8, 0.55)
    bolt(ctx, 72, 70, 2.6, rgb("#8a5a05"))

    # trigger guard opening and trigger
    ellipse_bore(ctx, 43, 58, 10.5, 11.5, rgb("#1a1408"), 5.0)
    ctx.move_to(44, 52); ctx.curve_to(39, 57, 40, 64, 46, 66)
    ctx.set_line_width(6.0); ctx.set_source_rgba(*INK); ctx.stroke_preserve()
    ctx.set_line_width(2.8); ctx.set_source_rgba(*rgb("#ffd83a")); ctx.stroke()
    bolt(ctx, 120, 56, 2.8, rgb("#8a5a05"))


def draw_bike_gun2(c):
    ctx = c.ctx
    # dark top rail / sight hardware
    rounded_rect(ctx, 212, 8, 16, 26, 6)
    fill_stroke(ctx, lin_grad(212, 8, 228, 34, [(0, rgb("#d3d5de")), (0.5, rgb("#8e91a3")), (1, rgb("#4a4d5e"))]), INK, 5.0)
    rounded_rect(ctx, 204, 16, 34, 9, 4.5)
    fill_stroke(ctx, lin_grad(204, 16, 238, 25, [(0, rgb("#a6a9b8")), (1, rgb("#454857"))]), INK, 4.5)
    # muzzle
    rounded_rect(ctx, 220, 44, 30, 22, 8)
    fill_stroke(ctx, lin_grad(220, 44, 250, 66, [(0, rgb("#f6b8ff")), (0.4, rgb("#d24fe8")), (1, rgb("#7a1290"))]), INK, 7.0)
    gloss(ctx, 228, 49, 240, 49, 2.2, 0.7)
    rounded_rect(ctx, 244, 46, 10, 18, 5)
    fill_stroke(ctx, lin_grad(244, 46, 254, 64, [(0, rgb("#6c6f82")), (1, rgb("#2d2f3c"))]), INK, 5.0)

    # round scope/bolt knob above the lavender block
    rounded_rect(ctx, 196, 22, 12, 16, 5)
    fill_stroke(ctx, lin_grad(196, 22, 208, 38, [(0, rgb("#e2e4ec")), (1, rgb("#7e8194"))]), INK, 5.0)
    circle(ctx, 202, 42, 12.0)
    fill_stroke(ctx, rad_grad(202, 42, 1, 12.5, [(0, rgb("#f4f5fa")), (0.5, rgb("#aeb1c2")), (1, rgb("#5c5f72"))]), INK, 6.0)
    circle(ctx, 202, 42, 4.8)
    fill_stroke(ctx, rgb("#3b3e4e"), INK, 2.4)

    # main purple body
    body = [(10, 38), (24, 22), (58, 14), (104, 14), (148, 16), (176, 24), (198, 32), (214, 40), (214, 54), (190, 62), (166, 64), (160, 78), (154, 96), (132, 104), (104, 102), (86, 92), (70, 86), (44, 84), (22, 76), (12, 60)]
    smooth_poly(ctx, body, 0.32)
    fill_stroke(ctx, lin_grad(40, 14, 150, 104, [(0, rgb("#f9bcff")), (0.25, rgb("#e55bf5")), (0.62, rgb("#b522d0")), (1, rgb("#630b7c"))]), INK, 9.0)
    ctx.save(); smooth_poly(ctx, body, 0.32); ctx.clip()
    ctx.rectangle(0, 76, 230, 32); ctx.set_source_rgba(0.22, 0.0, 0.28, 0.36); ctx.fill()
    ctx.restore()
    ctx.move_to(34, 28); ctx.curve_to(62, 16, 110, 16, 150, 22)
    ctx.set_line_width(3.8); ctx.set_source_rgba(1, 0.86, 1, 0.62); ctx.stroke()

    # rear purple grip / stock
    grip = [(22, 64), (70, 64), (88, 74), (86, 92), (72, 108), (40, 110), (20, 100), (14, 82)]
    smooth_poly(ctx, grip, 0.3)
    fill_stroke(ctx, lin_grad(24, 64, 76, 110, [(0, rgb("#e55bf5")), (0.45, rgb("#b522d0")), (1, rgb("#5c0b72"))]), INK, 8.0)
    gloss(ctx, 32, 74, 32, 92, 3.0, 0.42)

    # pale green accent bars
    rounded_rect(ctx, 27, 15, 20, 10, 5)
    fill_stroke(ctx, lin_grad(27, 15, 47, 25, [(0, rgb("#f2ffd6")), (0.45, rgb("#b7e6a0")), (1, rgb("#648f58"))]), INK, 4.5)
    rounded_rect(ctx, 106, 23, 26, 12, 6)
    fill_stroke(ctx, lin_grad(106, 23, 132, 35, [(0, rgb("#f6ffe0")), (0.45, rgb("#c0e8a8")), (1, rgb("#6b8c5e"))]), INK, 4.5)
    gloss(ctx, 112, 27, 126, 27, 1.8, 0.62)

    # dark slots
    vent_slot(ctx, 46, 36, 28, 7, rgb("#3a0a45"), 3.0, 3.4)
    vent_slot(ctx, 132, 42, 26, 8, rgb("#3a0a45"), 3.2, 3.6)
    bolt(ctx, 86, 60, 3.0, rgb("#6f1b86"))

    # lavender trigger / magazine block
    rounded_rect(ctx, 180, 46, 38, 62, 12)
    fill_stroke(ctx, lin_grad(180, 46, 218, 108, [(0, rgb("#fbf3ff")), (0.4, rgb("#d7c7ea")), (0.8, rgb("#a18bb8")), (1, rgb("#6a587d"))]), INK, 8.0)
    gloss(ctx, 190, 56, 208, 56, 2.8, 0.62)
    ellipse_bore(ctx, 192, 92, 12.0, 10.0, rgb("#1a1322"), 4.5)
    ctx.move_to(192, 84); ctx.curve_to(185, 89, 186, 96, 194, 99)
    ctx.set_line_width(6.0); ctx.set_source_rgba(*INK); ctx.stroke_preserve()
    ctx.set_line_width(2.8); ctx.set_source_rgba(*rgb("#e6d8f5")); ctx.stroke()
    bolt(ctx, 202, 74, 2.8, rgb("#6a587d"))


def draw_police_gun(c):
    ctx = c.ctx
    # scope mount posts
    rounded_rect(ctx, 92, 36, 16, 22, 5)
    fill_stroke(ctx, lin_grad(92, 36, 108, 58, [(0, rgb("#8fb6b6")), (1, rgb("#3d6464"))]), INK, 5.5)
    rounded_rect(ctx, 134, 36, 16, 22, 5)
    fill_stroke(ctx, lin_grad(134, 36, 150, 58, [(0, rgb("#8fb6b6")), (1, rgb("#3d6464"))]), INK, 5.5)

    # top scope
    rounded_rect(ctx, 64, 16, 94, 26, 11)
    fill_stroke(ctx, lin_grad(64, 16, 158, 42, [(0, rgb("#f2fbfb")), (0.35, rgb("#bdd9d9")), (0.72, rgb("#7fa6a6")), (1, rgb("#456c6c"))]), INK, 8.0)
    gloss(ctx, 78, 22, 144, 22, 2.8, 0.7)
    rounded_rect(ctx, 52, 10, 30, 36, 11)
    fill_stroke(ctx, lin_grad(52, 10, 82, 46, [(0, rgb("#f6fdfd")), (0.4, rgb("#c2dede")), (1, rgb("#719999"))]), INK, 7.5)
    gloss(ctx, 61, 18, 61, 34, 2.8, 0.68)
    rounded_rect(ctx, 150, 14, 28, 30, 10)
    fill_stroke(ctx, lin_grad(150, 14, 178, 44, [(0, rgb("#f6fdfd")), (0.4, rgb("#c2dede")), (1, rgb("#719999"))]), INK, 7.5)
    gloss(ctx, 159, 21, 159, 34, 2.4, 0.62)
    for x in (88, 122):
        rounded_rect(ctx, x, 14, 10, 30, 4)
        fill_stroke(ctx, lin_grad(x, 14, x + 10, 44, [(0, rgb("#9cc2c2")), (1, rgb("#4c7474"))]), INK, 4.5)
    # top turret knob
    rounded_rect(ctx, 106, 4, 26, 16, 6)
    fill_stroke(ctx, lin_grad(106, 4, 132, 20, [(0, rgb("#d6eaea")), (0.5, rgb("#93b6b6")), (1, rgb("#4f7676"))]), INK, 6.0)
    gloss(ctx, 114, 7, 124, 7, 2.2, 0.65)

    # under-barrel dark teal block
    rounded_rect(ctx, 118, 62, 38, 48, 9)
    fill_stroke(ctx, lin_grad(118, 62, 156, 110, [(0, rgb("#9cc2c2")), (0.45, rgb("#5f8c8c")), (1, rgb("#2c4e4e"))]), INK, 7.5)
    gloss(ctx, 130, 72, 130, 96, 2.8, 0.45)
    bolt(ctx, 142, 98, 2.8)

    # long barrel shroud
    rounded_rect(ctx, 154, 56, 92, 34, 12)
    fill_stroke(ctx, lin_grad(154, 56, 246, 90, [(0, rgb("#f6fdfd")), (0.35, rgb("#cfe2e2")), (0.72, rgb("#93b2b2")), (1, rgb("#567878"))]), INK, 8.5)
    gloss(ctx, 168, 62, 226, 62, 2.8, 0.72)
    rounded_rect(ctx, 236, 52, 22, 42, 10)
    fill_stroke(ctx, lin_grad(236, 52, 258, 94, [(0, rgb("#f8ffff")), (0.4, rgb("#cfe6e6")), (1, rgb("#6e9494"))]), INK, 8.0)
    gloss(ctx, 244, 61, 244, 84, 2.4, 0.62)
    # barrel vents
    vent_slot(ctx, 170, 66, 22, 10, rgb("#12262a"), 4.0, 4.0)
    vent_slot(ctx, 200, 66, 22, 10, rgb("#12262a"), 4.0, 4.0)
    vent_slot(ctx, 230, 66, 18, 10, rgb("#12262a"), 4.0, 4.0)

    # main pale teal body
    body = [(22, 66), (34, 56), (64, 54), (104, 56), (120, 64), (126, 82), (118, 100), (104, 112), (84, 118), (60, 114), (42, 102), (28, 86)]
    smooth_poly(ctx, body, 0.32)
    fill_stroke(ctx, lin_grad(36, 54, 118, 118, [(0, rgb("#f6fdfd")), (0.3, rgb("#d3e8e8")), (0.68, rgb("#9bc0c0")), (1, rgb("#5c8484"))]), INK, 9.0)
    ctx.save(); smooth_poly(ctx, body, 0.32); ctx.clip()
    ctx.rectangle(0, 96, 150, 26); ctx.set_source_rgba(0.08, 0.16, 0.18, 0.34); ctx.fill()
    ctx.restore()
    ctx.move_to(38, 64); ctx.curve_to(62, 56, 92, 58, 112, 66)
    ctx.set_line_width(3.8); ctx.set_source_rgba(1, 1, 1, 0.7); ctx.stroke()
    bolt(ctx, 100, 86, 3.0, rgb("#4f7373"))

    # trigger guard and opening
    guard = [(36, 96), (44, 118), (64, 130), (86, 128), (96, 112), (96, 96), (78, 104), (58, 104)]
    smooth_poly(ctx, guard, 0.3)
    fill_stroke(ctx, lin_grad(44, 96, 86, 130, [(0, rgb("#8fb6b6")), (0.5, rgb("#5f8c8c")), (1, rgb("#2f5353"))]), INK, 7.5)
    ellipse_bore(ctx, 68, 112, 13.0, 8.0, rgb("#10201f"), 4.0)
    ctx.move_to(68, 105); ctx.curve_to(61, 108, 62, 114, 70, 116)
    ctx.set_line_width(6.0); ctx.set_source_rgba(*INK); ctx.stroke_preserve()
    ctx.set_line_width(2.8); ctx.set_source_rgba(*rgb("#d6eaea")); ctx.stroke()


WHEELS = {
    "spycar_wheel": (186, 186, draw_spycar_wheel),
    "lambo_wheel": (216, 216, draw_lambo_wheel),
    "mustang_wheel": (216, 216, draw_mustang_wheel),
    "humvy_wheel": (264, 264, draw_humvy_wheel),
    "bike_wheel": (192, 192, draw_bike_wheel),
    "police_wheel": (168, 168, draw_police_wheel),
}

GUNS = {
    "spycar_gun1": (306, 126, draw_spycar_gun1),
    "spycar_gun2": (360, 222, draw_spycar_gun2),
    "spycar_gun3": (372, 210, draw_spycar_gun3),
    "spycar_gun4": (342, 138, draw_spycar_gun4),
    "spycar_gun5": (486, 246, draw_spycar_gun5),
    "lambo_gun": (288, 168, draw_lambo_gun),
    "mustang_gun": (240, 144, draw_mustang_gun),
    "humvy_gun1": (480, 192, draw_humvy_gun1),
    "humvy_gun2": (624, 144, draw_humvy_gun2),
    "bike_gun1": (192, 96, draw_bike_gun1),
    "bike_gun2": (264, 120, draw_bike_gun2),
    "police_gun": (264, 144, draw_police_gun),
}


# Solid (alpha >= 200) bounding boxes of the original sprites in base canvas
# coordinates. Each redraw is scaled and shifted once to match this footprint so
# the parts keep the exact same size and anchor on screen as before.
TARGET_BBOX = {
    "spycar_wheel": (0, 0, 186, 186),
    "lambo_wheel": (8, 8, 209, 207),
    "mustang_wheel": (7, 8, 209, 209),
    "humvy_wheel": (7, 8, 257, 257),
    "bike_wheel": (0, 0, 192, 192),
    "police_wheel": (0, 0, 168, 168),
    "spycar_gun1": (7, 7, 306, 126),
    "spycar_gun2": (0, 8, 356, 215),
    "spycar_gun3": (0, 4, 372, 210),
    "spycar_gun4": (7, 7, 338, 138),
    "spycar_gun5": (0, 0, 486, 242),
    "lambo_gun": (0, 9, 280, 155),
    "mustang_gun": (12, 10, 229, 129),
    "humvy_gun1": (7, 6, 480, 185),
    "humvy_gun2": (5, 12, 618, 137),
    "bike_gun1": (0, 13, 192, 83),
    "bike_gun2": (9, 0, 251, 120),
    "police_gun": (7, 0, 257, 137),
}

SOLID_ALPHA = 200
FIT_MARGIN = 1.25


def solid_bbox(c):
    c.surface.flush()
    w, h = c.surface.get_width(), c.surface.get_height()
    buf = np.frombuffer(c.surface.get_data(), dtype=np.uint8).reshape(h, c.surface.get_stride())
    alpha = buf[:, :w * 4].reshape(h, w, 4)[..., 3]
    ys, xs = np.where(alpha >= SOLID_ALPHA)
    if len(xs) == 0:
        return None
    s = c.scale
    return (xs.min() / s, ys.min() / s, (xs.max() + 1) / s, (ys.max() + 1) / s)


def draw_fitted(name, w, h, fn):
    c = Canvas(w, h)
    fn(c)
    target = TARGET_BBOX.get(name)
    b = solid_bbox(c)
    if not target or not b:
        return c
    tw, th = target[2] - target[0], target[3] - target[1]
    nw, nh = b[2] - b[0], b[3] - b[1]
    if nw <= 0 or nh <= 0:
        return c
    # Fit each axis to the old solid footprint (limited by the canvas margin) so
    # the part keeps the same width and height on screen as the original sprite.
    sx = min(tw / nw, (w - 2.0 * FIT_MARGIN) / nw)
    sy = min(th / nh, (h - 2.0 * FIT_MARGIN) / nh)
    mw, mh = nw * sx, nh * sy
    ocx = min(max((target[0] + target[2]) / 2.0, FIT_MARGIN + mw / 2.0), w - FIT_MARGIN - mw / 2.0)
    ocy = min(max((target[1] + target[3]) / 2.0, FIT_MARGIN + mh / 2.0), h - FIT_MARGIN - mh / 2.0)
    ncx, ncy = (b[0] + b[2]) / 2.0, (b[1] + b[3]) / 2.0
    c2 = Canvas(w, h)
    c2.ctx.translate(ocx, ocy)
    c2.ctx.scale(sx, sy)
    c2.ctx.translate(-ncx, -ncy)
    fn(c2)
    return c2


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else OUT_DEFAULT
    only = set(sys.argv[2:]) if len(sys.argv) > 2 else None
    parts = {**WHEELS, **GUNS}
    for name, (w, h, fn) in parts.items():
        if only and name not in only:
            continue
        c = draw_fitted(name, w, h, fn)
        c.save(os.path.join(out_dir, name + ".png"))
        print("wrote", name, int(w * OUT_SCALE), "x", int(h * OUT_SCALE))


if __name__ == "__main__":
    main()
