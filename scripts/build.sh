#!/bin/bash
set -euo pipefail
pin=$(jq -er '.dependencies["@handrail/lease"] | split("#")[1] | select(test("^[0-9a-f]{40}$"))' package.json)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tar -xzf vendor/lease-sdk.git.tar.gz -C "$tmp"
test "$(git --git-dir="$tmp" rev-parse HEAD)" = "$pin"
git --git-dir="$tmp" fsck --strict
DOCKER_BUILDKIT=1 docker build --secret id=lease_cache,src=vendor/lease-sdk.git.tar.gz "$@" .
