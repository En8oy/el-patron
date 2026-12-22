#!/usr/bin/env python3
"""Writes the logo, the mascot and the icons of El Patrón.

    python3 docs/brand/make_brand.py

It needs rsvg-convert, ImageMagick and the Python package fonttools. The shapes
are the same as in app/lib/components/boss_face.dart: change both together.
"""
import math
import re
import shutil
import subprocess
from collections import Counter
from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

HERE = Path(__file__).parent
APP = HERE.parent.parent / "app"
CX, CY, RING = 128, 150, 94

# --- Shapes ---------------------------------------------------------------

def num(v):
    return ("%.2f" % v).rstrip("0").rstrip(".")

def pt(p):
    return num(p[0]) + " " + num(p[1])

def poly(*points):
    return "M" + "L".join(map(pt, points)) + "Z"

def circle(x, y, r):
    r_ = num(r)
    return (f"M{num(x - r)} {num(y)}A{r_} {r_} 0 1 1 {num(x + r)} {num(y)}"
            f"A{r_} {r_} 0 1 1 {num(x - r)} {num(y)}Z")

def turned(angle, x=CX, y=CY):
    a = math.radians(angle)
    c, s = math.cos(a), math.sin(a)
    return lambda along, up: (x + along * c - up * s, y - along * s - up * c)

def below(r, up, angle, x=CX, y=CY):
    """The part of a circle that is below a line."""
    at = turned(angle, x, y)
    if up >= r:
        return circle(x, y, r)
    k = math.sqrt(r * r - up * up)
    return (f"M{pt(at(-k, up))}L{pt(at(k, up))}"
            f"A{num(r)} {num(r)} 0 {int(up > 0)} 1 {pt(at(-k, up))}Z")

# angle, cut, lid, eye, pupil, gaze, glint, brow, thickness, half, slide, monocle
FACES = {
    "watching": (20, 60, 14, 55, 27, None, 0, 74, 36, 88, 18, 80),
    "suspicious": (14, 94, 80, 58, 25, (-20, 6), 0, 102, 30, 68, 8, 80),
    "angry": (30, 48, -2, 57, 22, None, 0, 58, 44, 94, 8, 6),
    "furious": (36, 34, -14, 60, 15, None, 0, 42, 54, 98, 0, -8),
    "proud": (12, 94, 80, 60, 41, (0, -4), 13, 102, 30, 68, 8, 80),
    "asleep": (0, 94, None, 56, 0, None, 0, 106, 24, 62, 0, 80),
}
POSES = {"hips": "watching", "fist": "angry", "hat": "proud"}

def parts(name, x=CX, y=CY, k=1.0, grow=0):
    angle, cut, lid, eye, pupil, gaze, glint, brow, thick, half, slide, mono = FACES[name]
    at = turned(angle, x, y)
    s = lambda v: v * k
    out = dict(head=below(s(RING), s(cut), angle, x, y), glint="", pupil="")
    if lid is None:
        out["eye"] = poly((x - 55, y + 10), (x + 55, y + 10), (x + 51.5, y + 22), (x - 51.5, y + 22))
    else:
        out["eye"] = below(s(eye), s(lid), angle, x, y)
        p = s(pupil + grow)
        if gaze:
            out["pupil"] = circle(x + gaze[0], y + gaze[1], p)
        else:
            out["pupil"] = (f"M{pt(at(-p, s(lid)))}A{num(p)} {num(p)} 0 0 0 "
                            f"{pt(at(p, s(lid)))}Z")
    if glint:
        out["glint"] = circle(x + gaze[0] + 15, y + gaze[1] - 16, glint)
    out["brow"] = poly(at(s(slide - half), s(brow)), at(s(slide - half), s(brow + thick)),
                       at(s(slide + half), s(brow + thick)), at(s(slide + half), s(brow)))
    h = 1.25 if thick > 40 else 1
    out["fine"] = (f"M{pt(at(s(-88), s(brow - 4)))}C{pt(at(s(-40), s(brow + 14 * h)))} "
                   f"{pt(at(s(30), s(brow + 26 * h)))} {pt(at(s(112), s(brow + 22 * h)))}"
                   f"C{pt(at(s(80), s(brow + 10)))} {pt(at(s(40), s(brow + 2)))} "
                   f"{pt(at(s(-88), s(brow - 4)))}Z")
    out["monocle"] = below(s(70), s(mono), angle, x, y)
    out["chain"] = (f"M{pt((x + s(62), y + s(34)))}C{pt((x + s(72), y + s(54)))} "
                    f"{pt((x + s(62), y + s(72)))} {pt((x + s(40), y + s(82)))}")
    return out

