FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential ca-certificates cmake curl git jq python3 python3-pip \
      python3-venv ripgrep tini && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/agent-runtime
COPY versions.json .
RUN set -eu; test "$(dpkg --print-architecture)" = amd64; \
    npm install --global --no-fund --no-audit \
      "@openai/codex@$(jq -r .codex versions.json)" \
      "@anthropic-ai/claude-code@$(jq -r .claude versions.json)" \
      "@xai-official/grok@$(jq -r .grok versions.json)"; \
    npm cache clean --force; \
    curl --fail --silent --show-error --location --retry 3 \
      "https://github.com/google-antigravity/antigravity-cli/releases/download/$(jq -r .agy versions.json)/agy_cli_linux_x64.tar.gz" \
      -o /tmp/agy.tar.gz; \
    echo "$(jq -r .agy_linux_x64_sha256 versions.json)  /tmp/agy.tar.gz" | sha256sum -c -; \
    tar -xOzf /tmp/agy.tar.gz antigravity > /usr/local/bin/agy; \
    chmod 755 /usr/local/bin/agy; rm /tmp/agy.tar.gz

# TODO install the public HTTPS Git dependency with a full SHA and lockfile
# once c0x65o/handrail-lease-sdk provides its package and doctor command.
ARG HANDRAIL_LEASE_SDK_COMMIT
RUN test -z "$HANDRAIL_LEASE_SDK_COMMIT" || { echo 'Lease SDK installation pending' >&2; exit 1; }
COPY scripts/smoke.sh /opt/agent-runtime/smoke.sh
RUN useradd --create-home --no-log-init --skel /var/empty --shell /bin/bash agent \
    && install -d -o agent -g agent /work
ENV HOME=/home/agent DISABLE_AUTOUPDATER=1
USER agent
WORKDIR /work
ENTRYPOINT ["/usr/bin/tini","--"]
CMD ["/bin/bash"]
