{ config, ... }:
let
  publicKeys = builtins.fromJSON (builtins.readFile ../../secrets/nix-cache-public-keys.json);
in
{
  # Login "systems" for cache.madsmogensen.dk, read by the nix daemon (root)
  age.secrets.nix-cache-netrc.file = ../../secrets/nix-cache-netrc.age;

  nix.settings = {
    netrc-file = config.age.secrets.nix-cache-netrc.path;

    # Build locally if a substituter fails mid-download (e.g. the home server
    # is unreachable) instead of erroring out.
    fallback = true;

    # Priority 50 = asked after cache.nixos.org (40) and the cachix caches (41),
    # so the home server only serves what isn't available publicly.
    extra-substituters = [ "https://cache.madsmogensen.dk?priority=50" ];
    extra-trusted-public-keys = [
      publicKeys.ci
      publicKeys.server
    ];
  };
}
