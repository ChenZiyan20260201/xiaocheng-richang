// 内测通道页面：输码换凭证（cookie 由服务端种），再读内测版信息
(function () {
  const $ = (id) => document.getElementById(id);
  const WEEK = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"];

  const form = $("code-form");
  const input = $("code-input");
  const submit = $("code-submit");
  const msg = $("code-msg");
  const gate = $("gate");
  const buildBox = $("build");

  const setMsg = (text, ok) => {
    if (!msg) return;
    msg.textContent = text || "";
    msg.className = ok ? "insider-msg ok" : "insider-msg";
  };

  const fmtMB = (n) => (Number(n || 0) / 1048576).toFixed(1) + " MB";

  const weeklyText = (w) =>
    w && typeof w.weekday === "number"
      ? `每周${WEEK[w.weekday]} ${String(w.hour).padStart(2, "0")}:00 出新包`
      : "";

  function renderBuild(build, weekly, extra) {
    if (!buildBox) return;
    if (!build || !build.version) {
      setMsg("内测通道开着，但这周的内测包还没放上来。", true);
      return;
    }
    buildBox.hidden = false;
    $("build-version").textContent = "v" + build.version;
    $("build-date").textContent = build.date || "日期未标";
    $("build-weekly").textContent = weeklyText(weekly);

    const win = build.files && build.files.windows;
    const apk = build.files && build.files.android;
    const winBtn = $("dl-windows");
    if (win && winBtn) {
      winBtn.hidden = false;
      winBtn.href = win.url;
      winBtn.setAttribute("download", win.file || "");
      winBtn.textContent = `下载 Windows 内测包（${fmtMB(win.size)}）`;
    }
    const apkBtn = $("dl-android");
    if (apk && apkBtn) {
      apkBtn.hidden = false;
      apkBtn.href = apk.url;
      apkBtn.setAttribute("download", apk.file || "");
      apkBtn.textContent = `下载 Android 内测包（${fmtMB(apk.size)}）`;
    }

    const list = $("build-notes");
    if (list) {
      list.innerHTML = "";
      (build.notes || []).forEach((n) => {
        const li = document.createElement("li");
        li.textContent = String(n);
        list.appendChild(li);
      });
      if (!list.children.length) {
        const li = document.createElement("li");
        li.textContent = "这一版只修了小问题，没写说明。";
        list.appendChild(li);
      }
    }
    if (extra) $("build-tip").textContent = extra;
  }

  async function loadState() {
    const res = await fetch("/api/insider/latest", { cache: "no-store", credentials: "same-origin" });
    if (res.status === 403) return false;
    let data = null;
    try {
      data = await res.json();
    } catch {
      return false;
    }
    if (!data || !data.ok) return false;
    gate.classList.add("is-pass");
    form.hidden = true;
    renderBuild(data.build, data.weekly, "本周码有效期到 " + (data.code_expires || "下次换码为止") + "。");
    return true;
  }

  form &&
    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const code = (input.value || "").trim();
      if (!code) {
        setMsg("先把内测版本码填上。");
        input.focus();
        return;
      }
      submit.disabled = true;
      setMsg("正在验证…", true);
      try {
        const res = await fetch("/api/insider/redeem", {
          method: "POST",
          headers: { "content-type": "application/json" },
          credentials: "same-origin",
          body: JSON.stringify({ code }),
        });
        const data = await res.json().catch(() => null);
        if (!res.ok || !data || !data.ok) {
          setMsg((data && data.error) || "验证失败，稍后再试");
          return;
        }
        // 服务端已种 cookie；这里再按 token 直接给出文件地址，稳妥一点
        setMsg("验证通过，正在读取内测包…", true);
        form.hidden = true;
        gate.classList.add("is-pass");
        renderBuild(data.build, data.weekly, "本周码有效期到 " + (data.expires_at || "下次换码为止") + "。");
        if (history.replaceState) history.replaceState(null, "", "insider");
      } catch (err) {
        setMsg("连不上服务器，检查网络再试");
      } finally {
        submit.disabled = false;
      }
    });

  const out = $("build-out");
  out &&
    out.addEventListener("click", async () => {
      try {
        await fetch("/api/insider/logout", { method: "POST", credentials: "same-origin" });
      } catch {}
      buildBox.hidden = true;
      form.hidden = false;
      gate.classList.remove("is-pass");
      input.value = "";
      setMsg("已退出内测通道，可以换一个码进来。", true);
    });

  loadState();
})();