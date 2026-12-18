#!/usr/bin/env python3
"""Regenerate the hand-made map fixes on top of the assets prepared by prepare_assets.py.

prepare_assets.py rebuilds assets/data/levels/levelN.json and the ground tiles from
the original bundle, which would drop the hand edits. This module re-applies them:

  * start collisions: the tilted start slope (and the boxes that went with it) is
    replaced by a flat platform from x = -1000 up to the existing road; on levels
    9-12 the slope is mirrored around its top to make a symmetric ramp with a
    small flat summit;
  * road extensions: 0.webp on every level and end.webp on levels 2 and 5, made of
    a mirrored 660 world-px slice of the first / last tile, plus the tile widths
    and extension sizes in assets/ground/sizes.json;
  * holes filled in levels 7 and 9: tiles 17 and 18 are restored from the patched
    images in tools/source/ground_patches/lvl_N/.

prepare_assets.py calls apply_level_fixes() from prepare_levels() and
apply_ground_fixes() at the end of prepare_ground(). The HD ground tiles are
source PNGs upscaled by GROUND_PX_SCALE before being written as WebP.

If tiles 17/18 of levels 7 or 9 are edited by hand again in assets/ground/,
run `python tools/map_fixes.py --capture-patches` to refresh the stored patches.
"""
import json
import os
import shutil
import sys

from PIL import Image

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
PATCH_DIR = os.path.join(TOOLS_DIR, "source", "ground_patches")

# Ground tile images are 2x the world size (see GROUND_SCALE in scripts/game/game.gd):
# the bundle PNG tiles are 1x and prepare_ground() upscales them by this factor.
GROUND_PX_SCALE = 2
WEBP_QUALITY = 92

# Road extension length in world px: mirrored slice of the first tile (0.webp)
# and of the last tile (end.webp).
EXT_START = {n: 660 for n in range(1, 13)}
EXT_END = {2: 660, 5: 660}

# Ground collision edits per level, applied to the "ground" list after
# prepare_levels() has built it from the source JSON. Boxes are
# (x, y, width, rotation): "replace" maps an original box to the boxes that
# replace it in place ([] removes it); "append" boxes go at the end of the list.
GROUND_FIXES = {
    1: {
        "replace": {
            (-37.75, 294.4, 342.575, -2.8724519959297314): [],
            (-325.8, 123.8, 103.875, -1.4387714473347633): [],
        },
        "append": [(-409.55, 369.55, 590.45, 0.0)],
    },
    2: {
        "replace": {
            (-439.85, 395.85, 351.425, 0.13010500663029506): [(-578.625, 435.2, 421.375, 0.0)],
        },
    },
    4: {
        "replace": {
            (-37.75, 292.4, 342.575, -2.8724519959297314): [],
            (-325.8, 121.8, 103.875, -1.4387714473347633): [],
        },
        "append": [(-409.55, 367.55, 590.45, 0.0)],
    },
    5: {
        "replace": {
            (-29.6, 401.95, 352.175, 0.10858000711972962): [(-442.2375, 425.6, 557.7625, 0.0)],
            (-225.45, 75, 320.975, 2.0223478064749547): [],
            # Invisible near-vertical support boxes that cross the road (x 3664..6943, source
            # indices 114-120): no art and no drivable face. With the wall stop in
            # car_base.gd they would block the level, so they are removed from the collision.
            (3663.95, 170.55, 251.725, 1.561061407746221): [],
            (4048.25, 138.5, 305.725, 1.561061407746221): [],
            (4642.05, 172.45, 305.725, 1.561061407746221): [],
            (5317, 304.7, 305.725, 1.561061407746221): [],
            (5605.45, 137.9, 305.725, 1.561061407746221): [],
            (6220.35, 304.7, 305.725, 1.561061407746221): [],
            (6943.4, 216.55, 305.725, 1.561061407746221): [],
        },
    },
    6: {
        "replace": {
            (27, 181.7, 263.175, 0.7499032860727631): [(-408.1125, 373.45, 591.8875, 0.0)],
        },
    },
    7: {
        "replace": {
            (43.05, 267.7, 297.625, 0.5889460908461182): [(-373.2875, 439.75, 626.7125, 0.0)],
        },
    },
    8: {
        "replace": {
            (-441.7, 401.55, 156.9, 0.2617807456715189): [],
            (-160.65, 442.5, 160.825, 0.03596465894097507): [],
        },
        "append": [(-554.4625, 444.1, 445.5375, 0.0)],
    },
    9: {
        "replace": {
            (-46.35, 389.1, 179.525, 0.2617807456715189): [
                (65.3294, 419.0222, 63.9066, 0.2617807456715189),
                (-58.1294, 419.0222, 63.9066, -0.2617807456715189),
            ],
            (-225.6, 164.35, 184.225, 1.5307330629362896): [],
        },
        "append": [(-535.0, 429.15, 465.0, 0.0), (3.6, 402.8, 8.0, 0.0)],
    },
    10: {
        "replace": {
            (-45.45, 361.35, 344.675, 0.24372877453852576): [
                (145.819, 408.9133, 147.5808, 0.24372877453852576),
                (-140.619, 408.9133, 147.5808, -0.24372877453852576),
            ],
        },
        "append": [(-610.0, 440.0, 390.0, 0.0), (2.6, 373.6, 8.0, 0.0)],
    },
    11: {
        "replace": {
            (-21.95, 397.6, 352.225, 0.10830863100465056): [
                (174.4055, 418.9506, 154.7121, 0.10830863100465056),
                (-133.2055, 418.9506, 154.7121, -0.10830863100465056),
            ],
            (-725.9, 362.1, 360.075, -0.005081045043762178): [],
        },
        "append": [(-600.0, 432.6, 400.0, 0.0), (20.6, 402.3, 8.0, 0.0)],
    },
    12: {
        "replace": {
            (-51.6, 363.8, 350.875, 0.1433281340747565): [
                (152.6386, 393.2752, 144.5205, 0.1433281340747565),
                (-133.4386, 393.2752, 144.5205, -0.1433281340747565),
            ],
            (-744, 315.65, 353.575, -0.0034027209247942426): [],
        },
        "append": [(-570.0, 407.5, 430.0, 0.0), (9.6, 372.7, 8.0, 0.0)],
    },
}

