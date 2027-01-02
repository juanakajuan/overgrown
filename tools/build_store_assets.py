#!/usr/bin/env python3
"""Generate Steam and itch.io store capsule/header artwork for Overgrown.

Reads the 1080p store captures (default: /home/juanix/Pictures/overgrown-v1-kit/)
plus the repo's icon (docs/logo/icon.png) and display/body fonts
(assets/fonts/Fraunces.ttf, assets/fonts/Figtree.ttf) to produce crisp,
aspect-ratio-preserved store artwork with zero stretching.

Usage:
    python3 tools/build_store_assets.py
    python3 tools/build_store_assets.py --captures-dir /path/to/captures --out-dir /path/to/out
"""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import Dict, Tuple

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_CAPTURES_DIR = Path("/home/juanix/Pictures/overgrown-v1-kit")
DEFAULT_OUT_DIR = Path("/home/juanix/Pictures/overgrown-store-art")

ICON_PATH = REPO_ROOT / "docs" / "logo" / "icon.png"
FRAUNCES_PATH = REPO_ROOT / "assets" / "fonts" / "Fraunces.ttf"
FIGTREE_PATH = REPO_ROOT / "assets" / "fonts" / "Figtree.ttf"

# Overgrown palette (mirrors scripts/ui.gd)
CREAM = (255, 248, 230, 255)
PAPER = (246, 236, 214, 255)
GOLD = (255, 208, 105, 255)
INK = (34, 39, 25, 255)
INK_DARK = (18, 22, 12, 255)
CORAL = (226, 89, 46, 255)


def load_variable_font(path: Path, size: int, axes: Dict[str, float]) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(path), size=size)
    try:
        available = font.get_variation_axes()
        if available:
            values = []
            for ax in available:
                name = ax["name"].decode("utf-8") if isinstance(ax["name"], bytes) else str(ax["name"])
                # Match by short tag or name
                key = None
                for k in axes:
                    if k.lower() == name.lower() or (k == "wght" and "weight" in name.lower()) or (
                        k == "opsz" and "optical" in name.lower()
                    ) or (k == "SOFT" and "soft" in name.lower()) or (k == "WONK" and "wonk" in name.lower()):
                        key = k
                        break
                val = axes[key] if key is not None else ax["default"]
                val = max(ax["minimum"], min(ax["maximum"], val))
                values.append(val)
            font.set_variation_by_axes(values)
    except Exception:
        pass
    return font


def cover_crop(
    img: Image.Image,
    target_w: int,
    target_h: int,
    anchor: Tuple[float, float] = (0.5, 0.5),
    sharpen: bool = False,
) -> Image.Image:
    """Aspect-ratio-preserving cover crop centered around normalized anchor (0..1, 0..1)."""
    src_w, src_h = img.size
    target_ratio = target_w / target_h
    src_ratio = src_w / src_h

    if src_ratio > target_ratio:
        crop_h = src_h
        crop_w = int(round(src_h * target_ratio))
    else:
        crop_w = src_w
        crop_h = int(round(src_w / target_ratio))

    cx = anchor[0] * src_w
    cy = anchor[1] * src_h
    left = int(round(cx - crop_w / 2.0))
    top = int(round(cy - crop_h / 2.0))
    left = max(0, min(src_w - crop_w, left))
    top = max(0, min(src_h - crop_h, top))

    cropped = img.crop((left, top, left + crop_w, top + crop_h))
    resized = cropped.resize((target_w, target_h), Image.Resampling.LANCZOS)
    if sharpen:
        resized = resized.filter(ImageFilter.UnsharpMask(radius=1.6, percent=115, threshold=3))
    return resized.convert("RGBA")


def apply_warm_grade(img: Image.Image, contrast: float = 1.05, color: float = 1.07) -> Image.Image:
    rgb = img.convert("RGB")
    rgb = ImageEnhance.Contrast(rgb).enhance(contrast)
    rgb = ImageEnhance.Color(rgb).enhance(color)
    return rgb.convert("RGBA")


