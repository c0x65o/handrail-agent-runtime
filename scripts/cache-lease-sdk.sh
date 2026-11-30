#!/bin/bash
# Refresh the private build input from the registered SDK checkout.
set -euo pipefail
repo=${1:?Pass the lease SDK checkout}
pin=$(jq -er '.dependencies["@handrail/lease"] | split("#")[1] | select(test("^[0-9a-f]{40}$"))' package.json)
git -C "$repo" cat-file -e "$pin^{commit}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/sdk/objects/pack" "$tmp/sdk/refs/heads"
printf 'ref: refs/heads/build-pin\n' > "$tmp/sdk/HEAD"
printf '%s\n' "$pin" | tee "$tmp/sdk/shallow" > "$tmp/sdk/refs/heads/build-pin"
{ printf '%s\n' "$pin"; git -C "$repo" rev-parse "$pin^{tree}"; git -C "$repo" ls-tree -rt "$pin" --format='%(objectname)'; } |
  sort -u | git -C "$repo" pack-objects "$tmp/sdk/objects/pack/pack" >/dev/null
git --git-dir="$tmp/sdk" fsck --strict
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -C "$tmp/sdk" -czf "$tmp/sdk.tar.gz" .
install -m 644 "$tmp/sdk.tar.gz" vendor/lease-sdk.git.tar.gz
