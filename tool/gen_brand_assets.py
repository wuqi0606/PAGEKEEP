"""Generate the unified 藏页 / Pagekeep brand icon from one vector-like definition.

Approved scheme: A「折页书签」— warm red tile, cream folded page, red bookmark
placed right of the page centre (not centred).

Outputs:
  assets/brand/app_icon.png                      nav / login / in-app logo
  windows/runner/resources/app_icon.ico          Windows taskbar & shortcut icon
  android/.../mipmap-*/ic_launcher.png           legacy launcher icon
  android/.../drawable-*/ic_launcher_background.png  adaptive background
  android/.../drawable-*/ic_launcher_foreground.png  adaptive foreground
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]

# Design units are 512 x 512 (matches the approved design board).
BASE = 512
SUPERSAMPLE = 4
S = BASE * SUPERSAMPLE


def _scaled_points(points: list[tuple[float, float]]) -> list[tuple[float, float]]:
    return [(x * SUPERSAMPLE, y * SUPERSAMPLE) for x, y in points]


def _tile_mask(size: int, radius: float) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)
    pad = 8 * SUPERSAMPLE
    draw.rounded_rectangle(
        (pad, pad, size - pad, size - pad),
        radius=radius * SUPERSAMPLE,
        fill=255,
    )
    return mask


def _gradient(size: int, start: tuple[int, int, int], end: tuple[int, int, int], diag: bool = True) -> Image.Image:
    coords = np.linspace(0.0, 1.0, size, dtype=np.float32)
    if diag:
        xx, yy = np.meshgrid(coords, coords)
        t = (xx + yy) / 2.0
    else:
        t = np.tile(coords, (size, 1))
    arr = np.zeros((size, size, 4), dtype=np.uint8)
    for c in range(3):
        arr[:, :, c] = (start[c] + (end[c] - start[c]) * t).astype(np.uint8)
    arr[:, :, 3] = 255
    return Image.fromarray(arr, "RGBA")


def _page_mask(art_size: int) -> Image.Image:
    """Page silhouette: rounded page with the bottom-right corner cut for the fold."""
    mask = Image.new("L", (art_size, art_size), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle(
        (130 * SUPERSAMPLE, 102 * SUPERSAMPLE, 384 * SUPERSAMPLE, 390 * SUPERSAMPLE),
        radius=46 * SUPERSAMPLE,
        fill=255,
    )
    # Cut the folded corner triangle away from the page body.
    d.polygon(
        _scaled_points([(294, 390), (384, 390), (384, 300)]),
        fill=0,
    )
    return mask


def _glyph_layer(include_tile: bool, scale: float = 1.0, center: tuple[float, float] = (256, 256)) -> Image.Image:
    """Warm red tile + folded page + right-shifted red bookmark ribbon."""
    canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    if include_tile:
        bg = _gradient(S, (0xCB, 0x3E, 0x2E), (0x97, 0x1B, 0x13), diag=True)
        tile_mask = _tile_mask(S, 118)
        tile = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        tile.paste(bg, (0, 0), tile_mask)
        ring = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        rd = ImageDraw.Draw(ring)
        inset = 19 * SUPERSAMPLE
        rd.rounded_rectangle(
            (inset, inset, S - inset, S - inset),
            radius=108 * SUPERSAMPLE,
            outline=(255, 255, 255, 46),
            width=max(1, 3 * SUPERSAMPLE),
        )
        tile = Image.alpha_composite(tile, ring)
        canvas = Image.alpha_composite(canvas, tile)

    art_size = BASE * SUPERSAMPLE
    art = Image.new("RGBA", (art_size, art_size), (0, 0, 0, 0))

    page_mask = _page_mask(art_size)

    # 1. Soft drop shadow (dy 10, blur 10, warm dark 22%).
    shadow_mask = Image.new("L", (art_size, art_size), 0)
    dy = 10 * SUPERSAMPLE
    shadow_mask.paste(page_mask, (0, dy))
    shadow_mask = shadow_mask.filter(ImageFilter.GaussianBlur(10 * SUPERSAMPLE))
    shadow_alpha = shadow_mask.point(lambda v: int(v * 0.22))
    shadow = Image.new("RGBA", (art_size, art_size), (0x3E, 0x1B, 0x12, 0))
    shadow.putalpha(shadow_alpha)
    art = Image.alpha_composite(art, shadow)

    # 2. Cream page body (#FFF9F5).
    page = Image.new("RGBA", (art_size, art_size), (0xFF, 0xF9, 0xF5, 0))
    page.putalpha(page_mask)
    art = Image.alpha_composite(art, page)

    # 3. Folded corner flap (#EFCAC0), following the page cut edge.
    flap = Image.new("RGBA", (art_size, art_size), (0, 0, 0, 0))
    fd = ImageDraw.Draw(flap)
    fd.polygon(
        _scaled_points(
            [
                (294, 390),
                (294, 340),
                (298, 326),
                (308, 312),
                (320, 303),
                (334, 300),
                (384, 300),
            ]
        ),
        fill=(0xEF, 0xCA, 0xC0, 255),
    )
    flap.putalpha(Image.composite(flap.getchannel("A"), Image.new("L", flap.size, 0), page_mask))
    art = Image.alpha_composite(art, flap)

    # 4. Red bookmark ribbon — shifted right of the page centre (approved revision).
    # Original A path: M220 102 H298 V242 L259 212 L220 242 Z (centred).
    # Shift +26 design units right: centre x 285 vs page centre x 257.
    ribbon = Image.new("RGBA", (art_size, art_size), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ribbon)
    rd.polygon(
        _scaled_points([(246, 102), (324, 102), (324, 242), (285, 212), (246, 242)]),
        fill=(0xB4, 0x23, 0x18, 255),
    )
    ribbon.putalpha(Image.composite(ribbon.getchannel("A"), Image.new("L", ribbon.size, 0), page_mask))
    art = Image.alpha_composite(art, ribbon)

    if scale != 1.0 or center != (256, 256):
        new_size = int(round(art_size * scale))
        art = art.resize((new_size, new_size), Image.Resampling.LANCZOS)
        placed = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        cx = int(round(center[0] * SUPERSAMPLE))
        cy = int(round(center[1] * SUPERSAMPLE))
        placed.alpha_composite(art, (cx - new_size // 2, cy - new_size // 2))
        art = placed

    return Image.alpha_composite(canvas, art)


def _render_icon(size: int) -> Image.Image:
    full = _glyph_layer(include_tile=True)
    return full.resize((size, size), Image.Resampling.LANCZOS)


def _export() -> None:
    brand_dir = ROOT / "assets" / "brand"
    brand_dir.mkdir(parents=True, exist_ok=True)

    # In-app logo at 512px.
    full = _glyph_layer(include_tile=True)
    full.resize((512, 512), Image.Resampling.LANCZOS).save(brand_dir / "app_icon.png")

    # Windows .ico with common taskbar / explorer sizes.
    ico_sizes = [16, 24, 32, 48, 64, 128, 256]
    ico = _render_icon(256)
    ico.save(
        ROOT / "windows" / "runner" / "resources" / "app_icon.ico",
        format="ICO",
        sizes=[(s, s) for s in ico_sizes],
    )

    # Android legacy launcher icons.
    android = ROOT / "android" / "app" / "src" / "main" / "res"
    legacy = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, px in legacy.items():
        _render_icon(px).save(android / folder / "ic_launcher.png")

    # Adaptive icon: full-bleed warm red background + centered folded-page glyph.
    adaptive = {
        "drawable-mdpi": 108,
        "drawable-hdpi": 162,
        "drawable-xhdpi": 216,
        "drawable-xxhdpi": 324,
        "drawable-xxxhdpi": 432,
    }
    bg_master = _gradient(BASE, (0xCB, 0x3E, 0x2E), (0x97, 0x1B, 0x13), diag=True)
    fg_master = _glyph_layer(include_tile=False, scale=0.76)
    for folder, px in adaptive.items():
        bg_master.resize((px, px), Image.Resampling.LANCZOS).save(
            android / folder / "ic_launcher_background.png"
        )
        fg_master.resize((px, px), Image.Resampling.LANCZOS).save(
            android / folder / "ic_launcher_foreground.png"
        )

    print("brand assets generated")


if __name__ == "__main__":
    _export()
