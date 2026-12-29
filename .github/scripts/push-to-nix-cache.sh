#!/usr/bin/env bash
# Upload the store paths in the given closures that were built in this job
# (marked "ultimate") to the home cache. Paths substituted from cache.nixos.org,
# nix-community, nixos-cuda, hyprland, etc. carry those caches' signatures and
# are not uploaded.
#
# This deliberately doesn't use `nix copy`: it insists on uploading the whole
# closure of every path, and ncps's /upload endpoint reports every path it
# doesn't store itself as missing (it doesn't consult its upstreams there), so
# `nix copy` would upload all of glibc, systemd, ... too. Instead each selected
# path is uploaded as its own NAR + narinfo. Clients resolve the references
# from whichever substituter has them.
#
# Usage: push-to-nix-cache.sh <installable>...
# Env:   NIX_CACHE_SIGNING_KEY  secret key in nix format (name:base64)
#        NIX_CACHE_URL          upload URL, defaults to
#                               https://cache.madsmogensen.dk/upload
#                               (ncps only accepts PUT under /upload)
#        NIX_CACHE_NETRC        netrc with the cache login, default /etc/nix/netrc
#        NIX_CACHE_DRY_RUN_DIR  if set, write the files into this directory as a
#                               file:// binary cache instead of uploading
#        NIX_CACHE_JOBS         parallel uploads, default 4
set -euo pipefail

if [ -z "${NIX_CACHE_SIGNING_KEY:-}" ]; then
  echo "NIX_CACHE_SIGNING_KEY is not set (e.g. Dependabot or fork PR); not pushing."
  exit 0
fi

export NIX_CACHE_URL="${NIX_CACHE_URL:-https://cache.madsmogensen.dk/upload}"
export NIX_CACHE_NETRC="${NIX_CACHE_NETRC:-/etc/nix/netrc}"
export NIX_CACHE_DRY_RUN_DIR="${NIX_CACHE_DRY_RUN_DIR:-}"
jobs="${NIX_CACHE_JOBS:-4}"

work="$(mktemp -d)"
export work
trap 'rm -rf "$work"' EXIT
printf '%s' "$NIX_CACHE_SIGNING_KEY" > "$work/key"

# Query and filter in plain command substitutions (not `mapfile < <(...)`),
# so that a failure aborts the script instead of looking like an empty result.
# The jq filter handles both the object (path -> info) and older array output.
closure_json="$(nix path-info --json --json-format 1 --recursive "$@")"
selected="$(jq -r '
  (if type == "array" then .[] else to_entries[] | .value + {path: .key} end)
  | select(.ultimate == true)
  | .path
  | if startswith("/") then . else "/nix/store/" + . end
' <<< "$closure_json")"

if [ -z "$selected" ]; then
  echo "Nothing was built locally; nothing to push."
  exit 0
fi
mapfile -t paths <<< "$selected"

echo "Uploading ${#paths[@]} locally built paths to ${NIX_CACHE_DRY_RUN_DIR:-$NIX_CACHE_URL}"
nix store sign --key-file "$work/key" "${paths[@]}"

# Store path info after signing, keyed by full store path, in a uniform shape.
nix path-info --json --json-format 1 "${paths[@]}" | jq '
  (if type == "array" then .[] else to_entries[] | .value + {path: .key} end)
  | .path |= (if startswith("/") then . else "/nix/store/" + . end)
' | jq -s 'map({key: .path, value: .}) | from_entries' > "$work/info.json"

if [ -n "$NIX_CACHE_DRY_RUN_DIR" ]; then
  mkdir -p "$NIX_CACHE_DRY_RUN_DIR/nar"
  printf 'StoreDir: /nix/store\nWantMassQuery: 1\nPriority: 50\n' > "$NIX_CACHE_DRY_RUN_DIR/nix-cache-info"
fi

put() { # <local file> <remote name> <content type>
  if [ -n "$NIX_CACHE_DRY_RUN_DIR" ]; then
    cp "$1" "$NIX_CACHE_DRY_RUN_DIR/$2"
  else
    curl --silent --show-error --fail --retry 3 --netrc-file "$NIX_CACHE_NETRC" \
      -X PUT -H "Content-Type: $3" --upload-file "$1" "$NIX_CACHE_URL/$2"
  fi
}

have() { # <remote name>
  if [ -n "$NIX_CACHE_DRY_RUN_DIR" ]; then
    [ -e "$NIX_CACHE_DRY_RUN_DIR/$1" ]
  else
    curl --silent --fail --head --netrc-file "$NIX_CACHE_NETRC" "$NIX_CACHE_URL/$1" > /dev/null
  fi
}

upload_one() { # <store path>
  local path="$1" base hash dir info nar_hash file_hash file_size
  base="$(basename "$path")"
  hash="${base%%-*}"

  if have "$hash.narinfo"; then
    echo "  = $base (already cached)"
    return 0
  fi

  dir="$(mktemp -d -p "$work")"
  info="$(jq -c --arg p "$path" '.[$p]' "$work/info.json")"

  nix store dump-path "$path" | zstd -q -T0 -o "$dir/nar.zst"
  file_hash="$(nix-hash --type sha256 --flat --base32 "$dir/nar.zst")"
  file_size="$(stat -c %s "$dir/nar.zst")"
  nar_hash="$(nix hash convert --hash-algo sha256 --to nix32 "$(jq -r .narHash <<< "$info")")"

  {
    echo "StorePath: $path"
    echo "URL: nar/$file_hash.nar.zst"
    echo "Compression: zstd"
    echo "FileHash: sha256:$file_hash"
    echo "FileSize: $file_size"
    echo "NarHash: sha256:$nar_hash"
    echo "NarSize: $(jq -r .narSize <<< "$info")"
    echo "References: $(jq -r '[.references[] | split("/") | last] | join(" ")' <<< "$info")"
    jq -r 'select(.deriver != null) | "Deriver: " + (.deriver | split("/") | last)' <<< "$info"
    jq -r '.signatures[]? | "Sig: " + .' <<< "$info"
    jq -r 'select(.ca != null and (.ca | type) == "string") | "CA: " + .ca' <<< "$info"
  } > "$dir/narinfo"

  # NAR first, so the narinfo never points at a missing file
  put "$dir/nar.zst" "nar/$file_hash.nar.zst" application/x-nix-nar
  put "$dir/narinfo" "$hash.narinfo" text/x-nix-narinfo
  rm -rf "$dir"
  echo "  + $base ($file_size bytes)"
}
export -f put have upload_one

# The bash -c child doesn't inherit set -e, so repeat it: a failed NAR upload
# (or dump-path) must stop that path before its narinfo is published, and make
# xargs (and this script) exit nonzero.
printf '%s\n' "${paths[@]}" | xargs -P "$jobs" -I{} bash -c 'set -euo pipefail; upload_one "$1"' _ {}
