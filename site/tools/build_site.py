#!/usr/bin/env python3
"""组装官网静态产物。

约定：
    更新日志永久保留      -> src/changelog.json 全量渲染
    安装包只留最新两版    -> releases/ 下最多两个版本目录
    下载走直链            -> 单文件归档，体积必须低于 Cloudflare Pages 的 25 MiB 上限

用法：
    python3 tools/build_site.py --version v2026.11.28-3 \
        --package ../dist/CityLife_windows/CityLife.exe --out build/site
"""

import argparse
import re
import json
import shutil
import tempfile
from datetime import datetime
from pathlib import Path

LIMIT = 25 * 1024 * 1024   # Pages 单文件上限 25 MiB
KEEP_RELEASES = 2

ROOT = Path(__file__).resolve().parent.parent        # .../site
SRC = ROOT / "src"
PKG_ROOT = ROOT.parent / "dist" / "pkgs"
INSIDER_DIR = "_insider"        # 内测包目录，重新构建站点时要保住，不然还得重传一遍


def make_archive_android(apk: Path, version: str) -> Path:
    """安卓包压成 7z（APK 本身已压缩，这里只求过 25 MiB 直链上限）。"""
    target = apk.parent / f"CityLife_android_{version}.7z"
    if target.exists() and target.stat().st_size > 0:
        return target
    print(f"  压缩 {apk.name} -> {target.name}")
    import py7zr

    with py7zr.SevenZipFile(target, "w", filters=[{"id": py7zr.FILTER_LZMA2, "preset": 9}]) as archive:
        archive.write(apk, "CityLife.apk")
    return target


def make_archive(exe: Path, version: str) -> Path:
    """把 exe 压成 7z（LZMA2 + x86 过滤器），归档内文件名固定为 CityLife.exe。"""
    target = exe.parent / f"CityLife_windows_{version}.7z"
    if target.exists() and target.stat().st_size > 0:
        return target
    print(f"  压缩 {exe.name} -> {target.name}（约 1-2 分钟）")
    import py7zr

    staged = exe.parent / "CityLife.exe"
    if staged != exe:
        shutil.copy2(exe, staged)
    filters = [{"id": py7zr.FILTER_X86}, {"id": py7zr.FILTER_LZMA2, "preset": 9}]
    with py7zr.SevenZipFile(target, "w", filters=filters) as archive:
        archive.write(staged, "CityLife.exe")
    if staged != exe:
        staged.unlink()
    return target


def stage(version: str, package: Path) -> Path:
    PKG_ROOT.mkdir(parents=True, exist_ok=True)
    version_dir = PKG_ROOT / version
    version_dir.mkdir(exist_ok=True)
    if package.suffix.lower() == ".exe":
        copied = version_dir / package.name
        shutil.copy2(package, copied)
        return make_archive(copied, version)
    if package.suffix.lower() == ".apk":
        copied = version_dir / package.name
        shutil.copy2(package, copied)
        return make_archive_android(copied, version)
    target = version_dir / package.name
    if not target.exists():
        shutil.copy2(package, target)
    return target


def _version_key(name: str) -> tuple:
    """版本排序：正式版本号（v2.0.0 这种）整体排在日期流水号（v2026.11.29-18）之上，
    同类内部按数字逐段比较，避免 "v2.0.0" 因为字符序被排到 "v2026..." 后面。"""
    nums = [int(n) for n in re.findall(r"\d+", name)] or [0]
    return (1 if nums[0] < 1000 else 0, nums)


