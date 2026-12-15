#!/usr/bin/env python3
"""Generate custom FrontierOS Windows cursor assets (.cur and .ani).

Uses 4x supersampling (128x128 -> 32x32 LANCZOS) and writes authentic Windows
32-bit BGRA DIB .cur files plus RIFF ACON 12-frame .ani revolver animations.
"""

from __future__ import annotations

import math
import struct
from pathlib import Path
from PIL import Image, ImageDraw

INK_BLACK = (17, 16, 14, 255)
CHARCOAL_SLATE = (29, 26, 23, 255)
AGED_PARCHMENT = (230, 217, 190, 255)
BURNISHED_BRASS = (200, 159, 93, 255)
BRASS_HIGHLIGHT = (235, 204, 146, 255)
DEAD_EYE_CRIMSON = (184, 29, 36, 255)

SIZE = 32
SS = 4
CANVAS = SIZE * SS


def encode_cur_bytes(img: Image.Image, hotspot_x: int, hotspot_y: int) -> bytes:
    """Encode a 32x32 RGBA Pillow Image into a Windows .cur byte buffer."""
    rgba = img.convert("RGBA").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    pixels = rgba.load()

    # DIB stores rows bottom-up in BGRA order
    xor_rows = bytearray()
    and_rows = bytearray()
    for y in range(SIZE - 1, -1, -1):
        and_word = 0
        for x in range(SIZE):
            r, g, b, a = pixels[x, y]
            xor_rows.extend((b, g, r, a))
            if a < 16:
                and_word |= 1 << (31 - x)
        and_rows.extend(struct.pack(">I", and_word))

    # BITMAPINFOHEADER (40 bytes): biHeight = 2 * SIZE for XOR + AND masks
    bmp_header = struct.pack(
        "<IIIHHIIIIII",
        40,
        SIZE,
        SIZE * 2,
        1,
        32,
        0,
        len(xor_rows) + len(and_rows),
        0,
        0,
        0,
        0,
    )
    image_data = bmp_header + bytes(xor_rows) + bytes(and_rows)

    # ICONDIR (6 bytes, type=2 for cursor) + ICONDIRENTRY (16 bytes)
    icondir = struct.pack("<HHH", 0, 2, 1)
    entry = struct.pack(
        "<BBBBHHII",
        SIZE,
        SIZE,
        0,
        0,
        hotspot_x,
        hotspot_y,
        len(image_data),
        22,
    )
    return icondir + entry + image_data


def riff_chunk(tag: bytes, payload: bytes) -> bytes:
    """Build a 2-byte aligned RIFF chunk."""
    pad = b"\x00" if (len(payload) % 2 == 1) else b""
    return tag + struct.pack("<I", len(payload)) + payload + pad


def encode_ani_bytes(frames: list[bytes], rate_jiffies: int = 5) -> bytes:
    """Pack a sequence of .cur frame byte buffers into a Windows RIFF ACON .ani."""
    anih = struct.pack(
        "<IIIIIIIII",
        36,            # cbSize
        len(frames),   # nFrames
        len(frames),   # nSteps
        0,             # iWidth (0 = from frame)
        0,             # iHeight
        0,             # iBitCount
        0,             # nPlanes
        rate_jiffies,  # iDispRate (1/60s ticks; 5 ~= 12 fps smooth spin)
        1,             # bfAttributes (1 = AF_ICON)
    )
    anih_chunk = riff_chunk(b"anih", anih)

    icon_chunks = b"".join(riff_chunk(b"icon", frame) for frame in frames)
    fram_list = riff_chunk(b"LIST", b"fram" + icon_chunks)

    inam = riff_chunk(b"INAM", b"FrontierOS Revolver\x00")
    iart = riff_chunk(b"IART", b"FrontierOS Studio\x00")
    info_list = riff_chunk(b"LIST", b"INFO" + inam + iart)

    acon_body = b"ACON" + info_list + anih_chunk + fram_list
    return riff_chunk(b"RIFF", acon_body)


