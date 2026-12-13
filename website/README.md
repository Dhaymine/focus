# Focus website

The website has been refreshed to match the current FOCUS app identity: a dark-first interface, a restrained violet-to-blue brand gradient, clear responsive cards, and a two-color palette showcase. The palette section mirrors the app's system: each palette contains exactly two colors, with the first six shown by default and the remaining palettes revealed with **See all palettes**.

The redesign keeps the site static (plain HTML, CSS and JavaScript) and preserves the existing GitHub Releases download discovery, release notes, multilingual support, theme toggle, install guides, screenshot gallery, and GitHub Pages deployment workflow.

A static website for Focus, built with plain HTML, CSS and JavaScript. It has no build step or framework dependency.

The layout follows the same broad product-site structure used by Sideloadly: a compact top navigation, a clear product introduction and download action, a feature overview, a short getting-started section, release notes and FAQs. Focus has its own copy, colors, icons and layout. Both dark and light themes are included. The site supports English, Arabic (RTL), Spanish, and French.

## Publish it

1. Replace the existing `website/` folder in the Focus repository with this folder.
2. Keep the existing `.github/workflows/website.yml` workflow. It does not need to be replaced for this redesign.
3. Push the change to the `main` branch.
4. GitHub Pages deploys the site using the existing **Deploy website** workflow.

The workflow replaces `__REPO__` in `config.js` with the current repository name. GitHub Pages should already be configured to use **GitHub Actions** as its source.

## Languages and themes

The site detects the browser language on the first visit (English, Arabic, Spanish, or French) and remembers the visitor's choice in `localStorage` as `focus-language`. Arabic switches the document to RTL. The language selector remains available in the header.


The theme button in the header switches between dark and light mode. The selected theme is saved in `localStorage` as `focus-theme`. On a first visit, the site follows the visitor's operating-system color preference.

## Downloads and release notes

The browser requests public release metadata from the GitHub Releases API using the repository in `config.js`. The website uses the release asset's direct `browser_download_url` for each download button. It does not send visitors to the repository or the Releases browsing page to download Focus.

Supported asset types:

| Platform | Asset matching |
|---|---|
| Windows | Setup or installer `.exe`, `.msi`, `.msix`, other `.exe`, and Windows-named `.zip` |
| Linux | `.AppImage`, `.deb`, `.pkg.tar.zst`, `.rpm`, and Linux-named `.tar.gz`, `.tgz`, or `.tar.zst` |
| Android | `.apk` |
| iOS | `.ipa` (unsigned; install with a sideloading tool) |
| macOS | `.dmg`, `.pkg`, or macOS-named `.zip` / `.tar.gz` (only shown when an asset exists) |

The site detects Windows, Linux, Android, iOS/iPadOS, and macOS. It highlights the visitor's detected platform and makes the main download buttons point directly to the best matching asset. macOS is only shown when an actual macOS asset is published (or the visitor is on macOS). If a release has no asset for a platform, it says so instead of inventing a download link. For each platform, the site selects the newest release that includes compatible assets, and displays all supported installer formats from that release. A new published release appears automatically without a website redeployment. The repository must be public for the browser-side API request to work without authentication.

## Application screenshots

The website includes two real Focus screenshots in `assets/screenshots/` (`dashboard.webp` and `focus-timer.webp`). They are shown in a responsive gallery and open in an accessible enlarged preview when clicked.

To add more real screenshots, put the image files in `assets/screenshots/` and list them in `assets/screenshots/screenshots.json`, for example:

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

The gallery and its navigation links appear automatically when valid entries are listed. The `titleKey` and `captionKey` fields can reference translations in `js/i18n.js` so captions change with the selected language.

## Test locally

From the `website/` directory, temporarily set `repo` in `config.js` to `Dhaymine/focus`, then run:

```bash
python3 -m http.server 8080
```

Open `http://localhost:8080`. Restore `repo: "__REPO__"` before committing so the deployment workflow can insert the repository automatically.


## iOS unsigned IPA

The iOS Build (unsigned) workflow creates `focus-unsigned.ipa`. To make it appear in the website download cards, run the workflow from **Actions → iOS Build (unsigned)** and provide the tag of an existing GitHub Release in the `release_tag` input. The workflow builds that tag and attaches the unsigned IPA to that release. The website automatically detects `.ipa` release assets. Users need a compatible sideloading tool, such as [Sideloadly](https://sideloadly.io/), to install the unsigned IPA.

The Android installation note explains the Play Protect setting path. Play Protect should be re-enabled immediately after installing the APK; Google recommends leaving it enabled.
