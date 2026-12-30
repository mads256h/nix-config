{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix.url = "github:ryantm/agenix";
    agenix.inputs.nixpkgs.follows = "nixpkgs";

    hyprland.url = "github:hyprwm/hyprland?ref=v0.57.2";
    hyprland.inputs.nixpkgs.follows = "nixpkgs";

    hyprland-plugins.url = "github:hyprwm/hyprland-plugins";
    hyprland-plugins.inputs.hyprland.follows = "hyprland";

    rose-pine-hyprcursor = {
      url = "github:ndom91/rose-pine-hyprcursor";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.hyprlang.follows = "hyprland/hyprlang";
    };

    hy3.url = "github:outfoxxed/hy3?ref=hl0.57.0";
    hy3.inputs.hyprland.follows = "hyprland";

    stylix.url = "github:nix-community/stylix";
    stylix.inputs.nixpkgs.follows = "nixpkgs";

    nixvim.url = "github:nix-community/nixvim";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";

    spicetify-nix.url = "github:Gerg-L/spicetify-nix";
    spicetify-nix.inputs.nixpkgs.follows = "nixpkgs";

    lanzaboote.url = "github:nix-community/lanzaboote/v1.2.0";
    lanzaboote.inputs.nixpkgs.follows = "nixpkgs";

    nixos-wsl.url = "github:nix-community/NixOS-WSL/main";
    nixos-wsl.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    inputs@{
      nixpkgs,
      home-manager,
      nur,
      agenix,
      stylix,
      lanzaboote,
      ...
    }:
    let
      inherit (nixpkgs) lib;

      hosts = import ./hosts.nix { inherit inputs; };

      makeModules =
        hostname:
        { sysconfig, modules }:
        [
          (./systems + "/${hostname}/configuration")

          ./configuration/common

          home-manager.nixosModules.home-manager
          {
            home-manager.extraSpecialArgs = {
              inherit inputs;
              inherit sysconfig;
            };
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.mads = {
              imports = [
                (./systems + "/${hostname}/home.nix")
                agenix.homeManagerModules.default
              ];
            };
          }

          agenix.nixosModules.default

          nur.modules.nixos.default

          stylix.nixosModules.stylix
        ]
        ++ lib.optionals sysconfig.baremetal [
          ./modules/ci-vm.nix
          lanzaboote.nixosModules.lanzaboote
        ]
        ++ modules;

      makeSystem =
        hostname: host:
        lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = {
            inherit inputs;
            inherit (host) sysconfig;
          };
          modules = makeModules hostname host;
        };
    in
    {
      nixosConfigurations = lib.mapAttrs makeSystem hosts;

      checks.x86_64-linux = import ./tests { inherit inputs hosts makeModules; };
    };
}
