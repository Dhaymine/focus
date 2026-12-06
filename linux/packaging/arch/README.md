# FOCUS for Arch Linux

Native package built with `makepkg`. Output: `focus-<version>-<release>-x86_64.pkg.tar.zst`
(x86_64 only: it is the only architecture built and tested).

## Install and update

```bash
sudo pacman -U focus-<version>-<release>-x86_64.pkg.tar.zst   # install or upgrade
sudo pacman -R focus                                          # remove (user data is kept)
```

Launch from the application menu or with `focus`. There is no pacman repository:
update by installing the newer package from the GitHub release.

## Layout

| Path | Content |
|---|---|
| `/usr/lib/focus/` | Flutter bundle (`focus`, `lib/`, `data/`). Not `/opt` as in the DEB: namcap only accepts ELF files under `usr/lib`, `usr/bin`, ... |
| `/usr/bin/focus` | symlink to `/usr/lib/focus/focus` |
| `/usr/share/applications/com.focus.app.focus.desktop` | menu entry |
| `/usr/share/icons/hicolor/{48,128,256,512}x…/apps/focus.png` | icons |
| `/usr/share/metainfo/com.focus.app.focus.metainfo.xml` | AppStream data |
| `/usr/share/licenses/focus/LICENSE` | license |

The Flutter plugin libraries are linked against the build tree, so they come out of
`flutter build linux` with the checkout's `linux/flutter/ephemeral` as RUNPATH.
`tools/package_linux_arch.sh` rewrites it to `$ORIGIN` (`tools/fix_elf_runpath.py`, in place, no
extra tool), proves with `readelf` that no build path is left, and both PKGBUILDs refuse a tarball
that still has one. `focus-bin` therefore gets the same fixed files.

No install script is needed: pacman's own hooks refresh the desktop, icon and
AppStream caches. The package is `!strip`: `libapp.so` is a Dart AOT snapshot in an
ELF file and must not be stripped.

## Dependencies (Arch package names)

| Package | Why |
|---|---|
| `glibc`, `gcc-libs` | C and C++ runtime of the executable and the Flutter engine |
| `gtk3`, `glib2` | GTK window and Flutter Linux embedder (`libgtk-3`, `libgdk-3`, `libglib-2.0`, `libgobject-2.0`, `libgio-2.0`) |
| `gstreamer`, `gst-plugins-base-libs` | audio playback (`audioplayers_linux`) |
| `gst-plugins-base`, `gst-plugins-good` | GStreamer plugins needed at run time (playbin, decoders for WAV/OGG/FLAC…) |
| `libsecret`, `jsoncpp` | keyring storage (`flutter_secure_storage_linux`) |
| `sqlite` | `libsqlite3.so.0`, loaded by name at run time by Drift (invisible to `ldd`) |

Optional (`optdepends`): `zenity`/`kdialog` (file dialogs), `gnome-keyring`/`kwallet`,
`polkit` (website blocking), `gst-libav`/`gst-plugins-ugly` (MP3/AAC). Java is **not**
required: the only JNI library in the build (`libdartjni.so`, from Android-only
plugins) is never loaded on Linux and is removed from the package.

These were derived from the linked libraries of the executable and the bundle.

`makepkg` runs in CI without `--syncdeps`, so `tools/ci_arch_build.sh` reads `depends`/`optdepends`
from both PKGBUILDs, checks every name with `pacman -Sp` and installs the `depends` before building.
Adding a dependency to a PKGBUILD is therefore enough; nothing else has to be edited. CI also builds
`focus-bin` from the freshly made tarball (its release download does not exist yet) and checks that
both packages contain the same files.
`namcap` runs in CI and fails the build on any error, including a missing dependency.

## Files

* `focus/PKGBUILD`, `focus/.SRCINFO` — package built by CI/releases from a local
  tarball. Do not run `makepkg` here by hand: use `tools/package_linux_arch.sh`,
  which creates the tarball, sets `pkgver`/`pkgrel`/`url` and the real checksum.
* `focus-bin/PKGBUILD`, `focus-bin/.SRCINFO` — AUR variant that downloads the
  release tarball `focus-<version>-linux-x86_64.tar.gz` from GitHub.
* `LICENSE` — installed as the package license.

## Build locally (on Arch, as a normal user, not root)

```bash
flutter build linux --release
VERSION=1.2.3 bash tools/package_linux_arch.sh   # dist/focus-1.2.3-1-x86_64.pkg.tar.zst
bash tools/package_linux_arch.sh --srcinfo       # regenerate both .SRCINFO files
```

## Publishing to the AUR later (nothing is published automatically)

1. In `focus-bin/PKGBUILD` replace `OWNER/REPO` in `url` with the real repository.
2. After a release exists: set `pkgver`, run `updpkgsums` (replaces `SKIP`), then
   `makepkg --printsrcinfo > .SRCINFO`.
3. Test with `makepkg -si` in a clean Arch environment, then push `PKGBUILD` and
   `.SRCINFO` to `ssh://aur@aur.archlinux.org/focus-bin.git` with your own AUR account.

The committed `SKIP` checksums are placeholders for files that only exist after a
release; the AUR must get real checksums. `OWNER/REPO` is also still a placeholder
in the committed `PKGBUILD`s: CI fills in the URL when it builds the package.

## When the startup smoke test fails

`tools/ci_arch_verify.sh smoke` starts the installed app under Xvfb. If it does not stay up it
still fails with the **original exit status** (134 = SIGABRT), and before exiting it collects
evidence into the `arch-smoke-diagnostics` artifact (and the job summary):

| File | Content |
|---|---|
| `core-setup.txt`, `core-search.txt` | `ulimit -c`, `core_pattern`, every place searched for a core, and why none was found if so |
| `core-gdb.log` | **primary evidence**: gdb on the core of the normal crashing run (`thread apply all bt full`, all threads, shared libraries) |
| artifact `arch-smoke-core` | the compressed core itself (`.zst`; `zstd -d`), kept 7 days |
| `plain.log` | output of the original, un-debugged run |
| `gdb.log` | a second, GDB-supervised execution (it may not crash even when the normal run does): every C++ throw (`catch throw`: type, value, backtrace), then `bt full` and `thread apply all bt full` at the abort |
| `report.md` | exact exception, the library/plugin that threw it, whether ATK is on the crash path |
| `variant-*.log` | the same app with a session bus, a keyring, an AT-SPI bus, a window manager (experiments to tell causes apart; `experiment-NO_AT_BRIDGE` is a test, never a product setting) |
| `environment.txt` | package versions, D-Bus / display state |

Runners have no GPU, login session or compositor, so all of this is headless. To test a real
desktop, open a terminal inside your Arch session and run `bash tools/arch_desktop_diagnose.sh`
(needs `gdb`); it produces the same `report.md` for your real X11/Wayland session.

"(core dumped)" only means the kernel tried. The workflow therefore sets the host's
`kernel.core_pattern` to `/diag/core.%e.%p.%t` for the smoke step (the default pipes cores to the host's
apport, so no file ever reaches the container) and restores it afterwards.
