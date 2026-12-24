#!/usr/bin/env python3
"""
Composite raw Flutter app captures into upload-ready marketing screenshots
for the Apple App Store and Google Play Store, plus an optional warm-editorial
Google Play feature graphic candidate.

All outputs are validated as opaque 24-bit RGB PNGs (no alpha channel).
"""

from __future__ import annotations

import json
import math
import os
import random
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Tuple

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SCRIPT_DIR = Path(__file__).resolve().parent
RAW_DIR = SCRIPT_DIR / "raw"
OUT_DIR = ROOT / "supplemental" / "screenshots"
FONTS_DIR = ROOT / "assets" / "fonts"
CONFIG_PATH = SCRIPT_DIR / "config.json"


# ---------------------------------------------------------------------------
# Color Themes (matched to lib/ui/theme/app_theme.dart & book_cover_theme.dart)
# ---------------------------------------------------------------------------

THEMES = {
    "parchment": {
        "bg_top": (250, 246, 239),
        "bg_bottom": (233, 223, 206),
        "glow": (201, 164, 97, 46),
        "accent": (139, 58, 58),        # Warm burgundy
        "accent_soft": (184, 146, 82),  # Antique gold
        "headline": (31, 27, 23),
        "subtitle": (96, 86, 76),
        "motif_rgba": (139, 58, 58, 18),
        "grain_alpha": 8,
    },
    "burgundy": {
        "bg_top": (118, 42, 49),
        "bg_bottom": (56, 18, 22),
        "glow": (212, 163, 89, 54),
        "accent": (218, 182, 112),
        "accent_soft": (218, 182, 112),
        "headline": (250, 245, 236),
        "subtitle": (232, 217, 194),
        "motif_rgba": (232, 200, 138, 26),
        "grain_alpha": 10,
    },
    "indigo": {
        "bg_top": (39, 63, 91),
        "bg_bottom": (17, 29, 44),
        "glow": (212, 163, 89, 48),
        "accent": (222, 178, 102),
        "accent_soft": (222, 178, 102),
        "headline": (250, 245, 236),
        "subtitle": (215, 221, 228),
        "motif_rgba": (222, 185, 120, 24),
        "grain_alpha": 10,
    },
    "olive": {
        "bg_top": (47, 75, 61),
        "bg_bottom": (22, 37, 29),
        "glow": (206, 168, 106, 48),
        "accent": (214, 176, 114),
        "accent_soft": (214, 176, 114),
        "headline": (250, 245, 236),
        "subtitle": (218, 226, 218),
        "motif_rgba": (216, 184, 126, 24),
        "grain_alpha": 10,
    },
}


# ---------------------------------------------------------------------------
# Font helpers
# ---------------------------------------------------------------------------

def load_font(filename: str, size: int) -> ImageFont.FreeTypeFont:
    path = FONTS_DIR / filename
    if not path.exists():
        raise FileNotFoundError(f"Missing bundled font: {path}")
    return ImageFont.truetype(str(path), size=size)


def draw_centered_text(
    draw: ImageDraw.ImageDraw,
    text: str,
    font: ImageFont.FreeTypeFont,
    color: Tuple[int, int, int],
    cx: float,
    y: float,
    line_spacing: float = 1.12,
) -> float:
    """Draw multi-line centered text and return bottom Y coordinate."""
    lines = text.split("\n")
    ascent, descent = font.getmetrics()
    line_height = (ascent + descent) * line_spacing
    curr_y = y
    for line in lines:
        bbox = draw.textbbox((0, 0), line, font=font)
        w = bbox[2] - bbox[0]
        draw.text((cx - w / 2.0 - bbox[0], curr_y), line, font=font, fill=color)
        curr_y += line_height
    return curr_y


def wrap_text(
    draw: ImageDraw.ImageDraw,
    text: str,
    font: ImageFont.FreeTypeFont,
    max_width: float,
) -> str:
    if "\n" in text:
        return text
    words = text.split()
    lines = []
    current = ""
    for word in words:
        candidate = f"{current} {word}".strip()
        bbox = draw.textbbox((0, 0), candidate, font=font)
        if bbox[2] - bbox[0] <= max_width or not current:
            current = candidate
        else:
            lines.append(current)
            current = word
    if current:
        lines.append(current)
    return "\n".join(lines)


# ---------------------------------------------------------------------------
# Background + editorial motifs + subtle paper grain
# ---------------------------------------------------------------------------

def make_vertical_gradient(
    size: Tuple[int, int],
    top: Tuple[int, int, int],
    bottom: Tuple[int, int, int],
) -> Image.Image:
    w, h = size
    # Build 1xH gradient and resize for speed & smoothness
    col = Image.new("RGB", (1, h))
    px = col.load()
    for y in range(h):
        t = y / max(1, h - 1)
        # Slight ease curve for richer feel
        t_eased = t * t * (3 - 2 * t)
        r = int(round(top[0] + (bottom[0] - top[0]) * t_eased))
        g = int(round(top[1] + (bottom[1] - top[1]) * t_eased))
        b = int(round(top[2] + (bottom[2] - top[2]) * t_eased))
        px[0, y] = (r, g, b)
    return col.resize((w, h), Image.Resampling.BILINEAR)


def add_radial_glow(
    base: Image.Image,
    center: Tuple[float, float],
    radius: float,
    color_rgba: Tuple[int, int, int, int],
) -> Image.Image:
    w, h = base.size
    glow_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(glow_layer)
    cx, cy = center
    d.ellipse(
        [cx - radius, cy - radius, cx + radius, cy + radius],
        fill=color_rgba,
    )
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(radius=radius * 0.45))
    return Image.alpha_composite(base.convert("RGBA"), glow_layer).convert("RGB")


