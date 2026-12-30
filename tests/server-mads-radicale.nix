# Logs in to server-mads' radicale through nginx. The real password files can't
# be decrypted in a VM, so they are replaced with test logins.
{ hostPkgs, ... }:
let
  # "mads" is in both files, "nginxonly" is only known to nginx
  htpasswd =
    name: users:
    hostPkgs.runCommand name { nativeBuildInputs = [ hostPkgs.apacheHttpd ]; } (
      hostPkgs.lib.concatMapStrings (user: "htpasswd -nbB ${user} password >> $out\n") users
    );

  event = hostPkgs.writeText "event.ics" ''
    BEGIN:VCALENDAR
    VERSION:2.0
    PRODID:-//test//test//EN
    BEGIN:VEVENT
    UID:event
    DTSTAMP:20260101T000000Z
    DTSTART:20260101T000000Z
    SUMMARY:test
    END:VEVENT
    END:VCALENDAR
  '';
in
{
  name = "server-mads-radicale";

  nodes.machine =
    { lib, ... }:
    {
      imports = [ ../systems/server-mads/configuration/services/radicale.nix ];

      # Stand-in for agenix
      options.age.secrets = lib.mkOption { type = lib.types.attrsOf lib.types.anything; };

      config = {
        age.secrets.htpasswd-nginx.path = "${htpasswd "htpasswd-nginx" [
          "mads"
          "nginxonly"
        ]}";

        services.nginx = {
          enable = true;
          recommendedProxySettings = true;
        };

        systemd.tmpfiles.rules = [
          "d /mnt/data/radicale 0750 radicale radicale"
          "d /mnt/data/radicale/collections 0750 radicale radicale"
          "L /mnt/data/radicale/users - - - - ${htpasswd "htpasswd-radicale" [ "mads" ]}"
        ];
      };
    };

  testScript = ''
    machine.wait_for_unit("radicale.service")
    machine.wait_for_unit("nginx.service")
    machine.wait_for_open_port(5232)
    machine.wait_for_open_port(80)


    def request(host, login=None, method="PROPFIND", path="mads/"):
        """Returns the status code and whether nginx was the one asking for a login"""
        auth = f"-u {login}" if login else ""
        code = machine.succeed(
            f"curl -sS -o /dev/null -D /tmp/headers -w '%{{http_code}}' -X {method} {auth}"
            f" -H 'Depth: 0' -H 'Host: {host}' http://127.0.0.1/radicale/{path}"
        ).strip()
        status, _ = machine.execute("grep -iF 'Basic realm=\"secured\"' /tmp/headers")
        return code, status == 0


    def check(expected, *args, **kwargs):
        actual = request(*args, **kwargs)
        assert actual == expected, f"{args} {kwargs}: expected {expected}, got {actual}"


    for host in ["home.madsmogensen.dk", "server-mads.lan"]:
        with subtest(f"nginx rejects missing and wrong logins on {host}"):
            check(("401", True), host)
            check(("401", True), host, "mads:wrong")

        with subtest(f"The login is passed on to radicale on {host}"):
            check(("207", False), host, "mads:password")
            check(("201", False), host, "mads:password", method="MKCALENDAR", path=f"mads/{host}/")
            machine.succeed(f"test -d /mnt/data/radicale/collections/collection-root/mads/{host}")

        with subtest(f"nginx allows large uploads on {host}"):
            machine.succeed(
                "head -c 20M /dev/zero > /tmp/large",
                f"curl -sS -o /dev/null -T /tmp/large -u mads:password -H 'Host: {host}'"
                " http://127.0.0.1/radicale/mads/large.ics",
            )
            machine.fail("journalctl -u nginx | grep -F 'client intended to send too large body'")

        with subtest(f"Uploads without a known size work on {host}"):
            # Radicale needs the size, which nginx only adds if it buffers the upload
            machine.succeed(
                f"curl -sS --fail -T - -u mads:password -H 'Host: {host}' -H 'Content-Type: text/calendar'"
                f" http://127.0.0.1/radicale/mads/{host}/event.ics < ${event}"
            )
            machine.succeed(
                f"grep -F SUMMARY:test /mnt/data/radicale/collections/collection-root/mads/{host}/event.ics"
            )

        with subtest(f"Radicale checks the login itself on {host}"):
            check(("401", False), host, "nginxonly:password")
  '';
}
