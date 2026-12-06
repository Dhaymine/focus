# FOCUS

Personal productivity app for Android, Windows and Linux, built with Flutter.

FOCUS helps you concentrate, organize study sessions, manage tasks, count down to exams and track your progress.

## Features (planned)

- Customizable Pomodoro engine with cycles, custom sounds and ambient audio
- Focus Mode (Android per-app network blocking via local VPN, Windows Firewall rules, Linux program closing and hosts-file website blocking)
- Tasks with priorities, subtasks, reminders and time tracking
- Multiple countdowns with Android widgets and a Windows mini window
- Statistics with interactive charts
- Offline-first with optional Supabase sync
- English, French, Arabic (full RTL), dark and light themes

## Platforms

Android, Windows and Linux (AppImage, DEB and native Arch Linux package, see [LINUX.md](LINUX.md)). An unsigned iOS build is available through the iOS workflow.

## Status

See [PROJECT_STATUS.md](PROJECT_STATUS.md) for the current stage and [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md) for the plan.

## Documentation

- [ARCHITECTURE.md](ARCHITECTURE.md)
- [LINUX.md](LINUX.md)
- [CHANGELOG.md](CHANGELOG.md)

## Building

Builds run on GitHub Actions (Actions tab). Download results from a finished run under **Artifacts**.

## Privacy

Core features work offline without an account. FOCUS never inspects or transmits your network traffic.
App blocking on Android uses a local VPN that only drops packets of the apps you select.
