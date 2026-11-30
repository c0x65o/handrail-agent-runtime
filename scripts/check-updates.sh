#!/bin/bash
# Run in a clean main checkout. Only replace the manifest after offline smoke.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
test "$(git branch --show-current)" = main
test -z "$(git status --porcelain)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git archive HEAD | tar -x -C "$tmp"
release=$(curl -fsSL https://api.github.com/repos/google-antigravity/antigravity-cli/releases/latest)
digest=$(jq -er '.assets[] | select(.name=="agy_cli_linux_x64.tar.gz") | .digest | select(test("^sha256:[0-9a-f]{64}$"))' <<<"$release")
jq --arg codex "$(npm view @openai/codex dist-tags.latest)" \
   --arg claude "$(npm view @anthropic-ai/claude-code dist-tags.latest)" \
   --arg grok "$(npm view @xai-official/grok dist-tags.latest)" \
   --arg agy "$(jq -er .tag_name <<<"$release")" --arg sum "${digest#sha256:}" \
   '.codex=$codex | .claude=$claude | .grok=$grok | .agy=$agy | .agy_linux_x64_sha256=$sum' \
   versions.json > "$tmp/versions.json"
jq -e '[.codex,.claude,.grok,.agy] | all(test("^[0-9]+\\.[0-9]+\\.[0-9]+$"))' "$tmp/versions.json" >/dev/null
(cd "$tmp" && scripts/build.sh --pull --iidfile "$tmp/image-id")
docker run --rm --network none "$(cat "$tmp/image-id")" /opt/agent-runtime/smoke.sh
test "$(git branch --show-current)" = main
test -z "$(git status --porcelain)"
cp "$tmp/versions.json" versions.json
