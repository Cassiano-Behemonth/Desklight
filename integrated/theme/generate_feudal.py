"""Gera o wallpaper "Japao Feudal" (arte original, sem assets externos).

Uso: python generate_feudal.py    (grava feudal/wallpaper.png, 1920x1080)
Requer Pillow e numpy.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

W, H = 3840, 2160
HORIZON = 1620
rng = random.Random(12)


def gradient(stops):
    ys = np.arange(H)
    pos = [p * H for p, _ in stops]
    cols = [np.interp(ys, pos, [c[i] for _, c in stops]) for i in range(3)]
    arr = np.repeat(np.stack(cols, 1)[:, None, :], W, 1)
    arr += np.random.default_rng(5).uniform(-1.2, 1.2, (H, W, 1))
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def over(img, color, mask, strength=1.0):
    if strength != 1.0:
        mask = mask.point(lambda v: int(v * strength))
    img.paste(Image.new("RGB", img.size, color), (0, 0), mask)


def shape(img, color, fn, blur=0, strength=1.0):
    mask = Image.new("L", img.size, 0)
    fn(ImageDraw.Draw(mask))
    if blur:
        mask = mask.filter(ImageFilter.GaussianBlur(blur))
    over(img, color, mask, strength)


def ridge(base, amp, step, seed):
    r = random.Random(seed)
    xs = list(range(-step, W + step * 2, step))
    ys = [base + r.uniform(-amp, amp) for _ in xs]
    pts = [(x, float(np.interp(x, xs, ys))) for x in range(0, W + 16, 16)]
    return pts


def hills(img, color, base, amp, step, seed, pines=0, size=1.0):
    pts = ridge(base, amp, step, seed)
    shape(img, color, lambda d: d.polygon(pts + [(W, H), (0, H)], fill=255))
    d = ImageDraw.Draw(img)
    r = random.Random(seed + 1)
    for _ in range(pines):
        x = r.randrange(W)
        y = float(np.interp(x, [p[0] for p in pts], [p[1] for p in pts])) + 12
        h = r.uniform(50, 120) * size
        d.line((x, y - h * .9, x, y), fill=color, width=max(3, int(h / 18)))
        for i in range(4):
            top, w = y - h + i * h * .2, h * (.12 + i * .07)
            d.polygon([(x, top), (x - w, top + h * .26), (x + w, top + h * .26)], fill=color)


def mist(img, y, height, color, strength):
    def draw(d):
        for _ in range(26):
            x, w = rng.randrange(-300, W), rng.randrange(400, 1100)
            yy = y + rng.randrange(-height, height)
            d.ellipse((x, yy - 26, x + w, yy + 26), fill=255)
    shape(img, color, draw, blur=38, strength=strength)


def fuji(img):
    peak, base = 560, HORIZON
    cx = 2420

    def slope(side):
        pts = []
        for i in range(31):
            t = i / 30
            pts.append((cx + side * (90 + 1150 * t ** 1.35), peak + (base - peak) * t))
        return pts

    outline = slope(-1)[::-1] + [(cx - 40, peak + 14), (cx + 30, peak - 4)] + slope(1)
    shape(img, (104, 70, 112), lambda d: d.polygon(outline, fill=255))
    snow = [p for p in slope(-1) if p[1] < 790][::-1] + [(cx - 40, peak + 14), (cx + 30, peak - 4)]
    right = [p for p in slope(1) if p[1] < 790]
    snow += right
    x0, x1 = right[-1][0], snow[0][0]
    for i in range(1, 12):
        x = x0 + (x1 - x0) * i / 12
        snow.append((x, 790 + (90 if i % 2 else -30) + rng.uniform(-20, 20)))
    shape(img, (250, 226, 214), lambda d: d.polygon(snow, fill=255))


def pagoda(img, cx, base, color):
    d = ImageDraw.Draw(img)
    y, w = base, 250
    for tier in range(5):
        bh = 92 - tier * 7
        d.rectangle((cx - w * .52, y - bh, cx + w * .52, y), fill=color)
        for wx in (-0.3, 0, 0.3):
            d.rectangle((cx + w * wx - 11, y - bh + 30, cx + w * wx + 11, y - 18), fill=(255, 176, 90))
        ry = y - bh
        eave = [(cx - w * 1.08, ry - 20), (cx - w * .8, ry + 6), (cx, ry + 12), (cx + w * .8, ry + 6),
                (cx + w * 1.08, ry - 20), (cx + w * .55, ry - 34), (cx + w * .36, ry - 50),
                (cx - w * .36, ry - 50), (cx - w * .55, ry - 34)]
        d.polygon(eave, fill=color)
        y = ry - 46
        w *= .84
    d.line((cx, y - 190, cx, y + 6), fill=color, width=12)
    for i in range(5):
        d.ellipse((cx - 24, y - 170 + i * 30, cx + 24, y - 156 + i * 30), fill=color)


def torii(img, cx, base):
    red, dark = (190, 45, 40), (60, 18, 30)
    d = ImageDraw.Draw(img)
    for s in (-1, 1):
        d.polygon([(cx + s * 230 - 30, base), (cx + s * 205 - 24, base - 520),
                   (cx + s * 205 + 24, base - 520), (cx + s * 230 + 30, base)], fill=red)
        d.rectangle((cx + s * 230 - 40, base - 44, cx + s * 230 + 40, base), fill=dark)
    d.rectangle((cx - 290, base - 420, cx + 290, base - 382), fill=red)
    d.rectangle((cx - 22, base - 510, cx + 22, base - 420), fill=red)
    top = [(cx - 370, base - 590), (cx - 200, base - 556), (cx, base - 548), (cx + 200, base - 556),
           (cx + 370, base - 590), (cx + 340, base - 522), (cx, base - 505), (cx - 340, base - 522)]
    d.polygon(top, fill=red)
    d.line(top[:5], fill=dark, width=26, joint="curve")


def sakura(img):
    d = ImageDraw.Draw(img)
    bark = (34, 14, 30)
    r = random.Random(31)
    tips = []

    def branch(x, y, angle, length, width, depth):
        x2, y2 = x + math.cos(angle) * length, y + math.sin(angle) * length
        d.line((x, y, x2, y2), fill=bark, width=max(3, int(width)), joint="curve")
        d.ellipse((x2 - width / 2, y2 - width / 2, x2 + width / 2, y2 + width / 2), fill=bark)
        tips.append((x2, y2, depth))
        if depth > 0:
            branch(x2, y2, angle + r.uniform(-.35, .2), length * .82, width * .68, depth - 1)
            branch(x2, y2, angle + r.uniform(.3, .9), length * .6, width * .5, depth - 1)

    branch(-40, 1010, -0.28, 300, 70, 4)          # entra pela esquerda, abaixo do relogio
    pinks = [(255, 183, 204), (246, 143, 180), (255, 214, 226), (222, 98, 146)]
    for x, y, depth in tips:
        if depth > 2:
            continue
        for _ in range(70):
            px, py = x + r.gauss(0, 42), y + r.gauss(0, 30)
            s = r.uniform(6, 13)
            d.ellipse((px - s, py - s * .8, px + s, py + s * .8), fill=r.choice(pinks))


def water(img):
    depth = H - HORIZON
    mirror = img.crop((0, HORIZON - depth, W, HORIZON)).transpose(Image.FLIP_TOP_BOTTOM)
    src = np.asarray(mirror.filter(ImageFilter.GaussianBlur(4)), np.float32)
    out = np.empty_like(src)
    xs = np.arange(W)
    for y in range(depth):
        k = y / depth
        shift = int(np.sin(y * 0.29) * (2 + 22 * k) + np.sin(y * 0.09 + 1) * 12 * k)
        fade = 0.7 - 0.35 * k
        band = 1.0 if (y // 9) % 3 else 0.82
        out[y] = src[y, np.clip(xs + shift, 0, W - 1)] * fade * band + np.array((34, 20, 52)) * (1 - fade)
    img.paste(Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)), (0, HORIZON))
    d = ImageDraw.Draw(img)
    for _ in range(360):
        y = HORIZON + int(rng.random() ** 1.3 * depth)
        x = int(rng.gauss(1700, 700))
        d.line((x, y, x + rng.randrange(14, 90), y), fill=(214, 128, 100), width=2)


def main():
    img = gradient([(0, (24, 20, 52)), (0.28, (72, 40, 84)), (0.48, (186, 76, 88)),
                    (0.62, (244, 140, 92)), (0.75, (255, 200, 140)), (1, (50, 28, 60))])
    shape(img, (255, 150, 110), lambda d: d.ellipse((1180, 380, 2180, 1380), fill=255), blur=170, strength=0.6)
    shape(img, (226, 68, 58), lambda d: d.ellipse((1400, 600, 1960, 1160), fill=255), blur=2)
    mist(img, 640, 90, (255, 190, 160), 0.28)
    fuji(img)
    mist(img, 1220, 90, (255, 196, 170), 0.55)
    hills(img, (116, 62, 92), 1330, 110, 420, 2, pines=130, size=0.7)
    mist(img, 1400, 50, (250, 170, 150), 0.45)
    hills(img, (78, 40, 72), 1470, 80, 340, 5, pines=190)
    pagoda(img, 3190, 1500, (40, 18, 42))
    mist(img, 1530, 34, (228, 140, 140), 0.4)
    hills(img, (44, 20, 46), 1592, 26, 300, 9, pines=90, size=0.8)
    torii(img, 1150, 1690)
    water(img)
    # o torii fica sobre a agua: redesenha os pes por cima do reflexo
    torii(img, 1150, 1690)
    sakura(img)

    glow = Image.new("RGB", (W, H), (0, 0, 0))
    g = ImageDraw.Draw(glow)
    for x, y in LANTERNS:
        g.ellipse((x * 2 - 26, y * 2 - 34, x * 2 + 26, y * 2 + 34), fill=(255, 150, 60))
    img = ImageChops.screen(img, glow.filter(ImageFilter.GaussianBlur(34)))
    d = ImageDraw.Draw(img)
    for x, y in LANTERNS:
        x, y = x * 2, y * 2
        d.line((x, y - 70, x, y - 30), fill=(30, 12, 30), width=4)
        d.ellipse((x - 24, y - 32, x + 24, y + 32), fill=(255, 176, 84))
        for dy in (-32, 26):
            d.rectangle((x - 14, y + dy, x + 14, y + dy + 8), fill=(44, 16, 30))

    ys, xs = np.ogrid[0:H, 0:W]
    v = 1 - 0.34 * np.clip(((xs - W / 2) / (W / 1.5)) ** 2 + ((ys - H / 2) / (H / 1.35)) ** 2 - 0.25, 0, 1)
    img = Image.fromarray((np.asarray(img, np.float32) * v[..., None]).astype(np.uint8))

    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "feudal", "wallpaper.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    img.resize((1920, 1080), Image.LANCZOS).save(out, optimize=True)
    print(out)


# posicoes em 1920x1080 (a animacao em scene.js usa as mesmas)
LANTERNS = [(1470, 735), (1520, 750), (1672, 750), (1722, 735), (120, 520), (232, 505)]

if __name__ == "__main__":
    main()
