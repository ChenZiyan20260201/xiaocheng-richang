#!/usr/bin/env python3
"""更新宣传图：每次更新单独一张，只讲「这次更了哪个版本」。

分工：
    期图（make_promo.py）   讲这是第几期，不带版本号
    更新图（本脚本）        讲这次更新，带版本号，但图上不放条目文案
    配套文案                写在聊天里，不进图；口语短句，别写成汇报

用法：
    python3 tools/make_update_poster.py --version 2.4.8 --issue 2026-12-01 \
        --bg ../game/shots/v245/shop_front.png --out ../dist/promo/xiaocheng_update_2.4.8.png
"""

import argparse
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONT_DIR = Path("/usr/share/fonts/opentype/noto")
W, H = 1600, 900
BAND = 160
MARGIN = 96
ACCENT = (53, 208, 181)


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    path = FONT_DIR / f"NotoSansCJK-{name}.ttc"
    if not path.exists():
        raise SystemExit(f"缺字体 {path}")
    return ImageFont.truetype(str(path), size)


def fit_cover(img: Image.Image, w: int, h: int) -> Image.Image:
    scale = max(w / img.width, h / img.height)
    resized = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    left = (resized.width - w) // 2
    top = (resized.height - h) // 2
    return resized.crop((left, top, left + w, top + h))


def gradient(w: int, h: int, left_alpha: int = 250, right_alpha: int = 54) -> Image.Image:
    layer = Image.new("L", (w, h), 0)
    px = layer.load()
    for x in range(w):
        a = round(left_alpha + (right_alpha - left_alpha) * (x / max(1, w - 1)))
        for y in range(h):
            px[x, y] = a
    return layer


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", required=True, help="这次更新的版本号，例如 2.4.8")
    parser.add_argument("--bg", required=True, help="游戏截图，1280×720 起")
    parser.add_argument("--tag", default="UPDATE", help="左上小标签")
    parser.add_argument("--line", default="已经能玩了", help="版本号下面那行短句")
    parser.add_argument("--issue", default="", help="可选：这版属于哪一期，例如 2026-12-01")
    parser.add_argument("--url", default="xcrc.pages.dev")
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    ver = args.version.lstrip("v")
    if re.search(r"\.0$", ver):
        raise SystemExit("x.x.0 是正式版，更新宣传图要单独按正式版做，别按内测版走")

    issue_text = ""
    m = re.match(r"^(\d{4})-(\d{2})-(\d{2})$", args.issue.strip())
    if m:
        issue_text = f"{m.group(1)}年{m.group(2)}月{m.group(3)}期"

    bg = fit_cover(Image.open(args.bg).convert("RGB"), W, H).filter(ImageFilter.GaussianBlur(0.5))
    canvas = Image.composite(Image.new("RGB", (W, H), (6, 10, 16)), bg, gradient(W, H))
    draw = ImageDraw.Draw(canvas)

    # 城市标
    draw.rounded_rectangle((MARGIN, 78, MARGIN + 74, 152), radius=18, fill=ACCENT)
    draw.text((MARGIN + 37, 115), "城", font=font("Black", 40), fill=(8, 14, 20), anchor="mm")

    # 标签
    kick_font = font("Medium", 26)
    kw = draw.textlength(args.tag, font=kick_font)
    draw.rounded_rectangle((MARGIN, 186, MARGIN + kw + 48, 234), radius=24,
                           outline=(120, 160, 190), width=2)
    draw.text((MARGIN + 24, 210), args.tag, font=kick_font, fill=(150, 178, 200), anchor="lm")

    # 版本号
    draw.text((MARGIN - 4, 332), f"v{ver}", font=font("Black", 150),
              fill=(250, 252, 255), anchor="lm")
    draw.text((MARGIN, 452), args.line, font=font("Bold", 64),
              fill=ACCENT, anchor="lm")

    # 短分隔
    draw.rectangle((MARGIN, 520, MARGIN + 120, 525), fill=(255, 255, 255, 120))

    if issue_text:
        draw.text((MARGIN, 570), issue_text, font=font("Regular", 30),
                  fill=(176, 196, 214), anchor="lm")

    # 右下水印
    draw.text((W - MARGIN, H - BAND - 36), args.url, font=font("Medium", 26),
              fill=(140, 165, 188), anchor="rm")

    # 底部通栏白条
    draw.rectangle((0, H - BAND, W, H), fill=(255, 255, 255))
    draw.rectangle((MARGIN, H - BAND + 40, MARGIN + 6, H - 40), fill=ACCENT)
    draw.text((MARGIN + 26, H - BAND + 38), "《小城日常》", font=font("Bold", 34),
              fill=(20, 28, 38), anchor="la")
    bottom = "更新已上线" if not issue_text else f"更新已上线 · {issue_text}"
    draw.text((MARGIN + 26, H - BAND + 88), bottom, font=font("Regular", 24),
              fill=(96, 112, 130), anchor="la")
    draw.text((W - MARGIN, H - BAND // 2), args.url, font=font("Bold", 30),
              fill=(24, 32, 42), anchor="rm")

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, quality=95)
    print(f"更新图 {out}  {W}×{H}  v{ver}")


if __name__ == "__main__":
    main()