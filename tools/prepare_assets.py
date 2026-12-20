#!/usr/bin/env python3
"""Prepare HD assets for the Godot remake of Spy Car.

Reads the decompiled HTML5 game bundle (source dir) and writes:
  - assets/data/levels/levelN.json   (simplified level data + map_fixes.py edits)
  - assets/ground/lvl_N/*.webp       (HD ground tiles x2 + road extensions)
  - assets/ground/sizes.json         (tile widths and road extensions)
  - assets/sprites/...               (HD WebP decor/props/pickups, upscaled sprites, atlas frames)
  - assets/sounds/...                (selected original sounds)
  - assets/ui/...                    (UI icons)
The hand-made map edits (start collisions, road extensions, filled holes) are
re-applied by tools/map_fixes.py after the raw data is regenerated.
Usage: python tools/prepare_assets.py <source_dir>
The vehicles are only extracted here as a fallback: the shipped vehicle bodies and their
damage stages are HD vector art, regenerate them with
`python tools/redraw_vehicle_bodies.py --stages` (parts: tools/redraw_vehicle_parts.py).
"""
import json
import os
import shutil
import sys
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import map_fixes

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("TEMP", "/tmp"), "spycar_html5")
GAME = os.path.join(SRC, "game", "assets")
A = os.path.join(ROOT, "assets")

TILE_LAYOUT = {
    1: (12, 790, 474), 2: (20, 790, 576), 3: (20, 814, 550), 4: (22, 796, 444),
    5: (20, 820, 460), 6: (22, 814, 420), 7: (22, 816, 552), 8: (24, 772, 525),
    9: (24, 784, 475), 10: (24, 775, 520), 11: (24, 775, 608), 12: (24, 780, 386),
}

# HD pixel factors of the bundle art; game.gd draws these textures at 1 / factor
# (DECOR_TEX_SCALE, PROP_TEX_SCALE, PICKUP_TEX_SCALE) to keep the same size on screen.
DECOR_PX_SCALE = 2
PROP_PX_SCALE = 4
PICKUP_PX_SCALE = 6


def ensure(path):
    os.makedirs(path, exist_ok=True)


def _resize_hd(im, factor):
    im = im.resize((int(im.width * factor), int(im.height * factor)), Image.LANCZOS)
    return im.filter(ImageFilter.UnsharpMask(radius=1.2, percent=70, threshold=2))


def upscale(src, dst, factor=3, sharpen=True):
    im = Image.open(src).convert("RGBA")
    if sharpen:
        im = _resize_hd(im, factor)
    else:
        im = im.resize((int(im.width * factor), int(im.height * factor)), Image.LANCZOS)
    ensure(os.path.dirname(dst))
    im.save(dst, optimize=True)


def upscale_webp(src, dst, factor):
    """Upscale a bundle PNG by `factor` and save it as compressed WebP (keeps the APK small)."""
    im = _resize_hd(Image.open(src).convert("RGBA"), factor)
    ensure(os.path.dirname(dst))
    im.save(dst, "WEBP", quality=map_fixes.WEBP_QUALITY, method=4)


def copy_plain(src, dst):
    ensure(os.path.dirname(dst))
    shutil.copyfile(src, dst)


