#!/usr/bin/env bash
# Sign and upload the store paths in the given closures that no public cache
# provides:
#   - paths built in this job (marked "ultimate"), and
#   - paths substituted only from mads256h.cachix.org, which this cache replaces.
# Paths substituted from cache.nixos.org, nix-community, nixos-cuda, hyprland,
# etc. carry those caches' signatures and are skipped.
#
# Usage: push-to-nix-cache.sh <installable>...
# Env:   NIX_CACHE_SIGNING_KEY  secret key in nix format (name:base64)
#        NIX_CACHE_URL          defaults to https://cache.madsmogensen.dk
set -euo pipefail

if [ -z "${NIX_CACHE_SIGNING_KEY:-}" ]; then
  echo "NIX_CACHE_SIGNING_KEY is not set (e.g. Dependabot or fork PR); not pushing."
  exit 0
fi

cache_url="${NIX_CACHE_URL:-https://cache.madsmogensen.dk}"

key_file="$(mktemp)"
trap 'rm -f "$key_file"' EXIT
printf '%s' "$NIX_CACHE_SIGNING_KEY" > "$key_file"

# Handles both the object (path -> info) and the older array output of --json.
mapfile -t paths < <(
  nix path-info --json --recursive "$@" | jq -r '
    (if type == "array" then .[] else to_entries[] | .value + {path: .key} end)
    | select(
        .ultimate == true
        or ((.signatures // []) as $sigs
            | ($sigs | length) > 0
              and ($sigs | all(startswith("mads256h.cachix.org-1:"))))
      )
    | .path
    | if startswith("/") then . else "/nix/store/" + . end
    | select(endswith("-source") | not)
  '
)

if [ "${#paths[@]}" -eq 0 ]; then
  echo "Nothing was built locally; nothing to push."
  exit 0
fi

echo "Pushing ${#paths[@]} locally built paths to $cache_url"
printf '  %s\n' "${paths[@]}"

nix store sign --key-file "$key_file" "${paths[@]}"
nix copy --to "${cache_url}?compression=zstd" "${paths[@]}"
