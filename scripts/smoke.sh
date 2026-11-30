#!/bin/bash
set -euo pipefail
pins=/opt/agent-runtime/versions.json
test "$(id -un)" = agent
test "$PWD" = /work && test -w .
test -z "$(ls -A "$HOME")"
for cli in codex claude grok agy; do
  version=$(jq -er --arg cli "$cli" '.[$cli]' "$pins")
  output=$("$cli" --version)
  case "$cli" in
    codex) test "$output" = "codex-cli $version" ;;
    claude) test "$output" = "$version (Claude Code)" ;;
    grok) [[ "$output" == "grok $version ("*")" ]] ;;
    agy) test "$output" = "$version" ;;
  esac
  echo "PASS $output"
done
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '#include <stdio.h>\nint main(void) { puts("hello"); }\n' > "$tmp/hello.c"
gcc "$tmp/hello.c" -o "$tmp/hello"
test "$("$tmp/hello")" = hello
python3 -m venv "$tmp/venv"
"$tmp/venv/bin/python" -c 'print("PASS Python venv")'
node -e 'if (process.versions.node.split(".")[0] !== "22") process.exit(1)'
git init -q "$tmp/repo"
git -C "$tmp/repo" status --porcelain
echo 'PASS gcc, Node 22 and Git'
command -v handrail-lease >/dev/null || { echo 'FAIL handrail-lease unavailable' >&2; exit 1; }
handrail-lease doctor