def extract_frame(atlas_name, frame_name, dst, factor=2):
    atlas_dir = os.path.join(GAME, "atlases")
    data = json.load(open(os.path.join(atlas_dir, atlas_name + ".json"), encoding="utf-8"))
    frames = data["frames"]
    fr = frames[frame_name]
    if isinstance(fr, dict) and "frame" in fr:
        fr = fr["frame"]
    x, y, w, h = fr["x"], fr["y"], fr["w"], fr["h"]
    atlas_images = {
        "heliocopter": "cars/heliocopter.png",
        "game_interfases": "ui/game_interfases.png",
        "shop": "ui/shop/shop.png",
        "btn_game": "ui/btn_game.png",
        "garage": "ui/garage/garage.png",
        "engine": "ui/select_level/engine/engine.png",
        "cogwheel": "ui/select_level/cogwheel/cogwheel_install.png",
        "crystal": "ui/select_level/powercoil/crystal.png",
        "lvl_unlock": "ui/select_level/lvl_unlock.png",
        "menu_btn": "ui/main_menu/menu_btn.png",
        "menu_logo": "ui/main_menu/menu_logo.png",
        "rings": "items/objects/rings.png",
        "items": "items/items.png",
        "cars": "cars/cars.png",
    }
    img_path = None
    if atlas_name in atlas_images:
        img_path = os.path.join(GAME, "images", atlas_images[atlas_name])
    if img_path is None or not os.path.exists(img_path):
        img_name = data.get("meta", {}).get("image") or (atlas_name + ".png")
        if not img_name.lower().endswith(".png"):
            img_name += ".png"
        for base, _dirs, files in os.walk(os.path.join(GAME, "images")):
            if img_name in files:
                img_path = os.path.join(base, img_name)
                break
    if img_path is None or not os.path.exists(img_path):
        raise FileNotFoundError(atlas_name)
    im = Image.open(img_path).convert("RGBA").crop((x, y, x + w, y + h))
    if factor != 1:
        im = im.resize((int(w * factor), int(h * factor)), Image.LANCZOS)
        im = im.filter(ImageFilter.UnsharpMask(radius=1.0, percent=60, threshold=2))
    ensure(os.path.dirname(dst))
    im.save(dst, optimize=True)


def _slim_decor(d):
    # Water blocks are sized by width/height (the other decor sprites use their 2x texture).
    out = {k: d.get(k) for k in ("type", "x", "y", "rotation", "scaleX", "scaleY")}
    if d.get("type") == "water":
        out["width"] = d.get("width")
        out["height"] = d.get("height")
    return out


def prepare_levels():
    out_dir = os.path.join(A, "data", "levels")
    ensure(out_dir)
    src_ref = os.path.join(ROOT, "tools", "source", "levels")
    ensure(src_ref)
    for n in range(1, 13):
        src = os.path.join(GAME, "levels", f"level{n}.json")
        raw = json.load(open(src, encoding="utf-8"))
        shutil.copyfile(src, os.path.join(src_ref, f"level{n}.json"))
        finish = next((d["x"] for d in raw.get("decor", []) if d.get("type") == "finish_sign"), 0)
        count, sx, sy = TILE_LAYOUT[n]
        slim = {
            "id": n,
            "location": (n - 1) // 3 + 1,
            "finish_x": finish,
            "tiles": {"count": count, "start_x": sx, "start_y": sy, "scale": 0.8},
            "ground": raw.get("ground", []),
            "decor": [_slim_decor(d) for d in raw.get("decor", [])],
            "decor2": [_slim_decor(d) for d in raw.get("decor2", [])],
            "objects": [{k: o.get(k) for k in ("type", "x", "y", "rotation", "width", "height", "scaleX", "scaleY")} for o in raw.get("objects", [])],
        }
        map_fixes.apply_level_fixes(n, slim)
        json.dump(slim, open(os.path.join(out_dir, f"level{n}.json"), "w", encoding="utf-8"), separators=(",", ":"))


def prepare_ground():
    counts = {}
    for n in range(1, 13):
        count = TILE_LAYOUT[n][0]
        counts[n] = count
        src_dir = os.path.join(GAME, "images", "maps", "ground", f"lvl_{n}")
        dst_dir = os.path.join(A, "ground", f"lvl_{n}")
        ensure(dst_dir)
        for i in range(1, count + 1):
            im = Image.open(os.path.join(src_dir, f"{i}.png")).convert("RGBA")
            scale = map_fixes.GROUND_PX_SCALE
            hd = im.resize((im.width * scale, im.height * scale), Image.LANCZOS)
            hd = hd.filter(ImageFilter.UnsharpMask(radius=1.2, percent=70, threshold=2))
            hd.save(os.path.join(dst_dir, f"{i}.webp"), "WEBP", quality=map_fixes.WEBP_QUALITY, method=4)
        if n == 5:
            for i in range(1, 11):
                copy_plain(os.path.join(src_dir, f"bridge_part_{i}.png"), os.path.join(dst_dir, f"bridge_part_{i}.png"))
    map_fixes.apply_ground_fixes(os.path.join(A, "ground"), counts)


