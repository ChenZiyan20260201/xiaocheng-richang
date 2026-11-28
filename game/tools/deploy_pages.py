#!/usr/bin/env python3
"""把 Godot Web 导出目录发布到 Cloudflare Pages，并只保留最新两版部署。

用法:
    CF_API_TOKEN=xxx python3 tools/deploy_pages.py --dir build/web --project city-life

环境变量:
    CF_API_TOKEN   必填，需要 Cloudflare Pages : Edit 权限
    CF_ACCOUNT_ID  可选，默认用本账号
    CF_PROJECT     可选，默认 city-life

说明:
    Pages 单个文件上限 25 MiB，而 Godot 的 index.wasm 约 37 MiB，
    脚本会把超限文件切成 .p00/.p01 分片，并在 index.html 注入 fetch 垫片，
    浏览器里仍按原来的 index.wasm 请求，垫片在内存里拼回家。
"""

import argparse
import hashlib
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

import requests

API = "https://api.cloudflare.com/client/v4"
DEFAULT_ACCOUNT = "6e5b2081a4e709e0d9ae5beecb8809e4"
CHUNK_LIMIT = 20 * 1024 * 1024  # 留足余量，低于 Pages 的 25 MiB
HARD_LIMIT = 24 * 1024 * 1024
KEEP_DEPLOYMENTS = 2

SHIM = """<script>
/* 分片垫片：大文件被拆成 .pNN，这里在内存里拼回原始文件 */
(function () {
  const PARTS = __PARTS__;
  const origFetch = window.fetch.bind(window);
  window.fetch = async function (input, init) {
    const raw = typeof input === "string" ? input : (input && input.url) || "";
    const clean = raw.split("?")[0].split("#")[0];
    for (const name in PARTS) {
      if (clean === name || clean.endsWith("/" + name)) {
        const base = /^[a-z][a-z0-9+.-]*:/i.test(raw) ? raw : new URL(raw, location.href).href;
        const buffers = await Promise.all(
          PARTS[name].map((part) =>
            origFetch(new URL(part, base).toString()).then((r) => {
              if (!r.ok) throw new Error(part + " -> " + r.status);
              return r.arrayBuffer();
            })
          )
        );
        const total = buffers.reduce((sum, b) => sum + b.byteLength, 0);
        const merged = new Uint8Array(total);
        let offset = 0;
        for (const buffer of buffers) {
          merged.set(new Uint8Array(buffer), offset);
          offset += buffer.byteLength;
        }
        return new Response(merged, {
          status: 200,
          headers: { "Content-Type": "application/wasm" },
        });
      }
    }
    return origFetch(input, init);
  };
})();
</script>
"""

BADGE = """<div id="build-badge" style="position:fixed;right:10px;bottom:8px;z-index:99;font:12px/1.4 ui-monospace,monospace;color:#9aa4b2;opacity:.75;pointer-events:none">__VERSION__</div>
"""


def prepare(source: Path, version: str) -> tuple[Path, dict]:
    """复制到临时目录，切分超限文件并注入垫片，返回 (目录, 分片表)"""
    staging = Path(tempfile.mkdtemp(prefix="pages-"))
    shutil.copytree(source, staging / "site")
    site = staging / "site"

    parts_map: dict[str, list[str]] = {}
    for path in sorted(site.rglob("*")):
        if not path.is_file() or path.stat().st_size <= HARD_LIMIT:
            continue
        rel = "/" + path.relative_to(site).as_posix()
        data = path.read_bytes()
        names = []
        for index, start in enumerate(range(0, len(data), CHUNK_LIMIT)):
            part_name = f"{rel}.p{index:02d}"
            (site / part_name.lstrip("/")).write_bytes(data[start:start + CHUNK_LIMIT])
            names.append(part_name.lstrip("/"))
        parts_map[rel.lstrip("/")] = names
        path.unlink()
        print(f"  切分 {rel} -> {len(names)} 片")

    index = site / "index.html"
    if index.exists():
        html = index.read_text(encoding="utf-8")
        inject = ""
        if parts_map:
            inject += SHIM.replace("__PARTS__", json.dumps(parts_map, ensure_ascii=False))
        inject += BADGE.replace("__VERSION__", version)
        marker = "<script src=\"index.js\"></script>"
        if marker in html:
            html = html.replace(marker, inject + marker, 1)
        else:
            html = html.replace("</body>", inject + "</body>", 1)
        index.write_text(html, encoding="utf-8")
        print(f"  已注入垫片/版本号：{version}")
    return site, parts_map


