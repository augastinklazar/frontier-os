#!/usr/bin/env python3
"""Generate engraved FrontierOS v2.0 Windows folder & shell icons (.ico).

Draws 512x512 high-resolution masters in aged leather (#3B281B / #281B12),
charcoal ink (#11100E / #1D1A17), burnished brass (#C89F5D / #EBCC92),
aged parchment (#E6D9BE), and dead-eye crimson (#B81D24), then encodes
multi-resolution PNG-compressed Windows .ico files (16..256 px).
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

INK_BLACK = (17, 16, 14, 255)
CHARCOAL_SLATE = (29, 26, 23, 255)
LEATHER_DARK = (40, 27, 18, 255)
LEATHER_MID = (59, 40, 27, 255)
LEATHER_LIGHT = (82, 56, 37, 255)
BURNISHED_BRASS = (200, 159, 93, 255)
BRASS_HIGHLIGHT = (235, 204, 146, 255)
BRASS_SHADOW = (132, 99, 52, 255)
AGED_PARCHMENT = (230, 217, 190, 255)
DEAD_EYE_CRIMSON = (184, 29, 36, 255)

CANVAS = 512
ICO_SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]


def new_canvas() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def draw_rivet(draw: ImageDraw.ImageDraw, cx: int, cy: int, r: int = 10) -> None:
    draw.ellipse([cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2], fill=INK_BLACK)
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=BURNISHED_BRASS)
    draw.ellipse([cx - r // 2, cy - r // 2, cx + r // 4, cy + r // 4], fill=BRASS_HIGHLIGHT)


def draw_leather_folder_base(draw: ImageDraw.ImageDraw, body_fill=LEATHER_MID, flap_fill=LEATHER_DARK) -> None:
    """Draw the signature FrontierOS aged-leather folder with brass hairline & stitched seam."""
    # Drop shadow
    draw.rounded_rectangle([38, 108, 482, 444], radius=28, fill=(10, 9, 8, 120))

    # Back tab & upper body
    draw.rounded_rectangle([34, 88, 224, 178], radius=18, fill=flap_fill, outline=INK_BLACK, width=5)
    draw.rounded_rectangle([34, 124, 478, 434], radius=24, fill=flap_fill, outline=INK_BLACK, width=6)

    # Recessed aged parchment index strip peeking above front pocket
    draw.rounded_rectangle([62, 136, 450, 178], radius=10, fill=AGED_PARCHMENT, outline=BRASS_SHADOW, width=3)
    draw.line([84, 152, 260, 152], fill=LEATHER_DARK, width=4)

    # Front stitched leather pocket
    draw.rounded_rectangle([34, 164, 478, 434], radius=24, fill=body_fill, outline=INK_BLACK, width=6)
    # Top burnished brass bevel edge
    draw.line([48, 170, 464, 170], fill=BURNISHED_BRASS, width=5)
    draw.line([50, 175, 462, 175], fill=BRASS_HIGHLIGHT, width=2)

    # Stitched inner perimeter border
    margin = 54
    right = 458
    top = 190
    bottom = 414
    dash = 14
    gap = 10
    for x in range(margin, right, dash + gap):
        draw.line([x, top, min(x + dash, right), top], fill=BRASS_SHADOW, width=3)
        draw.line([x, bottom, min(x + dash, right), bottom], fill=BRASS_SHADOW, width=3)
    for y in range(top, bottom, dash + gap):
        draw.line([margin, y, margin, min(y + dash, bottom)], fill=BRASS_SHADOW, width=3)
        draw.line([right, y, right, min(y + dash, bottom)], fill=BRASS_SHADOW, width=3)

    # Corner brass rivets
    draw_rivet(draw, 64, 200, 9)
    draw_rivet(draw, 448, 200, 9)
    draw_rivet(draw, 64, 404, 9)
    draw_rivet(draw, 448, 404, 9)


def draw_frontier_star(draw: ImageDraw.ImageDraw, cx: int, cy: int, outer_r: int, inner_r: int) -> None:
    pts = []
    for i in range(8):
        angle = -math.pi / 2 + i * (math.pi / 4)
        r = outer_r if i % 2 == 0 else inner_r
        pts.append((cx + math.cos(angle) * r, cy + math.sin(angle) * r))
    draw.polygon(pts, fill=BURNISHED_BRASS, outline=INK_BLACK)
    draw.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=DEAD_EYE_CRIMSON, outline=BRASS_HIGHLIGHT, width=3)


def build_frontier_folder() -> Image.Image:
    img, draw = new_canvas()
    draw_leather_folder_base(draw, body_fill=LEATHER_MID, flap_fill=LEATHER_DARK)

    # Central brass medallion & engraved 4-point compass star
    cx, cy = 256, 302
    draw.ellipse([cx - 72, cy - 72, cx + 72, cy + 72], fill=CHARCOAL_SLATE, outline=BURNISHED_BRASS, width=6)
    draw.ellipse([cx - 60, cy - 60, cx + 60, cy + 60], fill=LEATHER_DARK, outline=BRASS_SHADOW, width=3)
    draw_frontier_star(draw, cx, cy, 48, 17)
    return img


def build_code_chest() -> Image.Image:
    img, draw = new_canvas()
    # Charcoal-iron & leather strapped strongbox chest
    draw.rounded_rectangle([42, 120, 478, 434], radius=24, fill=(10, 9, 8, 120))
    draw.rounded_rectangle([38, 108, 474, 424], radius=22, fill=CHARCOAL_SLATE, outline=INK_BLACK, width=7)

    # Lid seam
    draw.rounded_rectangle([38, 108, 474, 214], radius=20, fill=LEATHER_DARK, outline=INK_BLACK, width=6)
    draw.line([44, 214, 468, 214], fill=BURNISHED_BRASS, width=7)

    # Vertical burnished brass straps
    for sx in (110, 366):
        draw.rectangle([sx, 108, sx + 36, 424], fill=BURNISHED_BRASS, outline=INK_BLACK, width=4)
        draw.line([sx + 8, 114, sx + 8, 418], fill=BRASS_HIGHLIGHT, width=3)
        draw_rivet(draw, sx + 18, 146, 8)
        draw_rivet(draw, sx + 18, 386, 8)

    # Center brass clasp & crimson seal
    draw.rounded_rectangle([218, 184, 294, 250], radius=10, fill=BURNISHED_BRASS, outline=INK_BLACK, width=5)
    draw.ellipse([240, 202, 272, 234], fill=DEAD_EYE_CRIMSON, outline=INK_BLACK, width=3)

    # Engraved parchment </> plate
    draw.rounded_rectangle([168, 276, 344, 372], radius=12, fill=INK_BLACK, outline=BURNISHED_BRASS, width=5)
    # '<'
    draw.line([216, 304, 188, 324, 216, 344], fill=AGED_PARCHMENT, width=10, joint="curve")
    # '/'
    draw.line([272, 296, 240, 352], fill=BURNISHED_BRASS, width=10)
    # '>'
    draw.line([296, 304, 324, 324, 296, 344], fill=AGED_PARCHMENT, width=10, joint="curve")
    return img


def build_downloads_satchel() -> Image.Image:
    img, draw = new_canvas()
    draw_leather_folder_base(draw, body_fill=LEATHER_LIGHT, flap_fill=LEATHER_MID)

    # Leather courier flap strap & brass buckle
    draw.rounded_rectangle([196, 166, 316, 232], radius=12, fill=LEATHER_DARK, outline=INK_BLACK, width=5)
    draw.rounded_rectangle([224, 198, 288, 242], radius=8, fill=BURNISHED_BRASS, outline=INK_BLACK, width=4)
    draw.rounded_rectangle([240, 210, 272, 230], radius=4, fill=INK_BLACK)

    # Engraved dispatch arrow medallion
    cx, cy = 256, 326
    draw.ellipse([cx - 64, cy - 64, cx + 64, cy + 64], fill=INK_BLACK, outline=BURNISHED_BRASS, width=6)
    # Arrow shaft + head + tray bar
    draw.line([cx, cy - 36, cx, cy + 16], fill=AGED_PARCHMENT, width=12)
    draw.polygon([(cx - 30, cy - 2), (cx + 30, cy - 2), (cx, cy + 32)], fill=BURNISHED_BRASS)
    draw.line([cx - 34, cy + 40, cx + 34, cy + 40], fill=DEAD_EYE_CRIMSON, width=8)
    return img


def build_media_gramophone() -> Image.Image:
    img, draw = new_canvas()
    # Leather & charcoal backing slab
    draw.rounded_rectangle([42, 74, 474, 446], radius=28, fill=LEATHER_DARK, outline=INK_BLACK, width=6)
    draw.rounded_rectangle([58, 90, 458, 430], radius=20, fill=CHARCOAL_SLATE, outline=BURNISHED_BRASS, width=4)

    # Dark lacquer phonograph disc
    cx, cy = 224, 286
    draw.ellipse([cx - 128, cy - 128, cx + 128, cy + 128], fill=INK_BLACK, outline=BRASS_SHADOW, width=4)
    for r in (104, 84, 66):
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(58, 52, 46, 255), width=2)
    draw.ellipse([cx - 42, cy - 42, cx + 42, cy + 42], fill=DEAD_EYE_CRIMSON, outline=BURNISHED_BRASS, width=4)
    draw.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=AGED_PARCHMENT)

    # Burnished brass gramophone horn sweeping top-right
    horn_poly = [(276, 232), (378, 114), (446, 174), (308, 256)]
    draw.polygon(horn_poly, fill=BURNISHED_BRASS, outline=INK_BLACK)
    draw.ellipse([364, 102, 456, 194], fill=BRASS_HIGHLIGHT, outline=INK_BLACK, width=5)
    draw.ellipse([382, 120, 438, 176], fill=LEATHER_DARK, outline=BRASS_SHADOW, width=3)

    # Tonearm needle resting on disc
    draw.line([362, 294, 290, 266, 246, 292], fill=AGED_PARCHMENT, width=8, joint="curve")
    draw_rivet(draw, 362, 294, 12)
    return img


def save_ico(img: Image.Image, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    img.save(dest, format="ICO", sizes=ICO_SIZES)


def main() -> None:
    out_dir = Path(__file__).resolve().parent
    assets = {
        "frontier-folder.ico": build_frontier_folder(),
        "frontier-code-chest.ico": build_code_chest(),
        "frontier-downloads-satchel.ico": build_downloads_satchel(),
        "frontier-media-gramophone.ico": build_media_gramophone(),
    }
    for filename, image in assets.items():
        target = out_dir / filename
        save_ico(image, target)
        print(f"Wrote {target} ({target.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