# Tiles whose hole-filling art is kept as source in tools/source/ground_patches/.
PATCHED_TILES = ((7, 17), (7, 18), (9, 17), (9, 18))


def _box(x, y, width, rotation):
    return {"type": "box", "x": x, "y": y, "width": width, "rotation": rotation}


def _same_box(g, values):
    if g.get("type") != "box":
        return False
    return all(abs(float(g.get(k, 0.0)) - float(v)) < 1e-6 for k, v in zip(("x", "y", "width", "rotation"), values))


def apply_level_fixes(level, slim):
    """Apply the ground collision fixes of `level` to the slim level dictionary."""
    spec = GROUND_FIXES.get(level)
    if not spec:
        return
    ground = slim.get("ground", [])
    replace = spec.get("replace", {})
    for values in replace:
        if not any(_same_box(g, values) for g in ground):
            print(f"map_fixes: level {level}: box {values} not found, ground fix skipped")
            return
    fixed = []
    for g in ground:
        hit = next((orig for orig in replace if _same_box(g, orig)), None)
        if hit is None:
            fixed.append(g)
        else:
            fixed.extend(_box(*values) for values in replace[hit])
    fixed.extend(_box(*values) for values in spec.get("append", []))
    slim["ground"] = fixed


def capture_patches(ground_dir):
    """Copy the current assets/ground tiles into tools/source/ground_patches/."""
    for level, index in PATCHED_TILES:
        src = os.path.join(ground_dir, f"lvl_{level}", f"{index}.webp")
        dst = os.path.join(PATCH_DIR, f"lvl_{level}", f"{index}.webp")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(src, dst)


def apply_ground_fixes(ground_dir, tile_counts):
    """Re-apply the ground image fixes in assets/ground.

    ground_dir is the assets/ground folder, tile_counts maps level -> tile count.
    Rewrites the hole-filled tiles, the 0.webp / end.webp extensions and sizes.json.
    """
    for level, index in PATCHED_TILES:
        src = os.path.join(PATCH_DIR, f"lvl_{level}", f"{index}.webp")
        dst = os.path.join(ground_dir, f"lvl_{level}", f"{index}.webp")
        if not os.path.exists(src):
            raise FileNotFoundError(f"missing patched tile {src}")
        with Image.open(src) as patch, Image.open(dst) as tile:
            if patch.size != tile.size:
                raise ValueError(f"patched tile {src} is {patch.size}, generated tile is {tile.size}")
        shutil.copyfile(src, dst)
    for level in sorted(tile_counts):
        lvl_dir = os.path.join(ground_dir, f"lvl_{level}")
        if EXT_START.get(level):
            _make_extension(os.path.join(lvl_dir, "1.webp"), os.path.join(lvl_dir, "0.webp"),
                            EXT_START[level], side="start")
        if EXT_END.get(level):
            last = os.path.join(lvl_dir, f"{tile_counts[level]}.webp")
            _make_extension(last, os.path.join(lvl_dir, "end.webp"), EXT_END[level], side="end")
    write_sizes_json(ground_dir, tile_counts)


def _make_extension(src_path, dst_path, ext_world_w, side):
    """Write the mirrored tile slice that extends the road before tile 1 ("start")
    or after the last tile ("end"). The slice touches the tile seam that the
    extension continues, so the road stays continuous at the join."""
    with Image.open(src_path) as im:
        tile = im.convert("RGBA")
    width, height = tile.size
    slice_w = ext_world_w * GROUND_PX_SCALE
    if slice_w > width:
        raise ValueError(f"{src_path}: tile width {width}px is smaller than the {slice_w}px extension")
    x0 = 0 if side == "start" else width - slice_w
    piece = tile.crop((x0, 0, x0 + slice_w, height)).transpose(Image.FLIP_LEFT_RIGHT)
    piece.save(dst_path, "WEBP", quality=WEBP_QUALITY, method=4)


def write_sizes_json(ground_dir, tile_counts):
    """Write assets/ground/sizes.json: tile widths in world px plus extension sizes."""
    data = {}
    ext = {}
    for level in sorted(tile_counts):
        lvl_dir = os.path.join(ground_dir, f"lvl_{level}")
        widths = []
        for index in range(1, tile_counts[level] + 1):
            with Image.open(os.path.join(lvl_dir, f"{index}.webp")) as im:
                widths.append(im.size[0] // GROUND_PX_SCALE)
        data[str(level)] = widths
        entry = {}
        if EXT_START.get(level):
            entry["start"] = EXT_START[level]
        if EXT_END.get(level):
            entry["end"] = EXT_END[level]
        if entry:
            ext[str(level)] = entry
    data["ext"] = ext
    with open(os.path.join(ground_dir, "sizes.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, separators=(",", ":"))


if __name__ == "__main__":
    if sys.argv[1:] == ["--capture-patches"]:
        capture_patches(os.path.join(os.path.dirname(TOOLS_DIR), "assets", "ground"))
        print("ground patches updated in", PATCH_DIR)
    else:
        print("usage: python tools/map_fixes.py --capture-patches")