def draw_compass_arrow(scale: float = 1.0, offset: tuple[float, float] = (0.0, 0.0)) -> Image.Image:
    """Engraved brass-and-ink compass pointer with Aged Parchment body."""
    img = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    ox, oy = offset
    pts = [
        (8, 8),
        (8, 96),
        (32, 74),
        (50, 110),
        (64, 103),
        (46, 67),
        (78, 64),
    ]
    scaled = [(ox + x * scale, oy + y * scale) for x, y in pts]

    # Ink Black outer silhouette
    draw.polygon(scaled, fill=AGED_PARCHMENT, outline=INK_BLACK)
    # Bold ink border by stroking edges
    for i in range(len(scaled)):
        p1 = scaled[i]
        p2 = scaled[(i + 1) % len(scaled)]
        draw.line([p1, p2], fill=INK_BLACK, width=max(4, int(6 * scale)))

    # Re-fill interior cleanly
    draw.polygon(scaled, fill=AGED_PARCHMENT)

    # Burnished Brass tip & engraved inner spine
    tip = [
        scaled[0],
        (scaled[0][0] + 22 * scale, scaled[0][1] + 40 * scale),
        (scaled[0][0] + 9 * scale, scaled[0][1] + 44 * scale),
        (scaled[0][0], scaled[0][1] + 34 * scale),
    ]
    draw.polygon(tip, fill=BURNISHED_BRASS)
    draw.line(
        [
            (ox + 15 * scale, oy + 20 * scale),
            (ox + 52 * scale, oy + 99 * scale),
        ],
        fill=INK_BLACK,
        width=max(2, int(3 * scale)),
    )
    # Re-stroke perimeter crispness
    for i in range(len(scaled)):
        p1 = scaled[i]
        p2 = scaled[(i + 1) % len(scaled)]
        draw.line([p1, p2], fill=INK_BLACK, width=max(3, int(5 * scale)))

    return img


def draw_link_pointer() -> Image.Image:
    """Crisp brass-accented gloved frontier pointer for links."""
    img = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Finger & palm silhouette
    body = [
        (40, 8),
        (52, 8),
        (54, 44),
        (68, 42),
        (78, 48),
        (90, 52),
        (98, 60),
        (98, 92),
        (86, 114),
        (38, 114),
        (20, 86),
        (16, 68),
        (28, 60),
        (38, 70),
    ]
    draw.polygon(body, fill=AGED_PARCHMENT)
    for i in range(len(body)):
        draw.line([body[i], body[(i + 1) % len(body)]], fill=INK_BLACK, width=6)

    # Brass cuff at wrist & brass fingertip cap
    draw.rectangle([38, 102, 86, 115], fill=BURNISHED_BRASS, outline=INK_BLACK, width=4)
    draw.polygon([(40, 8), (52, 8), (52, 26), (40, 26)], fill=BURNISHED_BRASS)
    draw.line([(40, 8), (52, 8), (52, 26), (40, 26), (40, 8)], fill=INK_BLACK, width=4)
    # Knuckle ink lines
    draw.line([(54, 44), (54, 62)], fill=INK_BLACK, width=4)
    draw.line([(70, 44), (70, 62)], fill=INK_BLACK, width=4)
    draw.line([(84, 51), (84, 66)], fill=INK_BLACK, width=4)
    return img


def draw_ibeam() -> Image.Image:
    """Slim Burnished Brass I-beam with Ink Black outline and parchment serifs."""
    img = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx = CANVAS // 2
    # Ink Black halo
    draw.line([(cx, 12), (cx, 116)], fill=INK_BLACK, width=14)
    draw.line([(40, 14), (88, 14)], fill=INK_BLACK, width=14)
    draw.line([(40, 114), (88, 114)], fill=INK_BLACK, width=14)
    draw.line([(50, 64), (78, 64)], fill=INK_BLACK, width=10)

    # Burnished Brass stem & Aged Parchment serifs
    draw.line([(cx, 14), (cx, 114)], fill=BURNISHED_BRASS, width=6)
    draw.line([(42, 14), (86, 14)], fill=AGED_PARCHMENT, width=6)
    draw.line([(42, 114), (86, 114)], fill=AGED_PARCHMENT, width=6)
    draw.line([(52, 64), (76, 64)], fill=BRASS_HIGHLIGHT, width=4)
    return img


