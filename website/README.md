# Focus website

A static website for Focus, built with plain HTML, CSS and JavaScript. It has no build step or framework dependency.

The layout follows the same broad product-site structure used by Sideloadly: a compact top navigation, a clear product introduction and download action, a feature overview, a short getting-started section, release notes and FAQs. Focus has its own copy, colors, icons and layout. Both dark and light themes are included.

## Publish it

1. Replace the existing `website/` folder in the Focus repository with this folder.
2. Keep the existing `.github/workflows/website.yml` workflow. It does not need to be replaced for this redesign.
3. Push the change to the `main` branch.
4. GitHub Pages deploys the site using the existing **Deploy website** workflow.

The workflow replaces `__REPO__` in `config.js` with the current repository name. GitHub Pages should already be configured to use **GitHub Actions** as its source.

## Themes

The theme button in the header switches between dark and light mode. The selected theme is saved in `localStorage` as `focus-theme`. On a first visit, the site follows the visitor's operating-system color preference.

## Downloads and release notes

The browser requests public release metadata from the GitHub Releases API using the repository in `config.js`. The website uses the release asset's direct `browser_download_url` for each download button. It does not send visitors to the repository or the Releases browsing page to download Focus.

Supported asset types:

| Platform | Asset matching |
|---|---|
| Windows | `Focus-Setup-x64.exe`, `.msi`, `.msix`, other `.exe`, and `*windows*.zip` |
| Linux | `.AppImage`, `.deb`, `.pkg.tar.zst`, `.rpm`, and `*linux*.tar.gz` |
| Android | `.apk` |

The site highlights the visitor's detected platform when possible. If a release has no asset for a platform, it says so instead of inventing a download link. A new published release appears automatically without a website redeployment. The repository must be public for the browser-side API request to work without authentication.

## Add real application screenshots later

The Screenshots section is intentionally hidden while the manifest is empty. It does not show generated mockups or placeholder images.

1. Put real application screenshots in `assets/screenshots/`.
2. Add them to `assets/screenshots/screenshots.json`, for example:

```json
{
  "screenshots": [
    {
      "file": "dashboard.png",
      "title": "Dashboard",
      "caption": "Your day at a glance"
    },
    {
      "file": "timer.png",
      "title": "Focus timer",
      "caption": "A study session with a clear break cycle"
    }
  ]
}
```

The gallery and its navigation links appear automatically when valid entries are listed.

## Test locally

From the `website/` directory, temporarily set `repo` in `config.js` to `Dhaymine/focus`, then run:

```bash
python3 -m http.server 8080
```

Open `http://localhost:8080`. Restore `repo: "__REPO__"` before committing so the deployment workflow can insert the repository automatically.
