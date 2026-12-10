#!/usr/bin/env python3
"""Render the GitHub social preview (1280x640) from assets/logo.png.

Usage: python3 scripts/social-preview.py [out.png]
Requires Pillow (dev only; not a runtime dependency of zjt).
The white background matches the logo, so the mark sits on it without a card.
"""
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = 1280, 640
BG = (255, 255, 255)
INK = (13, 17, 23)
SUB = (87, 96, 106)
ACCENT = (26, 127, 55)

BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
REG = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def fit(draw, text, font_path, size, max_width):
    while size > 12:
        font = ImageFont.truetype(font_path, size)
        if draw.textlength(text, font=font) <= max_width:
            return font, size
        size -= 1
    return ImageFont.truetype(font_path, size), size


def main(out):
    img = Image.new("RGB", (W, H), BG)
    draw = ImageDraw.Draw(img)

    logo = Image.open("assets/logo.png").convert("RGB").resize((280, 280), Image.LANCZOS)
    img.paste(logo, (80, (H - 280) // 2))

    left = 410
    right = W - 60
    max_w = right - left

    title, _ = fit(draw, "zjt", BOLD, 108, max_w)
    draw.text((left, 150), "zjt", font=title, fill=INK)

    tag = "The Swiss Army knife for AI-era workflows."
    tf, _ = fit(draw, tag, REG, 38, max_w)
    draw.text((left, 300), tag, font=tf, fill=SUB)

    line = "one layout  ·  state across machines  ·  write leases"
    lf, _ = fit(draw, line, BOLD, 28, max_w)
    draw.text((left, 370), line, font=lf, fill=ACCENT)

    small = "bash 3.2+  ·  no runtime dependencies  ·  MIT"
    sf, _ = fit(draw, small, REG, 24, max_w)
    draw.text((left, 430), small, font=sf, fill=SUB)

    draw.line([(left, 500), (right, 500)], fill=(208, 215, 222), width=2)
    mark, _ = fit(draw, "github.com/ataola/zjt", REG, 24, max_w)
    draw.text((left, 520), "github.com/ataola/zjt", font=mark, fill=SUB)

    img.save(out, optimize=True)
    print("wrote", out, img.size)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "docs/social-preview.png")