{
  lib,
  pkgs,
  config,
  withModuleCertificates,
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
in
{
  boot.kernelPackages = withModuleCertificates latestKernelPackage;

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