def prepare_vehicles():
    # Wheels and gun modules are only x3-upscaled here; tools/redraw_vehicle_parts.py
    # redraws them in HD vector art afterwards (run it again if this function runs).
    img = os.path.join(GAME, "images")
    out = os.path.join(A, "sprites", "vehicles")
    m = {
        "spycar_red": "cars/spy_car/spycar/red_car/red_car_001.png",
        "spycar_blue": "cars/spy_car/spycar/blue_car/blue_car_001.png",
        "spycar_black": "cars/spy_car/spycar/black_car/black_car_001.png",
        "spycar_pink": "cars/spy_car/spycar/pink_car/pink_car_001.png",
        "spycar_super": "cars/spy_car/spycar/supercar/supercar_001.png",
        "spycar_wheel": "cars/spy_car/wheel_spycar_01.png",
        "spycar_gun1": "cars/spy_car/weapon_01/weapon_01_001.png",
        "spycar_gun2": "cars/spy_car/weapon_02/weapon_02_001.png",
        "spycar_gun3": "cars/spy_car/weapon_03/weapon_03_001.png",
        "spycar_gun4": "cars/spy_car/weapon_04/weapon_04_001.png",
        "spycar_gun5": "cars/spy_car/weapon_05/weapon_05_001.png",
        "lambo": "cars/lamborgini/lambor/lambor_001.png",
        "lambo_wheel": "cars/lamborgini/wheel.png",
        "lambo_gun": "cars/lamborgini/weapon.png",
        "mustang1": "cars/mustang_1/mustang_01/mustang_01_001.png",
        "mustang1a": "cars/mustang_1/mustang_01a/mustang_01a_001.png",
        "mustang2": "cars/mustang_2/mustang_2/mustang_2_001.png",
        "mustang_wheel": "cars/mustang_1/wheel.png",
        "mustang_gun": "cars/mustang_1/weapon.png",
        "humvy1": "cars/humvy/humvy_01/humvy_01_01.png",
        "humvy2": "cars/humvy/humvy_02/humvy_02_01.png",
        "humvy_wheel": "cars/humvy/wheel.png",
        "humvy_gun1": "cars/humvy/weapon1.png",
        "humvy_gun2": "cars/humvy/weapon2.png",
        "bike1": "cars/bike/orange/bike_orange_001.png",
        "bike2": "cars/bike/violet/bike_violet_001.png",
        "bike_wheel": "cars/bike/wheel.png",
        "bike_gun1": "cars/bike/orange/weapon.png",
        "bike_gun2": "cars/bike/violet/weapon.png",
        "police": "cars/police/police/police_001.png",
        "police_wheel": "cars/police/wheel_police.png",
        "police_gun": "cars/police/weapon_police.png",
    }
    for name, rel in m.items():
        upscale(os.path.join(img, rel), os.path.join(out, name + ".png"), 3)
    # Original damage overlays: _002 (darkened wreck, shown below 30% health) and _003 (visible cracks, shown below 70% health).
    dmg = {
        "spycar_red": ("cars/spy_car/spycar/red_car/red_car_002.png", "cars/spy_car/spycar/red_car/red_car_003.png"),
        "spycar_blue": ("cars/spy_car/spycar/blue_car/blue_car_002.png", "cars/spy_car/spycar/blue_car/blue_car_003.png"),
        "spycar_black": ("cars/spy_car/spycar/black_car/black_car_002.png", "cars/spy_car/spycar/black_car/black_car_003.png"),
        "spycar_pink": ("cars/spy_car/spycar/pink_car/pink_car_002.png", "cars/spy_car/spycar/pink_car/pink_car_003.png"),
        "spycar_super": ("cars/spy_car/spycar/supercar/supercar_002.png", "cars/spy_car/spycar/supercar/supercar_003.png"),
        "lambo": ("cars/lamborgini/lambor/lambor_002.png", "cars/lamborgini/lambor/lambor_003.png"),
        "bike1": ("cars/bike/orange/bike_orange_002.png", None),
        "bike2": ("cars/bike/violet/bike_violet_002.png", None),
        "police": ("cars/police/police/police_002.png", "cars/police/police/police_003.png"),
        "mustang1": ("cars/mustang_1/mustang_01/mustang_01_002.png", "cars/mustang_1/mustang_01/mustang_01_003.png"),
        "mustang1a": ("cars/mustang_1/mustang_01a/mustang_01a_002.png", "cars/mustang_1/mustang_01a/mustang_01a_003.png"),
        "mustang2": ("cars/mustang_2/mustang_2/mustang_2_002.png", "cars/mustang_2/mustang_2/mustang_2_003.png"),
        "humvy1": ("cars/humvy/humvy_01/humvy_01_02.png", "cars/humvy/humvy_01/humvy_01_03.png"),
        "humvy2": ("cars/humvy/humvy_02/humvy_02_02.png", "cars/humvy/humvy_02/humvy_02_03.png"),
    }
    dmg_out = os.path.join(out, "damage")
    ensure(dmg_out)
    for name, (light_rel, heavy_rel) in dmg.items():
        upscale(os.path.join(img, light_rel), os.path.join(dmg_out, name + "_dmg1.png"), 3)
        if heavy_rel is not None:
            upscale(os.path.join(img, heavy_rel), os.path.join(dmg_out, name + "_dmg2.png"), 3)
    extract_frame("heliocopter", "heliochopter_001", os.path.join(out, "heli.png"), 3)
    extract_frame("heliocopter", "chops_01_001", os.path.join(out, "heli_rotor.png"), 3)


