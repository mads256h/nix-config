{
  config,
  lib,
  ...
}:
let
  htpasswdPath = "/run/webdav-htpasswd";
in
{
  age.secrets = {
    htpasswd-webdav = {
      file = ../../../../secrets/htpasswd.age;
      owner = "root";
      group = "webdav";
      mode = "440";
    };
  };

  services.webdav-server-rs = {
    enable = true;
    debug = true;
    settings = {
      server.listen = [
        "127.0.0.1:4918"
        "[::1]:4918"
      ];
      accounts = {
        auth-type = "htpasswd.default";
        acct-type = "unix";
      };

      htpasswd.default = {
        htpasswd = htpasswdPath;
      };
      location = [
        {
          route = [ "/*path" ];
          directory = "/mnt/share";
          handler = "filesystem";
          methods = [ "webdav-rw" ];
          autoindex = true;
          auth = "true";
          setuid = true;
        }
      ];
    };
  };

  # The server switches to the authenticated user for file access, so it needs
  # CAP_SETUID and CAP_SETGID. Limit what it can reach.
  systemd.services.webdav-server-rs = {
    restartTriggers = [ config.age.secrets.htpasswd-webdav.file ];
    unitConfig.RequiresMountsFor = [ "/mnt/share" ];

    serviceConfig = {
      ProtectSystem = lib.mkForce "strict";
      ProtectHome = true;
      ReadWritePaths = [ "/mnt/share" ];
      # The server can regain root, which owns most secrets, so hide them. Its
      # own password file is bound to a path that doesn't change when agenix
      # switches to a new generation.
      BindReadOnlyPaths = [ "${config.age.secrets.htpasswd-webdav.path}:${htpasswdPath}" ];
      InaccessiblePaths = [
        "-/boot"
        "-/etc/secrets"
        "-/etc/shadow"
        "-/etc/ssh"
        "-/run/agenix.d"
        "-/var/lib"
      ];

      LockPersonality = true;
      MemoryDenyWriteExecute = true;
      ProcSubset = "pid";
      ProtectHostname = true;
      ProtectProc = "invisible";
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      SystemCallArchitectures = "native";
      SystemCallErrorNumber = "EPERM";
      SystemCallFilter = [
        "@system-service"
        "quotactl" # Reports free space to clients
      ];
    };
  };

  services.nginx.virtualHosts."webdav.madsmogensen.dk".locations."/" = {
    basicAuthFile = config.age.secrets.htpasswd-nginx.path;
    proxyPass = "http://localhost:4918/";
    extraConfig = ''
      proxy_set_header  X-Script-Name /;
      proxy_pass_header Authorization;

      # Files can be large; don't cap or buffer uploads. The buffer is in /tmp,
      # which is a tmpfs.
      client_max_body_size 0;
      proxy_request_buffering off;
    '';
  };
}
