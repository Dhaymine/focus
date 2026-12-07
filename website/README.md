# Focus website

Static site (plain HTML, CSS and JavaScript, no build step) for the Focus app.
It is separate from the app: nothing here touches the Flutter project.

## Publish it

1. Copy the `website/` folder and `.github/workflows/website.yml` into the root of your Focus repository.
2. On GitHub: **Settings → Pages → Build and deployment → Source: GitHub Actions**.
3. Push to `main`. The **Deploy website** workflow publishes the site at `https://<owner>.github.io/<repo>/`.

The workflow writes your repository name into `website/config.js` during deployment.
Versions, download buttons and the changelog are read live from the GitHub Releases API
(`/repos/<owner>/<repo>/releases`) in the visitor's browser, so a new release appears
without redeploying. The repository must be public for the API to work without a token.

## Which release files show up

| Platform | Matched file names |
|---|---|
| Windows | `Focus-Setup-x64.exe` (primary installer), `*windows*.zip` (portable), other `.exe`, `.msi` |
| Linux | `.AppImage`, `.deb`, `.pkg.tar.zst`, `*linux*.tar.gz`, `.rpm` |
| Android | `.apk` |

`.zsync` files are hidden. If a release has no file for a platform, the card says so.

## Add screenshots

The repository contains no screenshots, so the Screenshots section is hidden.
Add PNG/JPG/WebP files to `assets/screenshots/` and list them in `assets/screenshots/screenshots.json`:

```json
{ "screenshots": [
  { "file": "timer.png", "title": "Pomodoro timer", "caption": "Study and break cycles" }
] }
```

The section and its menu link appear automatically.

## Try it locally

```bash
cd website
sed 's#__REPO__#owner/repo#' config.js > /tmp/c && cp /tmp/c config.js   # only for local tests
python3 -m http.server 8080
```

## Files

- `index.html`, `css/style.css`, `js/main.js`, `config.js`
- `assets/` icons copied from `linux/packaging/icons/`
