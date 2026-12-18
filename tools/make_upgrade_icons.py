"""Generate the six HD upgrade icons used by the garage (assets/ui/up_*.png).

Run from the project root:  python tools/make_upgrade_icons.py
The icons share the dark-neon rounded-square style of the rest of the UI.
"""
from pathlib import Path
import math

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "ui"
S = 512
SS = 2  # draw at 1024 then downscale for clean antialiasing


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def rounded_bg(accent):
    w = S * SS
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    grad = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    top = (24, 36, 78, 255)
    bot = (8, 13, 32, 255)
    px = grad.load()
    for y in range(w):
        c = lerp(top, bot, y / (w - 1))
        for x in range(w):
            px[x, y] = c
    mask = Image.new("L", (w, w), 0)
    pad = 14 * SS
    rad = 104 * SS
    ImageDraw.Draw(mask).rounded_rectangle([pad, pad, w - pad, w - pad], radius=rad, fill=255)
    img.paste(grad, (0, 0), mask)
    glow = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([w * 0.18, w * 0.18, w * 0.82, w * 0.82], fill=(accent[0], accent[1], accent[2], 70))
    glow = glow.filter(ImageFilter.GaussianBlur(46 * SS))
    img = Image.alpha_composite(img, Image.composite(glow, Image.new("RGBA", (w, w), (0, 0, 0, 0)), mask))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([pad, pad, w - pad, w - pad], radius=rad, outline=(accent[0], accent[1], accent[2], 190), width=10 * SS)
    d.rounded_rectangle([pad + 10 * SS, pad + 10 * SS, w - pad - 10 * SS, w - pad - 10 * SS], radius=rad - 10 * SS, outline=(255, 255, 255, 26), width=3 * SS)
    return img


def finish(img, name):
    img = img.resize((S, S), Image.LANCZOS).resize((128, 128), Image.LANCZOS)
    img.save(OUT / name)


def glow_layer(draw_fn, accent, blur=28):
    w = S * SS
    g = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(g), accent, True)
    return g.filter(ImageFilter.GaussianBlur(blur * SS))


def make_engine():
    accent = (255, 210, 63)
    img = rounded_bg(accent)
    pts = [(x * SS, y * SS) for x, y in [(300, 62), (146, 292), (242, 292), (204, 452), (374, 208), (272, 208), (332, 62)]]

    def draw(d, col, glow=False):
        if glow:
            d.polygon(pts, fill=(col[0], col[1], col[2], 120))
        else:
            d.polygon(pts, fill=(255, 210, 63, 255), outline=(120, 72, 0, 255), width=10 * SS)
            d.polygon([(300 * SS, 92 * SS), (196 * SS, 268 * SS), (252 * SS, 268 * SS), (232 * SS, 380 * SS), (322 * SS, 232 * SS), (268 * SS, 232 * SS)], fill=(255, 243, 176, 255))

    img = Image.alpha_composite(img, glow_layer(draw, accent, 22))
    draw(ImageDraw.Draw(img), accent)
    finish(img, "up_engine.png")


