#!/usr/bin/env python3
"""投放每周内测包。

和正式版分开走：
    正式版 -> build/site/releases/<版本>/   公开直链，保留最新两版
    内测版 -> build/site/_insider/v<版本>/  只有带内测凭证的人能下，只留最新一份

用法：
    export CLOUDFLARE_API_TOKEN=... CLOUDFLARE_ACCOUNT_ID=...
    python3 tools/build_insider.py --version v2.4.8 \\
        --package ../game/build/windows/CityLife.exe \\
        --package ../game/build/android/CityLife.apk \\
        --note "电梯按键改成短按" --note "修了 18F 走道贴图"

    不加 --push-kv 就只落盘（先看目录对不对），加了才写线上 insider:ver。
"""

import argparse
import json
import os
import shutil
import sys
import urllib.error
import urllib.request
from datetime import date, datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SITE_OUT = ROOT / "build" / "site"
INSIDER_DIR = SITE_OUT / "_insider"
PKG_ROOT = ROOT.parent / "dist" / "pkgs_insider"
LIMIT = 25 * 1024 * 1024

KV_NAMESPACE = "db87d17931ff4a8a9527a3354b3613fd"   # xcrc_users


def make_archive(package: Path, version: str, platform: str) -> Path:
    """exe / apk 压成 7z，单文件压到 Pages 25 MiB 直链上限内。"""
    suffix = "windows" if platform == "windows" else "android"
    target = package.parent / f"CityLife_{suffix}_{version}.7z"
    if target.exists() and target.stat().st_size > 0:
        print(f"  复用归档 {target.name}")
        return target

    import py7zr

    inner = "CityLife.exe" if platform == "windows" else "CityLife.apk"
    print(f"  压缩 {package.name} -> {target.name}")
    filters = [{"id": py7zr.FILTER_LZMA2, "preset": 9}]
    if platform == "windows":
        filters.insert(0, {"id": py7zr.FILTER_X86})
    with py7zr.SevenZipFile(target, "w", filters=filters) as archive:
        archive.write(package, inner)
    return target


def stage(version: str, packages: list[Path]) -> dict:
    PKG_ROOT.mkdir(parents=True, exist_ok=True)
    version_dir = PKG_ROOT / version
    version_dir.mkdir(exist_ok=True)

    files: dict[str, dict] = {}
    for package in packages:
        platform = "android" if package.suffix.lower() == ".apk" else "windows"
        copied = version_dir / package.name
        if package.resolve() != copied.resolve():
            shutil.copy2(package, copied)
        archive = make_archive(copied, version, platform)
        size = archive.stat().st_size
        if size > LIMIT:
            raise SystemExit(
                f"{archive.name} = {size / 1048576:.1f} MiB 超过 Pages 单文件 25 MiB，"
                "内测包也要走直链，请先压小（比如换 preset 或去资源）"
            )
        files[platform] = {
            "file": archive.name,
            "size": size,
            "ext": archive.suffix.lstrip("."),
            "src": archive,
        }
    return files


def publish(version: str, files: dict, notes: list[str], build_date: str) -> Path:
    """投放进站点目录：只留这一份内测包，旧的删掉。"""
    INSIDER_DIR.mkdir(parents=True, exist_ok=True)
    for old in INSIDER_DIR.iterdir():
        if old.is_dir() and old.name != version:
            shutil.rmtree(old)
            print(f"  清掉旧内测包 {old.name}")

    target_dir = INSIDER_DIR / version
    target_dir.mkdir(parents=True, exist_ok=True)
    for item in files.values():
        shutil.copy2(item["src"], target_dir / item["file"])
        print(f"  投放 {item['file']}  {item['size'] / 1048576:.1f} MiB")

    build = {
        "version": version.lstrip("v"),
        "date": build_date,
        "notes": notes,
        "built_at": datetime.now().astimezone().isoformat(timespec="seconds"),
        "files": {
            platform: {"file": item["file"], "size": item["size"], "ext": item["ext"]}
            for platform, item in files.items()
        },
    }
    manifest = INSIDER_DIR / "manifest.json"
    manifest.write_text(json.dumps(build, ensure_ascii=False, indent=2), encoding="utf-8")
    return manifest


def push_kv(build: dict) -> None:
    """写 insider:ver。wrangler kv 对线上只读，这里直接打 REST。"""
    token = os.environ.get("CLOUDFLARE_API_TOKEN")
    account = os.environ.get("CLOUDFLARE_ACCOUNT_ID")
    if not token or not account:
        raise SystemExit("要先 export CLOUDFLARE_API_TOKEN 和 CLOUDFLARE_ACCOUNT_ID")

    url = (
        f"https://api.cloudflare.com/client/v4/accounts/{account}"
        f"/storage/kv/namespaces/{KV_NAMESPACE}/values/insider%3Aver"
    )
    body = json.dumps(build, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(url, data=body, method="PUT")
    req.add_header("Authorization", f"Bearer {token}")
    req.add_header("content-type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=60) as res:
            payload = json.loads(res.read().decode("utf-8"))
    except urllib.error.HTTPError as err:
        raise SystemExit(f"写 KV 失败 {err.code}: {err.read().decode('utf-8', 'ignore')[:300]}")
    if not payload.get("success"):
        raise SystemExit(f"写 KV 失败: {payload}")
    print("  已写 KV insider:ver（线上生效有几十秒延迟）")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", required=True, help="内测版号，例如 v2.4.8")
    parser.add_argument("--package", action="append", required=True,
                        help="内测包，可重复：windows 的 .exe 与 android 的 .apk")
    parser.add_argument("--note", action="append", default=[], help="本版改动，可重复")
    parser.add_argument("--date", default=date.today().isoformat())
    parser.add_argument("--push-kv", action="store_true", help="写线上 insider:ver")
    args = parser.parse_args()

    version_file = ROOT.parent / "game" / "VERSION"
    if version_file.exists():
        game_ver = version_file.read_text(encoding="utf-8").strip()
        if args.version.lstrip("v") == game_ver:
            print(f"  ! 内测版号 {args.version} 和 game/VERSION 一样，"
                  "这样内测号看不到更新提示，建议内测版单独 +1")

    if not SITE_OUT.exists():
        raise SystemExit("build/site 不在，先跑 tools/build_site.py")

    files = stage(args.version, [Path(p).resolve() for p in args.package])
    manifest = publish(args.version, files, args.note, args.date)
    build = json.loads(manifest.read_text(encoding="utf-8"))

    total = sum(p.stat().st_size for p in INSIDER_DIR.rglob("*") if p.is_file())
    print(f"内测包已就位：{INSIDER_DIR / args.version}")
    print(f"  内测目录合计 {total / 1048576:.1f} MiB")
    print(f"  清单 {manifest.relative_to(SITE_OUT)}")

    if args.push_kv:
        push_kv(build)
    else:
        print("  没加 --push-kv，线上还是旧的；确认无误后重跑一次加上它")


if __name__ == "__main__":
    main()