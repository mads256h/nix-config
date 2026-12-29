{ config, pkgs, ... }:
let
  domain = "cache.madsmogensen.dk";
  port = 8501;
  publicKeys = builtins.fromJSON (builtins.readFile ../../../../secrets/nix-cache-public-keys.json);
in
{
  age.secrets = {
    # Two logins: "github-actions" (CI) and "systems" (my machines)
    nix-cache-htpasswd = {
      file = ../../../../secrets/nix-cache-htpasswd.age;
      owner = "root";
      group = "nginx";
      mode = "440";
    };
    # Read by systemd via LoadCredential, so root ownership is fine
    nix-cache-signing-key.file = ../../../../secrets/nix-cache-signing-key.age;
  };

  services.ncps = {
    enable = true;
    # ncps 0.10.1 installs a discarding OTel meter provider before the Prometheus
    # one, so all its cache metrics (ncps_nar_served_total, ncps_store_*, ...)
    # are missing from /metrics; only the generic HTTP metrics show up
    package = pkgs.ncps.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./ncps-prometheus-metrics.patch ];
    });
    server.addr = "127.0.0.1:${toString port}";

    # Exposes /metrics on the local port; scraped below
    prometheus.enable = true;

    # Don't send anonymous usage statistics to the ncps developers (on by default)
    analytics.reporting.enable = false;

    cache = {
      hostName = domain;
      secretKeyPath = config.age.secrets.nix-cache-signing-key.path;
      storage.local = "/mnt/data/ncps";

      # Least recently used paths are evicted nightly to stay below maxSize
      maxSize = "256G";
      lru.schedule = "0 4 * * *";

      # Only CI may push, and only paths signed with the CI key
      allowPutVerb = true;
      requireTrustedSignature = true;
      trustedUploadKeys = [ publicKeys.ci ];

      # ncps requires at least one upstream, but it is effectively unused:
      # clients list this cache with priority 50, after cache.nixos.org and the
      # cachix caches, so they only ask it for paths none of those have.
      # Proxying more caches here would just add failed lookups, and the
      # cached public paths would push CI-built paths out of the LRU.
      upstream = {
        urls = [ "https://cache.nixos.org" ];
        publicKeys = [ "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" ];
      };
    };
  };

  services.prometheus.scrapeConfigs = [
    {
      job_name = "ncps";
      static_configs = [ { targets = [ "127.0.0.1:${toString port}" ]; } ];
    }
  ];

  services.nginx.virtualHosts.${domain} = {
    enableACME = true;
    forceSSL = true;

    # Metrics are for the local Prometheus only, not for cache users
    locations."= /metrics".extraConfig = "deny all;";

    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString port}";
      basicAuthFile = config.age.secrets.nix-cache-htpasswd.path;
      extraConfig = ''
        # NARs can be large; don't cap or buffer uploads
        client_max_body_size 0;
        proxy_request_buffering off;
        proxy_read_timeout 600s;
        proxy_send_timeout 600s;
      '';
    };

    extraConfig = ''
      add_header Strict-Transport-Security "max-age=31536000; includeSubdomains; preload" always;
      add_header X-Content-Type-Options nosniff always;
    '';
  };
}