def collect(site: Path) -> tuple[dict, dict]:
    manifest = {}
    payload = {}
    for path in sorted(site.rglob("*")):
        if not path.is_file():
            continue
        rel = "/" + path.relative_to(site).as_posix()
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        manifest[rel] = digest
        payload.setdefault(digest, (rel, path))
    return manifest, payload


def deploy(token: str, account: str, project: str, site: Path) -> dict:
    manifest, payload = collect(site)
    files = {}
    handles = []
    for digest, (rel, path) in payload.items():
        handle = open(path, "rb")
        handles.append(handle)
        files[digest] = (rel, handle, "application/octet-stream")
    data = {
        "branch": "main",
        "manifest": json.dumps(manifest, ensure_ascii=False),
    }
    try:
        print(f"  上传 {len(files)} 个文件 …")
        response = requests.post(
            f"{API}/accounts/{account}/pages/projects/{project}/deployments",
            headers={"Authorization": f"Bearer {token}"},
            data=data,
            files=files,
            timeout=600,
        )
    finally:
        for handle in handles:
            handle.close()
    body = response.json()
    if not body.get("success"):
        raise SystemExit(f"上传失败: {json.dumps(body.get('errors'), ensure_ascii=False)}")
    return body["result"]


def list_deployments(token: str, account: str, project: str) -> list:
    response = requests.get(
        f"{API}/accounts/{account}/pages/projects/{project}/deployments",
        headers={"Authorization": f"Bearer {token}"},
        timeout=60,
    )
    body = response.json()
    if not body.get("success"):
        raise SystemExit(f"读取部署列表失败: {body.get('errors')}")
    items = body["result"]
    items.sort(key=lambda item: item.get("created_on", ""), reverse=True)
    return items


def prune(token: str, account: str, project: str) -> None:
    items = list_deployments(token, account, project)
    for item in items[KEEP_DEPLOYMENTS:]:
        url = f"{API}/accounts/{account}/pages/projects/{project}/deployments/{item['id']}"
        requests.delete(
            url,
            headers={"Authorization": f"Bearer {token}"},
            params={"force": "true"},
            timeout=60,
        )
        print(f"  删除旧部署 {item['short_id']} ({item.get('created_on', '')})")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", default="build/web")
    parser.add_argument("--project", default=os.environ.get("CF_PROJECT", "city-life"))
    parser.add_argument("--account", default=os.environ.get("CF_ACCOUNT_ID", DEFAULT_ACCOUNT))
    parser.add_argument("--version", default="")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    token = os.environ.get("CF_API_TOKEN", "")
    version = args.version or "local build"
    source = Path(args.dir)
    if not (source / "index.html").exists():
        raise SystemExit(f"{source} 里没有 index.html，先 make export-web")

    print(f"准备发布 {source} -> {args.project}")
    site, _ = prepare(source, version)
    total = sum(p.stat().st_size for p in site.rglob("*") if p.is_file())
    worst = max((p.stat().st_size for p in site.rglob("*") if p.is_file()), default=0)
    print(f"  文件合计 {total / 1048576:.1f} MiB，最大单文件 {worst / 1048576:.1f} MiB")

    if args.dry_run:
        print(f"  dry-run，输出目录：{site}")
        return
    if not token:
        raise SystemExit("缺少 CF_API_TOKEN")

    result = deploy(token, args.account, args.project, site)
    print(f"  部署完成: {result.get('url')}")
    print(f"  生产地址: https://{args.project}.pages.dev")
    prune(token, args.account, args.project)
    print("  已保留最新", KEEP_DEPLOYMENTS, "版")


if __name__ == "__main__":
    sys.exit(main())
