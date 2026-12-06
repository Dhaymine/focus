# CHANGELOG

Format based on Keep a Changelog.

## [Unreleased]

### Added
- Native Arch Linux package (`makepkg`/PKGBUILD, `.pkg.tar.zst`), AUR-ready `focus` and `focus-bin` PKGBUILDs and an independent Arch CI job; the unused Android JNI bridge (`libdartjni.so`) is no longer shipped in the Linux packages
- Linux support: GTK runner, AppImage and DEB packaging, desktop notifications, mini window, focus mode (program closing and hosts-file website blocking), keyring storage with file fallback, Linux CI jobs and compatibility checks (see LINUX.md)
- Project documentation (README, PROJECT_STATUS, DEVELOPMENT_ROADMAP, ARCHITECTURE, CHANGELOG)
- Bootstrap workflow, .gitignore, analysis options, Android + Windows build workflow

### Changed
- Scope reduced to Android and Windows only (iOS removed)
