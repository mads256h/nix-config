{
  ...
}:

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

    virtualHosts."home.madsmogensen.dk" = {
      enableACME = true;
      forceSSL = true;
    };

    virtualHosts."file.madsmogensen.dk" = {
      enableACME = true;
      forceSSL = true;
      root = "/mnt/data/file.madsmogensen.dk/www";
    };

    virtualHosts."spotify.madsmogensen.dk" = {
      enableACME = true;
      forceSSL = true;
    };

    virtualHosts."webdav.madsmogensen.dk" = {
      enableACME = true;
      forceSSL = true;
    };

    virtualHosts."server-mads.lan" = {
      locations."/torrents/" = {
        root = "/mnt";

        extraConfig = ''
          autoindex on;
        '';
      };
      # Only allow local connections to this virtual host
      extraConfig = ''
        allow 10.0.1.0/24;
        allow fdea:ab9e:9c44::/64;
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