def add_top_scrim(img: Image.Image, strength: float = 0.56, span: float = 0.60) -> Image.Image:
    """Smooth top atmospheric scrim so cream typography stays crisp against sunlit grass."""
    w, h = img.size
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = overlay.load()
    max_y = max(1, int(h * span))
    for y in range(max_y):
        t = 1.0 - (y / max_y)
        alpha = int(255 * strength * (t ** 1.55))
        if alpha <= 0:
            continue
        for x in range(w):
            px[x, y] = (20, 24, 14, alpha)
    return Image.alpha_composite(img, overlay)


def add_radial_vignette(img: Image.Image, strength: float = 0.30) -> Image.Image:
    """Subtle edge vignette to focus attention on the mower and logo."""
    w, h = img.size
    # Build at small resolution and upscale smoothly for speed
    sw, sh = max(64, w // 8), max(64, h // 8)
    vig = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    px = vig.load()
    for y in range(sh):
        ny = (y / (sh - 1) - 0.5) * 2.0
        for x in range(sw):
            nx = (x / (sw - 1) - 0.5) * 2.0
            d = (nx * nx + ny * ny) ** 0.5
            t = max(0.0, min(1.0, (d - 0.58) / 0.84))
            alpha = int(255 * strength * (t * t))
            px[x, y] = (18, 22, 12, alpha)
    vig = vig.resize((w, h), Image.Resampling.BILINEAR)
    return Image.alpha_composite(img, vig)


def add_left_scrim(img: Image.Image, strength: float = 0.58, span: float = 0.65) -> Image.Image:
    """Smooth left-to-right gradient scrim for wide banner layouts."""
    w, h = img.size
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = overlay.load()
    max_x = max(1, int(w * span))
    for x in range(max_x):
        t = 1.0 - (x / max_x)
        alpha = int(255 * strength * (t ** 1.45))
        if alpha <= 0:
            continue
        for y in range(h):
            px[x, y] = (20, 24, 14, alpha)
    return Image.alpha_composite(img, overlay)


def make_badge(icon: Image.Image, diameter: int, ring_px: int = 3) -> Image.Image:
    """Create a crisp circular badge with a warm paper ring and soft drop shadow."""
    pad = max(8, diameter // 6)
    canvas_size = diameter + pad * 2
    canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))

    # Drop shadow
    shadow = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    off_y = max(2, diameter // 26)
    sdraw.ellipse(
        (pad, pad + off_y, pad + diameter, pad + diameter + off_y),
        fill=(14, 18, 10, 150),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=max(3, diameter // 18)))
    canvas = Image.alpha_composite(canvas, shadow)

    # Outer cream ring
    ring_layer = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    rdraw = ImageDraw.Draw(ring_layer)
    rdraw.ellipse((pad, pad, pad + diameter, pad + diameter), fill=PAPER)
    canvas = Image.alpha_composite(canvas, ring_layer)

    # Circular masked icon inside the ring
    inner = max(8, diameter - ring_px * 2)
    resized_icon = icon.resize((inner, inner), Image.Resampling.LANCZOS).convert("RGBA")
    mask = Image.new("L", (inner, inner), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.ellipse((0, 0, inner - 1, inner - 1), fill=255)
    canvas.paste(resized_icon, (pad + ring_px, pad + ring_px), mask)
    return canvas


def draw_stylized_text(
    canvas: Image.Image,
    pos: Tuple[int, int],
    text: str,
    font: ImageFont.FreeTypeFont,
    fill: Tuple[int, int, int, int] = CREAM,
    stroke_width: int = 4,
    shadow_offset: Tuple[int, int] = (0, 5),
    shadow_blur: int = 8,
    shadow_alpha: int = 165,
) -> Image.Image:
    """Draw text with soft multi-pass drop shadow + crisp dark-ink outline."""
    w, h = canvas.size
    # Soft shadow layer
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.text(
        (pos[0] + shadow_offset[0], pos[1] + shadow_offset[1]),
        text,
        font=font,
        fill=(14, 18, 10, shadow_alpha),
        stroke_width=stroke_width + 2,
        stroke_fill=(14, 18, 10, shadow_alpha),
    )
    if shadow_blur > 0:
        shadow = shadow.filter(ImageFilter.GaussianBlur(radius=shadow_blur))
    out = Image.alpha_composite(canvas, shadow)

    # Main crisp text with warm dark-ink outline
    fg = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fdraw = ImageDraw.Draw(fg)
    fdraw.text(
        pos,
        text,
        font=font,
        fill=fill,
        stroke_width=stroke_width,
        stroke_fill=INK,
    )
    return Image.alpha_composite(out, fg)


def measure_text(text: str, font: ImageFont.FreeTypeFont, stroke_width: int = 0) -> Tuple[int, int, int, int]:
    dummy = Image.new("RGBA", (8, 8))
    draw = ImageDraw.Draw(dummy)
    return draw.textbbox((0, 0), text, font=font, stroke_width=stroke_width)


def compose_horizontal_lockup(
    canvas: Image.Image,
    icon: Image.Image,
    center_x: int,
    center_y: int,
    font_size: int,
    subtitle: str | None = None,
    subtitle_size: int = 0,
    left_align_x: int | None = None,
) -> Image.Image:
    """Place [Badge] Overgrown (+ optional subtitle) with exact visual alignment."""
    title_font = load_variable_font(
        FRAUNCES_PATH, font_size, {"wght": 680, "SOFT": 100, "opsz": 72, "WONK": 0}
    )
    stroke = max(2, round(font_size * 0.048))
    tb = measure_text("Overgrown", title_font, stroke_width=stroke)
    tw = tb[2] - tb[0]
    th = tb[3] - tb[1]

    badge_d = int(round(th * 1.12))
    ring_px = max(2, round(badge_d * 0.045))
    badge = make_badge(icon, badge_d, ring_px=ring_px)
    badge_pad = (badge.size[0] - badge_d) // 2
    gap = max(10, round(font_size * 0.20))

    total_w = badge_d + gap + tw
    if left_align_x is not None:
        start_x = left_align_x
    else:
        start_x = int(round(center_x - total_w / 2.0))

    # Vertical placement
    sub_gap = max(6, round(font_size * 0.14)) if subtitle else 0
    sub_h = 0
    sub_font = None
    sub_stroke = 0
    sb = (0, 0, 0, 0)
    if subtitle:
        sub_sz = subtitle_size if subtitle_size > 0 else max(14, round(font_size * 0.24))
        sub_font = load_variable_font(FIGTREE_PATH, sub_sz, {"wght": 700})
        sub_stroke = max(1, round(sub_sz * 0.08))
        sb = measure_text(subtitle, sub_font, stroke_width=sub_stroke)
        sub_h = sb[3] - sb[1]

    block_h = max(badge_d, th) + (sub_gap + sub_h if subtitle else 0)
    top_y = int(round(center_y - block_h / 2.0))
    row_h = max(badge_d, th)

    # Paste badge
    badge_y = top_y + (row_h - badge_d) // 2
    canvas.alpha_composite(badge, (start_x - badge_pad, badge_y - badge_pad))

    # Draw wordmark aligned to visual center of badge
    text_x = start_x + badge_d + gap - tb[0]
    text_y = top_y + (row_h - th) // 2 - tb[1]
    canvas = draw_stylized_text(
        canvas,
        (text_x, text_y),
        "Overgrown",
        title_font,
        fill=CREAM,
        stroke_width=stroke,
        shadow_offset=(0, max(3, round(font_size * 0.055))),
        shadow_blur=max(4, round(font_size * 0.085)),
        shadow_alpha=175,
    )

    if subtitle and sub_font is not None:
        sw = sb[2] - sb[0]
        if left_align_x is not None:
            sx = start_x - sb[0]
        else:
            sx = int(round(center_x - sw / 2.0)) - sb[0]
        sy = top_y + row_h + sub_gap - sb[1]
        canvas = draw_stylized_text(
            canvas,
            (sx, sy),
            subtitle,
            sub_font,
            fill=PAPER,
            stroke_width=sub_stroke,
            shadow_offset=(0, max(2, round(sub_font.size * 0.10))),
            shadow_blur=max(3, round(sub_font.size * 0.16)),
            shadow_alpha=185,
        )

    return canvas


def compose_vertical_lockup(
    canvas: Image.Image,
    icon: Image.Image,
    center_x: int,
    top_y: int,
    badge_d: int,
    font_size: int,
    subtitle: str | None = None,
    subtitle_size: int = 0,
) -> Image.Image:
    """Place stacked [Badge] / Overgrown / subtitle centered horizontally."""
    ring_px = max(3, round(badge_d * 0.045))
    badge = make_badge(icon, badge_d, ring_px=ring_px)
    badge_pad = (badge.size[0] - badge_d) // 2

    bx = int(round(center_x - badge_d / 2.0))
    canvas.alpha_composite(badge, (bx - badge_pad, top_y - badge_pad))

    title_font = load_variable_font(
        FRAUNCES_PATH, font_size, {"wght": 680, "SOFT": 100, "opsz": 72, "WONK": 0}
    )
    stroke = max(2, round(font_size * 0.048))
    tb = measure_text("Overgrown", title_font, stroke_width=stroke)
    tw = tb[2] - tb[0]
    th = tb[3] - tb[1]

    gap1 = max(10, round(font_size * 0.18))
    tx = int(round(center_x - tw / 2.0)) - tb[0]
    ty = top_y + badge_d + gap1 - tb[1]
    canvas = draw_stylized_text(
        canvas,
        (tx, ty),
        "Overgrown",
        title_font,
        fill=CREAM,
        stroke_width=stroke,
        shadow_offset=(0, max(3, round(font_size * 0.055))),
        shadow_blur=max(5, round(font_size * 0.085)),
        shadow_alpha=180,
    )

    if subtitle:
        sub_sz = subtitle_size if subtitle_size > 0 else max(15, round(font_size * 0.23))
        sub_font = load_variable_font(FIGTREE_PATH, sub_sz, {"wght": 700})
        sub_stroke = max(1, round(sub_sz * 0.08))
        sb = measure_text(subtitle, sub_font, stroke_width=sub_stroke)
        sw = sb[2] - sb[0]
        gap2 = max(8, round(font_size * 0.14))
        sx = int(round(center_x - sw / 2.0)) - sb[0]
        sy = top_y + badge_d + gap1 + th + gap2 - sb[1]
        canvas = draw_stylized_text(
            canvas,
            (sx, sy),
            subtitle,
            sub_font,
            fill=GOLD,
            stroke_width=sub_stroke,
            shadow_offset=(0, 2),
            shadow_blur=4,
            shadow_alpha=190,
        )

    return canvas


def build_all(captures_dir: Path, out_dir: Path) -> Dict[str, Path]:
    out_dir.mkdir(parents=True, exist_ok=True)

    orchard_path = captures_dir / "02_orchard_golden_hour.png"
    if not orchard_path.exists():
        raise FileNotFoundError(f"Missing hero capture: {orchard_path}")
    if not ICON_PATH.exists():
        raise FileNotFoundError(f"Missing icon: {ICON_PATH}")

    hero_src = Image.open(orchard_path).convert("RGB")
    icon = Image.open(ICON_PATH).convert("RGBA")

    outputs: Dict[str, Path] = {}

    def save_rgb(name: str, img: Image.Image) -> None:
        dest = out_dir / name
        img.convert("RGB").save(dest, format="PNG", optimize=True)
        outputs[name] = dest

    def save_rgba(name: str, img: Image.Image) -> None:
        dest = out_dir / name
        img.convert("RGBA").save(dest, format="PNG", optimize=True)
        outputs[name] = dest

    # 1. Steam Header Capsule (920x430)
    header = cover_crop(hero_src, 920, 430, anchor=(0.51, 0.62))
    header = apply_warm_grade(header)
    header = add_top_scrim(header, strength=0.58, span=0.62)
    header = add_radial_vignette(header, strength=0.26)
    header = compose_horizontal_lockup(
        header, icon, center_x=460, center_y=124, font_size=102,
        subtitle="A cozy robot mowing game", subtitle_size=24,
    )
    save_rgb("header_capsule.png", header)

    # 2. Steam Small Capsule (462x174) — maximum legibility at small browse size
    small = cover_crop(hero_src, 462, 174, anchor=(0.51, 0.66))
    small = apply_warm_grade(small, contrast=1.06, color=1.08)
    small = add_top_scrim(small, strength=0.64, span=0.76)
    small = add_radial_vignette(small, strength=0.34)
    small = compose_horizontal_lockup(
        small, icon, center_x=231, center_y=62, font_size=54,
    )
    save_rgb("small_capsule.png", small)

    # 3. Steam Main Capsule (1232x706)
    main_cap = cover_crop(hero_src, 1232, 706, anchor=(0.51, 0.56))
    main_cap = apply_warm_grade(main_cap)
    main_cap = add_top_scrim(main_cap, strength=0.56, span=0.54)
    main_cap = add_radial_vignette(main_cap, strength=0.25)
    main_cap = compose_horizontal_lockup(
        main_cap, icon, center_x=616, center_y=168, font_size=132,
        subtitle="Restore four overgrown gardens, one strip at a time.", subtitle_size=30,
    )
    save_rgb("main_capsule.png", main_cap)

    # 4. Steam Vertical / Library Capsule (748x896)
    vert = cover_crop(hero_src, 748, 896, anchor=(0.51, 0.64))
    vert = apply_warm_grade(vert)
    vert = add_top_scrim(vert, strength=0.60, span=0.56)
    vert = add_radial_vignette(vert, strength=0.28)
    vert = compose_vertical_lockup(
        vert, icon, center_x=374, top_y=56, badge_d=148, font_size=108,
        subtitle="A COZY ROBOT MOWING GAME", subtitle_size=24,
    )
    save_rgb("vertical_capsule.png", vert)

    # 5. Steam Library Hero (3840x1240) — scenic key art WITHOUT text/logo
    lib_hero = cover_crop(hero_src, 3840, 1240, anchor=(0.51, 0.66), sharpen=True)
    lib_hero = apply_warm_grade(lib_hero, contrast=1.05, color=1.08)
    lib_hero = add_left_scrim(lib_hero, strength=0.38, span=0.45)
    lib_hero = add_radial_vignette(lib_hero, strength=0.24)
    save_rgb("library_hero.png", lib_hero)

    # 6. Steam Library Logo (1280x720 transparent PNG)
    lib_logo = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
    lib_logo = compose_horizontal_lockup(
        lib_logo, icon, center_x=640, center_y=360, font_size=172,
    )
    save_rgba("library_logo.png", lib_logo)

    # 7. itch.io Cover (630x500)
    itch_cover = cover_crop(hero_src, 630, 500, anchor=(0.51, 0.62))
    itch_cover = apply_warm_grade(itch_cover)
    itch_cover = add_top_scrim(itch_cover, strength=0.60, span=0.58)
    itch_cover = add_radial_vignette(itch_cover, strength=0.28)
    itch_cover = compose_vertical_lockup(
        itch_cover, icon, center_x=315, top_y=28, badge_d=94, font_size=84,
        subtitle="A cozy robot mowing game", subtitle_size=22,
    )
    save_rgb("itch_cover.png", itch_cover)

    # 8. itch.io Banner (960x280) — lockup cleanly on left, mower unobstructed on right
    itch_banner = cover_crop(hero_src, 960, 280, anchor=(0.42, 0.68))
    itch_banner = apply_warm_grade(itch_banner)
    itch_banner = add_left_scrim(itch_banner, strength=0.68, span=0.68)
    itch_banner = add_radial_vignette(itch_banner, strength=0.24)
    itch_banner = compose_horizontal_lockup(
        itch_banner, icon, center_x=480, center_y=128, font_size=82,
        subtitle="A cozy robot mowing game", subtitle_size=22,
        left_align_x=40,
    )
    save_rgb("itch_banner.png", itch_banner)

    return outputs


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Steam and itch.io store artwork for Overgrown.")
    parser.add_argument("--captures-dir", type=Path, default=DEFAULT_CAPTURES_DIR)
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    args = parser.parse_args()

    outputs = build_all(args.captures_dir, args.out_dir)
    for name, path in outputs.items():
        with Image.open(path) as im:
            print(f"{name:22s}  {im.size[0]:4d}x{im.size[1]:<4d}  {im.mode:4s}  {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
