"""Generates the Gym Tracker app icon assets (dumbbell on a blue gradient).

Outputs 1024x1024 PNGs into assets/icon/:
  - background.png : blue gradient (adaptive icon background)
  - foreground.png : white dumbbell, transparent, inside the adaptive safe zone
  - icon.png       : composite (legacy launcher icon + web favicon)
"""
import os
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "icon")
os.makedirs(OUT, exist_ok=True)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def make_background():
    # Diagonal-ish blue gradient (top-left bright -> bottom-right deep indigo).
    top = (94, 143, 255)   # #5E8FFF
    bot = (39, 62, 178)    # #273EB2
    bg = Image.new("RGB", (SIZE, SIZE))
    px = bg.load()
    for y in range(SIZE):
        for x in range(SIZE):
            t = (x + y) / (2 * (SIZE - 1))
            px[x, y] = lerp(top, bot, t)
    # Soft radial highlight near the top-left for a bit of depth.
    glow = Image.new("L", (SIZE, SIZE), 0)
    gd = ImageDraw.Draw(glow)
    gd.ellipse([-260, -320, 620, 560], fill=90)
    glow = glow.filter(ImageFilter.GaussianBlur(160))
    white = Image.new("RGB", (SIZE, SIZE), (255, 255, 255))
    bg = Image.composite(white, bg, glow.point(lambda v: int(v * 0.35)))
    return bg


def dumbbell(draw, fill):
    r = 999  # helper unused
    # cap | plate | bar | plate | cap  — symmetric about x=512, within safe zone.
    draw.rounded_rectangle([330, 480, 694, 544], radius=30, fill=fill)   # bar
    draw.rounded_rectangle([268, 392, 360, 632], radius=42, fill=fill)   # L plate
    draw.rounded_rectangle([664, 392, 756, 632], radius=42, fill=fill)   # R plate
    draw.rounded_rectangle([212, 446, 272, 578], radius=30, fill=fill)   # L cap
    draw.rounded_rectangle([752, 446, 812, 578], radius=30, fill=fill)   # R cap


def make_foreground():
    fg = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(fg)
    dumbbell(d, (255, 255, 255, 255))
    return fg


def make_icon(bg, fg):
    # Rounded-square background + subtle dumbbell shadow + dumbbell.
    comp = bg.convert("RGBA")
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    dumbbell(sd, (10, 20, 60, 130))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    shadow = shadow.transform(
        (SIZE, SIZE), Image.AFFINE, (1, 0, 0, 0, 1, 16))  # nudge down
    comp.alpha_composite(shadow)
    comp.alpha_composite(fg)
    return comp.convert("RGB")


bg = make_background()
fg = make_foreground()
icon = make_icon(bg, fg)

bg.save(os.path.join(OUT, "background.png"))
fg.save(os.path.join(OUT, "foreground.png"))
icon.save(os.path.join(OUT, "icon.png"))
print("wrote background.png, foreground.png, icon.png to", os.path.abspath(OUT))