def make_grip():
    img = rounded_bg((34, 211, 238))
    wheel = Image.open(ROOT / "assets/sprites/vehicles/spycar_wheel.png").convert("RGBA")
    w = 360 * SS
    wheel = wheel.resize((w, w), Image.LANCZOS)
    img.alpha_composite(wheel, ((S * SS - w) // 2, (S * SS - w) // 2))
    finish(img, "up_grip.png")


def make_armor():
    accent = (56, 189, 248)
    img = rounded_bg(accent)
    w = S * SS

    def shield():
        cx, cy = 256, 262
        pts = [(140, 122), (156, 100), (256, 78), (356, 100), (372, 122)]
        for i in range(1, 21):
            t = i / 20
            pts.append((372 - 20 * (t ** 2), 122 + (300 - 122) * t))
        pts += [(352, 300), (320, 368), (256, 446), (192, 368), (160, 300)]
        for i in range(1, 21):
            t = i / 20
            pts.append((160 - 20 * ((1 - t) ** 2), 300 - (300 - 122) * t))
        return [((cx + (x - cx)) * SS, (cy + (y - cy)) * SS) for x, y in pts]

    sh = shield()
    img = Image.alpha_composite(img, glow_layer(lambda d, col, glow=False: d.polygon(sh, fill=(col[0], col[1], col[2], 130)), accent, 24))
    mask = Image.new("L", (w, w), 0)
    ImageDraw.Draw(mask).polygon(sh, fill=255)
    grad = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    gp = grad.load()
    for y in range(w):
        c = lerp((125, 211, 252, 255), (29, 78, 216, 255), min(1.0, max(0.0, (y - 78 * SS) / (368 * SS))))
        for x in range(w):
            gp[x, y] = c
    img.paste(grad, (0, 0), mask)
    d = ImageDraw.Draw(img)
    d.line(sh + [sh[0]], fill=(224, 242, 254, 255), width=10 * SS, joint="curve")
    d.line([(176 * SS, 140 * SS), (176 * SS, 280 * SS)], fill=(255, 255, 255, 95), width=10 * SS)
    star = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        r = 62 if i % 2 == 0 else 27
        star.append(((256 + math.cos(ang) * r) * SS, (258 + math.sin(ang) * r) * SS))
    d.polygon(star, fill=(255, 255, 255, 235), outline=(30, 64, 175, 255))
    finish(img, "up_armor.png")


def make_gun():
    img = rounded_bg((255, 210, 63))
    gun = Image.open(ROOT / "assets/sprites/vehicles/spycar_gun1.png").convert("RGBA")
    gw = 400 * SS
    gh = int(gun.height * gw / gun.width)
    gun = gun.resize((gw, gh), Image.LANCZOS)
    img.alpha_composite(gun, ((S * SS - gw) // 2, (S * SS - gh) // 2))
    finish(img, "up_gun.png")


def make_nitro():
    accent = (34, 211, 238)
    img = rounded_bg(accent)
    outer = [(x * SS, y * SS) for x, y in [(256, 58), (300, 150), (340, 222), (360, 292), (340, 366), (296, 424), (256, 444), (216, 424), (172, 366), (152, 292), (172, 222), (212, 150)]]
    inner = [(x * SS, y * SS) for x, y in [(256, 190), (286, 262), (304, 318), (292, 366), (266, 400), (256, 406), (246, 400), (220, 366), (208, 318), (226, 262)]]
    img = Image.alpha_composite(img, glow_layer(lambda d, col, glow=False: d.polygon(outer, fill=(col[0], col[1], col[2], 140)), accent, 24))
    d = ImageDraw.Draw(img)
    d.polygon(outer, fill=(34, 211, 238, 255), outline=(8, 51, 68, 255), width=10 * SS)
    d.polygon(inner, fill=(165, 243, 252, 255), outline=(14, 116, 144, 255), width=6 * SS)
    d.polygon([(256 * SS, 232 * SS), (274 * SS, 292 * SS), (268 * SS, 344 * SS), (256 * SS, 372 * SS), (244 * SS, 344 * SS), (238 * SS, 292 * SS)], fill=(255, 255, 255, 235))
    finish(img, "up_nitro.png")


def make_cash():
    img = rounded_bg((255, 210, 63))
    coin = Image.open(ROOT / "assets/ui/coin.png").convert("RGBA")
    cw = 340 * SS
    coin = coin.resize((cw, cw), Image.LANCZOS)
    img.alpha_composite(coin, ((S * SS - cw) // 2, (S * SS - cw) // 2))
    finish(img, "up_cash.png")


if __name__ == "__main__":
    make_engine()
    make_grip()
    make_armor()
    make_gun()
    make_nitro()
    make_cash()
    print("Upgrade icons written to", OUT)
