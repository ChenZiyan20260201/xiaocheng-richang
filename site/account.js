// 官网账号：注册 / 登录 / 保持登录（token 存在 localStorage）
(function () {
  const API = "/api";
  const KEY = "xcrc_account";

  const modal = document.getElementById("auth-modal");
  if (!modal) return;
  const navBtn = document.getElementById("nav-account");
  const form = document.getElementById("auth-form");
  const nameEl = document.getElementById("auth-name");
  const passEl = document.getElementById("auth-pass");
  const msgEl = document.getElementById("auth-msg");
  const submitEl = document.getElementById("auth-submit");
  const doneBox = document.getElementById("auth-done");
  const whoEl = document.getElementById("auth-who");
  const logoutEl = document.getElementById("auth-logout");
  const tabs = [...modal.querySelectorAll(".auth-tab")];

  let mode = "login";
  let state = read();

  function read() {
    try {
      const raw = localStorage.getItem(KEY);
      return raw ? JSON.parse(raw) : null;
    } catch {
      return null;
    }
  }
  function write(v) {
    state = v;
    try {
      if (v) localStorage.setItem(KEY, JSON.stringify(v));
      else localStorage.removeItem(KEY);
    } catch {
      /* 隐私模式下忽略 */
    }
    paint();
  }
  function msg(text, kind) {
    msgEl.textContent = text || "";
    msgEl.className = "auth-msg" + (kind ? " is-" + kind : "");
  }
  function paint() {
    const name = state && state.name;
    if (navBtn) {
      navBtn.textContent = name || "登录";
      navBtn.classList.toggle("is-on", !!name);
    }
    doneBox.hidden = !name;
    form.hidden = !!name;
    if (name) whoEl.textContent = name;
    tabs.forEach((t) => {
      t.classList.toggle("is-on", t.dataset.tab === mode);
    });
    submitEl.textContent = mode === "login" ? "登录" : "注册并登录";
    passEl.autocomplete = mode === "login" ? "current-password" : "new-password";
  }
  function open() {
    modal.hidden = false;
    document.body.classList.add("auth-open");
    msg("");
    paint();
    if (!state) setTimeout(() => nameEl.focus(), 30);
  }
  function close() {
    modal.hidden = true;
    document.body.classList.remove("auth-open");
  }

  async function post(path, body, token) {
    const headers = { "content-type": "application/json" };
    if (token) headers.authorization = "Bearer " + token;
    const res = await fetch(API + path, {
      method: "POST",
      headers,
      body: JSON.stringify(body || {}),
    });
    let data = {};
    try {
      data = await res.json();
    } catch {
      data = { ok: false, error: "服务器没有返回内容（" + res.status + "）" };
    }
    return data;
  }

  async function submit() {
    const name = nameEl.value.trim();
    const password = passEl.value;
    if (!name || !password) {
      msg("账号和密码都要填", "err");
      return;
    }
    submitEl.disabled = true;
    msg(mode === "login" ? "正在登录…" : "正在注册…");
    try {
      const data = await post(mode === "login" ? "/login" : "/register", { name, password });
      if (!data.ok) {
        msg(data.error || "失败了，稍后再试", "err");
        return;
      }
      write({ name: data.name, token: data.token, at: Date.now() });
      passEl.value = "";
      msg("", "");
    } catch (err) {
      msg("连不上服务器，检查一下网络", "err");
    } finally {
      submitEl.disabled = false;
      verify();
    }
  }

  function setAdminLink(on) {
    let a = document.getElementById("nav-admin");
    if (!on) {
      if (a) a.remove();
      return;
    }
    if (a) return;
    a = document.createElement("a");
    a.id = "nav-admin";
    a.href = "/admin.html";
    a.textContent = "后台";
    a.className = "nav-version";
    a.style.color = "var(--teal)";
    a.title = "管理账号、存档和封禁";
    document.querySelector(".nav-links")?.appendChild(a);
  }

  async function verify() {
    if (!state || !state.token) return;
    try {
      const res = await fetch(API + "/me", {
        headers: { authorization: "Bearer " + state.token },
        cache: "no-store",
      });
      const data = await res.json();
      if (!data.ok) { write(null); setAdminLink(false); }
      else {
        setAdminLink(!!data.admin);
        if (data.name !== state.name) write({ ...state, name: data.name });
      }
    } catch {
      /* 断网时保持本地登录态 */
    }
  }

  navBtn?.addEventListener("click", open);
  modal.querySelectorAll("[data-auth-close]").forEach((el) => el.addEventListener("click", close));
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && !modal.hidden) close();
  });
  tabs.forEach((t) =>
    t.addEventListener("click", () => {
      mode = t.dataset.tab === "register" ? "register" : "login";
      msg("");
      paint();
      nameEl.focus();
    }),
  );
  form?.addEventListener("submit", (e) => {
    e.preventDefault();
    submit();
  });
  logoutEl?.addEventListener("click", async () => {
    const token = state && state.token;
    write(null);
    mode = "login";
    paint();
    if (token) {
      try {
        await post("/logout", {}, token);
      } catch {
        /* 忽略 */
      }
    }
  });

  paint();
  verify();
})();
