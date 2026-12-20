{
  # Builds generic aarch64-linux packages (Raspberry Pi kernel, Determinate Nix,
  # Home Assistant) so a binary cache can serve them. Nothing host-specific.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/24fa04fa841017cb27eb4c30b116ab36c6bc399d";
    nixos-hardware.url = "github:NixOS/nixos-hardware/274a526859231d19c0de183ffb3b97857461b6c8";
    determinate.url = "https://api.flakehub.com/f/pinned/DeterminateSystems/determinate/3.24.1/01a175ad-626a-71b1-9aa9-f9508b85d2e9/source.tar.gz";
  };

  outputs =
    {
      nixpkgs,
      nixos-hardware,
      determinate,
      ...
    }:
    let
      system = "aarch64-linux";
      sys = nixpkgs.lib.nixosSystem {
        modules = [
          nixos-hardware.nixosModules.raspberry-pi-4
          (
            { pkgs, ... }:
            let
              mideaVersion = "2026.11.0";
              mideaLan =
                with pkgs.home-assistant.python3Packages;
                buildPythonPackage {
                  pname = "midea-lan";
                  version = mideaVersion;
                  format = "wheel";
                  src = pkgs.fetchurl {
                    url = "https://files.pythonhosted.org/packages/97/c6/2fa1e36432cad3988a60d2f1a2f33f08a1dc27acafb83087247a6272ca44/midea_lan-${mideaVersion}-py3-none-any.whl";
                    hash = "sha256-eZgWV66iNGDTk4Cji2XKEN9f+//uesTktUaPwGKYrwE=";
                  };
                  dependencies = [
                    aiofiles
                    aiohttp
                    colorlog
                    defusedxml
                    ifaddr
                    pycryptodome
                    platformdirs
                    typing-extensions
                  ];
                  pythonImportsCheck = [ "midealan" ];
                };
              mideaAcLan = pkgs.buildHomeAssistantComponent {
                owner = "wuwentao";
                domain = "midea_ac_lan";
                version = mideaVersion;
                src = pkgs.fetchFromGitHub {
                  owner = "wuwentao";
                  repo = "midea_ac_lan";
                  tag = "v${mideaVersion}";
                  hash = "sha256-TlL8aP6EDqyPUiFPsq1Vp2mCR+b7sUBCZavBR0uCeOw=";
                };
                dependencies = [ mideaLan ];
              };
            in
            {
              nixpkgs.hostPlatform = system;
              system.stateVersion = "26.05";
              boot.loader.grub.enable = false;
              fileSystems."/".device = "none";
              services.home-assistant = {
                enable = true;
                extraComponents = [
                  "apple_tv"
                  "ffmpeg"
                  "google_translate"
                  "icloud"
                  "mobile_app"
                  "playstation_network"
                  "braviatv"
                  "ssdp"
                  "stream"
                  "tailscale"
                  "xiaomi_miio"
                  "zeroconf"
                  "nintendo_parental_controls"
                ];
                customComponents = [
                  mideaAcLan
                  pkgs.home-assistant-custom-components.xiaomi_home
                ];
                config = {
                  default_config = { };
                  homeassistant = { };
                  http = { };
                  recorder = { };
                };
              };
            }
          )
        ];
      };
    in
    {
      packages.${system} = {
        kernel = sys.config.boot.kernelPackages.kernel;
        nix = determinate.inputs.nix.packages.${system}.default;
        hass = sys.config.services.home-assistant.package;
      };
    };
}
