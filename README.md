# rpi-cache-seed

Builds generic `aarch64-linux` packages (`kernel`, `nix`, and `hass`) from public upstream inputs to populate the public `iosevka-wliao` Cachix binary cache. This repository contains no host configuration and no secrets.

## Packages

- `kernel`: Raspberry Pi 4 Linux kernel (`nixos-hardware.nixosModules.raspberry-pi-4` `boot.kernelPackages.kernel`).
- `nix`: Determinate Nix (`determinate.inputs.nix.packages.aarch64-linux.default`).
- `hass`: Home Assistant with the pinned `extraComponents` and `customComponents` (`midea_ac_lan` built from the PyPI wheel, plus `xiaomi_home`).

Before building or pushing after a pin bump, verify the output paths match the target NixOS configuration.

## GitHub Actions (native `aarch64-linux`)

Run the `build` workflow (`.github/workflows/build.yml`) on `ubuntu-24.04-arm`. Provide a temporary `CACHIX_AUTH_TOKEN` secret (prefer a per-cache write-only token for `iosevka-wliao`) for the duration of the run and delete it afterward.

## Grok Build Cloud Agents

`.cursor/environment.json` sets up Determinate Nix, `qemu-user-static`, `binfmt-support`, and `cachix` on an Ubuntu Cloud Agent VM. Because managed Linux Cloud Agents are typically `x86_64`, `aarch64-linux` builds run under QEMU emulation unless `uname -m` reports `aarch64`.

1. Check the VM environment printed by `.cursor/start-nix.sh` (`uname -m`, `nproc`, `free -h`, and whether `/proc/sys/fs/binfmt_misc/qemu-aarch64` is enabled).
2. Store a **per-cache write-only** Cachix auth token for `iosevka-wliao` as a Grok Build **HTTP Secret** named `CACHIX_AUTH_TOKEN`, scoped strictly to `app.cachix.org`. Do not use a personal account token.
3. Restrict outbound domains to the hosts needed for building and caching (`cache.nixos.org`, `cache.flakehub.com`, `github.com`, `objects.githubusercontent.com`, `files.pythonhosted.org`, `app.cachix.org`, `iosevka-wliao.cachix.org`, and Cachix's upload storage host).
4. Build and push one package at a time:

```sh
nix build -L .#kernel
cachix push iosevka-wliao ./result
```
