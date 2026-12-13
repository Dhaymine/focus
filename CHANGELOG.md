# CHANGELOG

Format based on Keep a Changelog.

## [Unreleased]

## [1.1.0] - first official stable release
See `release-notes/v1.1.0.md` (this text is also the GitHub Release description shown under "What's New" in the app).

### UI/UX phase (Emerald & Amber)
- New identity: Emerald `#16866A` (selected/active states) and Amber `#E69A45` (primary action buttons) on White/Black, centralized in `AppPalette`; priority, chart, countdown and timetable colors keep their own meaning
- Category dialog: shared color picker beside the presets, live preview
- Statistics: shared `UnderlineTabs` range selector; study time shown as hours + minutes (stored minutes unchanged)
- Settings: language dropdown; new Arabic (Morocco) option (Western digits, Monday-first week)
- Mobile bottom bar lowered (64 dp); desktop sidebar restores its previous state and width
- App icons: `tools/apply_branding.py` no longer redraws the old gradient icon; adaptive Android icon added
- Timer ring / steppers no longer clipped or squeezed; Timetable density slider, fit-the-day toggle, compact landscape header; duplicate "today" button removed; New Activity uses subtle chips

### Added
- Native Arch Linux package (`makepkg`/PKGBUILD, `.pkg.tar.zst`), AUR-ready `focus` and `focus-bin` PKGBUILDs and an independent Arch CI job; the unused Android JNI bridge (`libdartjni.so`) is no longer shipped in the Linux packages
- Linux support: GTK runner, AppImage and DEB packaging, desktop notifications, mini window, focus mode (program closing and hosts-file website blocking), keyring storage with file fallback, Linux CI jobs and compatibility checks (see LINUX.md)
- Project documentation (README, PROJECT_STATUS, DEVELOPMENT_ROADMAP, ARCHITECTURE, CHANGELOG)
- Bootstrap workflow, .gitignore, analysis options, Android + Windows build workflow

### Fixed
- Arch Linux CI: initialise the pacman keyring before upgrading; Linux build no longer fails on clang 20+ because of the old `json.hpp` bundled in `flutter_secure_storage_linux` (diagnostic relaxed for that plugin target only, `-Werror` kept elsewhere)

### Changed
- Scope reduced to Android and Windows only (iOS removed)
