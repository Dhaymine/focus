# FOCUS on Linux

FOCUS runs natively on Linux (GTK 3 window, same Flutter code as Android and
Windows). Packages are built by GitHub Actions: **AppImage**, **DEB** and a native
**Arch Linux** package.

## Supported distributions

Built on Ubuntu 22.04 (glibc 2.35), so it runs on distributions at least that
recent:

| Distribution | Versions | Package |
|---|---|---|
| Ubuntu | 22.04, 24.04 and newer | DEB or AppImage |
| Linux Mint | 21 and newer (Ubuntu based) | DEB or AppImage |
| Debian | 12, 13 | DEB or AppImage |
| Fedora | 36 and newer | AppImage |
| Arch Linux | Rolling, x86_64 (built and tested on the official `archlinux` image; derivatives are untested) | native `.pkg.tar.zst` |

X11 and Wayland are both supported (GNOME, KDE Plasma, Cinnamon, XFCE, MATE).
Architecture: x86_64 (the scripts also handle aarch64 when built on ARM).

## Install

### AppImage (any distribution)

```bash
chmod +x FOCUS-<version>-x86_64.AppImage
./FOCUS-<version>-x86_64.AppImage
```

Fedora (and other distributions without FUSE 2) may need `sudo dnf install fuse-libs`,
or run it without FUSE: `./FOCUS-*.AppImage --appimage-extract-and-run`.
Tools like AppImageLauncher or Gear Lever add it to the application menu.

### DEB (Ubuntu, Linux Mint, Debian)

```bash
sudo apt install ./focus_<version>-<build>_amd64.deb
```

`apt` installs the dependencies (GTK 3, SQLite, libsecret, GStreamer, jsoncpp)
and adds FOCUS to the application menu. Launch it from the menu or with `focus`.

Remove: `sudo apt remove focus`. Your data is kept (see below).

### Arch Linux (native package)

```bash
sudo pacman -U focus-<version>-<release>-x86_64.pkg.tar.zst
```

`pacman` installs the dependencies (gtk3, glib2, gstreamer and plugins, libsecret,
jsoncpp, sqlite) and FOCUS appears in the application menu. Launch it from the menu
or with `focus`. The files live in `/usr/lib/focus` (the DEB uses `/opt/focus`) with a
`/usr/bin/focus` launcher. Remove: `sudo pacman -R focus`. Your data is kept.

Packaging files, the AUR plan and the release process: see
[linux/packaging/arch/README.md](linux/packaging/arch/README.md).

## Update

* **AppImage:** the file contains update information. Use *AppImageUpdate*
  (or AppImageLauncher / Gear Lever), which downloads only the changed parts of
  the newest release from GitHub.
* **DEB:** download the new `.deb` from the release and run the same
  `sudo apt install ./focus_<new version>.deb`; it upgrades in place.

* **Arch Linux:** download the new `.pkg.tar.zst` from the release and run
  `sudo pacman -U` again; it upgrades in place.

There is no automatic background update, no APT repository and no pacman repository.

## Optional system packages

| Needed for | Package (Debian/Ubuntu) | Fedora | Arch |
|---|---|---|---|
| Choosing files (backup, custom sounds) | `zenity` (or `kdialog`) | `zenity` | `zenity` / `kdialog` |
| Saving the cloud login in the keyring | `gnome-keyring` / KWallet | same | `gnome-keyring` / `kwallet` |
| Website blocking (password prompt) | `policykit-1` / `pkexec` | `polkit` | `polkit` |
| MP3/AAC custom sounds | `gstreamer1.0-libav`, `gstreamer1.0-plugins-ugly` | `gstreamer1-plugins-ugly`, RPM Fusion | `gst-libav`, `gst-plugins-ugly` |

## What works

| Feature | Linux |
|---|---|
| Pomodoro timer, tasks, countdowns, statistics, timetable | Same shared code as the other platforms |
| Local storage | SQLite database and settings in `~/.local/share/com.focus.app.focus/` |
| Cloud sync and sign-in (Supabase) | Works. The refresh token is kept in the desktop keyring; without a running keyring it is kept in a file readable only by you (mode 600) in the same folder |
| Backup / restore (JSON) | Works (native file dialog through `zenity`/`kdialog`) |
| Sounds and ambient audio | Works through GStreamer |
| Notifications (timer end, task reminders) | Desktop notifications through D-Bus. They are shown while FOCUS is running (also when its window is closed to the background); they cannot fire after FOCUS has been quit |
| Mini window (small always-on-top timer) | Works on X11. Some Wayland compositors ignore "always on top" |
| Focus mode | Closes the selected programs every 2 seconds (`pkill -x`) and blocks websites through `/etc/hosts` (one polkit password prompt when it starts and stops) |
| Android home widgets, Android VPN blocking, Windows firewall rules | Not applicable on Linux |

Focus mode limits: programs are matched by process name, so Flatpak/Snap apps
may not be stopped; a browser using DNS over HTTPS can ignore `/etc/hosts`;
FOCUS has to stay running for programs to be closed. Network blocking per
program is not possible without root, so Linux closes the program instead.

## Data locations

* Data and settings: `~/.local/share/com.focus.app.focus/`
* Fallback secret file (only when no keyring): `secure_fallback.json` in that folder

## Build from source

```bash
# Debian/Ubuntu build dependencies
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev \
  libstdc++-12-dev libsecret-1-dev libjsoncpp-dev libsqlite3-dev \
  libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev

# Arch Linux build dependencies
sudo pacman -S base-devel clang cmake ninja pkgconf gtk3 libsecret jsoncpp sqlite \
  gstreamer gst-plugins-base-libs

python3 tools/apply_branding.py          # icons
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter build linux --release            # build/linux/x64/release/bundle/

bash tools/package_linux_deb.sh          # dist/focus_<version>-<build>_amd64.deb
bash tools/package_linux_appimage.sh     # dist/FOCUS-<version>-x86_64.AppImage
bash tools/package_linux_arch.sh         # Arch Linux only, as a normal user (not root):
                                         # dist/focus-<version>-<release>-x86_64.pkg.tar.zst
```

`UPDATE_INFO="gh-releases-zsync|OWNER|REPO|latest|FOCUS-*-x86_64.AppImage.zsync"`
makes the AppImage self-updatable (set automatically in CI).

## Continuous integration

`build.yml` builds, analyzes, tests and packages Linux on every push, starts the
app under a virtual display (smoke test), then installs the DEB on clean
Ubuntu 22.04/24.04 and Debian 12/13 images and unpacks the AppImage on Fedora,
failing if any shared library cannot be resolved. The independent `arch` job builds
the bundle and the package (`makepkg`, as a non-root user) on the official
`archlinux` image, runs `namcap`, installs the package with `pacman -U` on a clean
Arch image and checks the installed files and libraries. `release.yml` attaches the
AppImage, its `.zsync` file, the DEB, the Arch `.pkg.tar.zst` and the Linux release
tarball (`focus-<version>-linux-x86_64.tar.gz`, used by the `focus-bin` AUR package)
to the GitHub release. A failing Linux
job never blocks the Android and Windows release.
