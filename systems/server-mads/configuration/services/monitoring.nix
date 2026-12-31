{
  config,
  lib,
  ...
}:

let
  # Enabled and scraped automatically
  exporters = {
    node = {
      port = 9002;
      enabledCollectors = [ "systemd" ];
    };
    nginx.port = 9003;
    smartctl.port = 9004;
    fail2ban.port = 9005;
    zfs.port = 9006;
  };
in
{
  services.grafana = {
    enable = true;
    settings = {
      server = {
        http_port = 8082;
        http_addr = "127.0.0.1";
        domain = "home.madsmogensen.dk";
        root_url = "https://home.madsmogensen.dk/grafana/";
        serve_from_sub_path = true;
      };
      plugins.disable_plugins = "cloudwatch,grafana_cloudwatch_datasource,grafana-cloudwatch-datasource,elasticsearch,grafana_elasticsearch_datasource,grafana-elasticsearch-datasource,postgres,grafana_postgresql_datasource,grafana-postgresql-datasource,grafana-pyroscope-datasource,jaeger,grafana-jaeger-datasource,mssql,grafana-mssql-datasource,mysql,grafana-mysql-datasource,opentsdb,grafana-opentsdb-datasource,cloudmonitoring,stackdriver,grafana_cloudmonitoring_datasource,tempo,grafana-tempo-datasource,zipkin,grafana-zipkin-datasource";
      security.secret_key = "SW2YcwTIb9zpOOhoPsMm"; # TODO: Replace this default key from nixos
    };
  };

  services.nginx.virtualHosts.${config.services.grafana.settings.server.domain} = {
    locations."/grafana/" = {
      basicAuthFile = config.age.secrets.htpasswd-nginx.path;
      proxyPass = "http://127.0.0.1:${toString config.services.grafana.settings.server.http_port}";
      proxyWebsockets = true;
      recommendedProxySettings = true;

      # Don't pass Authorization
      extraConfig = ''
        proxy_set_header Authorization "";
      '';
    };
  };

  services.prometheus = {
    listenAddress = "127.0.0.1";
    enable = true;
    port = 9001;

    exporters = lib.mapAttrs (_: exporter: exporter // { enable = true; }) exporters;

    scrapeConfigs = [
      {
        job_name = "server";
        static_configs = [
          {
            targets = lib.mapAttrsToList (_: exporter: "127.0.0.1:${toString exporter.port}") exporters;
          }
        ];
      }
    ];
  };

  services.nginx.statusPage = true;
}
