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
PLAIN_BAND = 96
MARGIN = 96
ACCENT = (53, 208, 181)


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    path = FONT_DIR / f"NotoSansCJK-{name}.ttc"
    if not path.exists():
        raise SystemExit(f"缺字体 {path}")
    return ImageFont.truetype(str(path), size)


def fit_cover(img: Image.Image, w: int, h: int, focus: str = "center") -> Image.Image:
    scale = max(w / img.width, h / img.height)
    resized = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    extra = max(0, resized.width - w)
    if focus == "right":
        left = extra
    elif focus == "left":
        left = 0
    else:
        left = extra // 2
    top = (resized.height - h) // 2
    return resized.crop((left, top, left + w, top + h))


def panel_mask(w: int, h: int, x0: int, feather: int = 220) -> Image.Image:
    """左侧整块不透明的遮罩，右侧羽化过渡，保证左边的字不被底图串味。"""
    m = Image.new("L", (w, h), 0)
    px = m.load()
    for x in range(w):
        if x <= x0:
            a = 255
        elif x >= x0 + feather:
            a = 0
        else:
            t = (x - x0) / feather
            a = round(255 * (1 - t) ** 1.6)
        for y in range(h):
            px[x, y] = a
    return m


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
    parser.add_argument("--tag", default="VERSION UPDATE", help="左上小标签")
    parser.add_argument("--line", default="本次更新已上线", help="版本号下面那行短句")
    parser.add_argument("--issue", default="", help="兼容旧参数，图里不写期号")
    parser.add_argument("--url", default="xcrc.pages.dev")
    parser.add_argument("--focus", default="right", choices=["left", "center", "right"],
                        help="背景取景重心，默认靠右，把左边腾出来放字")
    parser.add_argument("--crop", type=float, default=0.70,
                        help="背景横向留多少（0.7=取七成；1.0=整张，配强压角）")
    parser.add_argument("--trim", type=int, default=0,
                        help="从截图底部先切掉多少像素，去掉被白条压住的半行字")
    parser.add_argument("--style", default="plain", choices=["plain", "panel"],
                        help="plain=底图原样当实截，字只放底部白条；panel=左侧压暗板放字")
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    ver = args.version.lstrip("v")
    if re.search(r"\.0$", ver):
        raise SystemExit("x.x.0 是正式版，更新宣传图要单独按正式版做，别按内测版走")

    # 背景就是这次更新的内容（主菜单、内测面板这种），压暗到能放字的程度
    src = Image.open(args.bg).convert("RGB")
    if args.style != "plain" and args.crop < 0.999 and args.focus != "center":
        # 切掉原图左边那排字（游戏标题、菜单），纵向贴顶，别把右上角的按钮切掉
        cw = int(src.width * max(0.35, min(1.0, args.crop)))
        x0 = src.width - cw if args.focus == "right" else 0
        src = src.crop((x0, 0, x0 + cw, src.height))
    bg = fit_cover(src, W, H)
    if args.style == "plain":
        # 底图就是游戏实截，整张摆上去不压色；所有字只占底部一条，不盖在画面上
        if args.trim > 0:
            src = src.crop((0, 0, src.width, max(200, src.height - args.trim)))
        canvas = Image.new("RGB", (W, H), (255, 255, 255))
        canvas.paste(fit_cover(src, W, H - PLAIN_BAND), (0, 0))
    elif args.crop >= 0.999:
        # 整张图当底：左边压一块实心暗板，右边原样露出这次更新的样子
        bg = bg.filter(ImageFilter.GaussianBlur(0.4))
        bg = Image.blend(bg, Image.new("RGB", (W, H), (6, 10, 16)), 0.16)
        solid = Image.new("RGB", (W, H), (8, 12, 18))
        canvas = Image.composite(solid, bg, panel_mask(W, H, int(W * 0.56), 260))
    else:
        bg = bg.filter(ImageFilter.GaussianBlur(1.4))
        canvas = Image.blend(bg, Image.new("RGB", (W, H), (4, 8, 13)), 0.38)
        canvas = Image.composite(Image.new("RGB", (W, H), (4, 8, 13)), canvas, gradient(W, H, 232, 40))
    draw = ImageDraw.Draw(canvas)

    if args.style == "plain":
        # 大字版本号进白条，画面留白给实截
        top = H - PLAIN_BAND
        draw.rectangle((0, top, W, H), fill=(255, 255, 255))
        draw.rectangle((MARGIN, top + 26, MARGIN + 6, H - 26), fill=ACCENT)
        draw.text((MARGIN + 26, top + PLAIN_BAND // 2), f"v{ver}", font=font("Black", 46),
                  fill=(16, 24, 34), anchor="lm")
        vw = draw.textlength(f"v{ver}", font=font("Black", 46))
        draw.text((MARGIN + 26 + vw + 20, top + PLAIN_BAND // 2 + 2), args.line,
                  font=font("Medium", 30), fill=(82, 98, 116), anchor="lm")
        draw.text((W - MARGIN, top + PLAIN_BAND // 2), args.url, font=font("Bold", 28),
                  fill=(20, 28, 38), anchor="rm")
        out = Path(args.out)
        out.parent.mkdir(parents=True, exist_ok=True)
        canvas.save(out, quality=95)
        print(f"更新图 {out}  {W}×{H}  v{ver}  plain")
        return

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

    # 右下水印
    draw.text((W - MARGIN, H - BAND - 36), args.url, font=font("Medium", 26),
              fill=(140, 165, 188), anchor="rm")

    # 底部通栏白条
    draw.rectangle((0, H - BAND, W, H), fill=(255, 255, 255))
    draw.rectangle((MARGIN, H - BAND + 40, MARGIN + 6, H - 40), fill=ACCENT)
    draw.text((MARGIN + 26, H - BAND + 38), "《小城日常》", font=font("Bold", 34),
              fill=(20, 28, 38), anchor="la")
    draw.text((MARGIN + 26, H - BAND + 88), "内测版 · 每周一期", font=font("Regular", 24),
              fill=(96, 112, 130), anchor="la")
    draw.text((W - MARGIN, H - BAND // 2), args.url, font=font("Bold", 30),
              fill=(24, 32, 42), anchor="rm")

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, quality=95)
    print(f"更新图 {out}  {W}×{H}  v{ver}")


if __name__ == "__main__":
    main()