#!/usr/bin/env bash
# CI only. Sourced by ci_arch_build.sh and ci_arch_verify.sh inside the official
# `archlinux` Docker image, as root.
#
# The image ships without an initialised pacman keyring. Without one, upgrading
# archlinux-keyring fails ("There is no secret key available to sign with") and
# later package signature checks cannot be trusted. Initialise and populate it
# first, then upgrade. Nothing here ignores errors: any failing command stops
# the job (set -e in the caller).

arch_prepare_pacman() {
  # pacman 7's download sandbox needs Landlock, which some container runtimes
  # block. Only pass the flag when this pacman knows it.
  PM=(pacman --noconfirm --needed)
  if pacman -S --help 2>&1 | grep -q -- '--disable-sandbox'; then
    PM+=(--disable-sandbox)
  fi

  pacman-key --init
  pacman-key --populate archlinux
  "${PM[@]}" -Syu
}