def add_subtle_grain(img: Image.Image, alpha: int = 9, seed: int = 42) -> Image.Image:
    w, h = img.size
    rng = random.Random(seed)
    gw, gh = max(1, w // 3), max(1, h // 3)
    noise_bytes = bytes(rng.randint(108, 148) for _ in range(gw * gh))
    noise = Image.frombytes("L", (gw, gh), noise_bytes).resize(
        (w, h), Image.Resampling.BILINEAR
    )
    # Convert grayscale noise into subtle warm overlay
    overlay = Image.merge("RGBA", (noise, noise, noise, Image.new("L", (w, h), alpha)))
    return Image.alpha_composite(img.convert("RGBA"), overlay).convert("RGB")


def draw_background_motif(
    base: Image.Image,
    motif: str,
    rgba: Tuple[int, int, int, int],
    is_landscape: bool,
) -> Image.Image:
    w, h = base.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    stroke = max(2, int(min(w, h) * 0.0022))

    # Subtle outer editorial double border hairline
    inset = int(min(w, h) * 0.035)
    hairline = (rgba[0], rgba[1], rgba[2], max(10, rgba[3] // 2))
    d.rounded_rectangle(
        [inset, inset, w - inset, h - inset],
        radius=int(min(w, h) * 0.015),
        outline=hairline,
        width=max(1, stroke // 2),
    )

    if motif == "arch":
        aw = w * (0.48 if is_landscape else 0.78)
        ah = h * (1.05 if is_landscape else 0.62)
        cx = w * 0.5
        top_y = h * (0.14 if is_landscape else 0.05)
        d.arc([cx - aw / 2, top_y, cx + aw / 2, top_y + aw], 180, 360, fill=rgba, width=stroke)
        d.line([cx - aw / 2, top_y + aw / 2, cx - aw / 2, top_y + ah], fill=rgba, width=stroke)
        d.line([cx + aw / 2, top_y + aw / 2, cx + aw / 2, top_y + ah], fill=rgba, width=stroke)
    elif motif == "compass":
        cx, cy = w * 0.5, h * (0.58 if is_landscape else 0.62)
        for frac in (0.36, 0.50, 0.64):
            r = min(w, h) * frac
            d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=rgba, width=stroke)
        d.line([0, cy, w, cy], fill=hairline, width=max(1, stroke // 2))
        d.line([cx, 0, cx, h], fill=hairline, width=max(1, stroke // 2))
    elif motif == "botanical":
        cx = w * 0.5
        base_y = h * 0.96
        for side in (-1, 1):
            for i in range(4):
                rx = w * (0.14 + i * 0.08) * side
                ry = h * (0.28 + i * 0.10)
                bbox = sorted([cx, cx + rx])
                d.arc(
                    [bbox[0] - abs(rx) * 0.4, base_y - ry, bbox[1] + abs(rx) * 0.4, base_y + ry * 0.2],
                    200 if side < 0 else 250,
                    310 if side < 0 else 350,
                    fill=rgba,
                    width=stroke,
                )
    elif motif == "horizon":
        for i in range(5):
            y = h * (0.14 + i * 0.055)
            d.line([w * 0.08, y, w * 0.92, y], fill=hairline, width=max(1, stroke // 2))

    return Image.alpha_composite(base.convert("RGBA"), layer).convert("RGB")


# ---------------------------------------------------------------------------
# Status Bar Icons (drawn crisp at supersampled resolution)
# ---------------------------------------------------------------------------

def _draw_asymmetric_rounded_rect(
    draw: ImageDraw.ImageDraw,
    box: Tuple[float, float, float, float],
    radii: Tuple[float, float, float, float],  # (tl, tr, br, bl)
    fill=None,
    outline=None,
    width: int = 1,
) -> None:
    """Draw a rounded rectangle with independent corner radii."""
    x0, y0, x1, y1 = box
    tl, tr, br, bl = radii
    pts = []
    # Top-left arc (180 -> 270)
    for i in range(17):
        a = math.radians(180 + (90 * i / 16))
        pts.append((x0 + tl + math.cos(a) * tl, y0 + tl + math.sin(a) * tl))
    # Top-right arc (270 -> 360)
    for i in range(17):
        a = math.radians(270 + (90 * i / 16))
        pts.append((x1 - tr + math.cos(a) * tr, y0 + tr + math.sin(a) * tr))
    # Bottom-right arc (0 -> 90)
    for i in range(17):
        a = math.radians(0 + (90 * i / 16))
        pts.append((x1 - br + math.cos(a) * br, y1 - br + math.sin(a) * br))
    # Bottom-left arc (90 -> 180)
    for i in range(17):
        a = math.radians(90 + (90 * i / 16))
        pts.append((x0 + bl + math.cos(a) * bl, y1 - bl + math.sin(a) * bl))
    if fill is not None:
        draw.polygon(pts, fill=fill)
    if outline is not None:
        draw.line(pts + [pts[0]], fill=outline, width=width, joint="curve")


def _draw_duo_status_ring(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    radius: float,
    color: Tuple[int, int, int, int],
) -> None:
    """Draw iOS 27 Duo's compact circular battery arc + Wi-Fi + signal dots."""
    stroke = max(2, int(radius * 0.13))
    # Battery arc around top/sides (leaving bottom open for signal dots)
    draw.arc(
        [cx - radius, cy - radius, cx + radius, cy + radius],
        142,
        398,
        fill=color,
        width=stroke,
    )
    # Wi-Fi arcs centered slightly above middle
    wcy = cy + radius * 0.18
    for frac in (0.62, 0.40):
        r = radius * frac
        draw.arc([cx - r, wcy - r, cx + r, wcy + r], 222, 318, fill=color, width=stroke)
    dot_r = max(1.5, stroke * 0.85)
    draw.ellipse([cx - dot_r, wcy - dot_r, cx + dot_r, wcy + dot_r], fill=color)
    # 4 cellular signal dots along the bottom opening
    dr = max(1.5, radius * 0.085)
    for idx, deg in enumerate((122, 102, 82, 62)):
        a = math.radians(deg)
        dx = cx + math.cos(a) * (radius * 0.88)
        dy = cy + math.sin(a) * (radius * 0.88)
        alpha = color[3] if idx < 3 else int(color[3] * 0.45)
        draw.ellipse([dx - dr, dy - dr, dx + dr, dy + dr], fill=(color[0], color[1], color[2], alpha))


def draw_status_bar(
    canvas: Image.Image,
    screen_box: Tuple[int, int, int, int],
    kind: str,
    left_tone: str,
    right_tone: str,
) -> Image.Image:
    """Draw minimal 9:41 clock + signal/wifi/battery inside the screen box."""
    x0, y0, x1, y1 = screen_box
    sw = x1 - x0
    sh = y1 - y0
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    tone_map = {
        "dark": (31, 27, 23, 240),
        "light": (250, 245, 236, 245),
    }
    lc = tone_map[left_tone]
    rc = tone_map[right_tone]

    if kind == "iphone":
        bar_h = int(sh * 0.062)
        cy = y0 + int(bar_h * 0.50)
        font_size = max(16, int(sw * 0.041))
        time_x = x0 + int(sw * 0.085)
        right_edge = x1 - int(sw * 0.072)
        # Dynamic Island pill
        di_w = int(sw * 0.295)
        di_h = int(bar_h * 0.56)
        di_x0 = x0 + (sw - di_w) // 2
        di_y0 = cy - di_h // 2
        d.rounded_rectangle([di_x0, di_y0, di_x0 + di_w, di_y0 + di_h], radius=di_h // 2, fill=(10, 10, 10, 255))
        # Subtle lens glint inside Dynamic Island
        lens_r = max(3, int(di_h * 0.22))
        lens_cx = di_x0 + di_w - int(di_h * 0.62)
        d.ellipse([lens_cx - lens_r, cy - lens_r, lens_cx + lens_r, cy + lens_r], fill=(28, 34, 48, 255))
    elif kind == "android_phone":
        bar_h = int(sh * 0.042)
        cy = y0 + int(bar_h * 0.54)
        font_size = max(15, int(sw * 0.036))
        time_x = x0 + int(sw * 0.068)
        right_edge = x1 - int(sw * 0.065)
        # Subtle punch-hole camera
        hole_r = max(5, int(sw * 0.022))
        cx = x0 + sw // 2
        d.ellipse([cx - hole_r, cy - hole_r, cx + hole_r, cy + hole_r], fill=(12, 12, 14, 255))
        d.ellipse([cx - hole_r // 2, cy - hole_r // 2, cx + hole_r // 2, cy + hole_r // 2], fill=(28, 34, 46, 255))
    elif kind == "duo_outer":
        # Authentic iPhone Duo outer vertical rail on the top-right corner:
        # circular camera cutout, stacked 9:41 clock, and circular Wi-Fi/battery/signal gauge.
        rail_cx = x1 - int(sw * 0.095)
        cam_r = int(sw * 0.046)
        cam_cy = y0 + int(sh * 0.082)
        font_size = max(16, int(sw * 0.036))

        # Subtle frosted pill behind camera/clock/gauge matching light vs dark app chrome
        pill_pad_x = int(sw * 0.062)
        pill_y0 = cam_cy - cam_r - int(sw * 0.025)
        ring_r = int(sw * 0.056)
        clock_y = cam_cy + cam_r + int(sw * 0.032)
        ring_cy = clock_y + int(font_size * 1.45) + ring_r
        pill_y1 = ring_cy + ring_r + int(sw * 0.028)
        # Only paint soft backing on light screens (dark ambient lyrics look cleaner open)
        if right_tone == "dark":
            d.rounded_rectangle(
                [rail_cx - pill_pad_x, pill_y0, rail_cx + pill_pad_x, pill_y1],
                radius=pill_pad_x,
                fill=(255, 252, 247, 175),
            )

        # Front camera cutout
        d.ellipse([rail_cx - cam_r, cam_cy - cam_r, rail_cx + cam_r, cam_cy + cam_r], fill=(8, 8, 10, 255))
        lens_r = max(3, int(cam_r * 0.28))
        d.ellipse([rail_cx - lens_r, cam_cy - lens_r, rail_cx + lens_r, cam_cy + lens_r], fill=(24, 30, 44, 255))

        font = load_font("PlusJakartaSans-Bold.ttf", font_size)
        tb = d.textbbox((0, 0), "9:41", font=font)
        tw = tb[2] - tb[0]
        d.text((rail_cx - tw / 2 - tb[0], clock_y - tb[1]), "9:41", font=font, fill=rc)

        _draw_duo_status_ring(d, rail_cx, ring_cy, ring_r, rc)
        return Image.alpha_composite(canvas.convert("RGBA"), layer).convert("RGB")
    else:
        # iPad / Android tablet / iPhone Duo inner landscape
        bar_h = int(sh * 0.030)
        cy = y0 + int(bar_h * 0.54)
        font_size = max(14, int(sh * 0.017))
        time_x = x0 + int(sw * 0.022)
        right_edge = x1 - int(sw * 0.022)

    font = load_font("PlusJakartaSans-SemiBold.ttf", font_size)
    tb = d.textbbox((0, 0), "9:41", font=font)
    th = tb[3] - tb[1]
    d.text((time_x, cy - th / 2 - tb[1]), "9:41", font=font, fill=lc)

    # Right cluster: Battery, Wi-Fi arcs, Cellular bars
    icon_h = max(10, int(font_size * 0.72))
    bw = int(icon_h * 1.95)
    bh = icon_h
    bx1 = right_edge
    bx0 = bx1 - bw
    by0 = cy - bh // 2
    stroke = max(1, int(bh * 0.14))
    # Battery outline + terminal + full fill
    cap_w = max(2, int(bh * 0.18))
    d.rounded_rectangle([bx0, by0, bx1 - cap_w - 1, by0 + bh], radius=max(2, bh // 4), outline=rc, width=stroke)
    d.rectangle([bx1 - cap_w, cy - bh // 4, bx1, cy + bh // 4], fill=(rc[0], rc[1], rc[2], 180))
    pad = max(2, stroke + 1)
    d.rounded_rectangle(
        [bx0 + pad, by0 + pad, bx1 - cap_w - 1 - pad, by0 + bh - pad],
        radius=max(1, bh // 6),
        fill=rc,
    )

    # Wi-Fi icon
    wifi_cx = bx0 - int(icon_h * 1.15)
    wifi_cy = by0 + bh - max(1, stroke)
    for r_frac in (0.98, 0.64):
        r = int(icon_h * r_frac)
        d.arc([wifi_cx - r, wifi_cy - r, wifi_cx + r, wifi_cy + r], 225, 315, fill=rc, width=max(1, stroke))
    dot_r = max(1, stroke)
    d.ellipse([wifi_cx - dot_r, wifi_cy - dot_r, wifi_cx + dot_r, wifi_cy + dot_r], fill=rc)

    # Signal bars (4 ascending)
    sig_right = wifi_cx - int(icon_h * 1.05)
    bar_w = max(2, int(icon_h * 0.22))
    bar_gap = max(1, int(icon_h * 0.15))
    for i in range(4):
        h_frac = 0.35 + i * 0.21
        cur_bh = max(3, int(icon_h * h_frac))
        sx0 = sig_right - (4 - i) * (bar_w + bar_gap)
        d.rounded_rectangle(
            [sx0, by0 + bh - cur_bh, sx0 + bar_w, by0 + bh],
            radius=max(1, bar_w // 2),
            fill=rc,
        )

    # Subtle home / gesture indicator pill at bottom (none on iPhone Duo outer)
    if kind in ("iphone", "android_phone"):
        ind_w = int(sw * (0.34 if kind == "iphone" else 0.30))
        ind_h = max(3, int(sh * (0.006 if kind == "iphone" else 0.005)))
        ix0 = x0 + (sw - ind_w) // 2
        iy0 = y1 - int(sh * (0.015 if kind == "iphone" else 0.014))
        ind_color = (250, 245, 236, 150) if right_tone == "light" else (31, 27, 23, 120)
        d.rounded_rectangle([ix0, iy0, ix0 + ind_w, iy0 + ind_h], radius=ind_h // 2, fill=ind_color)

    return Image.alpha_composite(canvas.convert("RGBA"), layer).convert("RGB")


# ---------------------------------------------------------------------------
# Device Frame Rendering
# ---------------------------------------------------------------------------

def composite_device(
    canvas: Image.Image,
    raw_screen: Image.Image,
    screen_box: Tuple[int, int, int, int],
    kind: str,
    status_left: str,
    status_right: str,
) -> Image.Image:
    """Place raw_screen inside a crisp platform-matched bezel with shadow."""
    x0, y0, x1, y1 = screen_box
    sw, sh = x1 - x0, y1 - y0
    w, h = canvas.size

    if kind == "duo_outer":
        # Authentic asymmetric iPhone Duo folded hardware frame:
        # left vertical hinge spine + tiny left radii; large sweeping right radii.
        bezel = max(14, int(sw * 0.028))
        hinge_w = max(10, int(sw * 0.022))
        r_left = max(12, int(sw * 0.030))
        r_right = int(sw * 0.175)
        screen_radii = (r_left, r_right, r_right, r_left)
        frame_radii = (r_left + bezel * 0.65, r_right + bezel, r_right + bezel, r_left + bezel * 0.65)
        body_color = (34, 32, 30)
        rim_color = (104, 98, 92, 220)
        inner_rim = (10, 9, 8, 255)
        shadow_offset = (0, int(sh * 0.022))
        shadow_blur = int(sw * 0.070)
        shadow_alpha = 100

        fx0 = x0 - bezel * 0.72
        fy0 = y0 - bezel
        fx1 = x1 + bezel
        fy1 = y1 + bezel
        hx0 = fx0 - hinge_w

        # Multi-layer drop shadow
        shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        sd = ImageDraw.Draw(shadow)
        ox, oy = shadow_offset
        _draw_asymmetric_rounded_rect(
            sd, (hx0 + ox, fy0 + oy, fx1 + ox, fy1 + oy), frame_radii, fill=(12, 9, 7, shadow_alpha)
        )
        shadow = shadow.filter(ImageFilter.GaussianBlur(radius=shadow_blur))

        contact = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        cd = ImageDraw.Draw(contact)
        _draw_asymmetric_rounded_rect(
            cd, (hx0, fy0 + max(4, oy // 3), fx1, fy1 + max(4, oy // 3)), frame_radii, fill=(10, 8, 6, shadow_alpha // 2)
        )
        contact = contact.filter(ImageFilter.GaussianBlur(radius=max(6, shadow_blur // 3)))

        out = Image.alpha_composite(canvas.convert("RGBA"), shadow)
        out = Image.alpha_composite(out, contact)

        # Chassis + left hinge spine + subtle top/right buttons
        frame_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        fd = ImageDraw.Draw(frame_layer)

        # Hinge spine peeking out along the straight left edge
        spine_pad = int(sh * 0.012)
        fd.rounded_rectangle(
            [hx0, fy0 + spine_pad, fx0 + bezel * 0.5, fy1 - spine_pad],
            radius=max(4, hinge_w // 2),
            fill=(54, 52, 50, 255),
        )
        # Right side power button
        bw = max(4, int(bezel * 0.30))
        fd.rounded_rectangle(
            [fx1 - 2, fy0 + int((fy1 - fy0) * 0.30), fx1 + bw, fy0 + int((fy1 - fy0) * 0.43)],
            radius=bw,
            fill=(62, 58, 54, 255),
        )
        # Top edge volume buttons
        bh = max(4, int(bezel * 0.25))
        fd.rounded_rectangle(
            [fx0 + int((fx1 - fx0) * 0.42), fy0 - bh, fx0 + int((fx1 - fx0) * 0.54), fy0 + 2],
            radius=bh,
            fill=(62, 58, 54, 255),
        )
        fd.rounded_rectangle(
            [fx0 + int((fx1 - fx0) * 0.57), fy0 - bh, fx0 + int((fx1 - fx0) * 0.69), fy0 + 2],
            radius=bh,
            fill=(62, 58, 54, 255),
        )

        # Main asymmetric bezel
        _draw_asymmetric_rounded_rect(fd, (fx0, fy0, fx1, fy1), frame_radii, fill=body_color)
        _draw_asymmetric_rounded_rect(
            fd, (fx0, fy0, fx1, fy1), frame_radii, outline=rim_color, width=max(2, int(bezel * 0.14))
        )
        _draw_asymmetric_rounded_rect(
            fd, (x0 - 2, y0 - 2, x1 + 2, y1 + 2), tuple(r + 2 for r in screen_radii), outline=inner_rim, width=2
        )
        out = Image.alpha_composite(out, frame_layer)

        # Supersampled asymmetric corner mask for screen
        resized = raw_screen.convert("RGB").resize((sw, sh), Image.Resampling.LANCZOS)
        ms = 2
        mask = Image.new("L", (sw * ms, sh * ms), 0)
        md = ImageDraw.Draw(mask)
        _draw_asymmetric_rounded_rect(
            md,
            (0, 0, sw * ms - 1, sh * ms - 1),
            tuple(r * ms for r in screen_radii),
            fill=255,
        )
        mask = mask.resize((sw, sh), Image.Resampling.LANCZOS)
        out.paste(resized, (x0, y0), mask)

        return draw_status_bar(out.convert("RGB"), screen_box, kind, status_left, status_right)

    if kind == "iphone":
        bezel = max(12, int(sw * 0.029))
        screen_radius = int(sw * 0.128)
        frame_radius = screen_radius + bezel
        body_color = (26, 23, 21)
        rim_color = (82, 74, 66, 200)
        inner_rim = (12, 10, 9, 255)
        shadow_offset = (0, int(sh * 0.020))
        shadow_blur = int(sw * 0.075)
        shadow_alpha = 95
    elif kind == "android_phone":
        bezel = max(10, int(sw * 0.024))
        screen_radius = int(sw * 0.088)
        frame_radius = screen_radius + bezel
        body_color = (24, 22, 21)
        rim_color = (76, 70, 64, 185)
        inner_rim = (10, 10, 10, 255)
        shadow_offset = (0, int(sh * 0.020))
        shadow_blur = int(sw * 0.072)
        shadow_alpha = 95
    elif kind == "duo_outer":
        bezel = max(12, int(sw * 0.025))
        screen_radius = int(sw * 0.075)
        frame_radius = screen_radius + bezel
        body_color = (26, 23, 21)
        rim_color = (88, 80, 72, 205)
        inner_rim = (12, 10, 9, 255)
        shadow_offset = (0, int(sh * 0.020))
        shadow_blur = int(sw * 0.068)
        shadow_alpha = 95
    elif kind in ("ipad", "duo_inner"):
        bezel = max(18, int(sh * 0.036))
        screen_radius = int(sh * 0.032)
        frame_radius = screen_radius + bezel
        body_color = (28, 26, 24)
        rim_color = (96, 88, 80, 210)
        inner_rim = (14, 12, 11, 255)
        shadow_offset = (0, int(sh * 0.028))
        shadow_blur = int(sh * 0.068)
        shadow_alpha = 100
    else:  # android_tablet
        bezel = max(14, int(sh * 0.030))
        screen_radius = int(sh * 0.028)
        frame_radius = screen_radius + bezel
        body_color = (24, 23, 22)
        rim_color = (84, 78, 72, 195)
        inner_rim = (10, 10, 10, 255)
        shadow_offset = (0, int(sh * 0.028))
        shadow_blur = int(sh * 0.068)
        shadow_alpha = 100

    fx0, fy0, fx1, fy1 = x0 - bezel, y0 - bezel, x1 + bezel, y1 + bezel

    # Multi-layer soft shadow
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    ox, oy = shadow_offset
    sd.rounded_rectangle(
        [fx0 + ox, fy0 + oy, fx1 + ox, fy1 + oy],
        radius=frame_radius,
        fill=(12, 9, 7, shadow_alpha),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=shadow_blur))

    # Tighter contact shadow
    contact = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cd = ImageDraw.Draw(contact)
    cd.rounded_rectangle(
        [fx0, fy0 + max(4, oy // 3), fx1, fy1 + max(4, oy // 3)],
        radius=frame_radius,
        fill=(10, 8, 6, shadow_alpha // 2),
    )
    contact = contact.filter(ImageFilter.GaussianBlur(radius=max(6, shadow_blur // 3)))

    out = Image.alpha_composite(canvas.convert("RGBA"), shadow)
    out = Image.alpha_composite(out, contact)

    # Device chassis body
    frame_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(frame_layer)

    # Subtle side buttons for phones
    if kind in ("iphone", "android_phone"):
        bw = max(3, int(bezel * 0.28))
        # Power button right
        fd.rounded_rectangle(
            [fx1 - 1, fy0 + int((fy1 - fy0) * 0.28), fx1 + bw, fy0 + int((fy1 - fy0) * 0.39)],
            radius=bw,
            fill=(56, 50, 46, 255),
        )
        # Volume buttons left
        fd.rounded_rectangle(
            [fx0 - bw, fy0 + int((fy1 - fy0) * 0.22), fx0 + 1, fy0 + int((fy1 - fy0) * 0.29)],
            radius=bw,
            fill=(56, 50, 46, 255),
        )
        fd.rounded_rectangle(
            [fx0 - bw, fy0 + int((fy1 - fy0) * 0.31), fx0 + 1, fy0 + int((fy1 - fy0) * 0.38)],
            radius=bw,
            fill=(56, 50, 46, 255),
        )

    fd.rounded_rectangle([fx0, fy0, fx1, fy1], radius=frame_radius, fill=body_color)
    fd.rounded_rectangle(
        [fx0, fy0, fx1, fy1],
        radius=frame_radius,
        outline=rim_color,
        width=max(2, int(bezel * 0.14)),
    )
    fd.rounded_rectangle(
        [x0 - 2, y0 - 2, x1 + 2, y1 + 2],
        radius=screen_radius + 2,
        outline=inner_rim,
        width=2,
    )

    # Tablet front camera dot on top bezel (hidden under-display on iPhone Duo inner)
    if kind in ("ipad", "android_tablet"):
        cam_r = max(3, int(bezel * 0.14))
        cx = (fx0 + fx1) // 2
        cy = (fy0 + y0) // 2
        fd.ellipse([cx - cam_r, cy - cam_r, cx + cam_r, cy + cam_r], fill=(10, 10, 12, 255))
        fd.ellipse([cx - cam_r // 2, cy - cam_r // 2, cx + cam_r // 2, cy + cam_r // 2], fill=(38, 48, 66, 255))

    out = Image.alpha_composite(out, frame_layer)

    # High-quality screen resize & smooth rounded mask (2x mask anti-aliasing)
    raw_rgb = raw_screen.convert("RGB")
    if kind in ("ipad", "android_tablet", "duo_inner"):
        # Extend the top edge seamlessly into a slim dedicated status-bar strip
        # so the 9:41 clock & system icons never touch Zone 3's top-right buttons.
        strip_h = max(24, int(raw_rgb.height * 0.030))
        extended = Image.new("RGB", (raw_rgb.width, raw_rgb.height + strip_h))
        top_row = raw_rgb.crop((0, 0, raw_rgb.width, 1)).resize(
            (raw_rgb.width, strip_h), Image.Resampling.NEAREST
        )
        extended.paste(top_row, (0, 0))
        extended.paste(raw_rgb, (0, strip_h))
        raw_rgb = extended

    resized = raw_rgb.resize((sw, sh), Image.Resampling.LANCZOS)
    mask_scale = 2
    mask = Image.new("L", (sw * mask_scale, sh * mask_scale), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle(
        [0, 0, sw * mask_scale - 1, sh * mask_scale - 1],
        radius=screen_radius * mask_scale,
        fill=255,
    )
    mask = mask.resize((sw, sh), Image.Resampling.LANCZOS)
    out.paste(resized, (x0, y0), mask)

    out_rgb = draw_status_bar(out.convert("RGB"), screen_box, kind, status_left, status_right)
    return out_rgb


# ---------------------------------------------------------------------------
# Slide Builders
# ---------------------------------------------------------------------------

@dataclass(frozen=True)
class ExportTarget:
    store: str
    folder: str
    size: Tuple[int, int]
    raw_source: str
    kind: str  # iphone | android_phone | ipad | android_tablet
    config_key: str  # slides_phone | slides_tablet


TARGETS = [
    ExportTarget("apple", "iphone_6.3", (1206, 2622), "iphone", "iphone", "slides_phone"),
    ExportTarget("apple", "iphone_duo_outer", (1398, 2034), "iphone_duo_outer", "duo_outer", "slides_phone"),
    ExportTarget("apple", "iphone_duo_inner", (2853, 2007), "iphone_duo_inner", "duo_inner", "slides_tablet"),
    ExportTarget("apple", "ipad_13", (2752, 2064), "ipad", "ipad", "slides_tablet"),
    ExportTarget("google_play", "phone", (1080, 1920), "android_phone", "android_phone", "slides_phone"),
    ExportTarget("google_play", "tablet_7in", (1920, 1080), "android_tablet", "android_tablet", "slides_tablet"),
    ExportTarget("google_play", "tablet_10in", (2560, 1440), "android_tablet", "android_tablet", "slides_tablet"),
]


def render_slide(target: ExportTarget, slide: dict, index: int) -> Image.Image:
    w, h = target.size
    is_landscape = w > h
    theme = THEMES[slide["theme"]]

    bg = make_vertical_gradient((w, h), theme["bg_top"], theme["bg_bottom"])
    glow_cy = h * (0.64 if not is_landscape else 0.62)
    bg = add_radial_glow(bg, (w * 0.5, glow_cy), min(w, h) * 0.62, theme["glow"])
    bg = draw_background_motif(bg, slide["motif"], theme["motif_rgba"], is_landscape)
    bg = add_subtle_grain(bg, alpha=theme["grain_alpha"], seed=100 + index)

    draw = ImageDraw.Draw(bg)

    if not is_landscape:
        # Phone portrait layout: generous editorial header + bold upright phone bezel
        raw_path = RAW_DIR / target.raw_source / f"{slide['id']}.png"
        raw = Image.open(raw_path)
        raw_aspect = raw.height / raw.width

        head_size = int(w * (0.092 if target.kind == "iphone" else (0.078 if target.kind == "duo_outer" else 0.088)))
        sub_size = int(w * (0.036 if target.kind == "iphone" else (0.031 if target.kind == "duo_outer" else 0.035)))
        headline = slide["headline"].replace("\n", " ") if target.kind == "duo_outer" else slide["headline"]
        head_font = load_font("Newsreader-SemiBold.ttf", head_size)
        # Auto-fit headline cleanly within 86% of canvas width so long lines never clip
        max_head_w = w * 0.86
        while head_size > 24:
            widest = max(
                (draw.textbbox((0, 0), ln, font=head_font)[2] - draw.textbbox((0, 0), ln, font=head_font)[0])
                for ln in headline.split("\n")
            )
            if widest <= max_head_w:
                break
            head_size -= 2
            head_font = load_font("Newsreader-SemiBold.ttf", head_size)
        sub_font = load_font("PlusJakartaSans-Medium.ttf", sub_size)

        top_pad = int(h * (0.072 if target.kind == "iphone" else (0.056 if target.kind == "duo_outer" else 0.062)))
        after_head = draw_centered_text(
            draw, headline, head_font, theme["headline"], w / 2, top_pad, line_spacing=1.06
        )

        # Delicate gold ornamental rule
        rule_y = after_head + int(h * 0.011)
        rule_hw = int(w * 0.065)
        rule_w = max(2, int(w * 0.0028))
        draw.line([w / 2 - rule_hw, rule_y, w / 2 + rule_hw, rule_y], fill=theme["accent_soft"], width=rule_w)

        subtitle = wrap_text(draw, slide["subtitle"], sub_font, w * 0.78)
        after_sub = draw_centered_text(
            draw, subtitle, sub_font, theme["subtitle"], w / 2, rule_y + int(h * 0.015), line_spacing=1.22
        )

        # Size phone screen to fit comfortably between subtitle and bottom edge
        avail_top = after_sub + int(h * (0.036 if target.kind == "duo_outer" else 0.044))
        bottom_margin = int(h * (0.040 if target.kind == "duo_outer" else 0.042))
        avail_h = h - avail_top - bottom_margin
        max_w = int(w * (0.76 if target.kind == "iphone" else (0.72 if target.kind == "duo_outer" else 0.67)))
        # Account for bezel + slight bottom breathing room
        screen_w = max_w
        screen_h = int(screen_w * raw_aspect)
        bezel_est = int(screen_w * 0.029)
        if screen_h + bezel_est * 2 > avail_h:
            screen_h = int(avail_h - bezel_est * 2)
            screen_w = int(screen_h / raw_aspect)
        sx0 = (w - screen_w) // 2
        sy0 = int(avail_top + (avail_h - screen_h) / 2)
        # Keep phone slightly higher from very bottom edge if tall
        bg = composite_device(
            bg,
            raw,
            (sx0, sy0, sx0 + screen_w, sy0 + screen_h),
            target.kind,
            slide["status_left"],
            slide["status_right"],
        )
    else:
        # Tablet landscape layout: refined centered top copy + wide landscape tablet
        raw_path = RAW_DIR / target.raw_source / f"{slide['id']}.png"
        raw = Image.open(raw_path)
        raw_aspect = raw.width / raw.height

        head_size = int(h * (0.068 if target.kind in ("ipad", "duo_inner") else 0.072))
        sub_size = int(h * (0.027 if target.kind in ("ipad", "duo_inner") else 0.028))
        head_font = load_font("Newsreader-SemiBold.ttf", head_size)
        sub_font = load_font("PlusJakartaSans-Medium.ttf", sub_size)

        top_pad = int(h * 0.056)
        headline = slide["headline"].replace("\n", " ")
        after_head = draw_centered_text(
            draw, headline, head_font, theme["headline"], w / 2, top_pad, line_spacing=1.08
        )
        rule_y = after_head + int(h * 0.010)
        rule_hw = int(w * 0.036)
        draw.line([w / 2 - rule_hw, rule_y, w / 2 + rule_hw, rule_y], fill=theme["accent_soft"], width=max(2, int(h * 0.0022)))

        after_sub = draw_centered_text(
            draw, slide["subtitle"], sub_font, theme["subtitle"], w / 2, rule_y + int(h * 0.014), line_spacing=1.2
        )

        avail_top = after_sub + int(h * 0.040)
        bottom_margin = int(h * 0.056)
        avail_h = h - avail_top - bottom_margin
        avail_w = int(w * (0.86 if target.kind in ("ipad", "duo_inner") else 0.84))

        bezel_est = int(avail_h * 0.034)
        max_screen_h = avail_h - bezel_est * 2
        max_screen_w = avail_w - bezel_est * 2

        if max_screen_w / max_screen_h > raw_aspect:
            screen_h = int(max_screen_h)
            screen_w = int(screen_h * raw_aspect)
        else:
            screen_w = int(max_screen_w)
            screen_h = int(screen_w / raw_aspect)

        sx0 = (w - screen_w) // 2
        sy0 = int(avail_top + (avail_h - screen_h) / 2)
        bg = composite_device(
            bg,
            raw,
            (sx0, sy0, sx0 + screen_w, sy0 + screen_h),
            target.kind,
            slide["status_left"],
            slide["status_right"],
        )

    return bg.convert("RGB")


# ---------------------------------------------------------------------------
# Warm-Editorial Google Play Feature Graphic Candidate (1024 x 500)
# ---------------------------------------------------------------------------

def draw_mini_book_cover(
    size: Tuple[int, int],
    title: str,
    subtitle: str,
    primary: Tuple[int, int, int],
    secondary: Tuple[int, int, int],
    foil: Tuple[int, int, int],
    motif: str,
) -> Image.Image:
    w, h = size
    # Supersample 2x for sharp rotation
    sw, sh = w * 2, h * 2
    img = make_vertical_gradient((sw, sh), primary, secondary).convert("RGBA")
    d = ImageDraw.Draw(img)

    # Spine crease
    spine_x = int(sw * 0.095)
    d.line([spine_x, 0, spine_x, sh], fill=(0, 0, 0, 90), width=4)
    d.line([spine_x + 4, 0, spine_x + 4, sh], fill=(255, 248, 232, 36), width=2)

    # Double hairline foil frame
    m1 = int(sw * 0.075)
    d.rounded_rectangle([m1 + 8, m1, sw - m1, sh - m1], radius=10, outline=(*foil, 88), width=3)
    m2 = m1 + 10
    d.rounded_rectangle([m2 + 8, m2, sw - m2, sh - m2], radius=6, outline=(*foil, 44), width=2)

    # Subtle geometric motif watermark
    mw = int(sw * 0.44)
    cx, cy = int(sw * 0.52), int(sh * 0.37)
    if motif == "arch":
        d.arc([cx - mw // 2, cy - mw // 2, cx + mw // 2, cy + mw // 2], 180, 360, fill=(*foil, 55), width=4)
        d.line([cx - mw // 2, cy, cx - mw // 2, cy + int(mw * 0.45)], fill=(*foil, 55), width=4)
        d.line([cx + mw // 2, cy, cx + mw // 2, cy + int(mw * 0.45)], fill=(*foil, 55), width=4)
    elif motif == "compass":
        r = mw // 2
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(*foil, 55), width=4)
        d.line([cx, cy - r - 12, cx, cy + r + 12], fill=(*foil, 42), width=3)
        d.line([cx - r - 12, cy, cx + r + 12, cy], fill=(*foil, 42), width=3)
    else:
        for i in range(3):
            r = mw // 2 - i * 16
            d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(*foil, 48), width=3)

    # Title + subtitle
    t_font = load_font("Newsreader-SemiBold.ttf", int(sw * 0.145))
    s_font = load_font("PlusJakartaSans-SemiBold.ttf", int(sw * 0.056))
    ink = (250, 245, 236)
    tb = d.textbbox((0, 0), title, font=t_font)
    tw = tb[2] - tb[0]
    d.text((sw * 0.52 - tw / 2 - tb[0], sh * 0.58), title, font=t_font, fill=ink)

    rule_y = int(sh * 0.72)
    d.line([sw * 0.42, rule_y, sw * 0.62, rule_y], fill=(*foil, 150), width=3)

    sb = d.textbbox((0, 0), subtitle.upper(), font=s_font)
    sw_t = sb[2] - sb[0]
    d.text((sw * 0.52 - sw_t / 2 - sb[0], sh * 0.76), subtitle.upper(), font=s_font, fill=(*foil, 225))

    # Rounded corner mask
    mask = Image.new("L", (sw, sh), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle([0, 0, sw - 1, sh - 1], radius=24, fill=255)
    out = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out.resize((w, h), Image.Resampling.LANCZOS)


def _composite_fanned_covers(
    rgba: Image.Image,
    *,
    center_x: int,
    top_y: int,
    center_size: Tuple[int, int],
    side_size: Tuple[int, int],
    spread_x: int,
    side_dy: int,
    angle: float,
    shadow_blur: int,
) -> None:
    cw, ch = center_size
    sw, sh = side_size
    covers = [
        {
            "title": "1 John",
            "subtitle": "Word of Life",
            "primary": (36, 59, 85),
            "secondary": (19, 32, 49),
            "foil": (212, 163, 89),
            "motif": "compass",
            "angle": angle,
            "size": (sw, sh),
            "cx": center_x - spread_x,
            "cy": top_y + side_dy + sh // 2,
        },
        {
            "title": "Jude",
            "subtitle": "Contend",
            "primary": (47, 74, 60),
            "secondary": (24, 41, 32),
            "foil": (196, 155, 102),
            "motif": "botanical",
            "angle": -angle,
            "size": (sw, sh),
            "cx": center_x + spread_x,
            "cy": top_y + side_dy + sh // 2,
        },
        {
            "title": "Philippians",
            "subtitle": "Epistle of Joy",
            "primary": (125, 50, 56),
            "secondary": (70, 24, 29),
            "foil": (201, 164, 97),
            "motif": "arch",
            "angle": 0,
            "size": (cw, ch),
            "cx": center_x,
            "cy": top_y + ch // 2,
        },
    ]

    sh_pad = shadow_blur * 3
    for c in covers:
        cover_img = draw_mini_book_cover(
            c["size"],
            c["title"],
            c["subtitle"],
            c["primary"],
            c["secondary"],
            c["foil"],
            c["motif"],
        )
        rotated = cover_img.rotate(c["angle"], resample=Image.Resampling.BICUBIC, expand=True)
        alpha_ch = rotated.getchannel("A")
        sh_img = Image.new("RGBA", rotated.size, (10, 6, 6, 130))
        sh_img.putalpha(alpha_ch.point(lambda a: int(a * 0.45)))
        sh_canvas = Image.new(
            "RGBA",
            (rotated.width + sh_pad * 2, rotated.height + sh_pad * 2),
            (0, 0, 0, 0),
        )
        sh_canvas.paste(sh_img, (sh_pad, sh_pad + max(6, shadow_blur // 2)))
        sh_canvas = sh_canvas.filter(ImageFilter.GaussianBlur(radius=shadow_blur))
        px = c["cx"] - rotated.width // 2
        py = c["cy"] - rotated.height // 2
        rgba.alpha_composite(sh_canvas, (px - sh_pad, py - sh_pad))
        rgba.alpha_composite(rotated, (px, py))


def generate_feature_graphic(out_path: Path) -> None:
    w, h = 1024, 500
    bg = make_vertical_gradient((w, h), (98, 34, 41), (36, 15, 19))
    bg = add_radial_glow(bg, (w * 0.74, h * 0.52), 340, (214, 168, 96, 62))
    bg = add_radial_glow(bg, (w * 0.15, h * 0.2), 260, (139, 58, 58, 52))
    bg = add_subtle_grain(bg, alpha=9, seed=7)

    rgba = bg.convert("RGBA")
    d = ImageDraw.Draw(rgba)

    # Fine double-hairline editorial frame
    d.rounded_rectangle([20, 20, w - 20, h - 20], radius=12, outline=(218, 182, 112, 58), width=1)
    d.rounded_rectangle([26, 26, w - 26, h - 26], radius=8, outline=(218, 182, 112, 28), width=1)

    # Subtle smooth background arch behind covers (2x supersampled)
    arch_layer = Image.new("RGBA", (w * 2, h * 2), (0, 0, 0, 0))
    ad = ImageDraw.Draw(arch_layer)
    ax, ay = 730 * 2, 275 * 2
    ad.arc(
        [ax - 238 * 2, ay - 238 * 2, ax + 238 * 2, ay + 238 * 2],
        180,
        360,
        fill=(222, 186, 118, 42),
        width=3,
    )
    rgba.alpha_composite(arch_layer.resize((w, h), Image.Resampling.LANCZOS))

    # Left typography
    eyebrow_font = load_font("PlusJakartaSans-SemiBold.ttf", 13)
    title_font = load_font("Newsreader-SemiBold.ttf", 66)
    sub_font = load_font("PlusJakartaSans-Regular.ttf", 20)

    tx = 64
    d.text((tx, 114), "BEREAN STANDARD BIBLE", font=eyebrow_font, fill=(218, 182, 112))
    d.text((tx, 146), "Scripture", font=title_font, fill=(250, 245, 236))
    d.text((tx, 212), "Songs", font=title_font, fill=(250, 245, 236))
    d.line([tx, 300, tx + 86, 300], fill=(218, 182, 112), width=2)
    d.text(
        (tx, 322),
        "Put the Bible to music with synced\nscrolling lyrics & offline listening.",
        font=sub_font,
        fill=(232, 219, 198),
        spacing=8,
    )

    _composite_fanned_covers(
        rgba,
        center_x=730,
        top_y=116,
        center_size=(168, 214),
        side_size=(152, 194),
        spread_x=168,
        side_dy=34,
        angle=8,
        shadow_blur=14,
    )

    final = rgba.convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, format="PNG", compress_level=6)
    validate_png(out_path, (1024, 500))


def generate_apple_header(out_path: Path) -> None:
    """App Store Connect Product Page Header — 3840x1646 (21:9), opaque RGB PNG."""
    w, h = 3840, 1646
    bg = make_vertical_gradient((w, h), (102, 36, 43), (34, 14, 18))
    bg = add_radial_glow(bg, (w * 0.72, h * 0.54), 1180, (214, 168, 96, 66))
    bg = add_radial_glow(bg, (w * 0.18, h * 0.25), 920, (139, 58, 58, 54))
    bg = add_subtle_grain(bg, alpha=9, seed=19)

    rgba = bg.convert("RGBA")
    d = ImageDraw.Draw(rgba)

    # Double-hairline editorial frame
    d.rounded_rectangle([68, 68, w - 68, h - 68], radius=36, outline=(218, 182, 112, 62), width=3)
    d.rounded_rectangle([90, 90, w - 90, h - 90], radius=24, outline=(218, 182, 112, 30), width=2)

    # Subtle background arch behind covers
    arch_center_x = 2720
    arch_r = 860
    arch_cy = 960
    d.arc(
        [arch_center_x - arch_r, arch_cy - arch_r, arch_center_x + arch_r, arch_cy + arch_r],
        180,
        360,
        fill=(222, 186, 118, 44),
        width=5,
    )

    # Left typography (kept well inside safe margins for header crops)
    eyebrow_font = load_font("PlusJakartaSans-SemiBold.ttf", 48)
    title_font = load_font("Newsreader-SemiBold.ttf", 248)
    sub_font = load_font("PlusJakartaSans-Regular.ttf", 72)

    tx = 240
    d.text((tx, 340), "BEREAN STANDARD BIBLE", font=eyebrow_font, fill=(218, 182, 112))
    d.text((tx, 432), "Scripture", font=title_font, fill=(250, 245, 236))
    d.text((tx, 680), "Songs", font=title_font, fill=(250, 245, 236))
    d.line([tx, 1004, tx + 320, 1004], fill=(218, 182, 112), width=6)
    d.text(
        (tx, 1072),
        "Put the Bible to music with synced\nscrolling lyrics & offline listening.",
        font=sub_font,
        fill=(232, 219, 198),
        spacing=26,
    )

    _composite_fanned_covers(
        rgba,
        center_x=arch_center_x,
        top_y=360,
        center_size=(620, 790),
        side_size=(548, 698),
        spread_x=610,
        side_dy=120,
        angle=8,
        shadow_blur=42,
    )

    final = rgba.convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, format="PNG", compress_level=6)
    validate_png(out_path, (w, h), max_mb=15.0)


def generate_apple_search_results(out_path: Path) -> None:
    """App Store Connect Search Results Asset — 3840x2560 (3:2), opaque RGB PNG."""
    w, h = 3840, 2560
    bg = make_vertical_gradient((w, h), (102, 36, 43), (32, 13, 17))
    bg = add_radial_glow(bg, (w * 0.5, h * 0.64), 1480, (214, 168, 96, 68))
    bg = add_radial_glow(bg, (w * 0.5, h * 0.16), 980, (139, 58, 58, 48))
    bg = add_subtle_grain(bg, alpha=9, seed=29)

    rgba = bg.convert("RGBA")
    d = ImageDraw.Draw(rgba)

    # Double-hairline editorial frame
    d.rounded_rectangle([80, 80, w - 80, h - 80], radius=42, outline=(218, 182, 112, 62), width=3)
    d.rounded_rectangle([106, 106, w - 106, h - 106], radius=28, outline=(218, 182, 112, 30), width=2)

    # Centered arch framing the fanned trio cleanly below the subtitle
    arch_r = 1040
    arch_cx = w // 2
    arch_cy = 1960
    d.arc(
        [arch_cx - arch_r, arch_cy - arch_r, arch_cx + arch_r, arch_cy + arch_r],
        180,
        360,
        fill=(222, 186, 118, 42),
        width=5,
    )

    # Centered top editorial lockup
    eyebrow_font = load_font("PlusJakartaSans-SemiBold.ttf", 52)
    title_font = load_font("Newsreader-SemiBold.ttf", 268)
    sub_font = load_font("PlusJakartaSans-Medium.ttf", 78)

    y_after_eye = draw_centered_text(d, "BEREAN STANDARD BIBLE", eyebrow_font, (218, 182, 112), w / 2, 236)
    y_after_title = draw_centered_text(d, "Scripture Songs", title_font, (250, 245, 236), w / 2, y_after_eye + 26)
    rule_y = y_after_title + 30
    d.line([w / 2 - 180, rule_y, w / 2 + 180, rule_y], fill=(218, 182, 112), width=6)
    draw_centered_text(
        d,
        "The Bible set to music with synced lyrics & offline listening",
        sub_font,
        (232, 219, 198),
        w / 2,
        rule_y + 44,
    )

    _composite_fanned_covers(
        rgba,
        center_x=w // 2,
        top_y=1020,
        center_size=(820, 1044),
        side_size=(710, 904),
        spread_x=835,
        side_dy=150,
        angle=8,
        shadow_blur=48,
    )

    final = rgba.convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, format="PNG", compress_level=6)
    validate_png(out_path, (w, h), max_mb=15.0)


# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------

def validate_png(path: Path, expected_size: Tuple[int, int], max_mb: float = 8.0) -> None:
    with Image.open(path) as im:
        assert im.format == "PNG", f"{path}: expected PNG, got {im.format}"
        assert im.mode == "RGB", f"{path}: expected opaque RGB (no alpha), got {im.mode}"
        assert im.size == expected_size, f"{path}: expected {expected_size}, got {im.size}"
    size_mb = path.stat().st_size / (1024 * 1024)
    assert size_mb < max_mb, f"{path}: file size {size_mb:.2f} MB exceeds {max_mb} MB limit"


def main() -> int:
    config = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
    total = 0

    for target in TARGETS:
        slides = config[target.config_key]
        out_folder = OUT_DIR / target.store / target.folder
        out_folder.mkdir(parents=True, exist_ok=True)
        for idx, slide in enumerate(slides, start=1):
            raw_path = RAW_DIR / target.raw_source / f"{slide['id']}.png"
            if not raw_path.exists():
                print(f"ERROR: Missing raw capture {raw_path}", file=sys.stderr)
                return 1
            img = render_slide(target, slide, idx)
            out_path = out_folder / f"{slide['id']}.png"
            img.save(out_path, format="PNG", compress_level=4)
            validate_png(out_path, target.size)
            size_kb = out_path.stat().st_size // 1024
            print(f"  OK  {out_path.relative_to(ROOT)}  {target.size[0]}x{target.size[1]} RGB  {size_kb} KB")
            total += 1

    header_path = OUT_DIR / "apple" / "header_3840x1646.png"
    generate_apple_header(header_path)
    print(f"  OK  {header_path.relative_to(ROOT)}  3840x1646 RGB  {header_path.stat().st_size // 1024} KB")

    search_path = OUT_DIR / "apple" / "search_results_3840x2560.png"
    generate_apple_search_results(search_path)
    print(f"  OK  {search_path.relative_to(ROOT)}  3840x2560 RGB  {search_path.stat().st_size // 1024} KB")

    fg_path = OUT_DIR / "google_play" / "feature_graphic_editorial.png"
    generate_feature_graphic(fg_path)
    fg_kb = fg_path.stat().st_size // 1024
    print(f"  OK  {fg_path.relative_to(ROOT)}  1024x500 RGB  {fg_kb} KB")

    print(f"\nGenerated and validated {total} screenshots + 3 editorial banners (Apple header, Apple search results, Google Play feature graphic).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
