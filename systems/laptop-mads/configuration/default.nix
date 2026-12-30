{ pkgs, withModuleCertificates, ... }:
{
  imports = [
    # Include the results of the hardware scan.
    ../hardware-configuration.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.consoleMode = "max";

  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
  };

  # Use latest kernel.
  boot.kernelPackages = withModuleCertificates pkgs.linuxPackages_zen;
  boot.kernelParams = [
    "pcie_aspm=off"
    "pcie_port_pm=off"
  ];

  networking.hostName = "laptop-mads";
  networking.networkmanager.enable = true;
}
