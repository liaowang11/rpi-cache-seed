#!/usr/bin/env bash
set -euo pipefail

sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  qemu-user-static \
  binfmt-support \
  curl \
  jq \
  ca-certificates

if [ ! -x /nix/var/nix/profiles/default/bin/nix ]; then
  init_flag="none"
  if [ -d /run/systemd/system ]; then
    init_flag="systemd"
  fi
  curl -fsSL https://install.determinate.systems/nix \
    | sh -s -- install linux --init "$init_flag" --no-confirm
fi

current_user="$(id -un)"
sudo mkdir -p /etc/nix
sudo tee /etc/nix/nix.custom.conf >/dev/null <<CONF
extra-platforms = aarch64-linux
extra-substituters = https://iosevka-wliao.cachix.org
extra-trusted-public-keys = iosevka-wliao.cachix.org-1:IJ+8jBJgx0SkMs2IA7V7XME5tdcVmpQSoL2JH1Bcy9E=
trusted-users = root ${current_user} @sudo @wheel
max-jobs = auto
CONF

sudo ln -sf /nix/var/nix/profiles/default/bin/nix /usr/local/bin/nix
sudo ln -sf /nix/var/nix/profiles/default/bin/nix-daemon /usr/local/bin/nix-daemon

cleanup_daemon() {
  local pid_file="/tmp/nix-daemon-setup.pid"
  if [ -f "$pid_file" ]; then
    local pid
    pid="$(sudo cat "$pid_file" 2>/dev/null || true)"
    if [ -n "$pid" ] && sudo kill -0 "$pid" 2>/dev/null; then
      sudo kill "$pid" 2>/dev/null || true
      for _ in $(seq 1 20); do
        sudo kill -0 "$pid" 2>/dev/null || break
        sleep 0.25
      done
      sudo kill -9 "$pid" 2>/dev/null || true
    fi
    sudo rm -f "$pid_file"
  fi
  sudo rm -f /nix/var/nix/daemon-socket/socket
}

if [ -d /run/systemd/system ]; then
  sudo systemctl restart nix-daemon || true
else
  trap cleanup_daemon EXIT
  sudo mkdir -p /nix/var/nix/daemon-socket
  sudo rm -f /nix/var/nix/daemon-socket/socket /tmp/nix-daemon-setup.pid
  sudo setsid sh -c 'echo $$ > /tmp/nix-daemon-setup.pid; exec /nix/var/nix/profiles/default/bin/nix-daemon' \
    </dev/null >/tmp/nix-daemon-setup.log 2>&1 &
  daemon_ready=0
  for _ in $(seq 1 60); do
    if [ -S /nix/var/nix/daemon-socket/socket ] \
      && NIX_REMOTE=daemon /nix/var/nix/profiles/default/bin/nix store ping >/dev/null 2>&1; then
      daemon_ready=1
      break
    fi
    sleep 0.25
  done
  if [ "$daemon_ready" -ne 1 ]; then
    echo "error: nix-daemon failed to become ready" >&2
    sudo cat /tmp/nix-daemon-setup.log >&2 || true
    exit 1
  fi
fi

if [ -r /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]; then
  # shellcheck disable=SC1091
  . /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
fi
export NIX_REMOTE=daemon
export PATH="/nix/var/nix/profiles/default/bin:$HOME/.nix-profile/bin:$PATH"

nix store ping

if [ ! -x "$HOME/.nix-profile/bin/cachix" ] && ! command -v cachix >/dev/null 2>&1; then
  nix profile add nixpkgs#cachix
fi
if [ -x "$HOME/.nix-profile/bin/cachix" ]; then
  sudo ln -sf "$HOME/.nix-profile/bin/cachix" /usr/local/bin/cachix
fi

nix --version
cachix --version
