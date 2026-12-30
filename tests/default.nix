{
  inputs,
  makeModules,
}:
let
  inherit (inputs) nixos-hardware;
  inherit (inputs.nixpkgs.legacyPackages.x86_64-linux.testers) runNixOSTest;

  mkVmBootTest = import ./vm-boot.nix { inherit inputs makeModules; };
in
{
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

  server-mads-lockdown = runNixOSTest ./server-mads-lockdown.nix;

  server-mads-initrd-ssh = runNixOSTest ./server-mads-initrd-ssh.nix;

  server-mads-radicale = runNixOSTest ./server-mads-radicale.nix;
}