def prepare_scraps():
    # Car parts (sc_* template children) that fly out when an enemy car breaks.
    out = os.path.join(A, "sprites", "scraps")
    ensure(out)
    m = {
        "bike_part_01": "cars/bike/bike_part_01.png",
        "bike_part_02": "cars/bike/bike_part_02.png",
        "bike_part_05": "cars/bike/bike_part_05.png",
        "bike_head_01": "cars/bike/head_01.png",
        "bike_head_02": "cars/bike/head_02.png",
        "bike_wheel": "cars/bike/wheel.png",
        "lambo_weapon": "cars/lamborgini/weapon.png",
        "lambo_wheel": "cars/lamborgini/wheel.png",
        "police_part_01": "cars/police/police_part_01.png",
        "police_part_02": "cars/police/police_part_02.png",
        "police_part_03": "cars/police/police_part_03.png",
        "police_wheel": "cars/police/wheel_police.png",
        "mustang1_part_01": "cars/mustang_1/mustang_part_01.png",
        "mustang1_part_02": "cars/mustang_1/mustang_part_02.png",
        "mustang1_part_03": "cars/mustang_1/mustang_part_03.png",
        "mustang1_wheel": "cars/mustang_1/wheel.png",
        "mustang2_part_01": "cars/mustang_2/mustang_part_01.png",
        "mustang2_part_02": "cars/mustang_2/mustang_part_02.png",
        "mustang2_part_03": "cars/mustang_2/mustang_part_03.png",
        "mustang2_wheel": "cars/mustang_2/wheel.png",
        "humvy_part_001": "cars/humvy/ham_part_001.png",
        "humvy_part_002": "cars/humvy/ham_part_002.png",
        "humvy_part_003": "cars/humvy/ham_part_003.png",
        "humvy_part_004": "cars/humvy/ham_part_004.png",
        "humvy_wheel": "cars/humvy/wheel.png",
    }
    for name, rel in m.items():
        upscale(os.path.join(GAME, "images", rel), os.path.join(out, name + ".png"), 3)