def ordered_packages() -> list[dict]:
    """每版最多两个平台包：windows / android。"""
    if not PKG_ROOT.exists():
        return []
    dirs = sorted(
        [d for d in PKG_ROOT.iterdir() if d.is_dir() and d.name.startswith("v")],
        key=lambda d: _version_key(d.name),
        reverse=True,
    )
    out = []
    for directory in dirs:
        entry: dict = {"version": directory.name}
        for archive in sorted(directory.glob("*.7z")):
            if "android" in archive.name:
                entry["android"] = archive
            elif "windows" in archive.name:
                entry["windows"] = archive
        if entry.get("windows") or entry.get("android"):
            out.append(entry)
    return out[:KEEP_RELEASES]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", required=True)
    parser.add_argument("--package", action="append",
                        help="当前版本安装包，可重复：windows 的 .exe 与 android 的 .apk")
    parser.add_argument("--out", default="build/site")
    args = parser.parse_args()

    version_file = ROOT.parent / "game" / "VERSION"
    if version_file.exists():
        single = "v" + version_file.read_text(encoding="utf-8").strip()
        if args.version != single:
            raise SystemExit(f"--version={args.version} 与 game/VERSION={single} 不一致：全平台只用一个版本号")
    for package in args.package or []:
        stage(args.version, Path(package).resolve())

    out = Path(args.out).resolve()
    keep = None
    if (out / INSIDER_DIR).exists():
        # 内测包不在 src 里，是单独投放的，先挪到临时目录，重建完再放回去
        keep = Path(tempfile.mkdtemp(prefix="xcrc_insider_"))
        shutil.move(str(out / INSIDER_DIR), str(keep / INSIDER_DIR))
        print(f"  暂存内测包目录 {INSIDER_DIR}/")
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(SRC, out)
    if keep:
        shutil.copytree(keep / INSIDER_DIR, out / INSIDER_DIR)
        shutil.rmtree(keep, ignore_errors=True)
        print(f"  已放回内测包目录 {INSIDER_DIR}/")

    releases = []
    for entry in ordered_packages():
        version = entry["version"]
        release_dir = out / "releases" / version
        release_dir.mkdir(parents=True, exist_ok=True)
        record = {"version": version}
        for platform in ("windows", "android"):
            package = entry.get(platform)
            if not package:
                continue
            size = package.stat().st_size
            if size > LIMIT:
                raise SystemExit(
                    f"{package.name} = {size / 1048576:.1f} MiB，超过 Pages 单文件 25 MiB 上限，无法直链。"
                )
            shutil.copy2(package, release_dir / package.name)
            record[platform] = {
                "file": package.name,
                "url": f"releases/{version}/{package.name}",
                "size": size,
                "ext": package.suffix.lstrip("."),
            }
        releases.append(record)

    if not releases:
        raise SystemExit("没有可用安装包，请用 --package 指定")

    latest = releases[0]
    missing = [p for p in ("windows", "android") if p not in latest]
    if missing:
        raise SystemExit(f"{latest['version']} 缺少 {'/'.join(missing)} 安装包：一个版本号必须同时出 Windows 和 Android")
    changelog_now = json.loads((SRC / "changelog.json").read_text(encoding="utf-8"))
    if changelog_now[0]["version"] != latest["version"]:
        raise SystemExit(f"changelog.json 最新条目 {changelog_now[0]['version']} 与安装包版本 {latest['version']} 不一致")

    meta = {
        "latest": releases[0]["version"],
        "releases": releases,
        "built_at": datetime.now().astimezone().isoformat(timespec="seconds"),
    }
    (out / "version.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")

    (out / "_headers").write_text(
        "/releases/*\n  Cache-Control: public, max-age=31536000, immutable\n"
        "/next.json\n  Cache-Control: no-store, max-age=0\n"
        "/version.json\n  Cache-Control: no-store, max-age=0\n"
        "/changelog.json\n  Cache-Control: no-store, max-age=0\n"
        "/admin.html\n  X-Robots-Tag: noindex, nofollow\n"
        "/admin\n  X-Robots-Tag: noindex, nofollow\n"
        "/insider\n  X-Robots-Tag: noindex, nofollow\n"
        "/insider.html\n  X-Robots-Tag: noindex, nofollow\n"
        "/_insider/*\n  Cache-Control: private, no-store\n  X-Robots-Tag: noindex, nofollow\n",
        encoding="utf-8",
    )

    changelog = json.loads((SRC / "changelog.json").read_text(encoding="utf-8"))
    total = sum(p.stat().st_size for p in out.rglob("*") if p.is_file())
    print(f"构建完成：{out}")
    print(f"  更新日志 {len(changelog)} 条（永久保留）")
    for release in releases:
        for platform in ("windows", "android"):
            item = release.get(platform)
            if item:
                print(f"  {platform:7s} 直链 {item['url']}  {item['size'] / 1048576:.1f} MiB")
    print(f"  站点合计 {total / 1048576:.1f} MiB")


if __name__ == "__main__":
    main()
