# Boots a host's full configuration in a VM and checks that everything starts
{
  inputs,
  makeModules,
}:
hostname: host:
let
  inherit (host) sysconfig;
in
inputs.nixpkgs.legacyPackages.x86_64-linux.testers.runNixOSTest {
  name = "${hostname}-vm-boot";
  node.pkgsReadOnly = false;
  node.specialArgs = { inherit inputs sysconfig; };
  nodes.machine = {
    imports = makeModules hostname host;
    ciVm.applyToCurrentSystem = true;
  };
  testScript =
    { nodes, ... }:
    ''
      def my_log(message):
        machine.succeed(f"echo 'nix tests: {message}' | systemd-cat")

      machine.start()
      my_log("Waiting for multi-user.target")
      machine.wait_for_unit("multi-user.target")
      my_log("Waiting until all services are started")
      machine.wait_until_succeeds("test -z \"$(systemctl list-jobs --no-legend --plain)\"")

      my_log("Checking if all services are startedd correctly")
      failed_units = machine.succeed("systemctl list-units --failed --no-legend --plain | awk '{print $1}'").strip()
      assert failed_units == "", f"One or more systemd units failed to start: {failed_units}"

      my_log("Checking that no kernel modules were rejected")
      machine.fail("dmesg | grep -E 'unsigned module|Loading of .* is rejected'")
    ''
    + (
      if sysconfig.laptop then
        ''
          my_log("Checking that module signatures are enforced and hibernation is allowed")
          machine.succeed("grep -Fx Y /sys/module/module/parameters/sig_enforce")
          machine.fail("grep -F '[disabled]' /sys/power/disk")
        ''
      else
        ''
          my_log("Checking that lockdown is active")
          machine.succeed("grep -F '[integrity]' /sys/kernel/security/lockdown")
        ''
    )
    + inputs.nixpkgs.lib.optionalString sysconfig.server ''
      for site in ${builtins.toJSON (builtins.attrNames nodes.machine.security.acme.certs)}:
          my_log(f"Checking website {site}")
          machine.succeed(
              "curl -sf 'http://127.0.0.1:${toString nodes.machine.services.prometheus.exporters.blackbox.port}/probe"
              f"?module=website&target=https://127.0.0.1&hostname={site}' | grep -Fx 'probe_success 1'"
          )
    ''
    + inputs.nixpkgs.lib.optionalString sysconfig.graphical ''
      my_log("Checking to see if hyprland has started")
      machine.wait_until_succeeds("find /run/user/*/hypr -maxdepth 2 -name 'hyprland.log' 2>/dev/null | grep -q .")
      my_log("Checking to see if wayland directories / files is created")
      machine.wait_until_succeeds("ls /run/user/1000/wayland-* >/dev/null 2>&1")
      my_log("Checking to see if hyprland-session.target is reached")
      machine.wait_until_succeeds("su - mads -c 'XDG_RUNTIME_DIR=/run/user/1000 systemctl --user is-active hyprland-session.target'")
      my_log("Starting librewolf")
      machine.succeed("""
        su - mads -c '
          export XDG_RUNTIME_DIR=/run/user/1000
          export WAYLAND_DISPLAY="$(basename "$(ls /run/user/1000/wayland-* | head -n 1)")"
          librewolf about:blank >/dev/null 2>&1 &
        '
      """)
      my_log("Waiting for Librewolf window in Hyprland")
      machine.wait_until_succeeds("""
        su - mads -c '
          export XDG_RUNTIME_DIR=/run/user/1000
          export WAYLAND_DISPLAY="$(basename "$(ls /run/user/1000/wayland-* | head -n 1)")"
          export HYPRLAND_INSTANCE_SIGNATURE="$(basename "$(ls -d /run/user/1000/hypr/* | head -n 1)")"
          timeout 5s hyprctl clients 2>/dev/null | grep -qi librewolf
        '
      """)
      machine.sleep(5)
      my_log("Taking screenshot")
      machine.screenshot("librewolf-ci.png")
    '';
}
