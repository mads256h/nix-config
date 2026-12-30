# All systems in this flake. Also used by the VM boot tests.
{ inputs }:
let
  inherit (inputs) nixos-hardware nixos-wsl;
in
{
  desktop-mads = {
    sysconfig = {
      baremetal = true;
      graphical = true;
      laptop = false;
      server = false;
      wsl = false;
    };
    modules = [
      nixos-hardware.nixosModules.common-cpu-amd
      nixos-hardware.nixosModules.common-gpu-nvidia-nonprime
      nixos-hardware.nixosModules.common-pc-ssd
    ];
  };

  laptop-mads = {
    sysconfig = {
      baremetal = true;
      graphical = true;
      laptop = true;
      server = false;
      wsl = false;
    };
    modules = [
      nixos-hardware.nixosModules.msi-gl62
    ];
  };

  server-mads = {
    sysconfig = {
      baremetal = true;
      graphical = false;
      laptop = false;
      server = true;
      wsl = false;
    };
    modules = [
      nixos-hardware.nixosModules.common-cpu-amd
      nixos-hardware.nixosModules.common-cpu-amd-pstate
      nixos-hardware.nixosModules.common-cpu-amd-zenpower
      nixos-hardware.nixosModules.common-pc-ssd
    ];
  };

  wsl = {
    sysconfig = {
      baremetal = false;
      graphical = false;
      laptop = true;
      server = false;
      wsl = true;
    };
    modules = [
      nixos-wsl.nixosModules.default
    ];
  };
}