def draw_revolver_cylinder(cx: float, cy: float, radius: float, angle_rad: float, target_img: Image.Image) -> None:
    """Draw a 6-chamber Burnished Brass revolver cylinder rotated by angle_rad."""
    draw = ImageDraw.Draw(target_img)

    # Outer fluted cylinder ring
    draw.ellipse(
        [cx - radius, cy - radius, cx + radius, cy + radius],
        fill=BURNISHED_BRASS,
        outline=INK_BLACK,
        width=max(3, int(radius * 0.14)),
    )
    inner_r = radius * 0.80
    draw.ellipse(
        [cx - inner_r, cy - inner_r, cx + inner_r, cy + inner_r],
        fill=CHARCOAL_SLATE,
        outline=INK_BLACK,
        width=max(2, int(radius * 0.08)),
    )

    # 6 chambers
    chamber_orbit = radius * 0.52
    chamber_r = radius * 0.21
    for idx in range(6):
        theta = angle_rad + idx * (math.pi / 3.0)
        hx = cx + math.cos(theta) * chamber_orbit
        hy = cy + math.sin(theta) * chamber_orbit
        fill_col = DEAD_EYE_CRIMSON if idx == 0 else INK_BLACK
        ring_col = BRASS_HIGHLIGHT if idx == 0 else BURNISHED_BRASS
        draw.ellipse(
            [hx - chamber_r, hy - chamber_r, hx + chamber_r, hy + chamber_r],
            fill=fill_col,
            outline=ring_col,
            width=max(2, int(radius * 0.07)),
        )

    # Center arbor pin
    pin_r = radius * 0.16
    draw.ellipse(
        [cx - pin_r, cy - pin_r, cx + pin_r, cy + pin_r],
        fill=AGED_PARCHMENT,
        outline=INK_BLACK,
        width=max(2, int(radius * 0.07)),
    )


def build_all(output_dir: Path) -> None:
    output_dir.mkdir(parents=True, exist_ok=True)

    # 1. Normal Select (hotspot top-left tip)
    arrow_cur = encode_cur_bytes(draw_compass_arrow(), 2, 2)
    (output_dir / "frontier-arrow.cur").write_bytes(arrow_cur)

    # 2. Link Select (hotspot index fingertip)
    hand_cur = encode_cur_bytes(draw_link_pointer(), 11, 2)
    (output_dir / "frontier-hand.cur").write_bytes(hand_cur)

    # 3. Text Select (hotspot center)
    ibeam_cur = encode_cur_bytes(draw_ibeam(), 16, 16)
    (output_dir / "frontier-ibeam.cur").write_bytes(ibeam_cur)

    # 4. Busy (12-frame rotating 6-chamber revolver cylinder)
    busy_frames: list[bytes] = []
    for i in range(12):
        frame = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        angle = (i / 12.0) * (2.0 * math.pi / 6.0) * 6.0
        draw_revolver_cylinder(CANVAS / 2, CANVAS / 2, 50.0, angle, frame)
        busy_frames.append(encode_cur_bytes(frame, 16, 16))
    (output_dir / "frontier-busy.ani").write_bytes(encode_ani_bytes(busy_frames, rate_jiffies=5))

    # 5. Working in Background (compass arrow + mini rotating cylinder)
    working_frames: list[bytes] = []
    for i in range(12):
        frame = draw_compass_arrow(scale=0.76, offset=(0.0, 0.0))
        angle = (i / 12.0) * (2.0 * math.pi)
        draw_revolver_cylinder(90.0, 90.0, 32.0, angle, frame)
        working_frames.append(encode_cur_bytes(frame, 2, 2))
    (output_dir / "frontier-working.ani").write_bytes(encode_ani_bytes(working_frames, rate_jiffies=5))

    print(f"Generated 5 FrontierOS cursor files in {output_dir}")


if __name__ == "__main__":
    build_all(Path(__file__).resolve().parent)