SNORE = ("M206 60H232V67L217 84H232V92H205V85L220 68H206Z"
         "M234 22H254V28L243 41H254V48H233V42L244 29H234Z")
SHOES = "M54 318A26 26 0 0 1 80 292H104V318ZM152 292H176A26 26 0 0 1 202 318H152Z"
FINE_SHOES = "M100 318H44C60 312 80 306 90 296H100ZM156 318H212C196 312 176 306 166 296H156Z"
LEGS = "M96 238V304M160 238V304M42 176C2 180 -10 214 46 214"
ARMS = {
    "hips": "M214 176C254 180 266 214 210 214",
    "fist": "M216 178C262 182 272 150 266 112",
    "hat": "M216 178C276 168 276 70 220 32",
}
HANDS = {"fist": (245, 74), "hat": (196, 6)}

def hand(pose):
    if pose not in HANDS:
        return ""
    x, y = HANDS[pose]
    a = "A14 14 0 0 1"
    return (f"M{x + 14} {y}H{x + 28}{a} {x + 42} {y + 14}V{y + 26}{a} {x + 28} {y + 40}"
            f"H{x + 14}{a} {x} {y + 26}V{y + 14}{a} {x + 14} {y}Z")

# --- The four drawings ----------------------------------------------------

def fill(d, color, more=""):
    return f'<path fill="{color}"{more} d="{d}"/>' if d else ""

def line(d, color, width):
    return (f'<path fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" '
            f'stroke-linejoin="round" d="{d}"/>') if d else ""

def seamless(d, color):
    return fill(d, color, f' stroke="{color}" stroke-width="1.5"')

def flat(name, c, pose=None, p=None, z=True):
    p = p or parts(name)
    o = ""
    if pose:
        o += line(LEGS + ARMS[pose], c["body"], 15) + fill(SHOES + hand(pose), c["body"])
    o += fill(p["head"], c["body"]) + fill(p["eye"], c["eye"])
    o += (seamless if c["pupil"] == c["body"] else fill)(p["pupil"], c["pupil"])
    o += fill(p["glint"], c["eye"]) + fill(p["brow"], c["brow"])
    return o + (fill(SNORE, c["body"]) if name == "asleep" and z else "")

GLOW = ('<defs><filter id="glow" x="-30%" y="-30%" width="160%" height="160%">'
        '<feGaussianBlur stdDeviation="7" result="b"/><feMerge><feMergeNode in="b"/>'
        '<feMergeNode in="SourceGraphic"/></feMerge></filter></defs>')

def lit(inner, c):
    return f'{GLOW}<g filter="url(#glow)">{inner}</g>' if c["glows"] else inner

def tubes(name, c, pose=None, p=None, light=True):
    p = p or parts(name)
    o = ""
    if pose:
        legs = "M96 247V292M160 247V292M34 177C2 180 -10 214 41 212"
        arm = {"hips": "M222 177C254 180 266 214 215 212", "fist": "M222 177C262 180 270 150 266 116",
               "hat": "M222 175C270 160 274 80 230 44"}[pose]
        o += line(legs + arm, c["body"], 7) + line(SHOES + hand(pose), c["body"], 7)
    o += line(p["head"], c["body"], 7) + line(p["eye"], c["eye"], 7)
    o += fill(p["pupil"], c["pupil"]) + fill(p["glint"], c["eye"])
    o += fill(p["brow"], c["brow"], ' fill-opacity=".2"') + line(p["brow"], c["brow"], 7)
    if name == "asleep":
        o += fill(SNORE, c["brow"])
    return lit(o, c) if light else o

