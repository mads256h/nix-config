{
  lib,
  pkgs,
  config,
  ...
}:
let
  zfsCompatibleKernelPackages = lib.filterAttrs (
    name: kernelPackages:
    (builtins.match "linux_[0-9]+_[0-9]+" name) != null
    && (builtins.tryEval kernelPackages).success
    && (!kernelPackages.${config.boot.zfs.package.kernelModuleAttribute}.meta.broken)
  ) pkgs.linuxKernel.packages;
  latestKernelPackage = lib.last (
    lib.sort (a: b: (lib.versionOlder a.kernel.version b.kernel.version)) (
      builtins.attrValues zfsCompatibleKernelPackages
    )
  );

  # nixpkgs signs each module with its own single-module certificate, but the
  # stock image doesn't contain those certificates. Relink it with the ones for
  # exactly the modules this system ships, including zfs and zenpower.
  #
  # NixOS calls `extend` on the package set, so replace the kernel after that.
  # Only the path of the image changes: the module packages inside the set still
  # see the original kernel, which avoids infinite recursion.
  withModuleCertificates =
    kernelPackages:
    kernelPackages
    // {
      extend =
        overlay:
        let
          extended = kernelPackages.extend overlay;
          image = extended.rebuildImage { inherit (config.system) modulesTree; };
        in
        extended
        // {
          kernel = extended.kernel // {
            inherit (image) drvPath outPath;
          };
        };
    };
in
{
  boot.kernelPackages = withModuleCertificates latestKernelPackage;

  # Stops root from modifying the running kernel. Without secure boot root can
  # still replace the kernel or its command line and reboot.
  #
  # Never set this without withModuleCertificates: the stock kernel would reject
  # every module, including the storage drivers in the initrd.
  boot.kernelParams = [ "lockdown=integrity" ];

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "nvme"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [
    "kvm-amd"
    "tcp_bbr"
  ];
  boot.extraModulePackages = [ ];

  # Allow serving as a router. Useful for wireguard.
  boot.kernel.sysctl."net.ipv4.ip_forward" = 1;

  # BBR keeps throughput up on long, slightly lossy paths (the CI runners are
  # ~160 ms away with ~1% loss, where cubic crawls at a few Mbit/s per
  # connection when serving the Nix cache). fq is the qdisc BBR is designed for.
  boot.kernel.sysctl."net.ipv4.tcp_congestion_control" = "bbr";
  boot.kernel.sysctl."net.core.default_qdisc" = "fq";
}
