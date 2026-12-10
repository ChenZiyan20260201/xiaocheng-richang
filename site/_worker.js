// 《小城日常》账号服务：Cloudflare Pages Functions（_worker.js 高级模式）
// 存储：KV 命名空间 USERS
//   user:<小写账号> -> {name, salt, hash, created_at}
//   sess:<token>    -> {name, key}（30 天过期）
// 站点与游戏共用同一套接口：/api/register /api/login /api/me /api/logout

const enc = new TextEncoder();
const SESSION_TTL = 60 * 60 * 24 * 30;
const NAME_RE = /^[\w\u4e00-\u9fa5]{3,16}$/;
// 管理员：这个账号名天然带管理权限，不用在数据里另存角色
const ADMIN_NAMES = ["chenziyan"];

// ---- 内测通道 ----
// KV：
//   insider:cfg            -> {code, note, active, weekly:{weekday,hour}, rotated_at, expires_at}
//   insider:tok:<token>    -> {at, code, ua}   （60 天）
//   insider:ver            -> {version, date, notes, files:{windows:{file,size},android:{...}}, built_at}
//   insider:use:<iso>:<r>  -> {at, code, ok, ua, ip}
// 内测包放在站内 /_insider/<版本>/ 下，Worker 一律拦一道，没码的拿不到文件
const INSIDER_PREFIX = "/_insider/";
const INSIDER_TTL = 60 * 60 * 24 * 14;   // 一周一码，凭证最多留两周
const INSIDER_COOKIE = "xc_it";
const WEEK_NAMES = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"];

const CORS = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "content-type, authorization",
  "access-control-allow-methods": "GET, POST, PUT, OPTIONS",
};

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
      ...CORS,
    },
  });
}

const hex = (buf) =>
  [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");

const unhex = (s) =>
  new Uint8Array((s.match(/.{1,2}/g) || []).map((h) => parseInt(h, 16)));

const randHex = (n) => hex(crypto.getRandomValues(new Uint8Array(n)));

async function pbkdf2(password, saltHex) {
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(password),
    "PBKDF2",
    false,
    ["deriveBits"],
  );
  const bits = await crypto.subtle.deriveBits(
    { name: "PBKDF2", salt: unhex(saltHex), iterations: 100000, hash: "SHA-256" },
    key,
    256,
  );
  return hex(bits);
}

function same(a, b) {
  if (typeof a !== "string" || typeof b !== "string" || a.length !== b.length) return false;
  let out = 0;
  for (let i = 0; i < a.length; i += 1) out |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return out === 0;
}

async function readBody(request) {
  try {
    const raw = await request.text();
    if (!raw) return {};
    return JSON.parse(raw);
  } catch {
    return {};
  }
}

function checkName(name) {
  if (!NAME_RE.test(name)) {
    return "账号要 3–16 位，只能用中文、字母、数字和下划线";
  }
  return "";
}

function checkPassword(password) {
  if (password.length < 6 || password.length > 64) return "密码要 6–64 位";
  return "";
}

async function newSession(env, name, key) {
  const token = randHex(24);
  await env.USERS.put("sess:" + token, JSON.stringify({ name, key }), {
    expirationTtl: SESSION_TTL,
  });
  // 顺便记一份「这个人的 token 列表」，封号时能立刻把他踢下线
  let list = [];
  try {
    list = JSON.parse((await env.USERS.get("sessions:" + key)) || "[]");
    if (!Array.isArray(list)) list = [];
  } catch {
    list = [];
  }
  list = list.filter((t) => t !== token).slice(-29);
  list.push(token);
  await env.USERS.put("sessions:" + key, JSON.stringify(list));
  return token;
}

async function killSessions(env, key) {
  let list = [];
  try {
    list = JSON.parse((await env.USERS.get("sessions:" + key)) || "[]");
    if (!Array.isArray(list)) list = [];
  } catch {
    list = [];
  }
  for (const t of list) await env.USERS.delete("sess:" + t);
  await env.USERS.delete("sessions:" + key);
  return list.length;
}

