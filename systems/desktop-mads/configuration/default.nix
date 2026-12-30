{
  pkgs,
  withModuleCertificates,
  ...
}:
{
  imports = [
    # Include the results of the hardware scan.
    ../hardware-configuration.nix

    ./sunshine.nix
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

  environment.variables = {
    "__GL_SHADER_DISK_CACHE_SKIP_CLEANUP" = 1;
  };

  # GPU Overclock
  services.lact.enable = true;

  networking.hostName = "desktop-mads";
  networking.networkmanager.enable = true;

  networking.firewall.enable = false;
}
