// 《小城日常》官网：更新日志渲染 + 版本/直链信息
(function () {
  const btn = document.getElementById("download-btn");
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

  // ---------- 最新版直链 ----------
  fetch("version.json", { cache: "no-store" })
    .then((r) => (r.ok ? r.json() : null))
    .then((data) => {
      if (!data || !data.releases || !data.releases.length) return;
      const latest = data.releases[0];
      const previous = data.releases[1];

      setText("nav-version", latest.version);
      setText("spec-version", latest.version);
      setText("spec-size", fmtMB(latest.size) + " 压缩包");
      setText("hero-meta", `Windows 10/11 · 单文件 · 免安装 · 约 ${fmtMB(latest.size)}`);

      if (btn && label) {
        btn.href = latest.url;
        btn.setAttribute("download", latest.file || "");
        label.textContent = `下载 ${latest.version}`;
      }

      if (note) {
        note.innerHTML = "直链下载，解压后双击 <code>CityLife.exe</code> 即可。";
        if (latest.ext === "7z") {
          note.innerHTML += " 压缩包为 7z 格式，Windows 11 可直接打开，更早的系统请装 7-Zip。";
        }
      }

      // 文件只留两版：这里最多出现一个回滚入口
      if (previous && prevSlot) {
        prevSlot.hidden = false;
        prevSlot.innerHTML = "";
        const link = document.createElement("a");
        link.href = previous.url;
        link.setAttribute("download", previous.file || "");
        link.textContent = `需要回滚？下载上一版 ${previous.version}（${fmtMB(previous.size)}）`;
        prevSlot.appendChild(link);
      }
    })
    .catch(() => {});
})();
