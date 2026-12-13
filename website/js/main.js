(() => {
  "use strict";

  const $ = (selector, root = document) => root.querySelector(selector);
  const i18n = window.FocusI18n;
  const t = (key, values = {}) => i18n?.format(key, values) || key;
  const currentLanguage = () => i18n?.language || "en";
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
    const nextLabel = t(theme === "dark" ? "theme.light" : "theme.dark");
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

  /* Scroll reveals: headings and content rise gently into view, with a light stagger. */
  let scrollRevealObserver = null;
  const revealSelector = [
    ".section-heading .eyebrow",
    ".section-heading h2",
    ".section-heading > p",
    ".feature-card:not([hidden])",
    ".palette-card:not([hidden])",
    ".screenshot-item",
    ".step-card",
    ".privacy-inner > *",
    ".release-summary",
    ".palette-note",
    ".download-card",
    "#install-help-guides > details",
    ".changelog-list > *",
    ".faq-list > details",
    ".final-cta-inner > *",
    ".footer-main > *"
  ].join(",");

  function observeScrollReveal(scope = document) {
    if (!scrollRevealObserver) return;
    const candidates = [];
    if (scope instanceof Element && scope.matches(revealSelector)) candidates.push(scope);
    if (scope.querySelectorAll) candidates.push(...scope.querySelectorAll(revealSelector));
    candidates.forEach(element => {
      if (element.classList.contains("scroll-reveal") || element.hidden || element.closest("[hidden]")) return;
      const parent = element.parentElement;
      const siblings = parent ? Array.from(parent.children).filter(node => node.matches(revealSelector)) : [];
      const index = Math.max(0, siblings.indexOf(element));
      element.style.setProperty("--reveal-delay", (window.matchMedia?.("(max-width: 700px)").matches ? 0 : Math.min(index * 24, 72)) + "ms");
      element.classList.add("scroll-reveal");
      scrollRevealObserver.observe(element);
    });
  }

  function initScrollReveals() {
    if (!("IntersectionObserver" in window)) return;
    scrollRevealObserver = new IntersectionObserver(entries => {
      entries.forEach(entry => {
        if (!entry.isIntersecting) return;
        entry.target.classList.add("is-visible");
        scrollRevealObserver.unobserve(entry.target);
      });
    }, { threshold: 0.01, rootMargin: "0px 0px 180px 0px" });

    root.classList.add("has-scroll-reveal");
    observeScrollReveal(document);

    /* Also reveal content rendered later, such as release assets and screenshots. */
    const revealMutationObserver = new MutationObserver(records => {
      records.forEach(record => record.addedNodes.forEach(node => {
        if (node.nodeType === Node.ELEMENT_NODE) observeScrollReveal(node);
      }));
    });
    revealMutationObserver.observe(document.body, { childList: true, subtree: true });
  }

  initScrollReveals();

  /* Mobile navigation */
  const menu = $("#menu");
  const burger = $("#burger");
  burger?.addEventListener("click", () => {
    const isOpen = menu.classList.toggle("open");
    burger.setAttribute("aria-expanded", String(isOpen));
    burger.setAttribute("aria-label", t(isOpen ? "menu.close" : "menu.open"));
  });
  menu?.addEventListener("click", event => {
    if (event.target.closest("a")) {
      menu.classList.remove("open");
      burger?.setAttribute("aria-expanded", "false");
      burger?.setAttribute("aria-label", t("menu.open"));
    }
  });

  /* Expand/collapse the full feature list while keeping the key features visible by default. */
  const featuresToggle = $("#features-toggle");
  const extraFeatureCards = Array.from(document.querySelectorAll(".feature-card-extra"));
  if (featuresToggle && extraFeatureCards.length) {
    const label = featuresToggle.querySelector("[data-i18n]");
    const setFeaturesExpanded = expanded => {
      extraFeatureCards.forEach(card => { card.hidden = !expanded; });
      if (expanded) observeScrollReveal($("#feature-grid"));
      featuresToggle.setAttribute("aria-expanded", String(expanded));
      const key = expanded ? "features.showLess" : "features.showMore";
      if (label) {
        label.dataset.i18n = key;
        label.textContent = t(key);
      }
    };
    setFeaturesExpanded(false);
    featuresToggle.addEventListener("click", () => {
      setFeaturesExpanded(featuresToggle.getAttribute("aria-expanded") !== "true");
    });
    document.addEventListener("focus-language-change", () => {
      if (label) label.textContent = t(label.dataset.i18n || "features.showMore");
    });
  }

  /* Expand/collapse the full two-color palette collection. */
  const palettesToggle = $("#palettes-toggle");
  const extraPaletteCards = Array.from(document.querySelectorAll(".palette-card-extra"));
  if (palettesToggle && extraPaletteCards.length) {
    const label = palettesToggle.querySelector("[data-i18n]");
    const setPalettesExpanded = expanded => {
      extraPaletteCards.forEach(card => { card.hidden = !expanded; });
      if (expanded) observeScrollReveal($("#palette-grid"));
      palettesToggle.setAttribute("aria-expanded", String(expanded));
      const key = expanded ? "palettes.showLess" : "palettes.showMore";
      if (label) {
        label.dataset.i18n = key;
        label.textContent = t(key);
      }
    };
    setPalettesExpanded(false);
    palettesToggle.addEventListener("click", () => {
      setPalettesExpanded(palettesToggle.getAttribute("aria-expanded") !== "true");
    });
    document.addEventListener("focus-language-change", () => {
      if (label) label.textContent = t(label.dataset.i18n || "palettes.showMore");
    });
  }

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
  const formatDate = value => new Date(value).toLocaleDateString(({ en: "en-US", ar: "ar", es: "es-ES", fr: "fr-FR" })[currentLanguage()], { year: "numeric", month: "short", day: "numeric" });

  function classify(asset) {
    const name = String(asset.name || "").toLowerCase();
    if (/\.(zsync|sha256|sig|txt|blockmap|json)$/.test(name)) return null;
    if (name.endsWith(".apk")) return { os: "android", kind: "download.asset.apk", note: "download.asset.apkNote", priority: 1 };
    if (name.endsWith(".ipa")) return { os: "ios", kind: "download.asset.ipa", note: "download.asset.ipaNote", priority: 1 };
    if (name.endsWith(".dmg")) return { os: "macos", kind: "download.asset.dmg", note: "download.asset.dmgNote", priority: 1 };
    if (name.endsWith(".pkg")) return { os: "macos", kind: "download.asset.pkg", note: "download.asset.pkgNote", priority: 2 };
    if ((name.includes("mac") || name.includes("darwin")) && (name.endsWith(".zip") || name.endsWith(".tar.gz"))) return { os: "macos", kind: "download.asset.maczip", note: "download.asset.maczipNote", priority: 3 };
    if (name.endsWith(".appimage")) return { os: "linux", kind: "download.asset.appimage", note: "download.asset.appimageNote", priority: 1 };
    if (name.endsWith(".deb")) return { os: "linux", kind: "download.asset.deb", note: "download.asset.debNote", priority: 2 };
    // Arch packages may be published uncompressed or with different tar compressors.
    // Accept the standard .pkg.tar suffix and common pacman package variants.
    if (/\.pkg\.tar(?:\.(?:zst|xz|gz|bz2|lz4))?$/.test(name)) return { os: "linux", kind: "download.asset.arch", note: "download.asset.archNote", priority: 3 };
    if (name.endsWith(".rpm")) return { os: "linux", kind: "download.asset.rpm", note: "download.asset.rpmNote", priority: 4 };
    if ((name.includes("linux") || name.includes("appimage")) && (name.endsWith(".tar.gz") || name.endsWith(".tgz") || name.endsWith(".tar.zst"))) return { os: "linux", kind: "download.asset.archive", note: "download.asset.archiveNote", priority: 5 };
    if (name.endsWith(".msi") || name.endsWith(".msix")) return { os: "windows", kind: "download.asset.installer", format: name.split(".").pop().toUpperCase(), note: "download.asset.installerNote", priority: 2 };
    if (name.endsWith(".exe")) {
      const setup = /(setup|installer|install).*(x64|x86_64|win64)|focus[-_ ]?setup/i.test(name);
      return { os: "windows", kind: setup ? "download.asset.setup" : "download.asset.exe", note: setup ? "download.asset.setupNote" : "download.asset.exeNote", priority: setup ? 1 : 3 };
    }
    if ((name.includes("windows") || name.includes("win64") || name.includes("win-x64")) && name.endsWith(".zip")) return { os: "windows", kind: "download.asset.zip", note: "download.asset.zipNote", priority: 4 };
    return null;
  }

  function detectOS() {
    const ua = navigator.userAgent || "";
    const platform = navigator.userAgentData?.platform || navigator.platform || "";
    if (/android/i.test(ua)) return "android";
    if (/iphone|ipad|ipod/i.test(ua) || (platform === "MacIntel" && navigator.maxTouchPoints > 1)) return "ios";
    if (/windows/i.test(ua) || /win/i.test(platform)) return "windows";
    if (/macintosh|mac os x/i.test(ua) || /mac/i.test(platform)) return "macos";
    if (/linux|x11|cros/i.test(ua) || /linux/i.test(platform)) return "linux";
    return null;
  }

  const osInfo = {
    windows: { title: "Windows", detailKey: "download.windowsDetail", icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 5.1 10.6 4v7H3zm9-1.3L21 2.5V11h-9zM3 13h7.6v7L3 18.9zm9 0H21v8.5l-9-1.3z"/></svg>' },
    linux: { title: "Linux", detailKey: "download.linuxDetail", icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M8 15.5c1.1 1 2.4 1.5 4 1.5s2.9-.5 4-1.5M8.5 9.5h.01M15.5 9.5h.01M9 12h6"/></svg>' },
    android: { title: "Android", detailKey: "download.androidDetail", icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m7 4 1.5 2M17 4l-1.5 2M5 9a7 7 0 0 1 14 0v7a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2zM2.5 10v5M21.5 10v5M9 21v-3m6 3v-3M9 10h.01M15 10h.01"/></svg>' },
    ios: { title: "iOS", detailKey: "download.iosDetail", icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M16.7 12.6c0-2 1.6-3 1.7-3.1a4 4 0 0 0-3.1-1.7c-1.3-.1-2.5.8-3.2.8s-1.7-.8-2.8-.8a4.2 4.2 0 0 0-3.6 2.2c-1.5 2.6-.4 6.4 1 8.5.7 1 1.5 2.1 2.6 2.1 1 0 1.4-.7 2.7-.7s1.7.7 2.8.7 1.8-1 2.5-2.1a9 9 0 0 0 1.1-2.3 3.8 3.8 0 0 1-1.7-3.6ZM14.6 5.8A3.9 3.9 0 0 0 15.5 3a4 4 0 0 0-2.6 1.3 3.6 3.6 0 0 0-.9 2.7 3.4 3.4 0 0 0 2.6-1.2Z"/></svg>' },
    macos: { title: "macOS", detailKey: "download.macosDetail", icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M16.7 12.6c0-2 1.6-3 1.7-3.1a4 4 0 0 0-3.1-1.7c-1.3-.1-2.5.8-3.2.8s-1.7-.8-2.8-.8a4.2 4.2 0 0 0-3.6 2.2c-1.5 2.6-.4 6.4 1 8.5.7 1 1.5 2.1 2.6 2.1 1 0 1.4-.7 2.7-.7s1.7.7 2.8.7 1.8-1 2.5-2.1a9 9 0 0 0 1.1-2.3 3.8 3.8 0 0 1-1.7-3.6ZM14.6 5.8A3.9 3.9 0 0 0 15.5 3a4 4 0 0 0-2.6 1.3 3.6 3.6 0 0 0-.9 2.7 3.4 3.4 0 0 0 2.6-1.2Z"/></svg>' }
  };

  function updateInstallGuideButton() {
    const button = $("#hero-install-help");
    const label = $("#install-help-label");
    if (!button || !label) return;
    const os = detectOS();
    const key = os && osInfo[os] ? "install.button." + os : "install.button.unknown";
    label.textContent = t(key);
    button.dataset.installOs = os || "unknown";
    button.setAttribute("aria-label", t(key));
  }

  $("#hero-install-help")?.addEventListener("click", () => {
    const os = detectOS();
    const guide = os ? document.getElementById("install-" + os) : null;
    if (guide) {
      guide.open = true;
      guide.scrollIntoView({ behavior: "smooth", block: "center" });
      guide.querySelector("summary")?.focus({ preventScroll: true });
    } else {
      $("#download")?.scrollIntoView({ behavior: "smooth", block: "start" });
    }
  });
  updateInstallGuideButton();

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
      const message = response.status === 403 ? t("release.rate") : t("release.problem", { status: response.status });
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
      error.textContent = message + " " + t("release.error");
    }
    const grid = $("#dl-grid");
    if (grid) grid.hidden = true;
    const sub = $("#dl-sub");
    if (sub) sub.textContent = t("release.check");
    const note = $("#hero-note");
    if (note) note.textContent = t("release.check");
    const changelog = $("#cl-list");
    if (changelog) changelog.textContent = t("release.notesUnavailable");
    [$("#hero-dl")].forEach(button => {
      if (!button) return;
      button.href = "#download";
      const label = button.querySelector("[data-download-label]");
      if (label) label.textContent = t("download.more");
    });
  }

  function makeAssetLink(item) {
    const { asset, kind } = item;
    const label = kind.format ? t(kind.kind, { format: kind.format }) : t(kind.kind);
    const note = t(kind.note) + " · " + formatSize(asset.size);
    const link = create("a", { class: "download-asset", href: asset.browser_download_url, rel: "noopener", download: asset.name, "aria-label": label + ": " + asset.name });
    const info = create("span", { class: "asset-info" }, create("strong", { text: label }), create("small", { text: note }), create("small", { class: "asset-filename", text: asset.name }));
    link.append(info, create("span", { class: "asset-arrow", text: "↓", "aria-hidden": "true" }));
    return link;
  }

  function renderDownloads(releases) {
    const currentOS = detectOS();
    const groups = { windows: [], linux: [], android: [], ios: [], macos: [] };
    // Select the newest available published asset for each platform, even when a
    // platform build was not attached to the very latest release.
    for (const os of Object.keys(groups)) {
      for (const release of releases) {
        const available = (release.assets || []).map(asset => ({ asset, kind: classify(asset), release }))
          .filter(item => item.kind && item.kind.os === os)
          .sort((a, b) => a.kind.priority - b.kind.priority);
        if (available.length) {
          groups[os] = available;
          break;
        }
      }
    }

    const grid = $("#dl-grid");
    grid.textContent = "";
    const order = ["windows", "linux", "android", "ios"];
    if (groups.macos.length || currentOS === "macos") order.push("macos");

    for (const os of order) {
      const info = osInfo[os];
      const items = groups[os];
      const recommended = os === currentOS;
      const hasMultipleAssets = items.length > 1;
      const card = create("article", { class: "download-card" + (recommended ? " is-recommended" : "") + (hasMultipleAssets ? " has-multiple-assets" : "") });
      const icon = create("span", { class: "os-icon" });
      icon.innerHTML = info.icon;
      const status = recommended ? t("download.recommended") : t(info.detailKey);
      const heading = create("div", { class: "download-card-head" }, icon,
        create("div", {}, create("h3", { text: info.title }), create("span", { class: "system-tag", text: status })));
      card.append(heading, create("p", { class: "download-card-description", text: t(info.detailKey) }));
      const assets = create("div", { class: "download-assets" });
      if (!items.length) {
        assets.append(create("p", { class: "no-assets", text: t("download.noAsset", { platform: info.title }) }));
      } else {
        items.sort((a, b) => a.kind.priority - b.kind.priority);
        items.forEach(item => assets.append(makeAssetLink(item)));
      }
      card.append(assets);
      grid.append(card);
    }

    const best = currentOS && groups[currentOS]?.[0];
    // The hero button is platform-aware; the navigation button remains a fixed
    // anchor to the complete downloads section.
    const primaryButtons = [$("#hero-dl")].filter(Boolean);
    if (best) {
      primaryButtons.forEach(button => {
        button.href = best.asset.browser_download_url;
        const label = button.querySelector("[data-download-label]");
        if (label) label.textContent = t("download.for", { platform: osInfo[currentOS].title });
        button.setAttribute("aria-label", t("download.for", { platform: osInfo[currentOS].title }));
      });
      $("#hero-note").textContent = best.release.tag_name + " · " + t(best.kind.kind, { format: best.kind.format || "" }) + " · " + formatSize(best.asset.size);
    } else {
      primaryButtons.forEach(button => {
        button.href = "#download";
        const label = button.querySelector("[data-download-label]");
        if (label) label.textContent = currentOS === "ios" ? t("download.iosPending") : t("download.choose");
        button.setAttribute("aria-label", currentOS === "ios" ? t("download.iosPending") : t("release.open"));
      });
      $("#hero-note").textContent = currentOS === "ios" ? t("download.iosNotPublished") : t("hero.note");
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
    if (!box.children.length) box.append(create("p", { text: t("release.noNotes") }));
    return box;
  }

  function renderChangelog(releases) {
    const list = $("#cl-list");
    list.textContent = "";
    if (!releases.length) {
      list.textContent = t("release.noUpdates");
      return;
    }
    releases.slice(0, 8).forEach((release, index) => {
      const details = create("details", { class: "cl-item" });
      const summary = create("summary", {},
        create("span", { class: "version", text: release.name || release.tag_name }),
        create("span", { class: "release-date", text: formatDate(release.published_at || release.created_at) })
      );
      if (index === 0) summary.append(create("span", { class: "release-tag", text: t("release.latest") }));
      if (release.prerelease) summary.append(create("span", { class: "release-tag", text: t("release.prerelease") }));
      details.append(summary, renderReleaseNotes(release.body));
      list.append(details);
    });
  }

  let pageReleases = [];
  let pageLatestRelease = null;

  function renderReleaseState(releases, latest) {
    const heroVersion = $("#hero-version");
    if (heroVersion) heroVersion.textContent = t("hero.whatsNew", { tag: latest.tag_name });
    const subtitle = $("#dl-sub");
    if (subtitle) subtitle.textContent = t("release.subtitle");
    const releaseBar = $("#release-bar");
    releaseBar.hidden = false;
    observeScrollReveal(releaseBar);
    $("#rb-ver").textContent = "Focus " + latest.tag_name;
    const downloads = (latest.assets || []).reduce((sum, asset) => sum + (asset.download_count || 0), 0);
    const locale = ({ en: "en-US", ar: "ar", es: "es-ES", fr: "fr-FR" })[currentLanguage()];
    const downloadCount = new Intl.NumberFormat(locale).format(downloads);
    $("#rb-meta").textContent = t("release.released", { date: formatDate(latest.published_at || latest.created_at) }) + (downloads ? " · " + downloadCount + " downloads" : "");
    renderDownloads(releases);
    renderChangelog(releases.filter(release => !release.prerelease));
  }

  async function initReleases() {
    if (!repo) {
      showDownloadError(t("release.unlinked"));
      return;
    }
    try {
      const releases = (await fetchReleases()).filter(release => !release.draft);
      const stable = releases.filter(release => !release.prerelease);
      const latest = stable[0] || releases[0];
      if (!latest) {
        showDownloadError(t("release.none"));
        const heroVersion = $("#hero-version");
        if (heroVersion) heroVersion.textContent = t("hero.whatsNewFallback");
        return;
      }

      pageReleases = stable.length ? stable : releases;
      pageLatestRelease = latest;
      renderReleaseState(pageReleases, pageLatestRelease);
    } catch (error) {
      showDownloadError(error.message || "Could not load the latest downloads.");
    }
  }

  /* Real application screenshots are loaded from the manifest. */
  async function initScreenshots() {
    try {
      const response = await fetch("assets/screenshots/screenshots.json", { cache: "no-cache" });
      if (!response.ok) return;
      const data = await response.json();
      const screenshots = Array.isArray(data.screenshots) ? data.screenshots : [];
      if (!screenshots.length) return;
      const gallery = $("#shots");
      const modal = $("#shot-modal");
      const modalImage = $("#shot-modal-image");
      const modalCaption = $("#shot-modal-caption");
      for (const screenshot of screenshots) {
        if (!screenshot.file) continue;
        if (screenshot.file.includes("..") || screenshot.file.includes("/") || screenshot.file.includes("\\")) continue;
        const getTitle = () => screenshot.titleKey ? t(screenshot.titleKey) : (screenshot.title || "Focus application screenshot");
        const getCaption = () => screenshot.captionKey ? t(screenshot.captionKey) : (screenshot.caption || "");
        const title = getTitle();
        const caption = getCaption();
        const figure = create("figure", { class: "screenshot-item" });
        const button = create("button", { class: "screenshot-open", type: "button", "aria-label": title });
        const image = create("img", { src: "assets/screenshots/" + screenshot.file, alt: title, loading: "lazy" });
        button.append(image);
        button.addEventListener("click", () => {
          const activeTitle = getTitle();
          const activeCaption = getCaption();
          modalImage.src = image.src;
          modalImage.alt = activeTitle;
          modal.dataset.shotIndex = String(screenshots.indexOf(screenshot));
          modalCaption.textContent = [activeTitle, activeCaption].filter(Boolean).join(": ");
          if (typeof modal.showModal === "function") modal.showModal();
          else modal.setAttribute("open", "");
        });
        figure.append(button);
        if (title || caption) figure.append(create("figcaption", { text: [title, caption].filter(Boolean).join(": ") }));
        gallery.append(figure);
      }
      if (gallery.children.length) {
        $("#screenshots").hidden = false;
        observeScrollReveal($("#screenshots"));
        $("#nav-shots").hidden = false;
        $("#footer-shots").hidden = false;
      }
      const close = () => { if (modal.open && modal.close) modal.close(); else modal.removeAttribute("open"); };
      $("#shot-close")?.addEventListener("click", close);
      modal?.addEventListener("click", event => { if (event.target === modal) close(); });
      document.addEventListener("keydown", event => { if (event.key === "Escape" && modal.open) close(); });
      document.addEventListener("focus-language-change", () => {
        gallery.querySelectorAll(".screenshot-item").forEach((figure, index) => {
          const shot = screenshots[index];
          if (!shot) return;
          const title = shot.titleKey ? t(shot.titleKey) : (shot.title || "Focus application screenshot");
          const caption = shot.captionKey ? t(shot.captionKey) : (shot.caption || "");
          figure.querySelector("img").alt = title;
          figure.querySelector("button").setAttribute("aria-label", title);
          const figcaption = figure.querySelector("figcaption");
          if (figcaption) figcaption.textContent = [title, caption].filter(Boolean).join(": ");
        });
        if (modal.open && modal.dataset.shotIndex !== undefined) {
          const activeShot = screenshots[Number(modal.dataset.shotIndex)];
          if (activeShot) {
            const title = activeShot.titleKey ? t(activeShot.titleKey) : (activeShot.title || "Focus application screenshot");
            const caption = activeShot.captionKey ? t(activeShot.captionKey) : (activeShot.caption || "");
            modalCaption.textContent = [title, caption].filter(Boolean).join(": ");
          }
        }
      });
    } catch (_) {
      /* Keep the screenshots section hidden if its manifest cannot be read. */
    }
  }

  document.addEventListener("focus-language-change", () => {
    setTheme(root.dataset.theme, false);
    updateInstallGuideButton();
    if (pageLatestRelease) renderReleaseState(pageReleases, pageLatestRelease);
  });

  initReleases();
  initScreenshots();
})();
