{ config, sysconfig, ... }:
let
  # nixpkgs signs each module with its own single-module certificate, but the
  # stock image doesn't contain those certificates. Relink it with the ones for
  # exactly the modules this system ships, including out-of-tree ones.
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
            hasModuleCertificates = true;
          };
        };
    };
in
{
  # Every host has to wrap its boot.kernelPackages in this
  _module.args = { inherit withModuleCertificates; };

  # Stops root from modifying the running kernel. Without secure boot root can
  # still replace the kernel or its command line and reboot.
  #
  # Lockdown always blocks hibernation, so laptops only enforce module signatures.
  boot.kernelParams = [
    (if sysconfig.laptop then "module.sig_enforce=1" else "lockdown=integrity")
  ];

  assertions = [
    {
      assertion = config.boot.kernelPackages.kernel.hasModuleCertificates or false;
      message = ''
        boot.kernelPackages must be wrapped in withModuleCertificates. Otherwise
        the kernel rejects every module and the system doesn't boot.
      '';
    }
  ];
}
