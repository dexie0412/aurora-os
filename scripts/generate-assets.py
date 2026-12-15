#!/usr/bin/env python3
"""
Generate every raster asset for Aurora OS from scratch.

All artwork is original and released under CC0 1.0:
  * "Aurora Bloom" wallpapers (light and dark): soft translucent petals fanned
    around a focal point, built with numpy and Pillow.
  * Derived images: GRUB background, menu highlight, Plymouth logo, SDDM
    background, Calamares images, icon PNGs, the live ISO boot splash.

Requirements: python3, python3-numpy, python3-pil, librsvg2-bin (rsvg-convert).
Usage:  scripts/generate-assets.py            (writes into the project tree)
The generated files are already committed, so you only need to run this if you
change the artwork. The output is deterministic (fixed random seed).
"""
import math
import os
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "src")
INC = os.path.join(ROOT, "config", "includes.chroot")
OUT_ASSETS = os.path.join(ROOT, "assets", "generated")

LOGO_SVG = os.path.join(SRC, "aurora-logo.svg")
START_SVG = os.path.join(SRC, "aurora-start.svg")


def p(*parts):
    path = os.path.join(*parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    return path


def svg_to_png(svg, out, width):
    subprocess.run(["rsvg-convert", "-w", str(width), svg, "-o", p(out)], check=True)


def lerp(a, b, t):
    return a + (b - a) * t


def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255.0


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def bloom(width, height, dark, seed=7):
    """Render one bloom wallpaper. Petals are computed at half size and
    upscaled; they are soft shapes, so no detail is lost."""
    rng = np.random.default_rng(seed)
    w, h = width // 2, height // 2
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    xn = xx / w
    yn = yy / h

    if dark:
        top, bottom = hex_rgb("#0a0f2c"), hex_rgb("#141a45")
    else:
        top, bottom = hex_rgb("#dfe9ff"), hex_rgb("#f6f0ff")
    img = top[None, None, :] * (1 - yn[..., None]) + bottom[None, None, :] * yn[..., None]

    # focal point slightly right of centre, like a flower seen at an angle
    cx, cy = 0.56 * w, 0.62 * h
    palette = ["#2ee6b8", "#3d8bff", "#5b6cff", "#8f5cff", "#c86bff", "#ff6fb5"]
    n_petals = 11
    for i in range(n_petals):
        ang = math.radians(lerp(-150, -30, i / (n_petals - 1)) + rng.uniform(-6, 6))
        length = h * rng.uniform(0.48, 0.68)
        width_p = length * rng.uniform(0.20, 0.28)
        # rotate coordinates into the petal frame
        dx, dy = xx - cx, yy - cy
        u = dx * math.cos(ang) + dy * math.sin(ang)          # along petal
        v = -dx * math.sin(ang) + dy * math.cos(ang)         # across petal
        t = u / length                                       # 0 at base, 1 at tip
        half = width_p * np.clip(np.sin(np.clip(t, 0, 1) * math.pi), 0, 1) ** 0.8 + 1e-3
        inside = 1.0 - smoothstep(0.86, 1.0, np.abs(v) / half)
        inside *= smoothstep(-0.02, 0.05, t) * (1 - smoothstep(0.92, 1.0, t))
        c0 = hex_rgb(palette[i % len(palette)])
        c1 = hex_rgb(palette[(i + 2) % len(palette)])
        tt = np.clip(t, 0, 1)[..., None]
        col = c0 * (1 - tt) + c1 * tt
        # sheen: brighter edge on one side gives a folded-glass look
        sheen = 0.25 * smoothstep(0.2, 1.0, v / half) * inside
        alpha = (0.55 if dark else 0.45) * inside
        a = alpha[..., None]
        img = img * (1 - a) + col * a + sheen[..., None] * (0.6 if dark else 0.35)

    img = np.clip(img, 0, 1)
    small = Image.fromarray((img * 255).astype(np.uint8), "RGB")
    # glow: a wide blur at quarter size, screened back on top
    q = small.resize((w // 2, h // 2), Image.BILINEAR).filter(ImageFilter.GaussianBlur(40))
    glow = np.asarray(q.resize((w, h), Image.BILINEAR), dtype=np.float32) / 255.0
    base = np.asarray(small, dtype=np.float32) / 255.0
    k = 0.35 if dark else 0.2
    out = 1 - (1 - base) * (1 - glow * k)
    # faint vignette for depth
    r = np.sqrt((xn - 0.5) ** 2 + (yn - 0.5) ** 2)
    vig = 1 - (0.35 if dark else 0.08) * smoothstep(0.35, 0.85, r)
    out = np.clip(out * vig[..., None], 0, 1)
    full = Image.fromarray((out * 255).astype(np.uint8), "RGB").resize((width, height), Image.LANCZOS)
    # a whisper of grain hides banding on 8-bit displays
    noise = rng.normal(0, 1.2, (height, width, 1)).astype(np.float32)
    arr = np.clip(np.asarray(full, dtype=np.float32) + noise, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


def rounded_rect(size, radius, fill):
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=fill)
    return im


def grub_select_slices(dst):
    """9-slice pixmaps for the GRUB menu highlight (rounded, translucent)."""
    r = 10
    tile = rounded_rect((3 * r, 3 * r), r, (61, 139, 255, 150))
    boxes = {
        "nw": (0, 0, r, r), "n": (r, 0, 2 * r, r), "ne": (2 * r, 0, 3 * r, r),
        "w": (0, r, r, 2 * r), "c": (r, r, 2 * r, 2 * r), "e": (2 * r, r, 3 * r, 2 * r),
        "sw": (0, 2 * r, r, 3 * r), "s": (r, 2 * r, 2 * r, 3 * r), "se": (2 * r, 2 * r, 3 * r, 3 * r),
    }
    for name, box in boxes.items():
        tile.crop(box).save(p(dst, f"select_{name}.png"))


def main():
    if not shutil.which("rsvg-convert"):
        sys.exit("rsvg-convert not found (apt install librsvg2-bin)")

    wp = os.path.join(INC, "usr/share/wallpapers/Aurora")
    print("Rendering wallpapers (takes under a minute)...")
    light4k = bloom(3840, 2160, dark=False)
    dark4k = bloom(3840, 2160, dark=True)
    for im, sub in ((light4k, "images"), (dark4k, "images_dark")):
        im.save(p(wp, "contents", sub, "3840x2160.png"))
        im.resize((1920, 1080), Image.LANCZOS).save(p(wp, "contents", sub, "1920x1080.png"))
    light4k.resize((640, 360), Image.LANCZOS).save(p(wp, "contents", "screenshot.png"))
    dark1080 = dark4k.resize((1920, 1080), Image.LANCZOS)

    # Logos and icons
    icons = os.path.join(INC, "usr/share/icons/hicolor")
    for size in (16, 22, 24, 32, 48, 64, 128, 256):
        svg_to_png(LOGO_SVG, os.path.join(icons, f"{size}x{size}/apps/aurora-logo.png"), size)
    shutil.copy(LOGO_SVG, p(icons, "scalable/apps/aurora-logo.svg"))
    shutil.copy(START_SVG, p(icons, "scalable/apps/aurora-start.svg"))
    shutil.copy(LOGO_SVG, p(icons, "scalable/apps/aurora-install.svg"))
    shutil.copy(LOGO_SVG, p(INC, "usr/share/pixmaps/aurora-logo.svg"))
    svg_to_png(LOGO_SVG, os.path.join(INC, "usr/share/pixmaps/aurora-logo.png"), 256)

    # Plymouth
    ply = os.path.join(INC, "usr/share/plymouth/themes/aurora")
    svg_to_png(LOGO_SVG, os.path.join(ply, "logo.png"), 160)
    dot = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    ImageDraw.Draw(dot).ellipse([0, 0, 11, 11], fill=(232, 240, 255, 255))
    dot.save(p(ply, "dot.png"))
    dark1080.filter(ImageFilter.GaussianBlur(6)).save(p(ply, "background.png"))

    # GRUB (installed system)
    grub = os.path.join(INC, "usr/share/grub/themes/aurora")
    bg = dark1080.filter(ImageFilter.GaussianBlur(8))
    bg = Image.blend(bg, Image.new("RGB", bg.size, (8, 12, 36)), 0.35)
    bg.save(p(grub, "background.png"))
    svg_to_png(LOGO_SVG, os.path.join(grub, "logo.png"), 128)
    grub_select_slices(grub)

    # SDDM background (the theme itself is derived from Breeze in a hook)
    sddm = os.path.join(INC, "usr/share/sddm/themes/aurora-assets")
    dark1080.save(p(sddm, "background.png"))
    svg_to_png(LOGO_SVG, os.path.join(sddm, "logo.png"), 128)

    # Calamares branding
    cal = os.path.join(INC, "usr/share/aurora/calamares/branding/aurora")
    svg_to_png(LOGO_SVG, os.path.join(cal, "logo.png"), 256)
    svg_to_png(LOGO_SVG, os.path.join(cal, "icon.png"), 64)
    welcome = dark4k.resize((800, 450), Image.LANCZOS).convert("RGBA")
    logo = Image.open(os.path.join(cal, "logo.png")).resize((180, 180), Image.LANCZOS)
    welcome.alpha_composite(logo, ((800 - 180) // 2, (450 - 180) // 2))
    welcome.save(p(cal, "welcome.png"))
    for i, (im, name) in enumerate(((dark4k, "slide1"), (light4k, "slide2"), (dark4k, "slide3"))):
        im.resize((800, 440), Image.LANCZOS).save(p(cal, f"{name}.png"))

    # Live ISO bootloader splash (used by scripts/brand-live-bootloaders.sh)
    live = os.path.join(OUT_ASSETS, "live-boot")
    splash = bg.copy().convert("RGBA")
    lg = Image.open(os.path.join(grub, "logo.png"))
    splash.alpha_composite(lg, ((1920 - 128) // 2, 300))
    splash.convert("RGB").save(p(live, "splash-1920x1080.png"))
    splash.convert("RGB").resize((640, 480), Image.LANCZOS).save(p(live, "splash-640x480.png"))
    splash.convert("RGB").resize((800, 600), Image.LANCZOS).save(p(live, "splash-800x600.png"))

    # Look-and-feel previews
    for lnf, im in (("org.aurora.desktop", light4k), ("org.aurora.desktop.dark", dark4k)):
        prev = os.path.join(INC, f"usr/share/plasma/look-and-feel/{lnf}/contents/previews")
        im.resize((1280, 720), Image.LANCZOS).save(p(prev, "fullscreenpreview.jpg"), quality=88)
        im.resize((320, 180), Image.LANCZOS).save(p(prev, "preview.png"))

    # README screenshots-of-art
    light4k.resize((960, 540), Image.LANCZOS).save(p(OUT_ASSETS, "wallpaper-light-preview.jpg"), quality=85)
    dark4k.resize((960, 540), Image.LANCZOS).save(p(OUT_ASSETS, "wallpaper-dark-preview.jpg"), quality=85)
    print("Assets written.")


if __name__ == "__main__":
    main()