function parseCookies(request) {
  const raw = request.headers.get("cookie") || "";
  const out = {};
  for (const piece of raw.split(";")) {
    const i = piece.indexOf("=");
    if (i < 0) continue;
    out[piece.slice(0, i).trim()] = decodeURIComponent(piece.slice(i + 1).trim());
  }
  return out;
}

function normCode(s) {
  return String(s || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
}

// 长得像 XC7F3K9QW2 这种，五位一段，好念也好抄
function makeCode() {
  const alphabet = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
  const pick = (n) => {
    const bytes = crypto.getRandomValues(new Uint8Array(n));
    return [...bytes].map((b) => alphabet[b % alphabet.length]).join("");
  };
  return "XC-" + pick(4) + "-" + pick(4);
}

function fmtCode(code) {
  return String(code || "");
}

async function insiderCfg(env) {
  const raw = await env.USERS.get("insider:cfg");
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch {
    return null;
  }
}

async function insiderBuild(env) {
  const raw = await env.USERS.get("insider:ver");
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch {
    return null;
  }
}

// 从 ?t= / x-insider: / cookie 三个地方找 token
async function insiderAuth(env, request, url) {
  let tok = url.searchParams.get("t") || request.headers.get("x-insider") || "";
  if (!tok) tok = parseCookies(request)[INSIDER_COOKIE] || "";
  tok = String(tok).trim();
  if (!tok || tok.length < 16) return null;
  const raw = await env.USERS.get("insider:tok:" + tok);
  if (!raw) return null;
  let rec = null;
  try {
    rec = JSON.parse(raw);
  } catch {
    return null;
  }
  const cfg = await insiderCfg(env);
  // 码被换掉、通道关掉、码过期，旧 token 一律作废
  if (!cfg || !cfg.active) return null;
  if (cfg.expires_at && Date.parse(cfg.expires_at) < Date.now()) return null;
  if (normCode(rec.code) !== normCode(cfg.code)) return null;
  return { token: tok, rec, cfg };
}

// 对内输出：文件地址带上 token，拿到地址的人才能下；不带 token 的裸地址会被 Worker 拦住
function publicBuild(build, token) {
  const files = {};
  const src = (build && build.files) || {};
  for (const platform of Object.keys(src)) {
    const item = src[platform] || {};
    files[platform] = {
      file: String(item.file || ""),
      size: Number(item.size || 0),
      ext: String(item.ext || "7z"),
      url: INSIDER_PREFIX + "v" + String((build && build.version) || "").replace(/^v/, "") + "/" + String(item.file || "") + "?t=" + token,
    };
  }
  return {
    version: String((build && build.version) || "").replace(/^v/, ""),
    tag: String((build && build.version) || ""),
    date: String((build && build.date) || ""),
    notes: Array.isArray(build && build.notes) ? build.notes : [],
    built_at: String((build && build.built_at) || ""),
    files,
  };
}

function insiderDenied() {
  return new Response(
    "<!doctype html><meta charset=\"utf-8\"><title>内测通道</title>" +
      "<body style=\"background:#0b0f14;color:#e7edf5;font:16px/1.7 system-ui;padding:60px 24px;text-align:center\">" +
      "<h1 style=\"font-size:22px\">这个文件在内测通道里</h1>" +
      "<p style=\"color:#93a4b8\">要先在 <a href=\"/insider\" style=\"color:#4fd1c5\">xcrc.pages.dev/insider</a> 输入内测版本码，才能下载。</p>" +
      "</body>",
    { status: 403, headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" } },
  );
}

function isAdmin(rec) {
  if (!rec) return false;
  return rec.role === "admin" || ADMIN_NAMES.includes(String(rec.name || "").toLowerCase());
}

function banInfo(rec) {
  const b = rec && rec.banned;
  if (!b) return null;
  if (typeof b !== "object") return { reason: "", at: "", by: "" };
  return { reason: String(b.reason || ""), at: String(b.at || ""), by: String(b.by || "") };
}

function saveKey(name) {
  return "save:user:" + String(name).toLowerCase();
}

async function loadUser(env, name) {
  const raw = await env.USERS.get("user:" + String(name).toLowerCase());
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch {
    return null;
  }
}

async function writeAudit(env, admin, action, target, detail) {
  const stamp = new Date().toISOString();
  const key = "audit:" + stamp + ":" + randHex(3);
  await env.USERS.put(
    key,
    JSON.stringify({ at: stamp, admin, action, target, detail: detail || "" }),
  );
}

// 从 Authorization: Bearer <token> 取当前会话，取不到返回 {token:"", sess:null}
async function readSession(env, request) {
  const auth = request.headers.get("authorization") || "";
  const token = auth.replace(/^Bearer\s+/i, "").trim();
  if (!token) return { token: "", sess: null };
  const raw = await env.USERS.get("sess:" + token);
  if (!raw) return { token, sess: null };
  try {
    return { token, sess: JSON.parse(raw) };
  } catch {
    return { token, sess: null };
  }
}

async function handleApi(request, env, url) {
  const path = url.pathname.replace(/\/+$/, "");
  if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });

  if (path === "/api/register" && request.method === "POST") {
    const body = await readBody(request);
    const name = String(body.name || "").trim();
    const password = String(body.password || "");
    const nameErr = checkName(name);
    if (nameErr) return json({ ok: false, error: nameErr }, 400);
    const passErr = checkPassword(password);
    if (passErr) return json({ ok: false, error: passErr }, 400);

    const key = "user:" + name.toLowerCase();
    const exist = await env.USERS.get(key);
    if (exist) return json({ ok: false, error: "这个账号已经被注册了" }, 409);

    const salt = randHex(16);
    const hash = await pbkdf2(password, salt);
    const rec = { name, salt, hash, created_at: new Date().toISOString() };
    if (ADMIN_NAMES.includes(name.toLowerCase())) rec.role = "admin";
    await env.USERS.put(key, JSON.stringify(rec));
    const token = await newSession(env, name, key);
    return json({ ok: true, name, token });
  }

  if (path === "/api/login" && request.method === "POST") {
    const body = await readBody(request);
    const name = String(body.name || "").trim();
    const password = String(body.password || "");
    if (!name || !password) return json({ ok: false, error: "账号和密码都要填" }, 400);

    const key = "user:" + name.toLowerCase();
    const raw = await env.USERS.get(key);
    if (!raw) {
      return json(
        { ok: false, error: "账号不存在。刚注册的账号可能要等半分钟才会生效" },
        404,
      );
    }
    let rec;
    try {
      rec = JSON.parse(raw);
    } catch {
      return json({ ok: false, error: "账号数据损坏，请联系作者" }, 500);
    }
    const hash = await pbkdf2(password, rec.salt);
    if (!same(hash, rec.hash)) return json({ ok: false, error: "密码不正确" }, 401);

    const ban = banInfo(rec);
    if (ban) {
      const why = ban.reason ? "：" + ban.reason : "";
      return json({ ok: false, error: "这个账号已被封禁" + why, banned: true }, 403);
    }

    const token = await newSession(env, rec.name, key);
    return json({ ok: true, name: rec.name, token, admin: isAdmin(rec) });
  }

  if (path === "/api/me" && request.method === "GET") {
    const auth = request.headers.get("authorization") || "";
    const token = auth.replace(/^Bearer\s+/i, "").trim();
    if (!token) return json({ ok: false, error: "没有登录" }, 401);
    const raw = await env.USERS.get("sess:" + token);
    if (!raw) return json({ ok: false, error: "登录已过期，请重新登录" }, 401);
    let sess;
    try {
      sess = JSON.parse(raw);
    } catch {
      return json({ ok: false, error: "登录已过期，请重新登录" }, 401);
    }
    const rec = await loadUser(env, sess.name);
    return json({
      ok: true,
      name: sess.name,
      admin: isAdmin(rec),
      banned: banInfo(rec),
    });
  }

  if (path === "/api/logout" && request.method === "POST") {
    const auth = request.headers.get("authorization") || "";
    const token = auth.replace(/^Bearer\s+/i, "").trim();
    if (token) {
      const raw = await env.USERS.get("sess:" + token);
      await env.USERS.delete("sess:" + token);
      if (raw) {
        try {
          const s = JSON.parse(raw);
          const key = "sessions:" + s.key;
          let list = JSON.parse((await env.USERS.get(key)) || "[]");
          if (Array.isArray(list)) {
            list = list.filter((t) => t !== token);
            await env.USERS.put(key, JSON.stringify(list));
          }
        } catch {}
      }
    }
    return json({ ok: true });
  }

  // ---- 云存档：每个账号一份，键 save:<user key>
  // 存 { name, updated_at, version, data }
  if (path === "/api/save" && (request.method === "GET" || request.method === "PUT" || request.method === "POST")) {
    const { sess } = await readSession(env, request);
    if (!sess) return json({ ok: false, error: "登录已过期，请重新登录" }, 401);
    const owner = await loadUser(env, sess.name);
    if (owner && banInfo(owner)) {
      return json({ ok: false, error: "这个账号已被封禁，不能再读写进度", banned: true }, 403);
    }
    const key = "save:" + sess.key;

    if (request.method === "GET") {
      const raw = await env.USERS.get(key);
      if (!raw) return json({ ok: true, empty: true, save: null });
      try {
        return json({ ok: true, empty: false, save: JSON.parse(raw) });
      } catch {
        return json({ ok: true, empty: true, save: null });
      }
    }

    const body = await readBody(request);
    const data = body && body.data;
    if (!data || typeof data !== "object") {
      return json({ ok: false, error: "存档内容不合法" }, 400);
    }
    // 版本号：任何一方（游戏 / 后台）写一次就 +1，客户端按版本号判断谁新
    const curRaw = await env.USERS.get(key);
    let cur = null;
    try {
      cur = curRaw ? JSON.parse(curRaw) : null;
    } catch {}
    const curRev = cur ? Number(cur.rev || 0) : 0;
    const baseRev = body.base_rev === undefined || body.base_rev === null ? null : Number(body.base_rev);
    // 客户端拿着旧版本号来写，说明后台在这期间改过：拒绝并把它最新的那份还回去
    if (baseRev !== null && Number.isFinite(baseRev) && curRev > baseRev) {
      return json({ ok: false, conflict: true, error: "云端有更新的存档", save: cur, rev: curRev }, 409);
    }
    const now = new Date().toISOString();
    const rev = curRev + 1;
    const packed = JSON.stringify({
      name: sess.name,
      updated_at: now,
      version: String(body.version || ""),
      rev,
      data,
    });
    if (packed.length > 256 * 1024) return json({ ok: false, error: "存档太大" }, 413);
    await env.USERS.put(key, packed);
    return json({ ok: true, updated_at: now, rev, bytes: packed.length });
  }

  // ---- 内测通道：输码换 token，之后拿 token 读内测版信息、下内测包
  if (path === "/api/insider/redeem" && request.method === "POST") {
    const body = await readBody(request);
    const given = normCode(body.code);
    const cfg = await insiderCfg(env);
    const ua = String(request.headers.get("user-agent") || "").slice(0, 120);
    const ip = String(request.headers.get("cf-connecting-ip") || "");
    const logUse = async (ok, why) => {
      const at = new Date().toISOString();
      await env.USERS.put(
        "insider:use:" + at + ":" + randHex(3),
        JSON.stringify({ at, ok, why: why || "", ua, ip }),
        { expirationTtl: 60 * 60 * 24 * 180 },
      );
    };
    if (!given) {
      await logUse(false, "空的");
      return json({ ok: false, error: "请填内测版本码" }, 400);
    }
    if (!cfg || !cfg.active || !cfg.code) {
      await logUse(false, "通道关闭");
      return json({ ok: false, error: "内测通道现在关着，等下个内测版开放" }, 403);
    }
    if (cfg.expires_at && Date.now() > Date.parse(cfg.expires_at)) {
      await logUse(false, "码过期");
      return json({ ok: false, error: "这个内测码过期了，找作者要新的" }, 403);
    }
    if (normCode(given) !== normCode(cfg.code)) {
      await logUse(false, "码不对");
      return json({ ok: false, error: "内测版本码不对，检查一下大小写以外的字符" }, 403);
    }
    const token = randHex(24);
    await env.USERS.put(
      "insider:tok:" + token,
      JSON.stringify({ at: new Date().toISOString(), code: cfg.code, ua }),
      { expirationTtl: INSIDER_TTL },
    );
    await logUse(true, "");
    const build = await insiderBuild(env);
    const payload = {
      ok: true,
      token,
      code: fmtCode(cfg.code),
      expires_at: cfg.expires_at || "",
      weekly: cfg.weekly || null,
      build: build ? publicBuild(build, token) : null,
    };
    // 同时种 cookie：浏览器里点下载按钮就带上了，不用把 token 拼在地址上
    return new Response(JSON.stringify(payload), {
      status: 200,
      headers: {
        "content-type": "application/json; charset=utf-8",
        "cache-control": "no-store",
        "set-cookie":
          INSIDER_COOKIE + "=" + token + "; Path=/; Max-Age=" + INSIDER_TTL + "; SameSite=Lax; HttpOnly; Secure",
        ...CORS,
      },
    });
  }

  // 内测版信息：没 token 一律 403，连版本号都不给
  if (path === "/api/insider/latest" && request.method === "GET") {
    const auth = await insiderAuth(env, request, url);
    if (!auth) return json({ ok: false, error: "内测权限已失效，请重新输入版本码", insider: false }, 403);
    const build = await insiderBuild(env);
    if (!build) return json({ ok: true, empty: true, build: null, weekly: auth.cfg.weekly || null });
    return json({
      ok: true,
      empty: false,
      build: publicBuild(build, auth.token),
      weekly: auth.cfg.weekly || null,
      code_expires: auth.cfg.expires_at || "",
    });
  }

  // 内测 token 还活着吗（游戏启动时探一下）
  // 退出内测：cookie 是 HttpOnly，只能由服务端来清
  if (path === "/api/insider/logout" && request.method === "POST") {
    const auth = await insiderAuth(env, request, url);
    if (auth) await env.USERS.delete("insider:tok:" + auth.token);
    return new Response(JSON.stringify({ ok: true }), {
      status: 200,
      headers: {
        "content-type": "application/json; charset=utf-8",
        "cache-control": "no-store",
        "set-cookie": INSIDER_COOKIE + "=; Path=/; Max-Age=0; SameSite=Lax; HttpOnly; Secure",
        ...CORS,
      },
    });
  }

  if (path === "/api/insider/ping" && request.method === "GET") {
    const auth = await insiderAuth(env, request, url);
    if (!auth) return json({ ok: false, insider: false, error: "内测权限已失效" }, 403);
    const build = await insiderBuild(env);
    return json({
      ok: true,
      insider: true,
      version: build ? String(build.version || "") : "",
      weekly: auth.cfg.weekly || null,
      code_expires: auth.cfg.expires_at || "",
    });
  }

  // ---- 管理员接口：只认管理员账号的会话，普通账号一律 403
  if (path.startsWith("/api/admin/")) {
    const { sess } = await readSession(env, request);
    if (!sess) return json({ ok: false, error: "请先登录管理员账号" }, 401);
    const adminRec = await loadUser(env, sess.name);
    if (!isAdmin(adminRec)) return json({ ok: false, error: "这个账号没有管理权限" }, 403);
    const adminName = adminRec.name;

    const collectUsers = async () => {
      const rows = [];
      let cursor = undefined;
      for (let page = 0; page < 10; page += 1) {
        const listed = await env.USERS.list({ prefix: "user:", limit: 200, cursor });
        for (const k of listed.keys) {
          const recRaw = await env.USERS.get(k.name);
          if (!recRaw) continue;
          let rec;
          try {
            rec = JSON.parse(recRaw);
          } catch {
            continue;
          }
          const saveRaw = await env.USERS.get("save:" + k.name);  // k.name 已是 user:xxx
          let save = null;
          if (saveRaw) {
            try {
              save = JSON.parse(saveRaw);
            } catch {
              save = null;
            }
          }
          rows.push({ rec, save, bytes: saveRaw ? saveRaw.length : 0 });
        }
        cursor = listed.cursor;
        if (!cursor) break;
      }
      return rows;
    };

    const rowView = (row) => {
      const d = (row.save && row.save.data) || {};
      const last = d.last && typeof d.last === "object" ? d.last : {};
      return {
        name: row.rec.name,
        created_at: row.rec.created_at || "",
        admin: isAdmin(row.rec),
        banned: banInfo(row.rec),
        updated_at: (row.save && row.save.updated_at) || "",
        version: (row.save && row.save.version) || "",
        bytes: row.bytes,
        money: Number(d.money || 0),
        earned_total: Number(d.earned_total || 0),
        jobs_done: Number(d.jobs_done || 0),
        chars_typed: Number(d.chars_typed || 0),
        best_job: Number(d.best_job || 0),
        zone: String(last.zone || ""),
      };
    };

    if (path === "/api/admin/overview" && request.method === "GET") {
      const rows = await collectUsers();
      const views = rows.map(rowView);
      const weekAgo = Date.now() - 7 * 86400000;
      return json({
        ok: true,
        admin: adminName,
        users: views.length,
        banned: views.filter((v) => v.banned).length,
        with_save: views.filter((v) => v.bytes > 0).length,
        money_total: views.reduce((a, v) => a + v.money, 0),
        jobs_total: views.reduce((a, v) => a + v.jobs_done, 0),
        active_7d: views.filter((v) => v.updated_at && Date.parse(v.updated_at) > weekAgo).length,
      });
    }

    if (path === "/api/admin/users" && request.method === "GET") {
      const q = String(url.searchParams.get("q") || "").trim().toLowerCase();
      const rows = await collectUsers();
      let views = rows.map(rowView);
      if (q) {
        views = views.filter(
          (v) => v.name.toLowerCase().includes(q) || v.zone.toLowerCase().includes(q),
        );
      }
      views.sort((a, b) => String(b.updated_at).localeCompare(String(a.updated_at)));
      return json({ ok: true, total: views.length, users: views });
    }

    if (path === "/api/admin/user" && request.method === "GET") {
      const name = String(url.searchParams.get("name") || "").trim();
      const rec = await loadUser(env, name);
      if (!rec) return json({ ok: false, error: "没有这个账号" }, 404);
      const saveRaw = await env.USERS.get(saveKey(name));
      let save = null;
      if (saveRaw) {
        try {
          save = JSON.parse(saveRaw);
        } catch {
          save = null;
        }
      }
      return json({
        ok: true,
        user: {
          name: rec.name,
          created_at: rec.created_at || "",
          admin: isAdmin(rec),
          banned: banInfo(rec),
        },
        save,
        bytes: saveRaw ? saveRaw.length : 0,
      });
    }

    if (path === "/api/admin/save" && request.method === "POST") {
      const body = await readBody(request);
      const name = String(body.name || "").trim();
      const data = body.data;
      if (!name || !data || typeof data !== "object" || Array.isArray(data)) {
        return json({ ok: false, error: "要指定账号和一份对象形式的存档" }, 400);
      }
      const rec = await loadUser(env, name);
      if (!rec) return json({ ok: false, error: "没有这个账号" }, 404);
      const now = new Date().toISOString();
      const curRaw = await env.USERS.get(saveKey(rec.name));
      let curRev = 0;
      try {
        curRev = curRaw ? Number(JSON.parse(curRaw).rev || 0) : 0;
      } catch {}
      const rev = curRev + 1;
      const packed = JSON.stringify({
        name: rec.name,
        updated_at: now,
        version: String(body.version || "admin"),
        rev,
        by: adminName,
        data,
      });
      if (packed.length > 256 * 1024) return json({ ok: false, error: "存档太大（上限 256KB）" }, 413);
      await env.USERS.put(saveKey(name), packed);
      await writeAudit(env, adminName, "save", rec.name, "改存档 · " + packed.length + " 字节");
      return json({ ok: true, name: rec.name, updated_at: now, rev, bytes: packed.length });
    }

    if (path === "/api/admin/ban" && request.method === "POST") {
      const body = await readBody(request);
      const name = String(body.name || "").trim();
      const wantBan = !!body.banned;
      const reason = String(body.reason || "").slice(0, 120);
      const rec = await loadUser(env, name);
      if (!rec) return json({ ok: false, error: "没有这个账号" }, 404);
      if (isAdmin(rec)) return json({ ok: false, error: "不能封禁管理员账号" }, 400);
      const now = new Date().toISOString();
      if (wantBan) {
        rec.banned = { reason, at: now, by: adminName };
      } else {
        rec.banned = null;
      }
      await env.USERS.put("user:" + name.toLowerCase(), JSON.stringify(rec));
      let kicked = 0;
      if (wantBan) kicked = await killSessions(env, "user:" + name.toLowerCase());
      await writeAudit(
        env,
        adminName,
        wantBan ? "ban" : "unban",
        rec.name,
        (wantBan ? "封禁：" + (reason || "未写原因") : "解封") + (kicked ? " · 踢下线 " + kicked + " 个会话" : ""),
      );
      return json({ ok: true, name: rec.name, banned: banInfo(rec), kicked });
    }

    if (path === "/api/admin/reset" && request.method === "POST") {
      const body = await readBody(request);
      const name = String(body.name || "").trim();
      const rec = await loadUser(env, name);
      if (!rec) return json({ ok: false, error: "没有这个账号" }, 404);
      await env.USERS.delete(saveKey(name));
      await writeAudit(env, adminName, "reset", rec.name, "清空云端进度");
      return json({ ok: true, name: rec.name });
    }

    if (path === "/api/admin/delete" && request.method === "POST") {
      const body = await readBody(request);
      const name = String(body.name || "").trim();
      const rec = await loadUser(env, name);
      if (!rec) return json({ ok: false, error: "没有这个账号" }, 404);
      if (isAdmin(rec)) return json({ ok: false, error: "不能删除管理员账号" }, 400);
      const key = "user:" + name.toLowerCase();
      await killSessions(env, key);
      await env.USERS.delete(saveKey(name));
      await env.USERS.delete(key);
      await writeAudit(env, adminName, "delete", rec.name, "删除账号与存档");
      return json({ ok: true, name: rec.name });
    }

    if (path === "/api/admin/audit" && request.method === "GET") {
      const limit = Math.min(Math.max(parseInt(url.searchParams.get("limit") || "40", 10) || 40, 1), 200);
      const listed = await env.USERS.list({ prefix: "audit:", limit: 1000 });
      const items = [];
      for (const k of listed.keys) {
        const raw = await env.USERS.get(k.name);
        if (!raw) continue;
        try {
          items.push(JSON.parse(raw));
        } catch {}
      }
      items.sort((a, b) => String(b.at).localeCompare(String(a.at)));
      return json({ ok: true, items: items.slice(0, limit) });
    }

    if (path === "/api/admin/insider" && request.method === "GET") {
      const cfg = (await insiderCfg(env)) || { code: "", active: false };
      const build = await insiderBuild(env);
      const listed = await env.USERS.list({ prefix: "insider:use:", limit: 200 });
      const uses = [];
      for (const k of listed.keys) {
        const raw = await env.USERS.get(k.name);
        if (!raw) continue;
        try {
          uses.push(JSON.parse(raw));
        } catch {}
      }
      uses.sort((a, b) => String(b.at).localeCompare(String(a.at)));
      return json({
        ok: true,
        code: cfg.code || "",
        active: !!cfg.active,
        note: cfg.note || "",
        weekly: cfg.weekly || { weekday: 6, hour: 20 },
        rotated_at: cfg.rotated_at || "",
        expires_at: cfg.expires_at || "",
        build: build || null,
        uses: uses.slice(0, 60),
        ok_count: uses.filter((u) => u.ok).length,
      });
    }

    if (path === "/api/admin/insider" && request.method === "POST") {
      const body = await readBody(request);
      const action = String(body.action || "");
      const cfg = (await insiderCfg(env)) || { code: "", active: false, weekly: { weekday: 6, hour: 20 } };
      if (action === "rotate") {
        cfg.code = makeCode();
        cfg.active = true;
        cfg.note = String(body.note || "").slice(0, 60);
        cfg.rotated_at = new Date().toISOString();
        const days = Math.max(1, Math.min(180, parseInt(body.days, 10) || 30));
        cfg.expires_at = new Date(Date.now() + days * 86400000).toISOString();
        await env.USERS.put("insider:cfg", JSON.stringify(cfg));
        await writeAudit(env, adminName, "insider", "code", "换内测码 " + cfg.code + "（" + days + " 天）");
        return json({ ok: true, code: cfg.code, active: true, expires_at: cfg.expires_at });
      }
      if (action === "toggle") {
        cfg.active = !!body.active;
        if (!cfg.code) cfg.code = makeCode();
        await env.USERS.put("insider:cfg", JSON.stringify(cfg));
        await writeAudit(env, adminName, "insider", "gate", cfg.active ? "开内测通道" : "关内测通道");
        return json({ ok: true, active: cfg.active, code: cfg.code });
      }
      if (action === "weekly") {
        const weekday = Math.max(0, Math.min(6, parseInt(body.weekday, 10)));
        const hour = Math.max(0, Math.min(23, parseInt(body.hour, 10)));
        cfg.weekly = { weekday, hour };
        if (!cfg.code) {
          cfg.code = makeCode();
          cfg.active = true;
          cfg.rotated_at = new Date().toISOString();
        }
        await env.USERS.put("insider:cfg", JSON.stringify(cfg));
        await writeAudit(env, adminName, "insider", "weekly", "内测节奏 " + WEEK_NAMES[weekday] + " " + hour + ":00");
        return json({ ok: true, weekly: cfg.weekly });
      }
      return json({ ok: false, error: "不认识的 action" }, 400);
    }

    return json({ ok: false, error: "没有这个管理接口" }, 404);
  }

  // ---- 检查更新：直接读站点上的 changelog.json，保持单一来源
  if (path === "/api/version" && request.method === "GET") {
    let list = null;
    try {
      const res = await env.ASSETS.fetch(new URL("/changelog.json", url).toString());
      if (res.ok) list = await res.json();
    } catch {
      list = null;
    }
    if (!Array.isArray(list) || list.length === 0) {
      return json({ ok: false, error: "版本信息暂时读不到" }, 503);
    }
    const latest = list[0];
    return json({
      ok: true,
      latest: String(latest.version || "").replace(/^v/, ""),
      title: String(latest.title || ""),
      notes: Array.isArray(latest.notes) ? latest.notes.slice(0, 6) : [],
      date: String(latest.date || ""),
      page: "https://xcrc.pages.dev",
    });
  }

  return json({ ok: false, error: "没有这个接口" }, 404);
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname.startsWith("/api/")) {
      if (!env.USERS) return json({ ok: false, error: "账号服务未绑定 KV" }, 500);
      try {
        return await handleApi(request, env, url);
      } catch (err) {
        return json({ ok: false, error: "服务出错：" + String(err && err.message || err) }, 500);
      }
    }
    // 内测包：没码的人连文件都拿不到（不是靠前端藏链接）
    if (url.pathname.startsWith(INSIDER_PREFIX)) {
      if (!env.USERS) return insiderDenied();
      try {
        const auth = await insiderAuth(env, request, url);
        if (!auth) return insiderDenied();
        const res = await env.ASSETS.fetch(request);
        const out = new Response(res.body, res);
        out.headers.set("cache-control", "private, no-store");
        out.headers.set("x-robots-tag", "noindex, nofollow");
        return out;
      } catch (err) {
        return insiderDenied();
      }
    }
    if (env.ASSETS) return env.ASSETS.fetch(request);
    return new Response("not found", { status: 404 });
  },
};
