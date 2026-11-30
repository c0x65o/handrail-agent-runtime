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

COPY package.json package-lock.json ./
# Use the builder's credential-free Git object cache when supplied.
RUN --mount=type=secret,id=lease_bundle \
    set -eu; \
    if [ -s /run/secrets/lease_bundle ]; then \
      git clone --bare /run/secrets/lease_bundle /tmp/lease.git; \
      git --git-dir=/tmp/lease.git symbolic-ref HEAD refs/heads/build-pin; \
      export GIT_CONFIG_COUNT=1 \
        GIT_CONFIG_KEY_0=url.file:///tmp/lease.git.insteadOf \
        GIT_CONFIG_VALUE_0=https://git@github.com/c0x65o/handrail-lease-sdk.git; \
    fi; \
    npm ci --no-audit --no-fund; \
    ln -s /opt/agent-runtime/node_modules/.bin/handrail-lease /usr/local/bin/handrail-lease; \
    npm cache clean --force; \
    if [ -d /tmp/lease.git ]; then find /tmp/lease.git -depth -delete; fi
COPY scripts/smoke.sh /opt/agent-runtime/smoke.sh
RUN useradd --create-home --no-log-init --skel /var/empty --shell /bin/bash agent \
    && install -d -o agent -g agent /work
ENV HOME=/home/agent DISABLE_AUTOUPDATER=1
USER agent
WORKDIR /work
ENTRYPOINT ["/usr/bin/tini","--"]
LABEL org.opencontainers.image.source="https://github.com/c0x65o/handrail-agent-runtime"
CMD ["/bin/bash"]
