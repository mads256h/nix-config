{ lib, ... }:
{
  services.fail2ban = {
    enable = true;
    ignoreIP = [
      # LAN
      "10.0.1.0/24"
      "fdea:ab9e:9c44::/64"
      # WireGuard
      "10.1.1.0/24"
    ];
    bantime = "1h";
    bantime-increment.enable = true;
    jails = {
      # By default (rotated=off) fail2ban opens system.journal as a fixed file
      # rather than the journal directory. When journald rotates it, fail2ban
      # keeps reading the archived file, which never gets new entries, and
      # every jail silently stops matching until fail2ban is restarted.
      # rotated=on opens the whole journal directory, which follows rotation.
      DEFAULT.settings.backend = lib.mkForce "systemd[rotated=on]";

      sshd.settings = {
        enabled = true;
        mode = "aggressive";
      };
      nginx-bad-request.settings.enabled = true;
      nginx-botsearch.settings.enabled = true;
      nginx-forbidden.settings.enabled = true;
      nginx-http-auth.settings.enabled = true;
      nginx-nosuchfile = {
        filter = {
          INCLUDES.before = "nginx-error-common.conf";
          Definition = {
            failregex = "^%(__prefix_line)s(?:open\\(\\) \".*\" failed|\".*\" is not found) \\(2: No such file or directory\\), client: <HOST>";
            ignoreregex = "";
            datepattern = "{^LN-BEG}";
            journalmatch = "_SYSTEMD_UNIT=nginx.service + _COMM=nginx";
          };
        };
        settings = {
          enabled = true;
        };
      };
    };
  };

  # With rotated=on every jail keeps a descriptor open on each journal file
  # (~160 files here, times 6 jails), well past the default soft limit of 1024
  systemd.services.fail2ban.serviceConfig.LimitNOFILE = 16384;
}
