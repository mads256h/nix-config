# Boots server-mads' kernel with lockdown through systemd-boot, so that the
# kernel installed by the bootloader is tested too. The normal VM boot test skips the
# bootloader.
{
  name = "server-mads-lockdown";

  node.specialArgs.sysconfig.laptop = false;

  nodes.machine =
    { config, pkgs, ... }:
    {
      imports = [
        ../configuration/baremetal/lockdown.nix
        ../systems/server-mads/configuration/kernel.nix
      ];

      virtualisation.useBootLoader = true;
      virtualisation.useEFIBoot = true;
      virtualisation.emptyDiskImages = [ 512 ];
      boot.loader.systemd-boot.enable = true;
      boot.loader.timeout = 0;

      boot.supportedFilesystems = [ "zfs" ];
      boot.zfs.forceImportRoot = false;
      networking.hostId = "deadbeef";
      boot.extraModulePackages = [ config.boot.kernelPackages.zenpower ];

      environment.systemPackages = [
        pkgs.binutils
        pkgs.jq
        pkgs.xz
      ];
    };

  testScript = ''
    machine.wait_for_unit("multi-user.target")

    with subtest("systemd-boot booted the rebuilt kernel"):
        machine.succeed("bootctl status | grep -F 'Product: systemd-boot'")
        kernel = machine.succeed(
            "jq -er '.\"org.nixos.bootspec.v1\".kernel' /run/booted-system/boot.json"
        ).strip()
        assert "linux-image-" in kernel, f"boot.json has the stock kernel: {kernel}"
        machine.succeed(f"test \"$(readlink -f /run/booted-system/kernel)\" = '{kernel}'")
        machine.succeed(f"find /boot/EFI/nixos -name '*.efi' -exec cmp -s {{}} {kernel} \\; -print | grep .")

    with subtest("Lockdown is active"):
        machine.succeed("grep -F '[integrity]' /sys/kernel/security/lockdown")

    with subtest("Out-of-tree modules load"):
        machine.succeed("modprobe zfs", "modprobe zenpower")
        machine.succeed("zpool create tank /dev/vdb", "touch /tank/file", "zpool status -x tank")

    with subtest("Only signed modules load"):
        machine.succeed("modprobe dummy", "rmmod dummy")
        machine.succeed("xz -dc $(modinfo -n dummy) > /tmp/dummy.ko", "strip --strip-debug /tmp/dummy.ko")
        machine.fail("insmod /tmp/dummy.ko")
        machine.succeed("dmesg | grep -F 'Lockdown: insmod: unsigned module loading is restricted'")
  '';
}
