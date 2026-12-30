{
  inputs,
  hosts,
  makeModules,
}:
let
  inherit (inputs.nixpkgs) lib;
  inherit (inputs.nixpkgs.legacyPackages.x86_64-linux.testers) runNixOSTest;

  mkVmBootTest = import ./vm-boot.nix { inherit inputs makeModules; };

  # WSL can't boot in a VM
  vmHosts = lib.filterAttrs (_: host: host.sysconfig.baremetal) hosts;
in
lib.mapAttrs' (
  hostname: host: lib.nameValuePair "${hostname}-vm-boot" (mkVmBootTest hostname host)
) vmHosts
// {
  server-mads-lockdown = runNixOSTest ./server-mads-lockdown.nix;

  server-mads-initrd-ssh = runNixOSTest ./server-mads-initrd-ssh.nix;

  server-mads-radicale = runNixOSTest ./server-mads-radicale.nix;
}
