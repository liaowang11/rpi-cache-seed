{
  # Builds generic aarch64-linux packages (Raspberry Pi kernel, Determinate Nix,
  # Home Assistant) so a binary cache can serve them. Nothing host-specific.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/fa1373130d5a21c040a47c5dbe1913d59ed91808";
    determinate.url = "https://api.flakehub.com/f/pinned/DeterminateSystems/determinate/3.24.1/01a175ad-626a-71b1-9aa9-f9508b85d2e9/source.tar.gz";
  };

  outputs =
    { nixpkgs, determinate, ... }:
    let
      system = "aarch64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      hass =
        (nixpkgs.lib.nixosSystem {
          modules = [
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
                customComponents = with pkgs.home-assistant-custom-components; [
                  midea_ac_lan
                  xiaomi_home
                ];
                config = {
                  default_config = { };
                  homeassistant = { };
                  http = { };
                  recorder = { };
                };
              };
            }
          ];
        }).config.services.home-assistant.package;
    in
    {
      packages.${system} = {
        kernel = pkgs.linuxPackages_rpi4.kernel;
        nix = determinate.inputs.nix.packages.${system}.default;
        inherit hass;
      };
    };
}
