#!/usr/bin/env python3
"""每发一版做一张宣传图。

版式固定：
    上半张       游戏实截 + 深色压角，左侧放大标题、版本胶囊、三条改动
    最底下一条   通栏纯白长条（不留字、不放假码，位置留给人工补码/二维码）

用法：
    python3 tools/make_promo.py --version v2.4.7 \\
        --bg ../game/shots/v245/street.png \\
        --point "内测码一周一换，只有输过码的人能拿内测包" \\
        --point "官网 /insider 输码取包，裸链接 403" \\
        --point "后台可直接换码、开关通道" \\
        --out ../dist/promo/xiaocheng_v2.4.7.png

不传 --point 就从 src/changelog.json 里取这一版的前三条。
"""

import argparse
import json
import textwrap
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT_DIR = Path("/usr/share/fonts/opentype/noto")
W, H = 1600, 900
BAND = 150           # 底部白条高度（通栏）
MARGIN = 96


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


def gradient(w: int, h: int, left_alpha: int = 232, right_alpha: int = 60) -> Image.Image:
    layer = Image.new("L", (w, h), 0)
    px = layer.load()
    for x in range(w):
        t = x / max(1, w - 1)
        a = round(left_alpha + (right_alpha - left_alpha) * t)
        for y in range(h):
            px[x, y] = a
    return layer


def notes_for(version: str) -> list[str]:
    try:
        data = json.loads((ROOT / "src" / "changelog.json").read_text(encoding="utf-8"))
    except Exception:
        return []
    for item in data:
        if str(item.get("version", "")).lstrip("v") == version.lstrip("v"):
            return [str(n) for n in item.get("notes", [])][:3]
    return []


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", required=True)
    parser.add_argument("--bg", required=True, help="游戏截图，1280×720 起")
    parser.add_argument("--point", action="append", default=[], help="改动要点，可重复，最多三条")
    parser.add_argument("--kicker", default="INSIDER CHANNEL")
    parser.add_argument("--sub", default="", help="副标题，默认按版本自动写")
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    ver = args.version.lstrip("v")
    points = args.point[:3] or notes_for(ver)
    points = [textwrap.shorten(p, 34, placeholder="…") for p in points]

    bg = fit_cover(Image.open(args.bg).convert("RGB"), W, H).filter(ImageFilter.GaussianBlur(0.6))
    canvas = Image.composite(Image.new("RGB", (W, H), (6, 10, 16)), bg, gradient(W, H))

    draw = ImageDraw.Draw(canvas)

    # 左上角城市标
    mark = font("Black", 40)
    draw.rounded_rectangle((MARGIN, 78, MARGIN + 74, 152), radius=18, fill=(53, 208, 181))
    draw.text((MARGIN + 37, 115), "城", font=mark, fill=(8, 14, 20), anchor="mm")

    # 版本胶囊
    pill_font = font("Bold", 26)
    pill_text = f"v{ver}"
    pw = draw.textlength(pill_text, font=pill_font)
    px0, py0 = MARGIN, 196
    draw.rounded_rectangle((px0, py0, px0 + pw + 56, py0 + 52), radius=26, fill=(53, 208, 181))
    draw.text((px0 + 28, py0 + 26), pill_text, font=pill_font, fill=(6, 14, 20), anchor="lm")

    kick = font("Medium", 24)
    draw.text((px0 + pw + 84, py0 + 26), args.kicker, font=kick,
              fill=(150, 178, 200), anchor="lm")

    # 主标题
    title = font("Black", 132)
    draw.text((MARGIN - 6, 300), "小城日常", font=title, fill=(246, 250, 255), anchor="lm")

    latin = font("Light", 34)
    draw.text((MARGIN, 388), "C I T Y   L I F E", font=latin, fill=(120, 214, 198), anchor="lm")

    # 副标题
    sub = args.sub or "生活向 3D 城市漫游 · 公交地铁自己跑，房子自己攒"
    draw.text((MARGIN, 442), sub, font=font("Regular", 30), fill=(196, 213, 228), anchor="lm")

    # 三条改动
    bullet_font = font("Regular", 27)
    y = 520
    for i, p in enumerate(points, start=1):
        draw.ellipse((MARGIN, y - 6, MARGIN + 12, y + 6), fill=(53, 208, 181))
        draw.text((MARGIN + 34, y), p, font=bullet_font, fill=(214, 227, 238), anchor="lm")
        y += 58 if i <= len(points) else 0

    # 右下角水印
    draw.text((W - MARGIN, H - BAND - 34), "xcrc.pages.dev", font=font("Medium", 26),
              fill=(140, 165, 188), anchor="rm")

    # 底部通栏白条：宽、干净，位置留给人工补码
    draw.rectangle((0, H - BAND, W, H), fill=(255, 255, 255))

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, quality=95)
    print(f"宣传图 {out}  {W}×{H}  白条 {BAND}px")


if __name__ == "__main__":
    main()