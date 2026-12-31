#!/usr/bin/env python3
"""Builds the logo: wordmark and icon, as SVG and PNG. Needs fontTools and rsvg-convert.
python3 tools/build_logo.py"""
import math
import random
import subprocess
from pathlib import Path

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/logo"
SOURCE = ROOT / "docs/logo"  # outside the Godot import
EM = 460.0
INK = "#232b16"

DEFS = """<defs>
<linearGradient id="paper" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fffaf0"/><stop offset=".55" stop-color="#f6ecd6"/><stop offset="1" stop-color="#dfcfa6"/></linearGradient>
<linearGradient id="visor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2c3145"/><stop offset="1" stop-color="#11131d"/></linearGradient>
<radialGradient id="glow"><stop offset="0" stop-color="#ffb640" stop-opacity=".5"/><stop offset="1" stop-color="#ffb640" stop-opacity="0"/></radialGradient>
<radialGradient id="ball" cx=".38" cy=".32" r=".75"><stop offset="0" stop-color="#ff9468"/><stop offset=".55" stop-color="#e2592e"/><stop offset="1" stop-color="#b03c18"/></radialGradient>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8d6fc0"/><stop offset=".5" stop-color="#eba26c"/><stop offset=".8" stop-color="#ffd069"/></linearGradient>
%s</defs>"""

# root, middle, tip: far blades are dark, near ones catch the evening sun
GRASS = {
    "back": [("#2f4a17", "#46691f", "#6d8f2e"), ("#2b4415", "#3f621c", "#86953a")],
    "mid": [("#38591a", "#5f8a2c", "#93b83f"), ("#33521a", "#557f27", "#a9cf4e")],
    "front": [("#446b1e", "#79a634", "#c3dc62"), ("#3f641c", "#6c9a30", "#e3cf6a"), ("#4a7320", "#86b43a", "#b5d856")],
}


def grass_defs() -> str:
    out = ""
    for layer, ramps in GRASS.items():
        for i, (a, b, c) in enumerate(ramps):
            out += (f'<linearGradient id="{layer}{i}" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="{a}"/>'
                    f'<stop offset=".5" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></linearGradient>\n')
    return out


def blade(x: float, y: float, h: float, lean: float, w: float) -> str:
    """One tapered blade, rooted at x, y, whose tip droops towards the lean."""
    tx, ty = x + lean, y - h
    cx, cy = x + lean * 0.18, y - h * 0.62
    return (f"M{x - w:.1f} {y:.1f}Q{cx - w:.1f} {cy:.1f} {tx:.1f} {ty:.1f}"
            f"Q{cx + w * 0.9:.1f} {cy + h * 0.06:.1f} {x + w:.1f} {y:.1f}Z")


def field(rng, layer: str, x0: float, x1: float, y, height, step: float, width: float) -> list:
    """Blades from x0 to x1. `y` and `height` are functions of the 0..1 position."""
    blades, x = [], x0
    while x < x1:
        t = (x - x0) / (x1 - x0)
        h = height(t) * rng.uniform(0.55, 1.12)
        # ends splay outwards so the tuft has no hard edge
        lean = h * (rng.gauss(0.05, 0.24) + 0.55 * (max(0, t - 0.94) - max(0, 0.06 - t)) / 0.06)
        blades.append((blade(x, y(t) + rng.uniform(-6, 8), h, lean, width * rng.uniform(0.75, 1.2)),
                       f"{layer}{rng.randrange(len(GRASS[layer]))}"))
        x += step * rng.uniform(0.6, 1.4)
    rng.shuffle(blades)
    return blades


def paint(blades: list) -> str:
    return "".join(f'<path d="{d}" fill="url(#{g})"/>' for d, g in blades)


