#!/usr/bin/env bash
set -euo pipefail

sudo update-binfmts --enable qemu-aarch64 2>/dev/null || true

if [ -d /run/systemd/system ]; then
  if ! sudo systemctl is-active --quiet nix-daemon; then
    sudo systemctl start nix-daemon || true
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
