{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nixpkgs-small.url = "github:NixOS/nixpkgs/nixos-unstable-small";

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
      self,
      nixpkgs,
      nixpkgs-small,
      nixos-hardware,
      home-manager,
      nur,
      agenix,
      stylix,
      lanzaboote,
      nixos-wsl,
      hyprland,
      ...
    }:
    let
      makeModules = hostname: sysconfig: [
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
      ];

      makeSystem =
        hostname: sysconfig: extraModules:
        nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = {
            inherit inputs;
            sysconfig = sysconfig;
          };

          modules = makeModules hostname sysconfig ++ extraModules;
        };

      makeBaremetalSystem =
        hostname: sysconfig: extraModules:
        makeSystem hostname
          (
            {
              baremetal = true;
              wsl = false;
            }
            // sysconfig
          )
          (
            [
              ./modules/ci-vm.nix
              lanzaboote.nixosModules.lanzaboote
            ]
            ++ extraModules
          );

      mkVmBootTest =
        name: hostname: sysconfig: extraModules: graphical:
        let
          vmSysconfig = {
            baremetal = true;
            wsl = false;
          }
          // sysconfig;
        in
        nixpkgs.legacyPackages.x86_64-linux.testers.runNixOSTest {
          name = "${name}-vm-boot";
          node.pkgsReadOnly = false;
          node.specialArgs = {
            inherit inputs;
            sysconfig = vmSysconfig;
          };
          nodes.machine = { ... }: {
            imports =
              makeModules hostname vmSysconfig
              ++ [
                ./modules/ci-vm.nix
                lanzaboote.nixosModules.lanzaboote
              ]
              ++ extraModules
              ++ [
                { ciVm.applyToCurrentSystem = true; }
              ];
          };
          testScript = ''
            def my_log(message):
              machine.succeed(f"echo 'nix tests: {message}' | systemd-cat")

            machine.start()
            my_log("Waiting for multi-user.target")
            machine.wait_for_unit("multi-user.target")
            my_log("Waiting until all services are started")
            machine.wait_until_succeeds("test -z \"$(systemctl list-jobs --no-legend --plain)\"")

            my_log("Checking if all services are startedd correctly")
            failed_units = machine.succeed("systemctl list-units --failed --no-legend --plain | awk '{print $1}'").strip()
            assert failed_units == "", f"One or more systemd units failed to start: {failed_units}"

            my_log("Checking that no kernel modules were rejected")
            machine.fail("dmesg | grep -E 'unsigned module|Loading of .* is rejected'")
          ''
          + (
            if sysconfig.laptop then
              ''
                my_log("Checking that module signatures are enforced and hibernation is allowed")
                machine.succeed("grep -Fx Y /sys/module/module/parameters/sig_enforce")
                machine.fail("grep -F '[disabled]' /sys/power/disk")
              ''
            else
              ''
                my_log("Checking that lockdown is active")
                machine.succeed("grep -F '[integrity]' /sys/kernel/security/lockdown")
              ''
          )
          + nixpkgs.lib.optionalString graphical ''
            my_log("Checking to see if hyprland has started")
            machine.wait_until_succeeds("find /run/user/*/hypr -maxdepth 2 -name 'hyprland.log' 2>/dev/null | grep -q .")
            my_log("Checking to see if wayland directories / files is created")
            machine.wait_until_succeeds("ls /run/user/1000/wayland-* >/dev/null 2>&1")
            my_log("Checking to see if hyprland-session.target is reached")
            machine.wait_until_succeeds("su - mads -c 'XDG_RUNTIME_DIR=/run/user/1000 systemctl --user is-active hyprland-session.target'")
            my_log("Starting librewolf")
            machine.succeed("""
              su - mads -c '
                export XDG_RUNTIME_DIR=/run/user/1000
                export WAYLAND_DISPLAY="$(basename "$(ls /run/user/1000/wayland-* | head -n 1)")"
                librewolf about:blank >/dev/null 2>&1 &
              '
            """)
            my_log("Waiting for Librewolf window in Hyprland")
            machine.wait_until_succeeds("""
              su - mads -c '
                export XDG_RUNTIME_DIR=/run/user/1000
                export WAYLAND_DISPLAY="$(basename "$(ls /run/user/1000/wayland-* | head -n 1)")"
                export HYPRLAND_INSTANCE_SIGNATURE="$(basename "$(ls -d /run/user/1000/hypr/* | head -n 1)")"
                timeout 5s hyprctl clients 2>/dev/null | grep -qi librewolf
              '
            """)
            machine.sleep(5)
            my_log("Taking screenshot")
            machine.screenshot("librewolf-ci.png")
          '';
        };
    in
    {
      nixosConfigurations."desktop-mads" =
        makeBaremetalSystem "desktop-mads"
          {
            graphical = true;
            laptop = false;
            server = false;
          }
          [
            nixos-hardware.nixosModules.common-cpu-amd
            nixos-hardware.nixosModules.common-gpu-nvidia-nonprime
            nixos-hardware.nixosModules.common-pc-ssd
          ];

      nixosConfigurations."laptop-mads" =
        makeBaremetalSystem "laptop-mads"
          {
            graphical = true;
            laptop = true;
            server = false;
          }
          [
            nixos-hardware.nixosModules.msi-gl62
          ];

      nixosConfigurations."wsl" =
        makeSystem "wsl"
          {
            baremetal = false;
            graphical = false;
            laptop = true;
            server = false;
            wsl = true;
          }
          [
            nixos-wsl.nixosModules.default
          ];

      nixosConfigurations."server-mads" =
        makeBaremetalSystem "server-mads"
          {
            graphical = false;
            laptop = false;
            server = true;
          }
          [
            nixos-hardware.nixosModules.common-cpu-amd
            nixos-hardware.nixosModules.common-cpu-amd-pstate
            nixos-hardware.nixosModules.common-cpu-amd-zenpower
            nixos-hardware.nixosModules.common-pc-ssd
          ];

      checks.x86_64-linux = {
        desktop-mads-vm-boot =
          mkVmBootTest "desktop-mads" "desktop-mads"
            {
              graphical = true;
              laptop = false;
              server = false;
            }
            [
              nixos-hardware.nixosModules.common-cpu-amd
              nixos-hardware.nixosModules.common-cpu-amd-pstate
              nixos-hardware.nixosModules.common-gpu-nvidia-nonprime
              nixos-hardware.nixosModules.common-pc-ssd
            ]
            true;

        laptop-mads-vm-boot =
          mkVmBootTest "laptop-mads" "laptop-mads"
            {
              graphical = true;
              laptop = true;
              server = false;
            }
            [
              nixos-hardware.nixosModules.msi-gl62
            ]
            true;

        server-mads-vm-boot =
          mkVmBootTest "server-mads" "server-mads"
            {
              graphical = false;
              laptop = false;
              server = true;
            }
            [
              nixos-hardware.nixosModules.common-cpu-amd
              nixos-hardware.nixosModules.common-cpu-amd-pstate
              nixos-hardware.nixosModules.common-cpu-amd-zenpower
              nixos-hardware.nixosModules.common-pc-ssd
            ]
            false;

        server-mads-lockdown = nixpkgs.legacyPackages.x86_64-linux.testers.runNixOSTest ./tests/server-mads-lockdown.nix;

        server-mads-initrd-ssh = nixpkgs.legacyPackages.x86_64-linux.testers.runNixOSTest ./tests/server-mads-initrd-ssh.nix;
      };
    };
}
