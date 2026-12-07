(() => {
  "use strict";

  const $ = (selector, root = document) => root.querySelector(selector);
  const $$ = (selector, root = document) => [...root.querySelectorAll(selector)];
  const NS = "http://www.w3.org/2000/svg";

  function makeIcon(symbol, className = "") {
    const svg = document.createElementNS(NS, "svg");
    if (className) svg.setAttribute("class", className);
    const use = document.createElementNS(NS, "use");
    use.setAttribute("href", `#i-${symbol}`);
    svg.append(use);
    return svg;
  }

  function make(tag, className, text) {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined) node.textContent = text;
    return node;
  }

  /* ---------- Mobile navigation and active section ---------- */
  const sidebar = $("#sidebar");
  const backdrop = $("#mobile-backdrop");
  const mobileMenu = $("#mobile-menu");

  function closeMobileMenu() {
    sidebar.classList.remove("open");
    backdrop.classList.remove("open");
    mobileMenu.setAttribute("aria-expanded", "false");
  }

  mobileMenu.addEventListener("click", () => {
    const opening = !sidebar.classList.contains("open");
    sidebar.classList.toggle("open", opening);
    backdrop.classList.toggle("open", opening);
    mobileMenu.setAttribute("aria-expanded", String(opening));
  });
  backdrop.addEventListener("click", closeMobileMenu);
  $$(".side-link").forEach(link => link.addEventListener("click", closeMobileMenu));
  document.addEventListener("keydown", event => {
    if (event.key === "Escape") closeMobileMenu();
  });

  const navLinks = $$(".side-link[data-section]");
  if ("IntersectionObserver" in window) {
    const sectionObserver = new IntersectionObserver(entries => {
      const visible = entries.filter(entry => entry.isIntersecting).sort((a, b) => b.intersectionRatio - a.intersectionRatio)[0];
      if (!visible) return;
      navLinks.forEach(link => link.classList.toggle("active", link.dataset.section === visible.target.id));
    }, { rootMargin: "-18% 0px -66% 0px", threshold: [0, .15, .35, .6] });
    navLinks.forEach(link => {
      const section = document.getElementById(link.dataset.section);
      if (section) sectionObserver.observe(section);
    });
  }

  /* ---------- Small decorative timer in the hero ---------- */
  const artTime = $("#art-time");
  let remaining = 25 * 60;
  function updateArtTimer() {
    const minutes = String(Math.floor(remaining / 60)).padStart(2, "0");
    const seconds = String(remaining % 60).padStart(2, "0");
    artTime.textContent = `${minutes}:${seconds}`;
    remaining = remaining <= 0 ? 25 * 60 : remaining - 1;
  }
  updateArtTimer();
  if (!window.matchMedia("(prefers-reduced-motion: reduce)").matches) window.setInterval(updateArtTimer, 1000);
  $("#year").textContent = String(new Date().getFullYear());

  /* ---------- GitHub repository configuration ---------- */
  function resolveRepository() {
    const config = window.FOCUS_CONFIG || {};
    const candidate = config.repo && !String(config.repo).includes("__") ? config.repo : config.fallbackRepo;
    if (candidate && /^[\w.-]+\/[\w.-]+$/.test(candidate)) return candidate;
    const hostMatch = location.hostname.match(/^([\w-]+)\.github\.io$/i);
    if (hostMatch) {
      const pathRepo = location.pathname.split("/").filter(Boolean)[0];
      return `${hostMatch[1]}/${pathRepo || `${hostMatch[1]}.github.io`}`;
    }
    return null;
  }
  const repository = resolveRepository();

  const formatSize = bytes => {
    if (!Number.isFinite(bytes) || bytes <= 0) return "Size unavailable";
    return bytes >= 1048576 ? `${(bytes / 1048576).toFixed(1)} MB` : `${Math.max(1, Math.round(bytes / 1024))} KB`;
  };
  const formatDate = value => {
    if (!value) return "Date unavailable";
    const date = new Date(value);
    if (Number.isNaN(date.getTime())) return "Date unavailable";
    return new Intl.DateTimeFormat(undefined, { year: "numeric", month: "short", day: "numeric" }).format(date);
  };

  function guessPlatform() {
    const ua = navigator.userAgent || "";
    if (/android/i.test(ua)) return "android";
    if (/windows/i.test(ua)) return "windows";
    if (/linux|x11|cros/i.test(ua)) return "linux";
    return null;
  }

  function classifyAsset(asset) {
    const name = asset.name.toLowerCase();
    if (/\.(zsync|sha256|sig|asc|txt|blockmap)$/.test(name)) return null;
    if (name.endsWith(".apk")) return { os: "android", kind: "Android APK", description: "Install on Android" };
    if (name.endsWith(".appimage")) return { os: "linux", kind: "AppImage", description: "Portable Linux application" };
    if (name.endsWith(".deb")) return { os: "linux", kind: "DEB package", description: "Debian, Ubuntu and Linux Mint" };
    if (name.endsWith(".pkg.tar.zst")) return { os: "linux", kind: "Arch package", description: "Install with pacman" };
    if (name.endsWith(".rpm")) return { os: "linux", kind: "RPM package", description: "Fedora and openSUSE" };
    if (name.includes("linux") && /\.(tar\.gz|tgz)$/.test(name)) return { os: "linux", kind: "Linux archive", description: "Portable extracted build" };
    if (name === "focus-setup-x64.exe") return { os: "windows", kind: "Windows installer", description: "Setup wizard · 64-bit", priority: 100 };
    if (name.endsWith(".msi") || name.endsWith(".msix")) return { os: "windows", kind: name.endsWith(".msi") ? "Windows MSI" : "Windows MSIX", description: "Windows installation package", priority: 80 };
    if (name.endsWith(".exe")) return { os: "windows", kind: "Windows executable", description: "Windows application", priority: 70 };
    if (name.includes("windows") && name.endsWith(".zip")) return { os: "windows", kind: "Portable ZIP", description: "Extract and run", priority: 40 };
    return null;
  }

  async function loadLatestReleases() {
    if (!repository) throw new Error("The website release source has not been configured.");
    const cacheKey = `focus-releases:${repository}`;
    try {
      const cached = JSON.parse(sessionStorage.getItem(cacheKey) || "null");
      if (cached && Date.now() - cached.time < 5 * 60 * 1000) return cached.releases;
    } catch (_) { /* Ignore unavailable or invalid browser storage. */ }

    const response = await fetch(`https://api.github.com/repos/${repository}/releases?per_page=30`, {
      headers: { Accept: "application/vnd.github+json" },
      cache: "no-store"
    });
    if (!response.ok) {
      if (response.status === 403) throw new Error("Release information is temporarily limited. Please try again in a few minutes.");
      if (response.status === 404) throw new Error("No public release source was found for this website.");
      throw new Error(`Release information could not be loaded (${response.status}).`);
    }
    const releases = await response.json();
    try { sessionStorage.setItem(cacheKey, JSON.stringify({ time: Date.now(), releases })); } catch (_) { /* Storage is optional. */ }
    return releases;
  }

  function makeDownloadLink(asset, label = "Download") {
    const link = make("a", "asset-download");
    link.href = asset.browser_download_url;
    link.setAttribute("aria-label", `Download ${asset.name}`);
    link.append(makeIcon("download"), document.createTextNode(label));
    return link;
  }

  function renderPlatformCard(platform, title, subtitle, items, currentPlatform) {
    const card = make("article", `download-card${platform === currentPlatform ? " recommended" : ""}`);
    const header = make("div", "download-card-head");
    const osIcon = make("span", `os-icon os-${platform}`);
    osIcon.append(makeIcon(platform === "windows" ? "monitor" : platform === "linux" ? "terminal" : "phone"));
    const heading = make("div");
    heading.append(make("h3", "", title), make("small", "", subtitle));
    header.append(osIcon, heading);
    if (platform === currentPlatform) header.append(make("span", "recommended-label", "YOUR DEVICE"));
    card.append(header);

    if (!items.length) {
      card.append(make("div", "download-empty", "No compatible file is attached to the latest release yet."));
      return card;
    }

    const list = make("div", "download-assets");
    items.forEach(({ asset, info }) => {
      const row = make("div", "asset-row");
      const details = make("div", "asset-info");
      details.append(make("b", "", info.kind), make("small", "", `${info.description} · ${formatSize(asset.size)}`));
      row.append(details, makeDownloadLink(asset));
      list.append(row);
    });
    card.append(list);
    return card;
  }

  function renderDownloads(release) {
    const grouped = { windows: [], linux: [], android: [] };
    for (const asset of (release.assets || [])) {
      const info = classifyAsset(asset);
      if (info) grouped[info.os].push({ asset, info });
    }
    grouped.windows.sort((a, b) => (b.info.priority || 0) - (a.info.priority || 0));
    const platform = guessPlatform();
    const grid = $("#download-grid");
    grid.replaceChildren(
      renderPlatformCard("windows", "Windows", "Windows 10 / 11 · 64-bit", grouped.windows, platform),
      renderPlatformCard("linux", "Linux", "AppImage · DEB · Arch · RPM", grouped.linux, platform),
      renderPlatformCard("android", "Android", "APK · Direct installation", grouped.android, platform)
    );

    const chosen = platform && grouped[platform] && grouped[platform][0];
    if (chosen) {
      const button = $("#hero-dl");
      button.href = chosen.asset.browser_download_url;
      button.setAttribute("aria-label", `Download Focus for ${platform}`);
      button.querySelector("span").textContent = `Download for ${platform[0].toUpperCase()}${platform.slice(1)}`;
      $("#hero-note").innerHTML = "";
      const noteIcon = makeIcon("check-circle", "");
      noteIcon.style.width = "14px";
      noteIcon.style.height = "14px";
      $("#hero-note").append(noteIcon, document.createTextNode(` ${release.tag_name} · ${chosen.info.kind} · ${formatSize(chosen.asset.size)}`));
    } else {
      $("#hero-dl").href = "#download";
      $("#hero-dl").querySelector("span").textContent = "Choose your download";
      $("#hero-note").textContent = "Choose the right build for your device below.";
    }
    $("#download-status").textContent = platform
      ? `Your device appears to be ${platform}. Available files are downloaded directly from this page.`
      : "Choose the download for your platform. Only published release files are shown.";
  }

  /* ---------- Safe, compact release-note rendering ---------- */
  function appendInlineText(parent, text) {
    const pattern = /(\*\*([^*]+)\*\*)|(`([^`]+)`)|\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)|(https?:\/\/[^\s]+)/g;
    let cursor = 0;
    let match;
    while ((match = pattern.exec(text))) {
      if (match.index > cursor) parent.append(document.createTextNode(text.slice(cursor, match.index)));
      if (match[2]) {
        const strong = make("b", "", match[2]);
        parent.append(strong);
      } else if (match[4]) {
        const code = make("code", "", match[4]);
        parent.append(code);
      } else if (match[5]) {
        // Keep release-note links as labels: visitors stay on the Focus website.
        parent.append(document.createTextNode(match[5]));
      } else if (match[7]) {
        parent.append(document.createTextNode(match[7].replace(/^https?:\/\/github\.com\//i, "")));
      }
      cursor = pattern.lastIndex;
    }
    if (cursor < text.length) parent.append(document.createTextNode(text.slice(cursor)));
  }

  function renderReleaseBody(markdown) {
    const body = make("div", "changelog-body");
    let list = null;
    String(markdown || "").replace(/\r/g, "").split("\n").forEach(raw => {
      const line = raw.trimEnd();
      if (!line.trim()) { list = null; return; }
      const heading = line.match(/^#{1,4}\s+(.+)/);
      const bullet = line.match(/^\s*[-*]\s+(.+)/);
      if (heading) {
        list = null;
        const h = make("h4");
        appendInlineText(h, heading[1]);
        body.append(h);
      } else if (bullet) {
        if (!list) { list = make("ul"); body.append(list); }
        const li = make("li");
        appendInlineText(li, bullet[1]);
        list.append(li);
      } else {
        list = null;
        const p = make("p");
        appendInlineText(p, line);
        body.append(p);
      }
    });
    if (!body.children.length) body.append(make("p", "", "No release notes were provided for this version."));
    return body;
  }

  function renderChangelog(releases) {
    const list = $("#cl-list");
    list.replaceChildren();
    if (!releases.length) {
      list.append(make("div", "changelog-empty", "No public releases have been published yet. Release notes will appear here after the first release."));
      return;
    }
    releases.slice(0, 6).forEach((release, index) => {
      const item = make("details", "changelog-item");
      if (index === 0) item.open = true;
      const summary = make("summary");
      summary.append(make("span", "changelog-version", release.name || release.tag_name || "Focus update"));
      summary.append(make("span", "changelog-date", formatDate(release.published_at || release.created_at)));
      if (index === 0) summary.append(make("span", "changelog-tag", "LATEST"));
      item.append(summary, renderReleaseBody(release.body));
      list.append(item);
    });
  }

  function showReleaseError(error) {
    const grid = $("#download-grid");
    grid.replaceChildren(
      renderPlatformCard("windows", "Windows", "Windows 10 / 11 · 64-bit", [], guessPlatform()),
      renderPlatformCard("linux", "Linux", "AppImage · DEB · Arch · RPM", [], guessPlatform()),
      renderPlatformCard("android", "Android", "APK · Direct installation", [], guessPlatform())
    );
    $("#download-status").textContent = error.message || "Release information is currently unavailable. Please try again later.";
    $("#cl-list").replaceChildren(make("div", "changelog-empty", "Release notes are temporarily unavailable."));
    $("#hero-version").textContent = "A calmer way to get things done";
    $("#hero-note").textContent = "Download links will appear here when a release is available.";
  }

  async function initReleases() {
    try {
      const all = (await loadLatestReleases()).filter(release => !release.draft);
      const stable = all.filter(release => !release.prerelease);
      const latest = stable[0] || all[0];
      if (!latest) {
        showReleaseError(new Error("No public release has been published yet. The download options will appear here after the first release."));
        $("#cl-list").replaceChildren(make("div", "changelog-empty", "No public releases have been published yet."));
        return;
      }
      const releaseLabel = latest.name || latest.tag_name || "Latest version";
      $("#hero-version").textContent = `LATEST RELEASE · ${releaseLabel}`;
      $("#side-version").textContent = releaseLabel;
      $("#release-version").textContent = `Focus ${releaseLabel}`;
      const totalDownloads = (latest.assets || []).reduce((sum, asset) => sum + (asset.download_count || 0), 0);
      $("#release-meta").textContent = `Published ${formatDate(latest.published_at)}${totalDownloads ? ` · ${totalDownloads.toLocaleString()} downloads` : ""}`;
      $("#release-summary").hidden = false;
      renderDownloads(latest);
      renderChangelog(all.filter(release => !release.prerelease));
    } catch (error) {
      showReleaseError(error);
      $("#download-status").textContent = `${error.message} The website will keep working; download links appear when release information is available.`;
    }
  }

  /* ---------- Real screenshots only: keep the section hidden until files exist. ---------- */
  async function initScreenshots() {
    try {
      const response = await fetch("assets/screenshots/screenshots.json", { cache: "no-store" });
      if (!response.ok) return;
      const data = await response.json();
      const screenshots = Array.isArray(data) ? data : (data.screenshots || []);
      if (!screenshots.length) return;
      const grid = $("#shots");
      for (const item of screenshots) {
        if (!item.file || /[\\/]|\.\./.test(item.file)) continue;
        const figure = make("figure");
        const image = make("img");
        image.src = `assets/screenshots/${encodeURIComponent(item.file)}`;
        image.alt = item.title || "Focus application screenshot";
        image.loading = "lazy";
        image.addEventListener("error", () => figure.remove(), { once: true });
        figure.append(image);
        if (item.title || item.caption) {
          const caption = make("figcaption");
          const strong = make("b", "", item.title || "Focus");
          caption.append(strong);
          if (item.caption) caption.append(document.createTextNode(` — ${item.caption}`));
          figure.append(caption);
        }
        grid.append(figure);
      }
      if (grid.children.length) {
        $("#screenshots").hidden = false;
        $("#shots-nav").hidden = false;
      }
    } catch (_) {
      // A missing or empty manifest is expected until the owner adds real screenshots.
    }
  }

  initReleases();
  initScreenshots();
})();