def fine(name, c, pose=None, p=None):
    fresh = p is None
    p = p or parts(name)
    o = ""
    if pose == "fist":
        o += line("M296 26L238 176", c["cane"], 6) + fill(circle(298, 20, 11), c["cane"])
    if pose:
        o += line(LEGS + ARMS[pose], c["body"], 8) + fill(FINE_SHOES, c["body"])
        o += fill({"hips": "", "fist": circle(267, 100, 17), "hat": circle(217, 28, 15)}[pose], c["body"])
    o += fill(p["head"], c["body"]) + fill(p["eye"], c["eye"])
    o += (seamless if c["pupil"] == c["body"] else fill)(p["pupil"], c["pupil"])
    o += fill(p["glint"], c["eye"]) + line(p["monocle"], c["metal"], 6 if fresh else 5)
    o += line(p["chain"], c["metal"], 4) + fill(p["fine"], c["brow"])
    return o + (fill(SNORE, c["body"]) if name == "asleep" else "")

def cells(inner, x, y, w, h, c):
    doc = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x} {y} {w} {h}" width="{w}" '
           f'height="{h}" shape-rendering="crispEdges">{inner}</svg>')
    png = subprocess.run(["rsvg-convert"], input=doc.encode(), capture_output=True, check=True).stdout
    raw = subprocess.run(["magick", "png:-", "-depth", "8", "rgba:-"], input=png,
                         capture_output=True, check=True).stdout
    out = {}
    for j in range(h // c):
        for i in range(w // c):
            seen = Counter()
            for yy in range(1, c, 2):
                for xx in range(1, c, 2):
                    q = ((j * c + yy) * w + i * c + xx) * 4
                    seen[raw[q:q + 3].hex() if raw[q + 3] > 127 else None] += 1
            color = seen.most_common(1)[0][0]
            if color:
                out[i, j] = color
    return out

def squares(inner, brow, x, y, w, h, c=8, extra=()):
    """The drawing in squares, with an empty one between the brow and the ring."""
    grid = cells(inner, x, y, w, h, c)
    top = cells(brow, x, y, w, h, c)
    for i, j in top:
        for di in (-1, 0, 1):
            for dj in (0, 1):
                grid.pop((i + di, j + dj), None)
    grid.update(top)
    grid.update(dict(extra))
    runs = {}
    for (i, j), color in sorted(grid.items(), key=lambda e: (e[0][1], e[0][0])):
        rows = runs.setdefault(color, [])
        if rows and rows[-1][1] == j and rows[-1][0] + rows[-1][2] == i:
            rows[-1][2] += 1
        else:
            rows.append([i, j, 1])
    return "".join(
        f'<path shape-rendering="crispEdges" fill="#{color}" d="'
        + "".join(f"M{x + i * c} {y + j * c}h{n * c}v{c}h-{n * c}z" for i, j, n in rows) + '"/>'
        for color, rows in runs.items())

def pixels(name, c, pose=None):
    p = parts(name, grow=3)
    p["glint"] = "M138 116H154V132H138Z" if p["glint"] else ""
    cut = FACES[name][1] < RING
    brow = f'<g transform="translate({-3 if cut else 0} {-4 if cut else 0})">{fill(p["brow"], c["brow"])}</g>'
    p["brow"] = ""
    z = []
    if name == "asleep":
        for left, top in ((28, 3), (32, 0)):
            for i, j in ((0, 0), (1, 0), (2, 0), (1, 1), (0, 2), (1, 2), (2, 2)):
                z.append(((left + i, top + j), c["body"].lstrip("#").lower()))
    return squares(flat(name, c, pose, p, z=False), brow, -22, -12, 336, 336, extra=z)

DRAW = {"comic": flat, "pixel": pixels, "neon": tubes, "elegant": fine}

def palette(ground, body, eye, pupil, brow=None, metal=None, cane=None, glows=False):
    metal = metal or body
    return dict(ground=ground, body=body, eye=eye, pupil=pupil, brow=brow or body,
                metal=metal, cane=cane or metal, glows=glows)

# The original colors of each style, from app/lib/theme/palette.dart.
COLORS = {
    ("comic", "light"): palette("#FFFFFF", "#1B1208", "#FFFFFF", "#1B1208"),
    ("comic", "dark"): palette("#1B1208", "#FFC31F", "#FFFFFF", "#1B1208"),
    ("pixel", "light"): palette("#EDF3FB", "#1C2150", "#FFFFFF", "#1C2150"),
    ("pixel", "dark"): palette("#14173A", "#FFD23F", "#FFFFFF", "#14173A"),
    ("neon", "light"): palette("#F8F5FF", "#5B21C9", "#1E1440", "#C4147A", "#C4147A"),
    ("neon", "dark"): palette("#0B0818", "#FF7CC0", "#F1ECFF", "#3DE8EC", "#3DE8EC", glows=True),
    ("elegant", "light"): palette("#F8FAF8", "#13251E", "#FFFFFF", "#13251E", metal="#C9A95C"),
    ("elegant", "dark"): palette("#0C1512", "#E3C988", "#FFFFFF", "#0C1512", metal="#0C1512", cane="#E3C988"),
}

# --- The name -------------------------------------------------------------

def moved(d, k, dx, dy):
    out = []
    for c, a in re.findall(r"([MLHVAZ])([^MLHVAZ]*)", d):
        n = [float(v) for v in re.findall(r"-?[\d.]+", a)]
        if c in "ML":
            n = [v * k + (dy if i % 2 else dx) for i, v in enumerate(n)]
        elif c == "H":
            n = [n[0] * k + dx]
        elif c == "V":
            n = [n[0] * k + dy]
        elif c == "A":
            n = [n[0] * k, n[1] * k, *n[2:5], n[5] * k + dx, n[6] * k + dy]
        out.append(c + " ".join(map(num, n)))
    return "".join(out)

# Drawn for the logo: 160 high, with stems of 42.
LETTERS = {
    "E": (104, "M0 0H104V35H42V62H96V96H42V125H104V160H0Z"),
    "L": (98, "M0 0H42V124H98V160H0Z"),
    "T": (130, "M0 0H130V36H86V160H44V36H0Z"),
    "A": (172, "M58 0H114L172 160H126L114.4 128H57.6L46 160H0ZM69.2 96H102.8L86 49.7Z"),
    "N": (134, "M0 0H46L92 80V0H134V160H88L42 80V160H0Z"),
    "P": (120, "M0 0H68A52 52 0 0 1 68 104H42V160H0ZM42 34V70H64A18 18 0 0 0 64 34Z"),
    "R": (124, "M0 0H68A52 52 0 0 1 85.8 100.9L119.9 160H74.3L42 104V160H0ZM42 34V70H64A18 18 0 0 0 64 34Z"),
}

def name_letters():
    x, d = 16.0, ""
    for c, gap in zip("PATR", (-14, -26, 10, 18)):
        d += moved(LETTERS[c][1], 1, x, 140)
        x += LETTERS[c][0] + gap
    face = x + 86
    x += 172 + 14
    d += moved(LETTERS["N"][1], 1, x, 140)
    d += moved(LETTERS["E"][1], .56, 16, 20) + moved(LETTERS["L"][1], .56, 16 + 118 * .56, 20)
    return d, face, round(x + 134 + 16)

def bodoni(text, x, y, size):
    font = bodoni.font
    glyphs, names, k = font.getGlyphSet(), font.getBestCmap(), size / font["head"].unitsPerEm
    d = ""
    for c, after in zip(text, text[1:] + " "):
        pen = SVGPathPen(glyphs, ntos=num)
        glyphs[names[ord(c)]].draw(TransformPen(pen, (k, 0, 0, -k, x, y)))
        d += pen.getCommands()
        x += (glyphs[names[ord(c)]].width * k
              - size * {"PA": .1, "AT": .06}.get(c + after, 0))
    return d, x

def logo(style, c):
    letters, face, width = name_letters()
    if style == "elegant":
        left, end = bodoni("PATR", 16, 300, 214)
        face, k = end + 84, .84
        n, right = bodoni("N", face + 84, 300, 214)
        el, _ = bodoni("EL", 16, 116, 108)
        p = parts("watching", face, 300 - 94 * k + 3, k)
        return fill(left + n + el, c["body"]) + fine("watching", c, p=p), round(right + 16)
    p = parts("watching", face, 218, 86 / RING)
    even = ' fill-rule="evenodd"'
    if style == "neon":
        return lit(line(letters, c["body"], 6) + tubes("watching", c, p=p, light=False), c), width
    if style == "pixel":
        brow = fill(p["brow"], c["brow"])
        p["brow"] = ""
        w = -(-width // 8) * 8
        return squares(fill(letters, c["body"], even) + flat("watching", c, p=p), brow, 0, 0, w, 312), w
    return fill(letters, c["body"], even) + flat("watching", c, p=p), width

# --- Files ----------------------------------------------------------------

def save(path, inner, box, title="El Patrón"):
    path.parent.mkdir(parents=True, exist_ok=True)
    x, y, w, h = map(num, box)
    path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x} {y} {w} {h}" width="{w}" '
                    f'height="{h}" role="img"><title>{title}</title>{inner}</svg>\n')

def png(source, target, size):
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), str(source), "-o", str(target)], check=True)

