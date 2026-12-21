#!/usr/bin/env bash
set -euo pipefail

pid_file="/tmp/nix-daemon.pid"
log_file="/tmp/nix-daemon.log"

stop_daemon() {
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

if [ "${1:-}" = "--stop" ]; then
  if [ ! -d /run/systemd/system ]; then
    stop_daemon
  fi
  exit 0
fi

if [ ! -e /proc/sys/fs/binfmt_misc/qemu-aarch64 ]; then
  if [ -x /usr/lib/systemd/systemd-binfmt ] && [ -r /usr/lib/binfmt.d/qemu-aarch64.conf ]; then
    sudo /usr/lib/systemd/systemd-binfmt /usr/lib/binfmt.d/qemu-aarch64.conf
  else
    sudo update-binfmts --import qemu-aarch64 2>/dev/null || true
    sudo update-binfmts --enable qemu-aarch64 2>/dev/null || true
  fi
fi

if [ -d /run/systemd/system ]; then
  if ! sudo systemctl is-active --quiet nix-daemon; then
    sudo systemctl start nix-daemon || true
  fi
elif [ -x /nix/var/nix/profiles/default/bin/nix-daemon ]; then
  if ! NIX_REMOTE=daemon /nix/var/nix/profiles/default/bin/nix store ping >/dev/null 2>&1; then
    stop_daemon
    sudo mkdir -p /nix/var/nix/daemon-socket
    sudo setsid sh -c 'echo $$ > /tmp/nix-daemon.pid; exec /nix/var/nix/profiles/default/bin/nix-daemon' \
      </dev/null >"$log_file" 2>&1 &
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
      sudo cat "$log_file" >&2 || true
      exit 1
    fi
  fi
fi

echo "arch: $(uname -m)"
echo "cpus: $(nproc)"
free -h
if [ -e /proc/sys/fs/binfmt_misc/qemu-aarch64 ]; then
  echo "binfmt qemu-aarch64: enabled"
else
  echo "binfmt qemu-aarch64: missing"
fi
if [ -x /nix/var/nix/profiles/default/bin/nix ] \
  && NIX_REMOTE=daemon /nix/var/nix/profiles/default/bin/nix store ping >/dev/null 2>&1; then
  echo "nix-daemon: ready"
else
  echo "nix-daemon: unavailable"
fi
