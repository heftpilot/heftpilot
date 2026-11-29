"""Draws the Heftpilot app icon as a laughing face ":-D": a cloud and a
paper plane are the eyes, a dashed flight trail the nose, the open exercise
book the grinning mouth.

  python tool/make_icon.py   ->  assets/icon/icon.png (1024x1024, no alpha)
                                 assets/icon/foreground.png (Android adaptive)
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

S = 4  # supersampling
N = 1024 * S
OUT = Path(__file__).resolve().parent.parent / "assets" / "icon"

SKY_TOP, SKY_BOTTOM = (37, 99, 235), (96, 165, 250)
PAGE, PAGE_SHADE = (255, 251, 240), (236, 228, 208)
LINE = (147, 197, 253)
INK = (30, 58, 138)
COVER = (22, 163, 74)          # green exercise-book cover, stands out from the sky
STAPLE, STAPLE_LIGHT = (148, 163, 184), (226, 232, 240)
PLANE, PLANE_SHADE, PLANE_FOLD = (251, 146, 60), (234, 88, 12), (254, 215, 170)
TRAIL = (255, 255, 255)


def p(x, y):
    return (x * S, y * S)


MOUTH_L, MOUTH_R = 170, 854
MOUTH_TOP = 590       # straight upper edge of the open book (the ":-D" line)
MOUTH_DEPTH = 200     # how far the grin curves down in the middle


def grin_bottom(x, extra=0):
    """Lower edge of the book: a smile arc (deepest at the spine)."""
    u = (x - MOUTH_L) / (MOUTH_R - MOUTH_L)
    # exponent < 1 makes a rounder, wider grin (more "D" than "V")
    return MOUTH_TOP + 60 + (MOUTH_DEPTH + extra) * math.sin(math.pi * u) ** 0.55


def page(x0, x1, top_outer, top_inner):
    """Polygon of one page: slightly tilted top edge, curved bottom edge."""
    pts = [p(x0, top_outer if x0 < 512 else top_inner),
           p(x1, top_inner if x0 < 512 else top_outer)]
    for i in range(41):
        x = x1 + (x0 - x1) * i / 40
        pts.append(p(x, grin_bottom(x)))
    return pts


def bend(x, left):
    """Lines rise towards the spine: lower at the outer edge, curving up
    into the fold (negative = higher on the page)."""
    u = (x - MOUTH_L) / (512 - MOUTH_L) if left else (MOUTH_R - x) / (MOUTH_R - 512)
    u = min(max(u, 0.0), 1.0)
    return 8 * (1 - u) - 24 * u ** 2.5


def scribble(d, xa, xb, y, left):
    """Handwriting hint: joined cursive loops ("ellelle") sitting on the line."""
    pts, t = [], 0.0
    while True:
        x = xa + 4.2 * t + 6.5 * math.sin(t)          # b > a: loops at the top
        if x > xb:
            break
        h = 7 + 3 * math.sin(t * 0.45 + xa)           # letters of varying height
        yy = y + bend(x, left) - 4 - h * (1 - math.cos(t))
        pts.append(p(x, yy))
        t += 0.04
    if len(pts) > 2:
        d.line(pts, fill=INK, width=4 * S, joint="curve")


def draw_book(d):
    # cover: a slightly larger grin behind the pages
    cover = [p(MOUTH_L, MOUTH_TOP + 40), p(512, MOUTH_TOP), p(MOUTH_R, MOUTH_TOP + 40)]
    for i in range(61):
        x = MOUTH_R - (MOUTH_R - MOUTH_L) * i / 60
        cover.append(p(x, grin_bottom(x, extra=34) + 10))
    d.polygon(cover, fill=COVER)
    # pages, tilted towards the spine like an open book
    # pages rise towards the spine, like the ruled lines on them
    d.polygon(page(MOUTH_L, 505, MOUTH_TOP + 10, MOUTH_TOP - 22), fill=PAGE)
    d.polygon(page(519, MOUTH_R, MOUTH_TOP + 10, MOUTH_TOP - 22), fill=PAGE)
    d.polygon([p(490, MOUTH_TOP - 20), p(505, MOUTH_TOP - 22),
               p(505, grin_bottom(505)), p(490, grin_bottom(490))], fill=PAGE_SHADE)
    d.polygon([p(519, MOUTH_TOP - 22), p(534, MOUTH_TOP - 20),
               p(534, grin_bottom(534)), p(519, grin_bottom(519))], fill=PAGE_SHADE)
    # ruled lines that bend down into the fold, like a real open book;
    # some carry a hint of handwriting
    writing = {(0, True): [(0.06, 0.38), (0.45, 0.82)],
               (1, True): [(0.10, 0.55), (0.62, 0.86)],
               (2, True): [(0.18, 0.70)],
               (0, False): [(0.08, 0.30), (0.37, 0.74)],
               (1, False): [(0.12, 0.58)]}
    row, y = 0, MOUTH_TOP + 55
    while y < grin_bottom(512) - 40:
        for x0, x1, left in ((MOUTH_L + 25, 488, True), (536, MOUTH_R - 25, False)):
            xs = [x for x in range(int(x0), int(x1) + 1, 2)
                  if grin_bottom(x) - 22 > y + bend(x, left)]
            if len(xs) > 10:
                d.line([p(x, y + bend(x, left)) for x in xs],
                       fill=LINE, width=7 * S, joint="curve")
                for a, b in writing.get((row, left), []):
                    xa = xs[0] + (xs[-1] - xs[0]) * a
                    xb = xs[0] + (xs[-1] - xs[0]) * b
                    scribble(d, xa, xb, y, left)
        row += 1
        y += 46
    # two staples in the fold – the detail that says "Schulheft"
    for sy in (MOUTH_TOP + 70, MOUTH_TOP + 175):
        d.rounded_rectangle([*p(506, sy), *p(518, sy + 52)], radius=5 * S, fill=STAPLE)
        d.rounded_rectangle([*p(509, sy + 6), *p(512, sy + 46)], radius=2 * S,
                            fill=STAPLE_LIGHT)


def bezier(p0, p1, p2, p3, n=400):
    pts = []
    for i in range(n + 1):
        t = i / n
        a, b, c, e = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t ** 2, t ** 3
        pts.append((a * p0[0] + b * p1[0] + c * p2[0] + e * p3[0],
                    a * p0[1] + b * p1[1] + c * p2[1] + e * p3[1]))
    return pts


def draw_trail(d):
    """The nose: the plane's dashed flight path. It starts at the dot above
    the mouth, swings up like the bridge of a nose and curves into the tail
    of the plane, which then heads for the cloud."""
    # swings out under the plane and comes back into its tail from behind
    start, tail = (505, 500), (812, 322)
    path = bezier(start, (540, 360), (960, 520), tail)
    # dashes of equal length along the curve
    dash, gap, run, on, seg = 30, 20, 0.0, True, [path[0]]
    for a, b in zip(path, path[1:]):
        run += math.dist(a, b)
        seg.append(b)
        if run >= (dash if on else gap):
            if on and a != path[0]:
                # a wide polyline frays on curves; stamp round dots instead
                for q in seg:
                    r = 7.5
                    d.ellipse([*p(q[0] - r, q[1] - r), *p(q[0] + r, q[1] + r)],
                              fill=TRAIL)
            on, run, seg = not on, 0.0, [b]
    r = 17
    d.ellipse([*p(start[0] - r, start[1] - r), *p(start[0] + r, start[1] + r)],
              fill=TRAIL)


def draw_cloud(d):
    """Left eye."""
    for cx, cy, rx, ry in ((255, 300, 80, 55), (320, 270, 95, 75),
                           (390, 305, 75, 52), (320, 320, 110, 45)):
        d.ellipse([*p(cx - rx, cy - ry), *p(cx + rx, cy + ry)], fill=(255, 255, 255))


def draw_plane(d):
    """Right eye, flying towards the cloud (tip points up to the left)."""
    tip = (600, 200)
    tail_top = (850, 265)
    tail_bottom = (760, 400)
    body = (770, 315)
    keel = (720, 355)
    d.polygon([p(*tip), p(*tail_top), p(*body)], fill=PLANE)
    d.polygon([p(*tip), p(*body), p(*tail_bottom)], fill=PLANE_SHADE)
    d.polygon([p(*tip), p(*body), p(*keel)], fill=PLANE_FOLD)


def render(background=True):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if background:
        for y in range(N):
            t = y / N
            c = tuple(int(SKY_TOP[i] + (SKY_BOTTOM[i] - SKY_TOP[i]) * t) for i in range(3))
            d.line([(0, y), (N, y)], fill=c)
    draw_cloud(d)
    draw_plane(d)
    draw_trail(d)
    draw_book(d)
    return img.resize((1024, 1024), Image.LANCZOS)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    icon = render().convert("RGB")  # App Store icons must not have alpha
    icon.save(OUT / "icon.png")
    # Android adaptive foreground: same drawing, shrunk into the safe zone
    fg = render(background=False)
    canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    small = fg.resize((680, 680), Image.LANCZOS)
    canvas.paste(small, (172, 172), small)
    canvas.save(OUT / "foreground.png")
    print("ok", OUT)
