// 《小城日常》账号服务：Cloudflare Pages Functions（_worker.js 高级模式）
// 存储：KV 命名空间 USERS
//   user:<小写账号> -> {name, salt, hash, created_at}
//   sess:<token>    -> {name, key}（30 天过期）
// 站点与游戏共用同一套接口：/api/register /api/login /api/me /api/logout

const enc = new TextEncoder();
const SESSION_TTL = 60 * 60 * 24 * 30;
const NAME_RE = /^[\w\u4e00-\u9fa5]{3,16}$/;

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
  return token;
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

    const token = await newSession(env, rec.name, key);
    return json({ ok: true, name: rec.name, token });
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
    return json({ ok: true, name: sess.name });
  }

  if (path === "/api/logout" && request.method === "POST") {
    const auth = request.headers.get("authorization") || "";
    const token = auth.replace(/^Bearer\s+/i, "").trim();
    if (token) await env.USERS.delete("sess:" + token);
    return json({ ok: true });
  }

  // ---- 云存档：每个账号一份，键 save:<user key>
  // 存 { name, updated_at, version, data }
  if (path === "/api/save" && (request.method === "GET" || request.method === "PUT" || request.method === "POST")) {
    const { sess } = await readSession(env, request);
    if (!sess) return json({ ok: false, error: "登录已过期，请重新登录" }, 401);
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
    const packed = JSON.stringify({
      name: sess.name,
      updated_at: String(body.updated_at || new Date().toISOString()),
      version: String(body.version || ""),
      data,
    });
    if (packed.length > 256 * 1024) return json({ ok: false, error: "存档太大" }, 413);
    await env.USERS.put(key, packed);
    return json({ ok: true, updated_at: String(body.updated_at || ""), bytes: packed.length });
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
    if (env.ASSETS) return env.ASSETS.fetch(request);
    return new Response("not found", { status: 404 });
  },
};
