"""Gera o wallpaper "Neon City" (arte original, sem assets externos).

Uso: python generate_wallpaper.py [saida.png] [largura altura]
Requer Pillow e numpy.
"""
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

W, H = 3840, 2160          # tela de desenho (2x), reduzida no final
HORIZON = 1700             # linha da agua
CYAN = (60, 235, 255)
MAGENTA = (255, 60, 190)
AMBER = (255, 190, 90)
VIOLET = (150, 100, 255)

rng = random.Random(7)


def gradient(stops):
    ys = np.arange(H)
    pos = [p * H for p, _ in stops]
    cols = [np.interp(ys, pos, [c[i] for _, c in stops]) for i in range(3)]
    arr = np.repeat(np.stack(cols, 1)[:, None, :], W, 1)
    noise = np.random.default_rng(3).uniform(-1.2, 1.2, (H, W, 1))
    return Image.fromarray(np.clip(arr + noise, 0, 255).astype(np.uint8))


def blank():
    return Image.new("RGB", (W, H), (0, 0, 0))


def add_glow(base, layer, radius, strength=1.0):
    blur = layer.filter(ImageFilter.GaussianBlur(radius))
    if strength != 1.0:
        blur = blur.point(lambda v: min(255, int(v * strength)))
    return ImageChops.screen(base, blur)


def radial(base, cx, cy, rx, ry, color, strength):
    y, x = np.ogrid[0:H, 0:W]
    d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
    a = (np.exp(-d * 2.2) * strength)[..., None]
    arr = np.asarray(base, np.float32)
    arr = arr + (np.array(color, np.float32) - arr) * a
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def sky():
    img = gradient([(0, (6, 7, 24)), (0.30, (17, 14, 52)), (0.55, (58, 24, 92)),
                    (0.70, (150, 44, 120)), (0.80, (235, 105, 120)), (1, (30, 12, 50))])
    d = ImageDraw.Draw(img)
    for _ in range(900):
        x, y = rng.randrange(W), int(rng.random() ** 1.7 * H * 0.45)
        v = rng.randrange(70, 210)
        r = 1 if rng.random() < 0.95 else 2
        d.ellipse((x, y, x + r, y + r), fill=(v, v, min(255, v + 40)))
    return img


def planet(img):
    cx, cy, r = 2440, 640, 330
    img = radial(img, cx, cy, r * 2.4, r * 2.4, (200, 80, 190), 0.55)
    y, x = np.mgrid[0:H, 0:W]
    inside = (x - cx) ** 2 + (y - cy) ** 2 <= r * r
    t = np.clip((y - (cy - r)) / (2 * r), 0, 1)
    top, bot = np.array((255, 214, 170)), np.array((225, 60, 170))
    col = top + (bot - top) * t[..., None]
    arr = np.array(img)
    # faixas horizontais que abrem na parte de baixo
    stripes = np.zeros_like(inside)
    yy, gap = cy + 20, 8
    while yy < cy + r:
        stripes |= (y >= yy) & (y < yy + gap)
        yy += 52
        gap += 5
    mask = inside & ~stripes
    arr[mask] = col[mask].astype(np.uint8)
    img = Image.fromarray(arr)
    ring = blank()
    ImageDraw.Draw(ring).arc((cx - 620, cy - 130, cx + 620, cy + 130), -12, 192, fill=(150, 215, 255), width=5)
    ring = ring.rotate(9, center=(cx, cy), resample=Image.BICUBIC)
    img = add_glow(img, ring, 14, 1.4)
    return ImageChops.screen(img, ring)


