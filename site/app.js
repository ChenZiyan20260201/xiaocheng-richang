// 《小城日常》官网：更新日志渲染 + 版本/直链信息
(function () {
  const btn = document.getElementById("download-btn");
  const androidBtn = document.getElementById("download-android");
  const androidNote = document.getElementById("download-android-note");
  const label = btn ? btn.querySelector(".btn-label") : null;
  const note = document.getElementById("download-note");
  const prevSlot = document.getElementById("download-prev");

  const setText = (id, text) => {
    const el = document.getElementById(id);
    if (el) el.textContent = text;
  };
  const fmtMB = (bytes) => (bytes / 1048576).toFixed(bytes > 10485760 ? 0 : 1) + " MB";

  // ---------- 更新日志（永久保留，全部由 changelog.json 渲染）----------
  fetch("changelog.json", { cache: "no-store" })
    .then((r) => (r.ok ? r.json() : []))
    .then((list) => {
      const host = document.getElementById("changelog-list");
      if (!host || !Array.isArray(list) || !list.length) return;
      host.innerHTML = "";
      list.forEach((entry) => {
        const li = document.createElement("li");
        const head = document.createElement("b");
        head.textContent = entry.version;
        const body = document.createElement("span");
        const date = entry.date ? `<em>${entry.date}</em>` : "";
        body.innerHTML = date + (entry.notes || []).map((n) => `<i>${n}</i>`).join("");
        li.append(head, body);
        host.appendChild(li);
      });
    })
    .catch(() => {});

  // ---------- 下一版倒计时（next.json 由开工时写入）----------
  const pad2 = (n) => String(Math.max(0, Math.floor(n))).padStart(2, "0");
  const timerEl = document.getElementById("next-timer");
  const stateEl = document.getElementById("next-state");
  const planEl = document.getElementById("next-plan");
  const titleEl = document.getElementById("next-title");
  const verEl = document.getElementById("next-ver");
  const lastEl = document.getElementById("next-last");
  const fmtDur = (sec) => {
    sec = Math.max(0, Math.round(sec));
    if (sec < 60) return sec + " 秒";
    const m = Math.floor(sec / 60);
    const s = sec % 60;
    return s ? `${m} 分 ${s} 秒` : `${m} 分钟`;
  };
  const hhmm = (iso) => {
    const d = new Date(iso);
    if (!d || isNaN(d.getTime())) return "--:--";
    return `${pad2(d.getHours())}:${pad2(d.getMinutes())}`;
  };
  const renderLast = (data) => {
    if (!lastEl) return;
    const last = data && data.last;
    if (!last || !last.version || !last.started_at || !last.finished_at) {
      lastEl.textContent = "";
      return;
    }
    const est = (new Date(last.eta).getTime() - new Date(last.started_at).getTime()) / 1000;
    const act = (new Date(last.finished_at).getTime() - new Date(last.started_at).getTime()) / 1000;
    if (!(act > 0)) { lastEl.textContent = ""; return; }
    const diff = Math.round(act - est);
    const off = est > 0 ? Math.abs(diff) / est : 0;
    const diffTxt = !(est > 0)
      ? "开工时未记预估"
      : off <= 0.4
        ? (diff === 0 ? "和预估基本一致" : diff > 0 ? `比预估晚 ${fmtDur(Math.abs(diff))}` : `比预估早 ${fmtDur(Math.abs(diff))}`)
        : (diff > 0 ? `超出预估 ${fmtDur(Math.abs(diff))}，下轮预估已按实测收紧` : `预估偏保守，下轮预估已按实测收紧`);
    lastEl.textContent = `上一轮 ${last.version} 已交付：${hhmm(last.started_at)} 开工 → ${hhmm(last.finished_at)} 收工，实际用时 ${fmtDur(act)}（开工预估 ${fmtDur(est)}，${diffTxt}）。`;
  };

  fetch("next.json", { cache: "no-store" })
    .then((r) => (r.ok ? r.json() : null))
    .then((data) => {
      if (!timerEl) return;
      if (!data || data.state !== "countdown" || !data.eta) {
        titleEl.textContent = "当前未产生更新规划";
        planEl.textContent = data && data.plan ? data.plan : "还没有接到新的需求，收到需求后会在这里挂出下一版倒计时。";
        timerEl.textContent = "--:--:--";
        timerEl.classList.add("is-idle");
        stateEl.textContent = "IDLE";
        verEl.textContent = "";
        renderLast(data);
        return;
      }
      renderLast(data);
      const target = new Date(data.eta).getTime();
      titleEl.textContent = "正在做：" + (data.plan || "小版本更新");
      verEl.textContent = data.version ? data.version : "";
      if (data.adjust) planEl.textContent = data.adjust;
      else planEl.textContent = "倒计时按当前进度实时走，随机型与工作量微调。";
      const tick = () => {
        const ms = target - Date.now();
        const over = -ms;
        if (ms > 0) {
          const total = Math.ceil(ms / 1000);
          timerEl.textContent = `${pad2(total / 3600)}:${pad2((total % 3600) / 60)}:${pad2(total % 60)}`;
          timerEl.classList.remove("is-over");
          stateEl.textContent = "预计剩余时间";
        } else {
          timerEl.textContent = "00:00:00";
          timerEl.classList.add("is-over");
          stateEl.textContent = over < 90000
            ? `已到预计时间，正在收尾（超出 ${Math.floor(over / 1000)} 秒）`
            : "预计时间已过，正在收尾并准备发布";
        }
      };
      tick();
      setInterval(tick, 500);
    })
    .catch(() => {
      if (titleEl) titleEl.textContent = "当前未产生更新规划";
    });

  // ---------- 最新版直链 ----------
  fetch("version.json", { cache: "no-store" })
    .then((r) => (r.ok ? r.json() : null))
    .then((data) => {
      if (!data || !data.releases || !data.releases.length) return;
      const latest = data.releases[0];
      const previous = data.releases[1];
      const win = latest.windows || latest;
      const android = latest.android || null;

      setText("nav-version", latest.version);
      setText("spec-version", latest.version);
      setText("spec-size", fmtMB(win.size) + " 压缩包");
      setText("hero-meta", `Windows 10/11 · 安卓 · 单文件 · 免安装 · 约 ${fmtMB(win.size)}`);

      if (btn && label) {
        btn.href = win.url;
        btn.setAttribute("download", win.file || "");
        label.textContent = `下载 Windows 版 ${latest.version}`;
      }

      if (androidBtn && android) {
        androidBtn.hidden = false;
        androidBtn.href = android.url;
        androidBtn.setAttribute("download", android.file || "");
        const alabel = androidBtn.querySelector(".btn-label");
        if (alabel) alabel.textContent = `下载 Android 版（${fmtMB(android.size)}）`;
        if (androidNote) androidNote.hidden = false;
      }

      if (note) {
        note.innerHTML = "直链下载，解压后双击 <code>CityLife.exe</code> 即可。";
        if (win.ext === "7z") {
          note.innerHTML += " 压缩包为 7z 格式，Windows 11 可直接打开，更早的系统请装 7-Zip。";
        }
      }

      // 文件只留两版：这里最多出现一个回滚入口
      if (previous && prevSlot) {
        const prevWin = previous.windows || previous;
        prevSlot.hidden = false;
        prevSlot.innerHTML = "";
        const link = document.createElement("a");
        link.href = prevWin.url;
        link.setAttribute("download", prevWin.file || "");
        link.textContent = `需要回滚？下载上一版 ${previous.version}（${fmtMB(prevWin.size)}）`;
        prevSlot.appendChild(link);
      }
    })
    .catch(() => {});
})();