FACE_BOX = (-12, -14, 276, 276)
BODY_BOX = (-24, -8, 336, 336)
YELLOW, INK = "#FFC31F", "#1B1208"

def vector(background):
    """The face as an Android vector of 108, inside the area that is never cut."""
    p = parts("watching")
    c = COLORS["comic", "light"]
    k = .235
    paths = [(p["head"], c["body"]), (p["eye"], c["eye"]), (p["pupil"], c["pupil"]), (p["brow"], c["brow"])]
    if background is None:  # One color: the eye is a hole.
        paths = [(p["head"] + p["eye"], INK), (p["pupil"], INK), (p["brow"], INK)]
    body = "".join(f'''
        <path
            android:fillColor="{color}"
            android:fillType="evenOdd"
            android:pathData="{d}" />''' for d, color in paths)
    return f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Made by docs/brand/make_brand.py. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <group
        android:scaleX="{k}"
        android:scaleY="{k}"
        android:translateX="{num(54 - 126 * k)}"
        android:translateY="{num(54 - 130 * k)}">{body}
    </group>
</vector>
'''

def icons():
    c = COLORS["comic", "light"]
    face = flat("watching", c)
    # Smaller details vanish: at 16 and 24 the brow and the gap are larger.
    small = dict(parts("watching"))
    at = turned(20)
    small["head"] = below(RING, 50, 20)
    small["eye"] = below(60, 8, 20)
    small["brow"] = poly(at(-76, 74), at(-76, 118), at(108, 118), at(108, 74))
    small["pupil"] = f"M{pt(at(-28, 8))}A28 28 0 0 0 {pt(at(28, 8))}Z"
    small = flat("watching", c, p=small)
    def tile(inner, k, rx):
        return (f'<rect width="256" height="256" rx="{rx}" fill="{YELLOW}"/>'
                f'<g transform="translate({num(128 - 126 * k)} {num(128 - 130 * k)}) scale({k})">{inner}</g>')
    out = HERE / "icon"
    save(out / "icon.svg", tile(face, .74, 56), (0, 0, 256, 256))
    save(out / "icon-small.svg", tile(small, .92, 48), (0, 0, 256, 256))
    save(out / "icon-square.svg", tile(face, .66, 0), (0, 0, 256, 256))
    png(out / "icon-square.svg", out / "store-512.png", 512)
    sizes = []
    for size in (16, 24, 32, 48, 64, 128, 256):
        target = out / f"icon-{size}.png"
        png(out / ("icon-small.svg" if size <= 32 else "icon.svg"), target, size)
        sizes.append(str(target))
    subprocess.run(["magick", *sizes, str(APP / "windows/runner/resources/app_icon.ico")], check=True)
    (APP / "linux/runner/resources").mkdir(exist_ok=True)
    shutil.copy(out / "icon-256.png", APP / "linux/runner/resources/app_icon.png")
    res = APP / "android/app/src/main/res"
    for folder, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        png(out / "icon.svg", res / f"mipmap-{folder}/ic_launcher.png", size)
    (res / "drawable/ic_launcher_foreground.xml").write_text(vector(YELLOW))
    (res / "drawable/ic_launcher_monochrome.xml").write_text(vector(None))

def main():
    font = TTFont(APP / "assets/fonts/BodoniModa-Variable.ttf")
    # The drawing for small text, whose thin strokes hold.
    bodoni.font = instantiateVariableFont(font, {"wght": 600, "opsz": 11})
    for folder in ("logo", "mascot", "icon"):
        shutil.rmtree(HERE / folder, ignore_errors=True)
    for (style, mode), c in COLORS.items():
        inner, width = logo(style, c)
        save(HERE / f"logo/{style}-{mode}.svg", inner, (0, 0, width, 320))
        for name in FACES:
            save(HERE / f"mascot/{style}/{mode}-{name}.svg", DRAW[style](name, c), FACE_BOX, f"El Patrón, {name}")
        for pose, name in POSES.items():
            save(HERE / f"mascot/{style}/{mode}-body-{pose}.svg", DRAW[style](name, c, pose), BODY_BOX,
                 f"El Patrón, {name}")
    # One color, with the eye open to what is behind.
    for label, color in (("black", "#000000"), ("white", "#FFFFFF")):
        for file, (d, face, width) in (("logo", name_letters()), ("symbol", ("", CX, 256))):
            p = parts("watching") if file == "symbol" else parts("watching", face, 218, 86 / RING)
            inner = fill(d + p["head"] + p["eye"], color, ' fill-rule="evenodd"')
            inner += fill(p["pupil"], color) + fill(p["brow"], color)
            box = FACE_BOX if file == "symbol" else (0, 0, width, 320)
            save(HERE / f"logo/one-color-{file}-{label}.svg", inner, box)
    icons()
    sheet()

def sheet():
    """All of it in one picture."""
    o, y = "", 0
    for (style, mode), c in COLORS.items():
        inner, width = logo(style, c)
        o += f'<rect y="{y}" width="1900" height="190" fill="{c["ground"]}"/>'
        o += f'<g transform="translate(30 {y + 42}) scale(.33)">{inner}</g>'
        for i, name in enumerate(FACES):
            o += f'<g transform="translate({360 + i * 150} {y + 42}) scale(.42)">{DRAW[style](name, c)}</g>'
        for i, (pose, name) in enumerate(POSES.items()):
            o += f'<g transform="translate({1300 + i * 195} {y + 14}) scale(.5)">{DRAW[style](name, c, pose)}</g>'
        y += 190
    doc = HERE / "overview.svg"
    save(doc, o, (0, 0, 1900, y))
    subprocess.run(["rsvg-convert", str(doc), "-o", str(HERE / "overview.png")], check=True)
    doc.unlink()

if __name__ == "__main__":
    main()
