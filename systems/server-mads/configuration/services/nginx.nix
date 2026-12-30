{
  ...
}:
let
  publicVirtualHost = {
    enableACME = true;
    forceSSL = true;

    extraConfig = ''
      # Always provide HSTS
      add_header Strict-Transport-Security "max-age=31536000; includeSubdomains; preload" always;

      # Minimize information leaked to other domains
      add_header 'Referrer-Policy' 'origin-when-cross-origin' always;

      # Disable embedding as a frame
      add_header X-Frame-Options DENY always;

      # Prevent injection of code in other mime types (XSS Attacks)
      add_header X-Content-Type-Options nosniff always;
    '';
  };
in
{
  age.secrets = {
    htpasswd-nginx = {
      file = ../../../../secrets/htpasswd.age;
      owner = "root";
      group = "nginx";
      mode = "440";
    };
  };

  services.nginx = {
    enable = true;

    # recommended settings
    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;

    # Allow your_spotify to import json files
    clientMaxBodySize = "500M";

    appendHttpConfig = ''
      charset UTF-8;
    '';

    virtualHosts."_" = {
      default = true;

      addSSL = true;
      sslCertificate = "/var/lib/acme/home.madsmogensen.dk/fullchain.pem";
      sslCertificateKey = "/var/lib/acme/home.madsmogensen.dk/key.pem";
      sslTrustedCertificate = "/var/lib/acme/home.madsmogensen.dk/chain.pem";

      # Lets fail2ban rule catch this
      extraConfig = "deny all;";
    };

    virtualHosts."home.madsmogensen.dk" = publicVirtualHost;

    virtualHosts."file.madsmogensen.dk" = publicVirtualHost // {
      root = "/mnt/data/file.madsmogensen.dk/www";
    };

    virtualHosts."spotify.madsmogensen.dk" = publicVirtualHost;

    virtualHosts."webdav.madsmogensen.dk" = publicVirtualHost;

    virtualHosts."server-mads.lan" = {
      locations."/torrents/" = {
        root = "/mnt";

        extraConfig = ''
          autoindex on;

          # Torrents can contain html files. Stop them from running scripts,
          # which could access the other services on this host.
          add_header Content-Security-Policy "sandbox allow-downloads" always;
          add_header X-Content-Type-Options nosniff always;
        '';
      };
      # Only allow connections from the LAN and WireGuard to this virtual host
      extraConfig = ''
        allow 10.0.1.0/24;
        allow fdea:ab9e:9c44::/64;
        allow 10.1.1.0/24;
        deny all;
      '';
    };

    virtualHosts."localhost" = {
      extraConfig = ''
        allow 127.0.0.1;
        allow ::1;
        deny all;
      '';
    };
  };

  security.acme = {
    acceptTerms = true;
    defaults.email = "mail@madsmogensen.dk";
    # 6 days validity
    # See https://letsencrypt.org/docs/profiles/
    defaults.profile = "shortlived";

    # Default to higher security key
    defaults.keyType = "EC384";
  };

  networking.firewall.allowedTCPPorts = [
    80
    443
  ];
}
