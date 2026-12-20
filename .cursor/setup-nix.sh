#!/usr/bin/env bash
set -euo pipefail

sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  qemu-user-static \
  binfmt-support \
  curl \
  jq \
  ca-certificates

if ! command -v nix >/dev/null 2>&1; then
  init_flag="none"
  if [ -d /run/systemd/system ]; then
    init_flag="systemd"
  fi
  curl -fsSL https://install.determinate.systems/nix \
    | sh -s -- install linux --init "$init_flag" --no-confirm
fi

sudo mkdir -p /etc/nix
sudo tee /etc/nix/nix.custom.conf >/dev/null <<'EOF'
extra-platforms = aarch64-linux
extra-substituters = https://iosevka-wliao.cachix.org
extra-trusted-public-keys = iosevka-wliao.cachix.org-1:IJ+8jBJgx0SkMs2IA7V7XME5tdcVmpQSoL2JH1Bcy9E=
max-jobs = auto
EOF

if [ -d /run/systemd/system ]; then
  sudo systemctl restart nix-daemon || true
fi

if [ -r /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]; then
  # shellcheck disable=SC1091
  . /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
fi
export PATH="/nix/var/nix/profiles/default/bin:$HOME/.nix-profile/bin:$PATH"

if ! command -v cachix >/dev/null 2>&1; then
  nix profile add nixpkgs#cachix
fi
