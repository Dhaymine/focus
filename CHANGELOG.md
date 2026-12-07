# CHANGELOG

Format based on Keep a Changelog.

## [Unreleased]

### Added
- Windows installer `Focus-Setup-x64.exe` (Inno Setup, `tools/windows/`): installs into Program Files (folder selectable), Start Menu and desktop shortcuts, Apps & Features entry, bundles the full Flutter Release directory and the Visual C++ runtime DLLs. Built, installed, launched and uninstalled in CI by a new `windows-installer` job in `build.yml` and `release.yml`, and attached to GitHub Releases. `focus-windows.zip` is still published
- Native Arch Linux package (`makepkg`/PKGBUILD, `.pkg.tar.zst`), AUR-ready `focus` and `focus-bin` PKGBUILDs and an independent Arch CI job; the unused Android JNI bridge (`libdartjni.so`) is no longer shipped in the Linux packages
- Linux support: GTK runner, AppImage and DEB packaging, desktop notifications, mini window, focus mode (program closing and hosts-file website blocking), keyring storage with file fallback, Linux CI jobs and compatibility checks (see LINUX.md)
- Project documentation (README, PROJECT_STATUS, DEVELOPMENT_ROADMAP, ARCHITECTURE, CHANGELOG)
- Bootstrap workflow, .gitignore, analysis options, Android + Windows build workflow

### Fixed
- Arch Linux CI: initialise the pacman keyring before upgrading; Linux build no longer fails on clang 20+ because of the old `json.hpp` bundled in `flutter_secure_storage_linux` (diagnostic relaxed for that plugin target only, `-Werror` kept elsewhere)

### Changed
- Scope reduced to Android and Windows only (iOS removed)
