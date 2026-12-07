(() => {
  "use strict";

  const $ = (selector, root = document) => root.querySelector(selector);
  const create = (tag, attrs = {}, ...children) => {
    const node = document.createElement(tag);
    for (const [key, value] of Object.entries(attrs)) {
      if (key === "class") node.className = value;
      else if (key === "text") node.textContent = value;
      else if (value !== null && value !== undefined) node.setAttribute(key, value);
    }
    children.filter(child => child !== null && child !== undefined && child !== "").forEach(child => node.append(child));
    return node;
  };

  /* Theme: saved preference wins; the initial theme follows the OS preference. */
  const root = document.documentElement;
  const themeButton = $("#theme");
  function setTheme(theme, save = true) {
    root.dataset.theme = theme;
    const nextLabel = theme === "dark" ? "Switch to light mode" : "Switch to dark mode";
    themeButton?.setAttribute("aria-label", nextLabel);
    themeButton?.setAttribute("title", nextLabel);
    if (save) {
      try { localStorage.setItem("focus-theme", theme); } catch (_) { /* storage can be unavailable */ }
    }
  }
  if (!root.dataset.theme) {
    let preferred = "dark";
    try {
      const saved = localStorage.getItem("focus-theme");
      preferred = saved || (window.matchMedia?.("(prefers-color-scheme: light)").matches ? "light" : "dark");
    } catch (_) { /* keep default */ }
    setTheme(preferred, false);
  } else {
    setTheme(root.dataset.theme, false);
  }
  themeButton?.addEventListener("click", () => setTheme(root.dataset.theme === "dark" ? "light" : "dark"));

  /* Mobile navigation */
  const menu = $("#menu");
  const burger = $("#burger");
  burger?.addEventListener("click", () => {
    const isOpen = menu.classList.toggle("open");
    burger.setAttribute("aria-expanded", String(isOpen));
    burger.setAttribute("aria-label", isOpen ? "Close navigation" : "Open navigation");
  });
  menu?.addEventListener("click", event => {
    if (event.target.closest("a")) {
      menu.classList.remove("open");
      burger?.setAttribute("aria-expanded", "false");
      burger?.setAttribute("aria-label", "Open navigation");
    }
  });

  const year = $("#year");
  if (year) year.textContent = String(new Date().getFullYear());

  /* GitHub repository configuration is used only for the Releases API.
     Visitors receive direct asset links; no release/repository page is linked. */
  function detectRepo() {
    const configured = (window.FOCUS_CONFIG && window.FOCUS_CONFIG.repo) || "";
    if (/^[\w.-]+\/[\w.-]+$/.test(configured) && !configured.includes("__")) return configured;
    const match = location.hostname.match(/^([\w-]+)\.github\.io$/i);
    if (match) {
      const repoName = location.pathname.split("/").filter(Boolean)[0] || (match[1] + ".github.io");
      return match[1] + "/" + repoName;
    }
    return null;
  }
  const repo = detectRepo();

  const formatSize = bytes => bytes >= 1048576
    ? (bytes / 1048576).toFixed(1) + " MB"
    : Math.max(1, Math.round(bytes / 1024)) + " KB";
  const formatDate = value => new Date(value).toLocaleDateString(undefined, { year: "numeric", month: "short", day: "numeric" });

  function classify(asset) {
    const name = asset.name.toLowerCase();
    if (/\.(zsync|sha256|sig|txt|blockmap)$/.test(name)) return null;
    if (name.endsWith(".apk")) return { os: "android", kind: "Android APK", note: "Install directly on Android", priority: 1 };
    if (name.endsWith(".appimage")) return { os: "linux", kind: "AppImage", note: "Portable · most Linux distributions", priority: 1 };
    if (name.endsWith(".deb")) return { os: "linux", kind: "DEB package", note: "Ubuntu, Debian and Linux Mint", priority: 2 };
    if (name.endsWith(".pkg.tar.zst")) return { os: "linux", kind: "Arch package", note: "Install with pacman", priority: 3 };
    if (name.endsWith(".rpm")) return { os: "linux", kind: "RPM package", note: "Fedora and openSUSE", priority: 4 };
    if (name.includes("linux") && (name.endsWith(".tar.gz") || name.endsWith(".tgz"))) return { os: "linux", kind: "Portable archive", note: "Extract and run", priority: 5 };
    if (name === "focus-setup-x64.exe") return { os: "windows", kind: "Windows installer", note: "Setup wizard · 64-bit", priority: 1 };
    if (name.endsWith(".msi") || name.endsWith(".msix")) return { os: "windows", kind: name.split(".").pop().toUpperCase() + " installer", note: "Windows installer", priority: 2 };
    if (name.endsWith(".exe")) return { os: "windows", kind: "Windows application", note: "Windows executable", priority: 3 };
    if (name.includes("windows") && name.endsWith(".zip")) return { os: "windows", kind: "Portable ZIP", note: "Extract, then run Focus", priority: 4 };
    return null;
  }

  function detectOS() {
    const ua = navigator.userAgent || "";
    if (/android/i.test(ua)) return "android";
    if (/windows/i.test(ua)) return "windows";
    if (/linux|x11|cros/i.test(ua)) return "linux";
    return null;
  }

  const osInfo = {
    windows: { title: "Windows", detail: "For Windows 10 and 11", icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 5.1 10.6 4v7H3zm9-1.3L21 2.5V11h-9zM3 13h7.6v7L3 18.9zm9 0H21v8.5l-9-1.3z"/></svg>' },
    linux: { title: "Linux", detail: "AppImage, DEB and Arch packages", icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M8 15.5c1.1 1 2.4 1.5 4 1.5s2.9-.5 4-1.5M8.5 9.5h.01M15.5 9.5h.01M9 12h6"/></svg>' },
    android: { title: "Android", detail: "Direct APK download", icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m7 4 1.5 2M17 4l-1.5 2M5 9a7 7 0 0 1 14 0v7a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2zM2.5 10v5M21.5 10v5M9 21v-3m6 3v-3M9 10h.01M15 10h.01"/></svg>' }
  };

  async function fetchReleases() {
    const cacheKey = "focus-release-assets:" + repo;
    try {
      const cached = JSON.parse(sessionStorage.getItem(cacheKey) || "null");
      if (cached && Date.now() - cached.time < 8 * 60 * 1000) return cached.data;
    } catch (_) { /* ignore cache issues */ }
    const response = await fetch("https://api.github.com/repos/" + repo + "/releases?per_page=20", {
      headers: { Accept: "application/vnd.github+json" }
    });
    if (!response.ok) {
      const message = response.status === 403 ? "The release service is temporarily rate-limited." : "The release service returned an error (" + response.status + ").";
      throw new Error(message);
    }
    const data = await response.json();
    try { sessionStorage.setItem(cacheKey, JSON.stringify({ time: Date.now(), data })); } catch (_) { /* optional cache */ }
    return data;
  }

  function showDownloadError(message) {
    const error = $("#dl-error");
    if (error) {
      error.hidden = false;
      error.textContent = message + " Please check back shortly.";
    }
    const grid = $("#dl-grid");
    if (grid) grid.hidden = true;
    const sub = $("#dl-sub");
    if (sub) sub.textContent = "The latest downloads are temporarily unavailable.";
    const note = $("#hero-note");
    if (note) note.textContent = "Downloads are being checked. Please try again shortly.";
    const changelog = $("#cl-list");
    if (changelog) changelog.textContent = "Release notes are temporarily unavailable.";
  }

  function makeAssetLink(asset, category) {
    const link = create("a", { class: "download-asset", href: asset.browser_download_url, rel: "noopener", download: asset.name, "aria-label": "Download " + asset.name });
    const info = create("span", { class: "asset-info" },
      create("strong", { text: category.kind }),
      create("small", { text: category.note + " · " + formatSize(asset.size) })
    );
    link.append(info, create("span", { class: "asset-arrow", text: "↓", "aria-hidden": "true" }));
    return link;
  }

  function renderDownloads(release) {
    const groups = { windows: [], linux: [], android: [] };
    for (const asset of release.assets || []) {
      const kind = classify(asset);
      if (kind) groups[kind.os].push({ asset, kind });
    }
    Object.values(groups).forEach(items => items.sort((a, b) => a.kind.priority - b.kind.priority));

    const currentOS = detectOS();
    const grid = $("#dl-grid");
    grid.textContent = "";

    for (const os of ["windows", "linux", "android"]) {
      const info = osInfo[os];
      const items = groups[os];
      const card = create("article", { class: "download-card" + (os === currentOS ? " is-recommended" : "") });
      const heading = create("div", { class: "download-card-head" },
        create("span", { class: "os-icon" }),
        create("div", {}, create("h3", { text: info.title }), create("span", { class: "system-tag", text: os === currentOS ? "Recommended for this device" : info.detail }))
      );
      heading.querySelector(".os-icon").innerHTML = info.icon;
      card.append(heading, create("p", { class: "download-card-description", text: info.detail }));
      const assets = create("div", { class: "download-assets" });
      if (!items.length) {
        assets.append(create("p", { class: "no-assets", text: "No " + info.title + " package is attached to this release yet." }));
      } else {
        for (const item of items) assets.append(makeAssetLink(item.asset, item.kind));
      }
      card.append(assets);
      grid.append(card);
    }

    const best = currentOS && groups[currentOS] && groups[currentOS][0];
    const heroButton = $("#hero-dl");
    if (best && heroButton) {
      heroButton.href = best.asset.browser_download_url;
      heroButton.textContent = "Download for " + osInfo[currentOS].title + " ↓";
      heroButton.setAttribute("aria-label", "Download Focus for " + osInfo[currentOS].title);
      $("#hero-note").textContent = release.tag_name + " · " + best.kind.kind + " · " + formatSize(best.asset.size);
    } else if (heroButton) {
      heroButton.href = "#download";
      heroButton.textContent = "Choose your download ↓";
      $("#hero-note").textContent = "Free to download · Windows, Linux and Android";
    }
  }

  /* Minimal safe Markdown renderer for release notes. */
  function appendInline(text, parent) {
    const pattern = /(\[([^\]]+)\]\((https?:\/\/[^\s)]+)\))|(\*\*([^*]+)\*\*)|(`([^`]+)`)|(https?:\/\/[^\s]+)/g;
    let last = 0;
    let match;
    while ((match = pattern.exec(text))) {
      if (match.index > last) parent.append(document.createTextNode(text.slice(last, match.index)));
      if (match[1]) {
        parent.append(create("a", { href: match[3], target: "_blank", rel: "noopener", text: match[2] }));
      } else if (match[4]) {
        parent.append(create("strong", { text: match[5] }));
      } else if (match[6]) {
        parent.append(create("code", { text: match[7] }));
      } else {
        parent.append(document.createTextNode(match[8]));
      }
      last = pattern.lastIndex;
    }
    if (last < text.length) parent.append(document.createTextNode(text.slice(last)));
  }

  function renderReleaseNotes(markdown) {
    const box = create("div", { class: "cl-body" });
    let list = null;
    for (const raw of (markdown || "").replace(/\r/g, "").split("\n")) {
      const line = raw.trimEnd();
      let match;
      if (!line.trim()) { list = null; continue; }
      if ((match = line.match(/^#{1,6}\s+(.*)/))) {
        list = null;
        box.append(create("h4", { text: match[1] }));
        continue;
      }
      if ((match = line.match(/^\s*[-*]\s+(.*)/))) {
        if (!list) { list = create("ul"); box.append(list); }
        const item = create("li");
        appendInline(match[1], item);
        list.append(item);
        continue;
      }
      list = null;
      const paragraph = create("p");
      appendInline(line, paragraph);
      box.append(paragraph);
    }
    if (!box.children.length) box.append(create("p", { text: "No release notes were provided for this version." }));
    return box;
  }

  function renderChangelog(releases) {
    const list = $("#cl-list");
    list.textContent = "";
    if (!releases.length) {
      list.textContent = "No updates have been published yet.";
      return;
    }
    releases.slice(0, 8).forEach((release, index) => {
      const details = create("details", { class: "cl-item" });
      if (index === 0) details.open = true;
      const summary = create("summary", {},
        create("span", { class: "version", text: release.name || release.tag_name }),
        create("span", { class: "release-date", text: formatDate(release.published_at || release.created_at) })
      );
      if (index === 0) summary.append(create("span", { class: "release-tag", text: "Latest" }));
      if (release.prerelease) summary.append(create("span", { class: "release-tag", text: "Pre-release" }));
      details.append(summary, renderReleaseNotes(release.body));
      list.append(details);
    });
  }

  async function initReleases() {
    if (!repo) {
      showDownloadError("The website is not connected to a Focus release source yet.");
      return;
    }
    try {
      const releases = (await fetchReleases()).filter(release => !release.draft);
      const stable = releases.filter(release => !release.prerelease);
      const latest = stable[0] || releases[0];
      if (!latest) {
        showDownloadError("The first Focus release has not been published yet.");
        const heroVersion = $("#hero-version");
        if (heroVersion) heroVersion.textContent = "The first release is on its way.";
        return;
      }

      const heroVersion = $("#hero-version");
      if (heroVersion) heroVersion.textContent = "Now available · " + latest.tag_name;
      const subtitle = $("#dl-sub");
      if (subtitle) subtitle.textContent = "Choose your platform. Every download starts directly from this page.";
      const releaseBar = $("#release-bar");
      releaseBar.hidden = false;
      $("#rb-ver").textContent = "Focus " + latest.tag_name;
      const downloads = (latest.assets || []).reduce((sum, asset) => sum + (asset.download_count || 0), 0);
      $("#rb-meta").textContent = "Released " + formatDate(latest.published_at || latest.created_at) + (downloads ? " · " + downloads.toLocaleString() + " downloads" : "");
      renderDownloads(latest);
      renderChangelog(releases.filter(release => !release.prerelease));
    } catch (error) {
      showDownloadError(error.message || "Could not load the latest downloads.");
    }
  }

  /* Screenshots are shown only when the manifest lists real image files. */
  async function initScreenshots() {
    try {
      const response = await fetch("assets/screenshots/screenshots.json", { cache: "no-cache" });
      if (!response.ok) return;
      const data = await response.json();
      const screenshots = Array.isArray(data.screenshots) ? data.screenshots : [];
      if (!screenshots.length) return;
      const gallery = $("#shots");
      for (const screenshot of screenshots) {
        if (!screenshot.file || /[\\/]|\.\./.test(screenshot.file)) continue;
        const figure = create("figure");
        const image = create("img", { src: "assets/screenshots/" + screenshot.file, alt: screenshot.title || "Focus application screenshot", loading: "lazy" });
        figure.append(image);
        if (screenshot.title || screenshot.caption) {
          figure.append(create("figcaption", { text: [screenshot.title, screenshot.caption].filter(Boolean).join(" — ") }));
        }
        gallery.append(figure);
      }
      if (gallery.children.length) {
        $("#screenshots").hidden = false;
        $("#nav-shots").hidden = false;
        $("#footer-shots").hidden = false;
      }
    } catch (_) {
      /* If no manifest or screenshots are available, keep the section hidden. */
    }
  }

  initReleases();
  initScreenshots();
})();