def windows(d, x0, y0, x1, y1, palette, density, cw, ch, dim):
    for y in range(y0 + ch, y1 - ch, ch * 2):
        lit_row = rng.random() < 0.12
        for x in range(x0 + cw, x1 - cw, cw * 2):
            if rng.random() < (0.75 if lit_row else density):
                c = rng.choice(palette)
                k = dim * rng.uniform(0.45, 1.0)
                d.rectangle((x, y, x + cw - 1, y + ch // 2), fill=tuple(int(v * k) for v in c))


def skyline(img, glow, seed, base_color, hmin, hmax, wmin, wmax, density, dim, detail):
    r = random.Random(seed)
    d, g = ImageDraw.Draw(img), ImageDraw.Draw(glow)
    x = -60
    while x < W + 60:
        bw = r.randrange(wmin, wmax)
        cx = x + bw / 2
        # skyline mais alto nas laterais-centro, baixo onde ficam os widgets do topo
        edge = 0.62 if (cx < 800 or cx > 3150) else 1.0
        bh = int(r.randrange(hmin, hmax) * edge)
        top = HORIZON - bh
        shade = r.uniform(0.85, 1.15)
        col = tuple(min(255, int(c * shade)) for c in base_color)
        d.rectangle((x, top, x + bw, HORIZON), fill=col)
        style = r.random()
        if style < 0.25:                       # topo escalonado
            d.rectangle((x + bw * .2, top - 70, x + bw * .8, top), fill=col)
            d.rectangle((x + bw * .36, top - 130, x + bw * .64, top - 70), fill=col)
        elif style < 0.45:                     # topo inclinado
            d.polygon([(x, top), (x + bw, top - 90), (x + bw, top)], fill=col)
        elif style < 0.62:                     # antena
            d.line((cx, top - 190, cx, top), fill=col, width=7)
            g.ellipse((cx - 7, top - 197, cx + 7, top - 183), fill=(255, 60, 80))
        windows(d, int(x), top, int(x + bw), HORIZON, [CYAN, AMBER, AMBER, VIOLET, (190, 210, 255)],
                density, 10 if detail < 2 else 14, 18 if detail < 2 else 24, dim)
        if detail >= 1 and r.random() < 0.4:   # fio de neon na aresta
            c = r.choice([CYAN, MAGENTA, VIOLET])
            ex = x + (4 if r.random() < .5 else bw - 4)
            g.line((ex, top + 6, ex, HORIZON), fill=c, width=5)
        if detail >= 1 and r.random() < 0.28:  # coroa luminosa
            g.line((x + 6, top + 12, x + bw - 6, top + 12), fill=r.choice([CYAN, MAGENTA]), width=8)
        if detail == 2 and r.random() < 0.5 and bw > 130:  # letreiro vertical
            c = r.choice([CYAN, MAGENTA, AMBER])
            sx, sy = x + bw * .35, top + r.randrange(60, max(61, bh // 2))
            sh = min(r.randrange(220, 380), HORIZON - sy - 40)
            if sh > 120:
                d.rectangle((sx, sy, sx + 62, sy + sh), fill=(10, 6, 24))
                g.rectangle((sx, sy, sx + 62, sy + sh), outline=c, width=5)
                for gy in range(int(sy) + 18, int(sy + sh) - 46, 56):   # glifos abstratos
                    for _ in range(4):
                        ax, ay = sx + r.choice([14, 26, 38]), gy + r.choice([0, 12, 24])
                        if r.random() < .5:
                            g.line((ax, ay, ax + r.choice([10, 22]), ay), fill=c, width=6)
                        else:
                            g.line((ax, ay, ax, ay + r.choice([10, 22])), fill=c, width=6)
        x += bw + r.randrange(-10, 26)


def spire(img, glow):
    d, g = ImageDraw.Draw(img), ImageDraw.Draw(glow)
    cx, top = 1500, 520
    body = (15, 12, 38)
    d.polygon([(cx - 120, HORIZON), (cx - 46, top + 180), (cx - 14, top), (cx + 14, top),
               (cx + 46, top + 180), (cx + 120, HORIZON)], fill=body)
    d.line((cx, top - 220, cx, top), fill=body, width=8)
    g.line((cx, top + 40, cx, HORIZON), fill=CYAN, width=6)
    for y, rx in ((top + 190, 130), (top + 250, 100), (top + 560, 150)):
        g.arc((cx - rx, y - 26, cx + rx, y + 26), 0, 360, fill=CYAN, width=5)
    g.ellipse((cx - 8, top - 230, cx + 8, top - 214), fill=(255, 80, 100))


def traffic(img, glow):
    g = ImageDraw.Draw(glow)
    for x0, y0, x1, y1, c in [(120, 1010, 1080, 930, CYAN), (2860, 880, 3720, 960, MAGENTA),
                              (1760, 1090, 2300, 1060, AMBER), (640, 760, 1060, 740, MAGENTA)]:
        for i in range(60):
            t0, t1 = i / 60, (i + 1) / 60
            col = tuple(int(v * t1 ** 2) for v in c)
            g.line((x0 + (x1 - x0) * t0, y0 + (y1 - y0) * t0, x0 + (x1 - x0) * t1, y0 + (y1 - y0) * t1),
                   fill=col, width=6)
        g.ellipse((x1 - 9, y1 - 7, x1 + 9, y1 + 7), fill=(255, 255, 255))
    # via elevada
    d = ImageDraw.Draw(img)
    d.rectangle((0, 1560, W, 1590), fill=(10, 8, 26))
    for x in range(140, W, 420):
        d.rectangle((x, 1590, x + 30, HORIZON), fill=(10, 8, 26))
    g.line((0, 1560, W, 1560), fill=CYAN, width=4)
    for x in range(0, W, 90):
        if rng.random() < 0.55:
            g.line((x, 1575, x + rng.randrange(20, 60), 1575), fill=rng.choice([AMBER, MAGENTA, (255, 255, 255)]), width=5)


def water(img):
    depth = H - HORIZON
    mirror = img.crop((0, HORIZON - depth * 2, W, HORIZON)).transpose(Image.FLIP_TOP_BOTTOM)
    mirror = mirror.resize((W, depth), Image.BICUBIC).filter(ImageFilter.GaussianBlur(3))
    src = np.asarray(mirror, np.float32)
    out = np.empty_like(src)
    xs = np.arange(W)
    for y in range(depth):
        k = y / depth
        shift = int(np.sin(y * 0.33) * (3 + 26 * k) + np.sin(y * 0.11 + 2) * 14 * k)
        row = src[y, np.clip(xs + shift, 0, W - 1)]
        fade = 0.62 - 0.38 * k
        band = 1.0 if (y // 7) % 3 else 0.72
        out[y] = row * fade * band + np.array((8, 6, 30)) * (1 - fade)
    img.paste(Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)), (0, HORIZON))
    d = ImageDraw.Draw(img)
    d.line((0, HORIZON, W, HORIZON), fill=(120, 90, 190), width=3)
    for _ in range(420):
        y = HORIZON + int(rng.random() ** 1.3 * depth)
        x = rng.randrange(W)
        c = rng.choice([CYAN, MAGENTA, VIOLET])
        d.line((x, y, x + rng.randrange(10, 80), y), fill=tuple(int(v * .5) for v in c), width=2)
    return img


def layer(img, seed, **kw):
    glow = blank()
    skyline(img, glow, seed, **kw)
    img = add_glow(img, glow, 26, 1.5)
    img = add_glow(img, glow, 7)
    return ImageChops.screen(img, glow)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "neon", "wallpaper.png")
    size = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (1920, 1080)

    img = planet(sky())
    img = layer(img, 11, base_color=(78, 40, 108), hmin=300, hmax=820, wmin=90, wmax=200,
                density=0.10, dim=0.55, detail=0)
    img = radial(img, W / 2, HORIZON, W * 0.75, 420, (190, 80, 160), 0.5)
    img = layer(img, 23, base_color=(38, 24, 70), hmin=240, hmax=760, wmin=130, wmax=260,
                density=0.14, dim=0.75, detail=1)
    glow = blank()
    spire(img, glow)
    img = ImageChops.screen(add_glow(img, glow, 22, 1.6), glow)
    img = radial(img, W / 2, HORIZON + 40, W * 0.7, 300, (130, 60, 170), 0.45)
    img = layer(img, 41, base_color=(13, 10, 34), hmin=120, hmax=500, wmin=150, wmax=330,
                density=0.09, dim=0.85, detail=2)
    glow = blank()
    traffic(img, glow)
    img = ImageChops.screen(add_glow(img, glow, 16, 1.6), glow)
    img = water(img)

    # vinheta
    y, x = np.ogrid[0:H, 0:W]
    v = 1 - 0.38 * np.clip(((x - W / 2) / (W / 1.5)) ** 2 + ((y - H / 2) / (H / 1.35)) ** 2 - 0.25, 0, 1)
    img = Image.fromarray((np.asarray(img, np.float32) * v[..., None]).astype(np.uint8))

    # preenche o tamanho pedido sem distorcer
    scale = max(size[0] / W, size[1] / H)
    img = img.resize((round(W * scale), round(H * scale)), Image.LANCZOS)
    left, top = (img.width - size[0]) // 2, (img.height - size[1]) // 2
    img.crop((left, top, left + size[0], top + size[1])).save(out, optimize=True)
    print(out, size)


if __name__ == "__main__":
    main()
