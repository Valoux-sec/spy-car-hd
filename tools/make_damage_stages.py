#!/usr/bin/env python3
"""Build progressive damage stages for the vehicle bodies.

The damage overlays (growing cracks from the front impact corner, shattered glass,
darkened wreck with extra cracks) are generated directly from the HD vector bodies
drawn by tools/redraw_vehicle_bodies.py, at the same 12 px per design unit size:

  s1: clean body + a few cracks near the impact corner (window intact)
  s2: clean body + more cracks (window intact)
  s3: shattered window + most cracks
  s4: full cracks + shattered window (damage/<name>_dmg2.png, or _dmg1.png for bikes)
  s5: wreck: darkened full-crack texture + extra cracks

This script is a thin command-line wrapper around that generator.

Output: assets/sprites/vehicles/damage/<name>_dmg1.png, _dmg2.png and
assets/sprites/vehicles/damage/stages/<name>_s1.webp, _s2, _s3, _s5
Usage: python tools/make_damage_stages.py [--only name1,name2]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import redraw_vehicle_bodies as rb  # noqa: E402


def main():
    args = sys.argv[1:]
    only = None
    i = 0
    while i < len(args):
        if args[i] == "--only" and i + 1 < len(args):
            only = [a.strip() for a in args[i + 1].split(",") if a.strip()]
            i += 1
        i += 1
    names = only if only else list(rb.BODIES)
    done = 0
    for n in names:
        if n not in rb.BODIES:
            print("skip", n)
            continue
        w, h = rb.build_damage_stages(n)
        done += 1
        print("stages", n, w, "x", h)
    print("damage stages written:", done)


if __name__ == "__main__":
    main()