def prepare_pickups():
    img = os.path.join(GAME, "images")
    out = os.path.join(A, "sprites", "pickups")
    m = {
        "coin": "items/bonuses/coin.png",
        "money1": "items/bonuses/money_1.png",
        "money2_left": "items/bonuses/money_2_left.png",
        "money2_right": "items/bonuses/money_2_right.png",
        "money3": "items/bonuses/money_3.png",
        "repair": "items/bonuses/repair.png",
        "star": "items/bonuses/star.png",
    }
    for name, rel in m.items():
        upscale_webp(os.path.join(img, rel), os.path.join(out, name + ".webp"), PICKUP_PX_SCALE)


def prepare_props():
    img = os.path.join(GAME, "images")
    out = os.path.join(A, "sprites", "props")
    m = {
        "barrel1": "items/objects/barel_01_01.png",
        "barrel2": "items/objects/barel_02_01.png",
        "box1": "items/objects/boxes/box_01/box_01.png",
        "box2": "items/objects/boxes/box_02.png",
        "brick": "items/objects/bricks/brick_01.png",
        "ice": "items/objects/ice.png",
        "spikeball1": "items/objects/spickeball01.png",
        "spikeball2": "items/objects/spickeball02.png",
        "aviabomb": "items/explosive/aviabomb.png",
        "grenade1": "items/explosive/granade01.png",
        "grenade2": "items/explosive/granade02.png",
        "tramp1": "items/objects/trumps/trumps_001.png",
        "tramp2": "items/objects/trumps/trump_box_001.png",
        "beam": "items/objects/beams/beams_001.png",
        "suitcase": "items/objects/cases/cases_001.png",
        "desk": "items/objects/desks/desk01.png",
        "bonusbox": "items/objects/boxes/bonus_box/bonus_box.png",
        "ring": "items/objects/rings/ring_01/ring_01.png",
        "bigwheel": "items/objects/big_whell.png",
        "scrap": "items/objects/boxes/box_01/boxscarp01.png",
    }
    for name, rel in m.items():
        upscale_webp(os.path.join(img, rel), os.path.join(out, name + ".webp"), PROP_PX_SCALE)


def prepare_decor():
    img = os.path.join(GAME, "images")
    out = os.path.join(A, "sprites", "decor")
    m = {
        "finish_sign": "decor/finish_sign.png",
        "decor1": "decor/decor_01.png",
        "sign_smokoko": "decor/sign_smokoko.png",
        "sign_supercar": "decor/sign_supercar.png",
        "bridge1": "decor/bridge_01.png",
        "bridge2": "decor/bridge_02.png",
        "bridge3": "decor/bridge_03.png",
        "bar1": "decor/bar1.png",
        "bar2": "decor/bar2.png",
        "bar3": "decor/bar3.png",
        "road1": "decor/road1_1.png",
        "road2": "decor/road1_2.png",
        "decor2": "decor/decor_02.png",
        "decor3": "decor/decor_03.png",
        "barel1a": "items/objects/barel_01_01.png",
        "barel1b": "items/objects/barel_01_02.png",
        "barel2a": "items/objects/barel_02_01.png",
        "barel2b": "items/objects/barel_02_02.png",
        "beam5": "items/objects/beams/beams_005.png",
    }
    for name, rel in m.items():
        upscale_webp(os.path.join(img, rel), os.path.join(out, name + ".webp"), DECOR_PX_SCALE)
    for i in range(1, 11):
        upscale_webp(os.path.join(img, "maps", "ground", "lvl_5", f"bridge_part_{i}.png"),
                     os.path.join(out, f"bridge_part_{i}.webp"), DECOR_PX_SCALE)


