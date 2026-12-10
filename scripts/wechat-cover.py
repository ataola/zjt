#!/usr/bin/env python3
"""生成 zjt 公众号封面（中文版）900x383。

字体坑（实测）：
- NAS 上唯一带 CJK 的字是 DroidSansFallbackFull.ttf；
- 但它没有 ASCII 字形（AI / 2813 / shell 全是方块），
- 所以中英混排要按「ASCII 段用 DejaVu、其余用 Droid」分段绘制。
"""
import re
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = 900, 383
BG = (255, 255, 255)
INK = (13, 17, 23)
SUB = (95, 102, 110)
ACCENT = (26, 127, 55)
CJK = "/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf"
LAT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
LAT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"

ASCII = re.compile(r"[\x20-\x7e]+")


def runs(text):
    """把一行切成 (是否 ASCII, 文本) 段。"""
    out, pos = [], 0
    for m in ASCII.finditer(text):
        if m.start() > pos:
            out.append((False, text[pos:m.start()]))
        out.append((True, m.group()))
        pos = m.end()
    if pos < len(text):
        out.append((False, text[pos:]))
    return out


def width(d, text, size):
    w = 0
    for is_ascii, seg in runs(text):
        f = ImageFont.truetype(LAT if is_ascii else CJK, size)
        w += d.textlength(seg, font=f)
    return w


def fit(d, text, size, max_w):
    while size > 12 and width(d, text, size) > max_w:
        size -= 1
    return size


def draw_mixed(d, x, y, text, size, fill, bold=False):
    """按基线绘制，中英各自用对的字体。"""
    for is_ascii, seg in runs(text):
        path = (LAT_BOLD if bold else LAT) if is_ascii else CJK
        f = ImageFont.truetype(path, size)
        d.text((x, y), seg, font=f, fill=fill, anchor="ls")
        x += d.textlength(seg, font=f)


def main(out):
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    logo = Image.open("assets/logo.png").convert("RGB").resize((196, 196), Image.LANCZOS)
    img.paste(logo, (46, (H - 196) // 2))

    left, max_w = 286, W - 36 - 286
    draw_mixed(d, left, 110, "四个 AI 共用一个终端", fit(d, "四个 AI 共用一个终端", 44, max_w), INK, bold=True)
    draw_mixed(d, left, 172, "我开源的多 AI 协作工具", fit(d, "我开源的多 AI 协作工具", 30, max_w), ACCENT)
    draw_mixed(d, left, 220, "2813 行 shell，零依赖", fit(d, "2813 行 shell，零依赖", 24, max_w), SUB)
    draw_mixed(d, left, 256, "不装框架，老 NAS 也能跑", fit(d, "不装框架，老 NAS 也能跑", 24, max_w), SUB)
    d.line([(left, 296), (W - 36, 296)], fill=(208, 215, 222), width=2)
    draw_mixed(d, left, 330, "github.com/ataola/zjt", fit(d, "github.com/ataola/zjt", 22, max_w), SUB)
    img.save(out, optimize=True)
    print("wrote", out, img.size)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "cover-zh.png")