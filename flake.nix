{
  description = "Nixos config flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    # Newer unstable used only for selected packages (tailscale, claude-code)
    nixpkgs-latest.url = "github:nixos/nixpkgs/nixos-unstable";
    # libopenshot stopped building against abseil 20260817 (2026-10-09 bump).
    # Pinned to the last nixpkgs where it built; drop once nixpkgs fixes it.
    nixpkgs-openshot.url = "github:nixos/nixpkgs/34ab99075ac4f7e40cf037eef32cb1c360bb85e9";
    # ktop kernel only: 7.2.9 corrupts BT SCO (calls) on the Intel 8087:0033
    # adapter. Bumped alone so the rest of the system stays put.
    nixpkgs-kernel.url = "github:nixos/nixpkgs/nixos-unstable";
    nix-flatpak.url = "github:gmodena/nix-flatpak";
    iwmenu.url = "github:e-tho/iwmenu";
    # Not following nixpkgs: it builds with zig_0_17, so it keeps its own pin.
    hyprfm.url = "github:soyeb-jim285/hyprfm";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, ... }@inputs:
  let
    latestPackagesOverlay = { pkgs, ... }: {
      nixpkgs.overlays = [
        (final: prev:
          let
            # legacyPackages ignores this host's nixpkgs.config, so unfree
            # packages (claude-code) need nixpkgs-latest imported with it.
            latest = import inputs.nixpkgs-latest {
              inherit (prev.stdenv.hostPlatform) system;
              inherit (prev) config;
            };
          in {
            inherit (latest) tailscale claude-code;
          })
      ];
    };
  in {
    # use "nixos", or your hostname as the name of the configuration
    # it's a better practice than "default" shown in the video
    nixosConfigurations = {
      desktop = nixpkgs.lib.nixosSystem {
        specialArgs = {inherit inputs;};
        modules = [
          ./hosts/desktop/configuration.nix
          ./modules/disk-health.nix
          ./modules/llama-server.nix
          inputs.home-manager.nixosModules.default
          inputs.nix-flatpak.nixosModules.nix-flatpak
          latestPackagesOverlay
        ];
      };
      laptop = nixpkgs.lib.nixosSystem {
        specialArgs = {inherit inputs;};
        modules = [
          ./hosts/laptop/configuration.nix
          inputs.home-manager.nixosModules.default
          latestPackagesOverlay
        ];
      };
      ktop = nixpkgs.lib.nixosSystem {
        specialArgs = {inherit inputs;};
        modules = [
          ./hosts/ktop/configuration.nix
          ./modules/disk-health.nix
          inputs.home-manager.nixosModules.default
          latestPackagesOverlay
        ];
      };
    };
  };
}
