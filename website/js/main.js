(() => {
  "use strict";
  const $ = (s, r = document) => r.querySelector(s);
  const el = (tag, props = {}, ...kids) => {
    const n = document.createElement(tag);
    for (const [k, v] of Object.entries(props)) {
      if (k === "class") n.className = v;
      else if (k === "text") n.textContent = v;
      else n.setAttribute(k, v);
    }
    kids.forEach(k => n.append(k));
    return n;
  };

  /* ---------- theme + menu ---------- */
  const root = document.documentElement;
  try { const t = localStorage.getItem("focus-theme"); if (t) root.dataset.theme = t; } catch (_) {}
  $("#theme").addEventListener("click", () => {
    const dark = getComputedStyle(root).colorScheme === "dark";
    const next = dark ? "light" : "dark";
    root.dataset.theme = next;
    try { localStorage.setItem("focus-theme", next); } catch (_) {}
  });
  const burger = $("#burger"), menu = $("#menu");
  burger.addEventListener("click", () => {
    const open = menu.classList.toggle("open");
    burger.setAttribute("aria-expanded", String(open));
  });
  menu.addEventListener("click", e => { if (e.target.closest("a")) { menu.classList.remove("open"); burger.setAttribute("aria-expanded", "false"); } });

  /* ---------- hero ring (decorative countdown) ---------- */
  (function ring() {
    const arc = $("#ring-arc"), label = $("#ring-time");
    const total = 25 * 60, C = 804;
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) { arc.style.strokeDashoffset = C * 0.25; return; }
    arc.classList.add("ring-arc");
    let left = total - 7;
    const draw = () => {
      const m = String(Math.floor(left / 60)).padStart(2, "0"), s = String(left % 60).padStart(2, "0");
      label.textContent = m + ":" + s;
      arc.style.strokeDashoffset = String(C * (1 - left / total));
    };
    draw();
    setInterval(() => { left = left <= 1 ? total : left - 1; draw(); }, 1000);
  })();

  /* ---------- repo detection ---------- */
  function detectRepo() {
    const cfg = (window.FOCUS_CONFIG && window.FOCUS_CONFIG.repo) || "";
    if (/^[\w.-]+\/[\w.-]+$/.test(cfg) && !cfg.includes("__")) return cfg;
    const m = location.hostname.match(/^([\w-]+)\.github\.io$/i);
    if (m) {
      const name = location.pathname.split("/").filter(Boolean)[0] || (m[1] + ".github.io");
      return m[1] + "/" + name;
    }
    return null;
  }
  const repo = detectRepo();
  const repoUrl = repo ? "https://github.com/" + repo : null;
  if (repoUrl) {
    $("#f-repo").href = repoUrl;
    $("#f-issues").href = repoUrl + "/issues";
    $("#cl-all").href = repoUrlReleases();
    $("#rb-link").href = repoUrlReleases();
  } else {
    $("#f-repo").hidden = true; $("#f-issues").hidden = true; $("#cl-all").hidden = true;
  }
  function repoUrlReleases() { return repoUrl + "/releases"; }

  /* ---------- helpers ---------- */
  const fmtSize = b => b >= 1048576 ? (b / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(b / 1024)) + " KB";
  const fmtDate = iso => new Date(iso).toLocaleDateString("en", { year: "numeric", month: "short", day: "numeric" });

  function classify(a) {
    const n = a.name.toLowerCase();
    if (n.endsWith(".zsync") || n.endsWith(".sha256") || n.endsWith(".sig") || n.endsWith(".txt")) return null;
    if (n.endsWith(".apk")) return { os: "android", kind: "APK", note: "Android sideload package" };
    if (n.endsWith(".appimage")) return { os: "linux", kind: "AppImage", note: "Any distribution" };
    if (n.endsWith(".deb")) return { os: "linux", kind: "DEB", note: "Ubuntu, Linux Mint, Debian" };
    if (n.endsWith(".pkg.tar.zst")) return { os: "linux", kind: "Arch package", note: "Arch Linux (pacman -U)" };
    if (n.endsWith(".rpm")) return { os: "linux", kind: "RPM", note: "Fedora, openSUSE" };
    if (n.includes("linux") && (n.endsWith(".tar.gz") || n.endsWith(".tgz"))) return { os: "linux", kind: "Portable tar.gz", note: "Extract and run" };
    if (n === "focus-setup-x64.exe") return { os: "windows", kind: "Installer", note: "Setup wizard for Windows 10/11 (64-bit)", primary: true };
    if (n.endsWith(".exe") || n.endsWith(".msi") || n.endsWith(".msix")) return { os: "windows", kind: n.split(".").pop().toUpperCase(), note: "Windows installer" };
    if (n.includes("windows") && n.endsWith(".zip")) return { os: "windows", kind: "Portable ZIP", note: "No install: unzip and run focus.exe" };
    return null;
  }

  function osGuess() {
    const ua = navigator.userAgent || "";
    if (/android/i.test(ua)) return "android";
    if (/windows/i.test(ua)) return "windows";
    if (/linux|x11|cros/i.test(ua)) return "linux";
    return null;
  }

  /* ---------- GitHub Releases ---------- */
  async function loadReleases() {
    const key = "focus-releases:" + repo;
    try {
      const c = JSON.parse(sessionStorage.getItem(key) || "null");
      if (c && Date.now() - c.t < 10 * 60 * 1000) return c.d;
    } catch (_) {}
    const res = await fetch("https://api.github.com/repos/" + repo + "/releases?per_page=30", { headers: { Accept: "application/vnd.github+json" } });
    if (!res.ok) throw new Error(res.status === 403 ? "GitHub rate limit reached" : "GitHub answered " + res.status);
    const data = await res.json();
    try { sessionStorage.setItem(key, JSON.stringify({ t: Date.now(), d: data })); } catch (_) {}
    return data;
  }

  function showError(msg) {
    const box = $("#dl-error");
    box.hidden = false;
    box.textContent = "";
    box.append(msg + " ");
    if (repoUrl) box.append(el("a", { href: repoUrlReleases(), target: "_blank", rel: "noopener", text: "Open the releases page on GitHub." }));
    $("#dl-grid").hidden = true;
    $("#dl-sub").textContent = "Downloads are hosted on GitHub Releases.";
    $("#hero-note").textContent = "";
    $("#cl-list").textContent = "Release notes could not be loaded.";
  }

  function renderDownloads(rel) {
    const groups = { windows: [], linux: [], android: [] };
    for (const a of rel.assets) { const c = classify(a); if (c) groups[c.os].push({ a, c }); }
    // The installer is the main Windows download; the ZIP stays as a secondary option.
    groups.windows.sort((x, y) => (y.c.primary ? 1 : 0) - (x.c.primary ? 1 : 0));
    const order = [["windows", "Windows"], ["linux", "Linux"], ["android", "Android"]];
    const mine = osGuess();
    const grid = $("#dl-grid");
    grid.textContent = "";
    for (const [os, title] of order) {
      const items = groups[os];
      const card = el("div", { class: "dl" + (os === mine ? " you" : "") });
      card.append(el("div", { class: "dl-head" }, el("h3", { text: title }), os === mine ? el("span", { class: "badge", text: "Your system" }) : ""));
      if (!items.length) {
        card.append(el("p", { class: "none", text: "No " + title + " file is attached to " + rel.tag_name + "." }));
      } else {
        const ul = el("ul");
        for (const { a, c } of items) {
          ul.append(el("li", {},
            el("span", { class: "nm" }, el("b", { text: c.kind }), el("small", { text: c.note + " · " + fmtSize(a.size) }), el("small", { text: a.name })),
            el("a", { class: "btn btn-sm" + (!c.primary && items.some(x => x.c.primary) ? " btn-ghost" : ""), href: a.browser_download_url, rel: "noopener", "aria-label": "Download " + a.name, text: "Download" })));
        }
        card.append(ul);
      }
      grid.append(card);
    }
    // hero button goes straight to the best file for this system
    const best = groups[mine] && groups[mine][0];
    if (best) {
      const b = $("#hero-dl");
      b.href = best.a.browser_download_url;
      b.textContent = "Download for " + order.find(o => o[0] === mine)[1];
      $("#hero-note").textContent = rel.tag_name + " · " + best.c.kind + " · " + fmtSize(best.a.size);
    } else {
      $("#hero-note").textContent = "Latest version " + rel.tag_name + " · " + fmtDate(rel.published_at);
    }
  }

  /* minimal safe markdown -> DOM (release notes) */
  function inline(text, parent) {
    const re = /(\[([^\]]+)\]\((https?:\/\/[^\s)]+)\))|(\*\*([^*]+)\*\*)|(`([^`]+)`)|(https?:\/\/[^\s)]+)/g;
    let last = 0, m;
    while ((m = re.exec(text))) {
      if (m.index > last) parent.append(text.slice(last, m.index));
      if (m[1]) parent.append(el("a", { href: m[3], target: "_blank", rel: "noopener", text: m[2] }));
      else if (m[4]) parent.append(el("b", { text: m[5] }));
      else if (m[6]) parent.append(el("code", { text: m[7] }));
      else { const u = m[8]; const short = u.replace(/^https:\/\/github\.com\//, ""); parent.append(el("a", { href: u, target: "_blank", rel: "noopener", text: short })); }
      last = re.lastIndex;
    }
    if (last < text.length) parent.append(text.slice(last));
  }
  function renderMarkdown(md) {
    const box = el("div", { class: "cl-body" });
    let ul = null;
    for (const raw of (md || "").replace(/\r/g, "").split("\n")) {
      const line = raw.trimEnd();
      let m;
      if (!line.trim()) { ul = null; continue; }
      if ((m = line.match(/^#{1,6}\s+(.*)/))) { ul = null; box.append(el("h4", { text: m[1] })); continue; }
      if ((m = line.match(/^\s*[-*]\s+(.*)/))) {
        if (!ul) { ul = el("ul"); box.append(ul); }
        const li = el("li"); inline(m[1], li); ul.append(li); continue;
      }
      ul = null;
      const p = el("p"); inline(line, p); box.append(p);
    }
    if (!box.children.length) box.append(el("p", { text: "No release notes were written for this version." }));
    return box;
  }

  function renderChangelog(releases) {
    const list = $("#cl-list");
    list.textContent = "";
    if (!releases.length) { list.textContent = "No releases have been published yet."; return; }
    releases.forEach((r, i) => {
      const d = el("details", { class: "cl-item" });
      if (i === 0) d.open = true;
      const s = el("summary", {}, el("span", { class: "v", text: r.name || r.tag_name }), el("span", { class: "d", text: fmtDate(r.published_at || r.created_at) }));
      if (i === 0) s.append(el("span", { class: "tag", text: "Latest" }));
      if (r.prerelease) s.append(el("span", { class: "tag", text: "Pre-release" }));
      d.append(s, renderMarkdown(r.body));
      list.append(d);
    });
  }

  async function init() {
    if (!repo) {
      showError("This site does not know which GitHub repository to read releases from. Set it in config.js.");
      return;
    }
    try {
      const all = (await loadReleases()).filter(r => !r.draft);
      const stable = all.filter(r => !r.prerelease);
      const latest = stable[0] || all[0];
      if (!latest) { showError("No release has been published yet."); return; }
      $("#hero-version").textContent = "Latest version " + latest.tag_name;
      $("#dl-sub").textContent = "Files come straight from the latest GitHub release. Pick the one for your system.";
      const bar = $("#release-bar");
      bar.hidden = false;
      $("#rb-ver").textContent = "Focus " + latest.tag_name;
      const total = latest.assets.reduce((n, a) => n + (a.download_count || 0), 0);
      $("#rb-meta").textContent = "Released " + fmtDate(latest.published_at) + (total ? " · " + total.toLocaleString("en") + " downloads" : "");
      $("#rb-link").href = latest.html_url;
      renderDownloads(latest);
      renderChangelog(all);
    } catch (e) {
      showError("Could not load releases (" + e.message + ").");
    }
  }

  /* ---------- screenshots (only real files listed in the manifest) ---------- */
  async function initShots() {
    try {
      const res = await fetch("assets/screenshots/screenshots.json", { cache: "no-cache" });
      if (!res.ok) return;
      const list = (await res.json()).screenshots || [];
      if (!list.length) return;
      const wrap = $("#shots");
      for (const s of list) {
        if (!s.file || /[\\/]|\.\./.test(s.file)) continue;
        const img = el("img", { src: "assets/screenshots/" + s.file, alt: s.title || "Focus screenshot", loading: "lazy" });
        wrap.append(el("figure", {}, img, el("figcaption", {}, el("b", { text: s.title || "" }), s.caption ? " – " + s.caption : "")));
      }
      if (wrap.children.length) { $("#screenshots").hidden = false; $("#nav-shots").hidden = false; }
    } catch (_) { /* manifest missing: section stays hidden */ }
  }

  init();
  initShots();
})();