def prepare_ui():
    img = os.path.join(GAME, "images")
    out = os.path.join(A, "ui")
    m = {
        "coin": "ui/select_level/coin.png",
        "star": "ui/select_level/star.png",
        "mini_star": "ui/select_level/mini_star.png",
        "stars_back": "ui/select_level/stars_back.png",
        "flag": "ui/flag.png",
        "position": "ui/position.png",
        "progress_health_01": "ui/progress_health_01.png",
        "progress_health_02": "ui/progress_health_02.png",
        "progress_nitro_01": "ui/progress_nitro_01.png",
        "progress_way_01": "ui/progress_way_01.png",
        "progress_way_02": "ui/progress_way_02.png",
        "end_star": "ui/end_popup/star.png",
        "end_flag": "ui/end_popup/flag.png",
        "money_ico": "ui/ico_money.png",
    }
    for name, rel in m.items():
        upscale(os.path.join(img, rel), os.path.join(out, name + ".png"), 2)
    extract_frame("game_interfases", "btn_pause_001", os.path.join(out, "pause.png"), 2)
    extract_frame("game_interfases", "btn_restart_001", os.path.join(out, "restart.png"), 2)
    extract_frame("game_interfases", "ico_rocket_001", os.path.join(out, "rocket.png"), 2)
    extract_frame("shop", "ico_money_001", os.path.join(out, "ico_money.png"), 2)
    extract_frame("shop", "ico_life_001", os.path.join(out, "ico_life.png"), 2)
    extract_frame("shop", "ico_energy_001", os.path.join(out, "ico_energy.png"), 2)
    extract_frame("shop", "ico_rocket_1_001", os.path.join(out, "ico_rocket.png"), 2)
    for i in range(1, 5):
        extract_frame("shop", f"gun_0{i}_001", os.path.join(out, f"gun{i}.png"), 2)
    for c in ("red", "blue", "black", "pink"):
        extract_frame("shop", f"btn_paint_{c}_001", os.path.join(out, f"paint_{c}.png"), 2)
    for i in range(16):
        p = os.path.join(img, "ui", "achievements", "icons", f"{i}.png")
        if os.path.exists(p):
            upscale(p, os.path.join(out, f"ach{i}.png"), 2)


def prepare_sounds():
    snd = os.path.join(GAME, "sounds")
    out = os.path.join(A, "sounds")
    ensure(out)
    m = {
        "music_menu": "music/menu.mp3",
        "music_theme": "music/theme.mp3",
        "engine": "fon.mp3",
        "button": "button/button.mp3",
        "buy": "button/buy.mp3",
        "close": "button/close.mp3",
        "failed": "button/failed.mp3",
        "bonus": "effect/bonus.mp3",
        "explosion": "effect/destroy/explosion.mp3",
        "big_explosion": "effect/destroy/big-explosion.mp3",
        "car_hit": "effect/destroy/car-hit.mp3",
        "jump": "effect/jump.mp3",
        "turbo": "effect/turbo.mp3",
        "rocket": "effect/raketa2.mp3",
        "gun": "guns/machinegun-2.mp3",
        "gun_heavy": "guns/heavy-gun.mp3",
        "finish": "finish/finish.mp3",
        "medal": "effect/medal.mp3",
        "trophy": "effect/trophy.mp3",
        "car_start": "cars/car-start-01.mp3",
        "siren": "effect/police/siren1.mp3",
        "heli": "cars/helicopter-2.mp3",
        "moto": "cars/moto-1.mp3",
    }
    for name, rel in m.items():
        p = os.path.join(snd, rel)
        if os.path.exists(p):
            copy_plain(p, os.path.join(out, name + ".mp3"))
        else:
            print("missing sound", rel)


if __name__ == "__main__":
    prepare_levels()
    prepare_ground()
    prepare_vehicles()
    prepare_scraps()
    prepare_pickups()
    prepare_props()
    prepare_decor()
    prepare_ui()
    prepare_sounds()
    print("assets prepared in", A)