class Wordmark:
    def __init__(self) -> None:
        font = instantiateVariableFont(TTFont(ROOT / "assets/fonts/Fraunces.ttf"),
                                       {"wght": 690, "SOFT": 100, "opsz": 60, "WONK": 0})
        self.glyphs, self.cmap = font.getGlyphSet(), font.getBestCmap()
        self.scale = EM / font["head"].unitsPerEm

    def glyph(self, ch: str, x: float, y: float) -> tuple:
        """SVG path, bounds and advance of one letter with its origin at x, y."""
        g = self.glyphs[self.cmap[ord(ch)]]
        m = (self.scale, 0, 0, -self.scale, x, y)
        path, bounds = SVGPathPen(self.glyphs, lambda v: f"{v:.1f}"), BoundsPen(self.glyphs)
        g.draw(TransformPen(path, m))
        g.draw(TransformPen(bounds, m))
        return path.getCommands(), bounds.bounds, g.width * self.scale


def outer(d: str) -> str:
    """The O without its counter. The outer contour comes first in the glyph."""
    return d.split("Z")[0] + "Z"


def antenna(box: tuple) -> str:
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    bx, by, r = x0 + w * 0.80, y0 - h * 0.17, w * 0.066
    stalk = f"M{x0 + w * .69:.1f} {y0 + h * .08:.1f}L{bx:.1f} {by:.1f}"
    return (f'<path d="{stalk}" stroke="{INK}" stroke-width="{w * .1:.1f}" stroke-linecap="round"/>'
            f'<circle cx="{bx:.1f}" cy="{by:.1f}" r="{r + w * .034:.1f}" fill="{INK}"/>'
            f'<path d="{stalk}" stroke="#cfc3a4" stroke-width="{w * .032:.1f}"/>'
            f'<circle cx="{bx:.1f}" cy="{by:.1f}" r="{r:.1f}" fill="url(#ball)"/>')


def face(shell: str, box: tuple) -> str:
    """The mower as the letter O: its shell is the ring, its visor is the counter."""
    x0, y0, x1, y1 = box
    cx, w, h = (x0 + x1) / 2, x1 - x0, y1 - y0
    vw, vh, vy = w * 0.62, h * 0.50, y0 + h * 0.52
    out = f'<path d="{shell}" fill="url(#paper)"/><clipPath id="shell"><path d="{shell}"/></clipPath><g clip-path="url(#shell)">'
    for side in (-1, 1):
        out += f'<path d="M{cx + side * w * .062:.1f} {y0:.1f}V{vy:.1f}" stroke="#e2592e" stroke-width="{w * .068:.1f}"/>'
    out += "</g>"
    for grow, fill in ((w * 0.035, INK), (0, "url(#visor)")):
        out += (f'<rect x="{cx - vw / 2 - grow:.1f}" y="{vy - vh / 2 - grow:.1f}" width="{vw + 2 * grow:.1f}" height="{vh + 2 * grow:.1f}" '
                f'rx="{vw * .42 + grow:.1f}" fill="{fill}"/>')
    ew, eh, ey = w * 0.088, h * 0.17, vy - h * 0.045
    for ex in (cx - w * 0.135, cx + w * 0.135):
        out += (f'<circle cx="{ex:.1f}" cy="{ey:.1f}" r="{w * .15:.1f}" fill="url(#glow)"/>'
                f'<rect x="{ex - ew / 2:.1f}" y="{ey - eh / 2:.1f}" width="{ew:.1f}" height="{eh:.1f}" rx="{ew / 2:.1f}" fill="#ffc04d"/>')
    return out


def svg(w: float, h: float, body: str, view: str = "") -> str:
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view or f"0 0 {w:.0f} {h:.0f}"}" '
            f'width="{w:.0f}" height="{h:.0f}" fill="none">\n{DEFS % grass_defs()}\n{body}\n</svg>\n')


