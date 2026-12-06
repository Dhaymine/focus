#!/usr/bin/env bash
# CI only. Runs inside the official `archlinux` Docker image with the repository
# mounted at /src:
#   docker run --rm -v "$PWD:/src" -e VERSION -e SOURCE_DATE_EPOCH \
#     -e GITHUB_REPOSITORY archlinux:latest bash /src/tools/ci_arch_build.sh
# As root it installs the toolchain and creates an unprivileged user; everything
# else (Flutter, makepkg) runs as that user, because makepkg refuses root.
# Results land in /src/dist.
set -euo pipefail

if [[ $EUID -eq 0 ]]; then
  # shellcheck source=tools/ci_arch_common.sh
  source "$(dirname "${BASH_SOURCE[0]}")/ci_arch_common.sh"
  arch_prepare_pacman

  "${PM[@]}" -S base-devel git clang cmake ninja pkgconf python curl unzip xz which \
    gtk3 glib2 libsecret jsoncpp sqlite gstreamer gst-plugins-base-libs \
    namcap pacman-contrib desktop-file-utils

  id builder >/dev/null 2>&1 || useradd --create-home builder
  rm -rf /home/builder/src
  cp -a /src /home/builder/src
  chown -R builder:builder /home/builder/src
  runuser -u builder -- env HOME=/home/builder VERSION="${VERSION:-}" \
    PKGREL="${PKGREL:-}" SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-}" \
    GITHUB_REPOSITORY="${GITHUB_REPOSITORY:-}" \
    bash /home/builder/src/tools/ci_arch_build.sh
  mkdir -p /src/dist
  cp -f /home/builder/src/dist/* /src/dist/
  chmod -R a+rX /src/dist
  exit 0
fi

# ---- unprivileged phase ----
# Empty values from the root phase mean "not set".
for v in VERSION PKGREL SOURCE_DATE_EPOCH GITHUB_REPOSITORY; do
  [[ -n "${!v:-}" ]] || unset "$v"
done
cd "$HOME/src"

# Flutter is not in the official Arch repositories: install the SDK at the
# version this repository was developed with (FLUTTER_VERSION.txt), falling back
# to the stable channel only if that tag does not exist.
tag="$(sed -n 's/^Flutter \([0-9][0-9.]*\).*/\1/p' FLUTTER_VERSION.txt | head -n1)"
if [[ -z "$tag" ]] || ! git clone --depth 1 --branch "$tag" https://github.com/flutter/flutter.git "$HOME/flutter"; then
  echo "::warning::Flutter tag '$tag' not found; using the stable channel"
  rm -rf "$HOME/flutter"
  git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "$HOME/flutter"
fi
export PATH="$HOME/flutter/bin:$PATH"
export CI=true
flutter --version
flutter config --no-analytics >/dev/null
flutter precache --linux

python3 tools/apply_branding.py
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter build linux --release

# Lint the packaging files: PKGBUILD syntax, namcap, and a .SRCINFO that matches
# the committed PKGBUILDs.
for d in focus focus-bin; do
  bash -n "linux/packaging/arch/$d/PKGBUILD"
  namcap "linux/packaging/arch/$d/PKGBUILD"
done
bash tools/package_linux_arch.sh --srcinfo
# .SRCINFO only matters when publishing to the AUR, so a stale or missing copy is
# a warning, not a build failure. The regenerated files are kept in dist/ (and
# uploaded with the package) so they can be committed.
mkdir -p dist
for d in focus focus-bin; do
  cp "linux/packaging/arch/$d/.SRCINFO" "dist/$d.SRCINFO"
done
if [[ -n "$(git status --porcelain -- 'linux/packaging/arch/*/.SRCINFO' 2>/dev/null)" ]]; then
  echo "::warning::.SRCINFO is missing or out of date: commit the dist/*.SRCINFO files from the artifact as linux/packaging/arch/<name>/.SRCINFO"
  git diff -- 'linux/packaging/arch/*/.SRCINFO' || true
fi

# Build the package.
bash tools/package_linux_arch.sh

# namcap on the finished package: warnings are shown, errors fail the job.
shopt -s nullglob
pkgs=(dist/focus-*-x86_64.pkg.tar.zst)
[[ ${#pkgs[@]} -eq 1 ]] || { echo "expected exactly one package, found ${#pkgs[@]}" >&2; exit 1; }
pkg="${pkgs[0]}"
pacman -Qip "$pkg"
pacman -Qlp "$pkg"
namcap "$pkg" | tee dist/namcap.txt
if grep -E ' E: ' dist/namcap.txt; then
  echo "::error::namcap reported errors"
  exit 1
fi
rm -f dist/namcap.txt
