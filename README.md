# Handrail agent runtime

Shared Linux amd64 worker base for Handrail projects. Debian Bookworm slim includes Node 22, Python 3 with pip and venv, git, build-essential (gcc, g++ and make), CMake, ripgrep, jq, curl, CA certificates and tini. Codex, Claude Code, Grok Build and Antigravity (`agy`) are on PATH. See [versions.json](versions.json) for the dev harness pins and Antigravity archive checksum.

The image includes the Node lease SDK and its `handrail-lease` wrapper. The Git dependency in `package.json` and `package-lock.json` pins the SDK commit. npm compiles the SDK during installation.

## Use in a project

After first publication, a child Dockerfile can inherit the CLIs and add project tools:

```dockerfile
FROM ghcr.io/c0x65o/handrail-agent-runtime:stable
USER root
RUN apt-get update && apt-get install -y --no-install-recommends unzip \
    && rm -rf /var/lib/apt/lists/*
USER agent
COPY --chown=agent:agent . /work
```

The entrypoint is tini. Commands run as the unprivileged agent user in /work with a fresh home. Supply per-session credentials and configuration through the lease wrapper at runtime. The build context allowlist excludes developer homes, login files and repository metadata.

For reproducible deployments, replace `stable` with a published UTC date and 12-character commit tag (`YYYY-MM-DD-<shortsha>`), or use `FROM ghcr.io/c0x65o/handrail-agent-runtime@sha256:<published-digest>`. Previous dated tags stay available when stable advances.

## Rebuild and verification

```bash
scripts/build.sh --pull -t ghcr.io/c0x65o/handrail-agent-runtime:dev
docker run --rm --network none ghcr.io/c0x65o/handrail-agent-runtime:dev /opt/agent-runtime/smoke.sh
```

The scheduled build reads a credential-free snapshot of the pinned SDK commit from this private repository. When the SDK pin changes, run `scripts/cache-lease-sdk.sh /path/to/handrail-lease-sdk` on the Handrail build host. The build checks the commit and Git object integrity, mounts the snapshot only for npm installation, and uses the workflow token for GHCR publication.

The smoke script checks the default user, writable workdir and empty home, each exact CLI version, a compiled C program, Python venv, Node 22, Git, and handrail-lease doctor. A missing SDK fails the gate.

The Agent runtime image GitHub Actions workflow runs Mondays at 05:23 UTC or on manual dispatch from main. It builds on an amd64 runner, runs offline smoke and publishes the dated tag before advancing stable. Re-running on the same UTC day and commit rechecks the existing dated image. The workflow uses the repository’s automatic GitHub Actions token with `packages: write` to publish to GHCR. Before moving `stable` to a different image, it saves the current image as `stable-prev`. The first publication creates `stable` alone alongside the dated tag. Worker pods can use their existing Handrail GHCR pull secrets. This builds a base image without deploying a project service.

Weekly runs retain the checked-in CLI versions. To evaluate newer upstream versions, run `scripts/check-updates.sh` on a clean main checkout with Docker, npm, jq, curl and git. It builds a temporary candidate and updates the local manifest only after smoke passes. Review the diff for host compatibility before committing it.
