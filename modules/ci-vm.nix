{
  lib,
  pkgs,
  config,
  sysconfig,
  ...
}:
let
  vmVariantConfig = {
    virtualisation.graphics = sysconfig.graphical;
    virtualisation.memorySize = 2048;
    virtualisation.cores = 2;
    virtualisation.resolution = lib.optionalAttrs sysconfig.graphical {
      x = 1920;
      y = 1080;
    };
    virtualisation.qemu.options = lib.optional sysconfig.graphical "-vga none -device virtio-gpu-pci";

    # Auto login
    services.getty.autologinUser = lib.mkForce "mads";

    # Don't try to load a real GPU driver or secure boot in containers CI
    services.xserver.videoDrivers = lib.mkForce [ "modesetting" ];
    boot.lanzaboote.enable = lib.mkForce false;
    # The real key only exists on the server
    boot.initrd.secrets = lib.optionalAttrs sysconfig.server {
      "/etc/secrets/initrd/ssh_host_mldsa44-ed25519_key" = lib.mkForce "${
        pkgs.callPackage ../tests/initrd-host-key.nix { }
      }/key";
    };
    boot.zswap.enable = lib.mkForce false;

    services.btrfs.autoScrub.enable = lib.mkForce false;

    # No NIC at all -> no DHCP wait, no interface-naming stall
    virtualisation.qemu.networkingOptions = lib.mkForce [ ];
    systemd.network.wait-online.enable = lib.mkForce false;
    networking.useDHCP = lib.mkForce false;
    networking.interfaces = lib.mkForce { };
    services.minecraft-server.enable = lib.mkForce false;
    services.ncps.enable = lib.mkForce false; # Signing key is an agenix secret that can't be decrypted in CI
    services.smartd.enable = lib.mkForce false; # There are no smart devices on vms
    services.transmission.settings.download-dir = lib.mkForce "${config.services.transmission.home}/Downloads";
    home-manager.users.mads.services.hyprpaper.enable = lib.mkForce false;
    systemd.timers = lib.optionalAttrs sysconfig.server {
      "acme-order-renew-file.madsmogensen.dk".enable = lib.mkForce false;
      "acme-order-renew-home.madsmogensen.dk".enable = lib.mkForce false;
      "acme-order-renew-webdav.madsmogensen.dk".enable = lib.mkForce false;
      "acme-order-renew-spotify.madsmogensen.dk".enable = lib.mkForce false;
      "acme-order-renew-cache.madsmogensen.dk".enable = lib.mkForce false;
      "acme-renew-file.madsmogensen.dk".enable = lib.mkForce false;
      "acme-renew-home.madsmogensen.dk".enable = lib.mkForce false;
      "acme-renew-webdav.madsmogensen.dk".enable = lib.mkForce false;
      "acme-renew-spotify.madsmogensen.dk".enable = lib.mkForce false;
      "acme-renew-cache.madsmogensen.dk".enable = lib.mkForce false;
    };

    # The share doesn't exist on vms, but the webdav sandbox needs it
    # Same ownership as on the real server
    systemd.tmpfiles.rules = lib.optionals sysconfig.server [
      "d /mnt/share 0755 root root"
      "d /mnt/share/Mads 0755 mads root"
      "d \"/mnt/share/Delte Filer\" 0775 root users"

      # Radicale's data is on a disk that doesn't exist on vms
      "d /mnt/data/radicale 0750 radicale radicale"
      "d /mnt/data/radicale/collections 0750 radicale radicale"
      "f /mnt/data/radicale/users 0400 radicale radicale"
    ];

    systemd.services = lib.optionalAttrs sysconfig.server {
      "acme-order-renew-file.madsmogensen.dk".enable = lib.mkForce false;
      "acme-order-renew-home.madsmogensen.dk".enable = lib.mkForce false;
      "acme-order-renew-webdav.madsmogensen.dk".enable = lib.mkForce false;
      "acme-order-renew-spotify.madsmogensen.dk".enable = lib.mkForce false;
      "acme-order-renew-cache.madsmogensen.dk".enable = lib.mkForce false;
      # The decrypted password file doesn't exist on vms
      "webdav-server-rs".serviceConfig.BindReadOnlyPaths = lib.mkForce [ ];
      "ps3netsrv".serviceConfig.ExecStartPre = [
        "+${pkgs.coreutils}/bin/install -d -o root -g users ${(lib.escapeShellArg "/mnt/share/Delte Filer/Spil/ps3")}"
      ];
    };
  };
in
{
  options.ciVm.applyToCurrentSystem = lib.mkOption {
    type = lib.types.bool;
    default = false;
  };

  config = lib.mkMerge [
    {
      virtualisation.vmVariant = vmVariantConfig;
    }
    (lib.mkIf config.ciVm.applyToCurrentSystem (
      builtins.removeAttrs vmVariantConfig [ "virtualisation" ]
    ))
  ];
}
