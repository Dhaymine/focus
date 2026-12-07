# Focus website

A static, responsive website for Focus. It uses plain HTML, CSS and JavaScript; there is no framework, package manager or build step.

## What is included

- Focus-inspired dark interface with a fixed desktop sidebar and a responsive mobile drawer.
- Locally embedded SVG icons for navigation, features and downloads (no icon CDN).
- Responsive feature cards based on the current app source tree.
- Automatic platform highlighting for Windows, Linux and Android.
- Latest release, direct asset downloads and release notes loaded from the public GitHub Releases API.
- Screenshot gallery prepared but hidden while `assets/screenshots/screenshots.json` contains an empty `screenshots` array.

## Publish on GitHub Pages

1. Keep the existing `website/` directory in the root of the Focus repository.
2. In GitHub, open **Settings → Pages → Build and deployment** and select **GitHub Actions** as the source.
3. Push changes to `main`. The existing `.github/workflows/website.yml` deploys the `website/` folder.

The workflow injects the repository name into `config.js` at deployment. Local previews use `fallbackRepo` in `config.js`.

## Downloads

The website reads the latest public release from the GitHub API, but visitors are not sent to the repository or its Releases page. Download buttons point directly to each matching release asset's `browser_download_url`.

Recognized assets:

| Platform | Asset types |
|---|---|
| Windows | `Focus-Setup-x64.exe`, other `.exe`, `.msi`, `.msix`, Windows `.zip` |
| Linux | `.AppImage`, `.deb`, `.pkg.tar.zst`, `.rpm`, Linux `.tar.gz` / `.tgz` |
| Android | `.apk` |

Checksums, signatures, `.zsync` and text sidecar files are not displayed as application downloads. Only assets actually attached to the latest release are shown.

## Add high-resolution screenshots later

1. Put real PNG, JPG or WebP screenshots in `assets/screenshots/`.
2. Edit `assets/screenshots/screenshots.json` and add entries:

```json
{
  "screenshots": [
    {
      "file": "dashboard.png",
      "title": "Dashboard",
      "caption": "Your study day at a glance"
    },
    {
      "file": "timer.png",
      "title": "Focus timer",
      "caption": "A session built around your rhythm"
    }
  ]
}
```

The gallery and its sidebar link appear automatically when valid image files are listed and load successfully. Until then, no placeholder or low-resolution screenshot is shown.

## Preview locally

From the repository root:

```bash
python -m http.server 8080 --directory website
```

Then open `http://localhost:8080`. The local configuration reads releases from `Dhaymine/focus`.

## Files

- `index.html` — website content and layout
- `css/style.css` — visual design and responsive styles
- `js/main.js` — navigation, release integration and screenshot gallery
- `config.js` — repository configuration
- `assets/` — Focus icons and future screenshots
