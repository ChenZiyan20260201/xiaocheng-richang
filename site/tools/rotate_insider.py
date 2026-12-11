#!/usr/bin/env python3
"""换内测码 / 开关内测通道（直接写 KV，不用登录后台）。

用法：
    export CLOUDFLARE_API_TOKEN=... CLOUDFLARE_ACCOUNT_ID=...
    python3 tools/rotate_insider.py --rotate --note "v2.4.8"          # 默认 7 天：一周一码
    python3 tools/rotate_insider.py --off
    python3 tools/rotate_insider.py --on
    python3 tools/rotate_insider.py --show
"""

import argparse
import json
import os
import random
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone

KV_NAMESPACE = "db87d17931ff4a8a9527a3354b3613fd"
ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"   # 和 Worker 的 makeCode() 同一张表，去掉易混字符


def _auth() -> tuple[str, str]:
    token = os.environ.get("CLOUDFLARE_API_TOKEN")
    account = os.environ.get("CLOUDFLARE_ACCOUNT_ID")
    if not token or not account:
        raise SystemExit("先 export CLOUDFLARE_API_TOKEN 和 CLOUDFLARE_ACCOUNT_ID")
    return token, account


def kv_get(key: str) -> dict:
    token, account = _auth()
    url = (
        f"https://api.cloudflare.com/client/v4/accounts/{account}"
        f"/storage/kv/namespaces/{KV_NAMESPACE}/values/{urllib.parse.quote(key, safe='')}"
    )
    req = urllib.request.Request(url)
    req.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(req, timeout=30) as res:
            return json.loads(res.read().decode("utf-8") or "{}")
    except urllib.error.HTTPError as err:
        if err.code == 404:
            return {}
        raise SystemExit(f"读 KV 失败 {err.code}: {err.read().decode('utf-8', 'ignore')[:200]}")


def kv_put(key: str, payload: dict) -> None:
    token, account = _auth()
    url = (
        f"https://api.cloudflare.com/client/v4/accounts/{account}"
        f"/storage/kv/namespaces/{KV_NAMESPACE}/values/{urllib.parse.quote(key, safe='')}"
    )
    req = urllib.request.Request(url, data=json.dumps(payload, ensure_ascii=False).encode(), method="PUT")
    req.add_header("Authorization", f"Bearer {token}")
    req.add_header("content-type", "application/json")
    with urllib.request.urlopen(req, timeout=30) as res:
        body = json.loads(res.read().decode("utf-8"))
    if not body.get("success"):
        raise SystemExit(f"写 KV 失败: {body}")


def make_code() -> str:
    pick = lambda n: "".join(random.choice(ALPHABET) for _ in range(n))
    return "XC-" + pick(4) + "-" + pick(4)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--rotate", action="store_true", help="换一个新码并开通道")
    parser.add_argument("--on", action="store_true", help="开通道（没码就顺手生成）")
    parser.add_argument("--off", action="store_true", help="关通道，旧凭证立刻失效")
    parser.add_argument("--show", action="store_true", help="只看当前配置")
    parser.add_argument("--note", default="", help="这版备注")
    parser.add_argument("--days", type=int, default=7, help="码有效期（天），一周一码就填 7")
    parser.add_argument("--weekday", type=int, default=6, help="出包星期 0=周日")
    parser.add_argument("--hour", type=int, default=20, help="出包时刻")
    args = parser.parse_args()

    cfg = kv_get("insider:cfg") or {}
    cfg.setdefault("weekly", {"weekday": args.weekday, "hour": args.hour})
    now = datetime.now(timezone.utc)

    if args.rotate:
        # 期次：同月接着上一期数，换月从 01 开始
        ym = now.strftime("%Y-%m")
        prev = str(cfg.get("issue", ""))
        seq = int(prev[-2:]) + 1 if prev.startswith(ym) else 1
        cfg["issue"] = f"{ym}-{seq:02d}"
        cfg["code"] = make_code()
        cfg["active"] = True
        cfg["note"] = args.note or cfg.get("note", "")
        cfg["rotated_at"] = now.isoformat(timespec="seconds").replace("+00:00", "Z")
        cfg["expires_at"] = (now + timedelta(days=args.days)).isoformat(timespec="seconds").replace("+00:00", "Z")
        kv_put("insider:cfg", cfg)
        print(f"新内测码 {cfg['code']}（{args.days} 天有效，到期或下次换码作废）")
        print(f"ISSUE={cfg['issue']}")
        return

    if args.on:
        if not cfg.get("code"):
            cfg["code"] = make_code()
            cfg["rotated_at"] = now.isoformat(timespec="seconds").replace("+00:00", "Z")
        cfg["active"] = True
        kv_put("insider:cfg", cfg)
        print(f"通道已开，当前码 {cfg['code']}")
        return

    if args.off:
        cfg["active"] = False
        kv_put("insider:cfg", cfg)
        print("通道已关，旧凭证全部失效")
        return

    build = kv_get("insider:ver") or {}
    print(json.dumps({"cfg": cfg, "build": build}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()