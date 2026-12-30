# Logs in over SSH while server-mads' kernel is still in the initrd. Boots
# through systemd-boot, which is what adds the host key to the initrd.
{ hostPkgs, ... }:
let
  hostKey = hostPkgs.callPackage ./initrd-host-key.nix { };
  clientKeys = import "${hostPkgs.path}/nixos/tests/ssh-keys.nix" hostPkgs;
in
{
  name = "server-mads-initrd-ssh";

  node.specialArgs.sysconfig.laptop = false;

  nodes.server =
    { config, lib, ... }:
    {
      imports = [
        ../configuration/baremetal/lockdown.nix
        ../configuration/common/ssh.nix
        ../systems/server-mads/configuration/initrd-ssh.nix
        ../systems/server-mads/configuration/kernel.nix
      ];

      # Stay in the initrd until the test switches root
      testing.initrdBackdoor = true;

      virtualisation.useBootLoader = true;
      virtualisation.useEFIBoot = true;
      boot.loader.systemd-boot.enable = true;
      boot.loader.timeout = 0;

      # The VM has another network card and no DHCP server
      networking.useNetworkd = true;
      systemd.network.networks.enp3s0 = {
        matchConfig.Name = "eth1";
        address = [ "${config.networking.primaryIPAddress}/24" ];
      };

      boot.initrd.secrets."/etc/secrets/initrd/ssh_host_mldsa44-ed25519_key" =
        lib.mkForce "${hostKey}/key";

      users.users.mads = {
        isNormalUser = true;
        openssh.authorizedKeys.keys = [ clientKeys.snakeOilEd25519PublicKey ];
      };
    };

  nodes.client = { };

  testScript = ''
    start_all()
    client.wait_for_unit("multi-user.target")
    client.succeed(
        "install -m 600 ${clientKeys.snakeOilEd25519PrivateKey} /root/key",
        "echo \"server $(cat ${hostKey}/key.pub)\" > /root/known_hosts",
    )

    with subtest("Log in to the initrd"):
        client.wait_until_succeeds("nc -z server 22", timeout=120)
        client.succeed(
            "ssh -i /root/key -o BatchMode=yes -o StrictHostKeyChecking=yes"
            " -o UserKnownHostsFile=/root/known_hosts root@server test -e /etc/initrd-release"
        )

    with subtest("The normal sshd starts after the initrd"):
        server.switch_root()
        server.wait_for_unit("multi-user.target")
        server.wait_for_unit("sshd.service")
        server.fail("test -e /etc/initrd-release")
  '';
}
