# vim: ts=2 sw=2 et
{
  config,
  lib,
  pkgs,
  ...
}:

let
  port = 5232;
in
{
  services.radicale = {
    enable = true;
    settings = {
      server = {
        hosts = [ "127.0.0.1:${toString port}" ];
        ssl = false;
      };
      auth = {
        type = "htpasswd";
        htpasswd_filename = "/mnt/data/radicale/users";
        htpasswd_encryption = "bcrypt";
      };
      storage.filesystem_folder = "/mnt/data/radicale/collections";
      web.type = "none";
    };
  };

  services.nginx = {
    virtualHosts."home.madsmogensen.dk" = {
      locations."/radicale/" = {
        # Radicale uses the same login and checks it again, nginx forwards the
        # Authorization header
        basicAuthFile = config.age.secrets.htpasswd-nginx.path;
        proxyPass = "http://localhost:${toString port}/";
        extraConfig = ''
          proxy_set_header  X-Script-Name /radicale;
          proxy_pass_header Authorization;

          # Same as radicale's own limit. Radicale needs nginx to buffer uploads,
          # and the buffer is in /tmp, which is a tmpfs.
          client_max_body_size 100M;
        '';
      };
    };

    virtualHosts."server-mads.lan" = {
      locations."/radicale/" = {
        basicAuthFile = config.age.secrets.htpasswd-nginx.path;
        proxyPass = "http://localhost:${toString port}/";
        extraConfig = ''
          proxy_set_header  X-Script-Name /radicale;
          proxy_pass_header Authorization;

          # Same as radicale's own limit. Radicale needs nginx to buffer uploads,
          # and the buffer is in /tmp, which is a tmpfs.
          client_max_body_size 100M;
        '';
      };
    };
  };
}
