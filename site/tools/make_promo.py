#!/usr/bin/env python3
"""内测期宣传图：一周一期，一期一张，只讲「某年某月第几期内测版本码发布」。

不写版本号、不写更新内容、不把内测码印在图上——这张图代表「期」。

版式：
    1600×900，游戏实截打底 + 左侧压深
    左上角城市标 + INSIDER ISSUE
    主标题两行：2026年12月02期 / 内测版本码发布！
    底部 150px 通栏白条，放期号说明与入口地址

用法：
    python3 tools/make_promo.py --bg ../game/shots/v245/street.png \\
        --out ../dist/promo/xiaocheng_insider_2026-12-02.png
    # 期号按当周周六是本月第几个周六算；也可以 --issue 2026-12 --no 3 手动指定
"""

import argparse
import re
from datetime import date, timedelta
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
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


def gradient(w: int, h: int, left_alpha: int = 240, right_alpha: int = 40) -> Image.Image:
    layer = Image.new("L", (w, h), 0)
    px = layer.load()
    for x in range(w):
        a = round(left_alpha + (right_alpha - left_alpha) * (x / max(1, w - 1)))
        for y in range(h):
            px[x, y] = a
    return layer


def issue_of(day: date) -> int:
    """这一期是这个月的第几期：按当周周六是本月第几个周六算（本周六出包）。"""
    sat = day + timedelta(days=(5 - day.weekday()) % 7)
    count = 0
    cur = sat
    while cur.month == sat.month:
        count += 1
        cur -= timedelta(days=7)
    return max(1, count)


def parse_issue(text: str) -> tuple[int, int, int]:
    """2026-12-01 / 2026年12月01期 / 2026-12-1 都认。"""
    m = re.match(r"^\s*(\d{4})\D{0,2}(\d{1,2})(?:\D{0,3}(\d{1,2}))?\D{0,3}\s*$", text)
    if not m:
        raise SystemExit(f"--issue 要写成 2026-12-01 这种 年月期，收到的是 {text!r}")
    year, month = int(m.group(1)), int(m.group(2))
    index = int(m.group(3)) if m.group(3) else 0
    if not 1 <= month <= 12:
        raise SystemExit("月份要在 1-12 之间")
    return year, month, index


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--issue", default="", help="期号，例如 2026-12-01（年月+当月第几期）；不填按当天和当月周序算")
    parser.add_argument("--no", type=int, default=0, help="本月第几期；不填按当周周六自动算")
    parser.add_argument("--bg", required=True, help="游戏截图，1280×720 起")
    parser.add_argument("--sub", default="本期内测版已放出 · 输码即得内测包")
    parser.add_argument("--url", default="xcrc.pages.dev/insider")
    parser.add_argument("--note", default="每周一期 · 内测码只在期内有效")
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    today = date.today()
    if args.issue:
        year, month, idx = parse_issue(args.issue)
    else:
        year, month, idx = today.year, today.month, 0
    no = args.no or idx
    if no <= 0:
        if args.issue:
            raise SystemExit("--issue 少了期次：写成 2026-12-02，或另加 --no 2")
        no = issue_of(today)

    bg = fit_cover(Image.open(args.bg).convert("RGB"), W, H).filter(ImageFilter.GaussianBlur(0.5))
    canvas = Image.composite(Image.new("RGB", (W, H), (6, 10, 16)), bg, gradient(W, H))
    draw = ImageDraw.Draw(canvas)

    # 左上城市标
    draw.rounded_rectangle((MARGIN, 78, MARGIN + 74, 152), radius=18, fill=ACCENT)
    draw.text((MARGIN + 37, 115), "城", font=font("Black", 40), fill=(8, 14, 20), anchor="mm")

    # 期号标签
    kick_font = font("Medium", 26)
    kick = "INSIDER ISSUE"
    kw = draw.textlength(kick, font=kick_font)
    draw.rounded_rectangle((MARGIN, 186, MARGIN + kw + 48, 234), radius=24,
                           outline=(120, 160, 190), width=2)
    draw.text((MARGIN + 24, 210), kick, font=kick_font, fill=(150, 178, 200), anchor="lm")

    # 主标题：两行，期号 + 发布
    line1 = font("Bold", 96)
    line2 = font("Black", 112)
    draw.text((MARGIN, 300), f"{year}年{month:02d}月{no:02d}期", font=line1,
              fill=(214, 230, 244), anchor="lm")
    draw.text((MARGIN, 418), "内测版本码发布！", font=line2, fill=(250, 252, 255), anchor="lm")

    # 分隔细线
    draw.rectangle((MARGIN, 500, MARGIN + 120, 505), fill=ACCENT)

    # 说明
    draw.text((MARGIN, 552), args.sub, font=font("Regular", 32), fill=(198, 216, 232), anchor="lm")
    draw.text((MARGIN, 604), args.note, font=font("Light", 26), fill=(146, 170, 192), anchor="lm")

    # 右下水印
    draw.text((W - MARGIN, H - BAND - 36), args.url, font=font("Medium", 26),
              fill=(140, 165, 188), anchor="rm")

    # 底部通栏白条
    draw.rectangle((0, H - BAND, W, H), fill=(255, 255, 255))
    draw.rectangle((MARGIN, H - BAND + 40, MARGIN + 6, H - 40), fill=ACCENT)
    draw.text((MARGIN + 26, H - BAND + 38), "《小城日常》内测通道", font=font("Bold", 34),
              fill=(20, 28, 38), anchor="la")
    draw.text((MARGIN + 26, H - BAND + 88), "一期一码，期内有效；下一期换新码，旧码作废",
              font=font("Regular", 24), fill=(96, 112, 130), anchor="la")
    draw.text((W - MARGIN, H - BAND // 2), args.url, font=font("Bold", 30),
              fill=(24, 32, 42), anchor="rm")

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, quality=95)
    print(f"期宣传图 {out}  {W}×{H}  期号 {year}年{month:02d}月{no:02d}期")


if __name__ == "__main__":
    main()