def build_wordmark(type_: Wordmark) -> str:
    rng = random.Random(11)
    base, x = 470.0, 110.0
    letters, boxes = [], []
    for ch in "Overgrown":
        d, box, adv = type_.glyph(ch, x, base)
        letters.append(d)
        boxes.append(box)
        x += adv + 3
    letters[0] = outer(letters[0])
    left, right = boxes[0][0] + 6, boxes[-1][2] + 2
    g_left, _, g_right, g_bottom = boxes[4]
    # the turf is a shallow bowl, deep enough in the middle for the g to stand in
    bowl = lambda t: base + 8 + (g_bottom - base - 4) * math.sin(math.pi * t) ** 0.8
    # short where the robot has been, taller and taller towards the end of the word
    near = lambda t: 56 + 100 * t ** 1.6 + 14 * math.sin(t * 23)
    far = lambda t: 80 + 320 * t ** 1.7 + 30 * math.sin(t * 17 + 1) - 170 * max(0, t - 0.93) / 0.07
    back = (field(rng, "back", left, right, lambda t: base + 8, far, 6.5, 11)
            + field(rng, "mid", left, right, lambda t: base + 8, lambda t: far(t) * 0.85, 9, 10))
    front = field(rng, "mid", left, right, lambda t: base + 8, near, 9, 7) + field(rng, "front", left, right, lambda t: base + 8, lambda t: near(t) * 0.82, 9, 6.5)
    for row in (0.25, 0.5, 0.75):
        front += field(rng, "mid", left, right, lambda t: base + 8 + (bowl(t) - base - 8) * row, lambda t: 58, 7, 7)
    # leave the g clear down to its foot, with turf behind it
    behind_g = field(rng, "back", g_left - 20, g_right + 20, lambda t: g_bottom, lambda t: 150, 4, 9)
    front = [(d, c) for d, c in front if not g_left - 4 < float(d[1:].split()[0]) < g_right - 2]
    front += field(rng, "front", left, right, bowl, lambda t: 46, 7, 6.5)
    word = "".join(letters)
    outline = f'stroke="{INK}" stroke-width="17" stroke-linejoin="round"'
    body = (f'<path d="{"".join(d for d, _ in back + behind_g + front)}" fill="{INK}" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>'
            f"{paint(back)}{paint(behind_g)}{antenna(boxes[0])}"
            f'<path d="{word}" fill="{INK}" {outline}/><path d="{word}" transform="translate(0 8)" fill="{INK}" {outline}/>'
            f'{face(letters[0], boxes[0])}<path d="{"".join(letters[1:])}" fill="url(#paper)"/>'
            f"{paint(front)}")
    return svg(x + 150, 620, body)


def build_icon(type_: Wordmark) -> str:
    rng = random.Random(4)
    d, box, _ = type_.glyph("O", 0, 0)
    d = outer(d)
    w, h = box[2] - box[0], box[3] - box[1]
    k = 640 / h
    place = f"translate({512 - k * (box[0] + w / 2):.1f} {545 - k * (box[1] + h / 2):.1f}) scale({k:.3f})"
    ground = lambda t: 1040
    back = field(rng, "back", -20, 1044, ground, lambda t: 420 + 200 * abs(t - 0.5) * 2, 34, 24)
    front = (field(rng, "mid", -20, 1044, ground, lambda t: 250 + 250 * abs(t - 0.45) * 2, 28, 23)
             + field(rng, "front", -20, 1044, ground, lambda t: 200 + 190 * abs(t - 0.45) * 2, 30, 22))
    body = (f'<clipPath id="tile"><rect width="1024" height="1024" rx="220"/></clipPath><g clip-path="url(#tile)">'
            f'<rect width="1024" height="1024" fill="url(#sky)"/>{paint(back)}'
            f'<g transform="{place}">{antenna(box)}<path d="{d}" fill="{INK}" stroke="{INK}" stroke-width="18"/>{face(d, box)}</g>'
            f"{paint(front)}</g>")
    return svg(1024, 1024, body)


def main() -> None:
    for folder in (OUT, SOURCE):
        folder.mkdir(parents=True, exist_ok=True)
    type_ = Wordmark()
    for name, art, width in (("wordmark", build_wordmark(type_), 2400), ("icon", build_icon(type_), 512)):
        (SOURCE / f"{name}.svg").write_text(art)
        subprocess.run(["rsvg-convert", "-w", str(width), SOURCE / f"{name}.svg", "-o", OUT / f"{name}.png"], check=True)


if __name__ == "__main__":
    main()
