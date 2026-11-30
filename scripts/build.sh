#!/bin/bash
# Run from the build context. Git authenticates on the host, outside Docker.
set -euo pipefail
sdk=https://github.com/c0x65o/handrail-lease-sdk.git
pin=$(jq -er '.dependencies["@handrail/lease"] | split("#")[1] | select(test("^[0-9a-f]{40}$"))' package.json)
tmp=$(mktemp -d)
trap 'find "$tmp" -depth -delete' EXIT
if [[ -n ${LEASE_SDK_CHECKOUT:-} ]]; then
  # CI already checked out the pinned repository with read-only access.
  test "$(git -C "$LEASE_SDK_CHECKOUT" rev-parse HEAD)" = "$pin"
  sdk=$LEASE_SDK_CHECKOUT
fi
git clone --bare --quiet "$sdk" "$tmp/git"
git -C "$tmp/git" branch build-pin "$pin"
git -C "$tmp/git" bundle create "$tmp/sdk.bundle" refs/heads/build-pin
DOCKER_BUILDKIT=1 docker build --secret "id=lease_bundle,src=$tmp/sdk.bundle" "$@" .
