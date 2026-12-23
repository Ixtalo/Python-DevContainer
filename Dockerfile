# Development image (CPU only).
# Python 3.13 on Debian Trixie; includes the non-root user 'vscode' (uid 1000).
FROM mcr.microsoft.com/devcontainers/python:3.13-trixie

# Prefer IPv4 over IPv6 for all name resolution (git, curl, apt, pip, npm, ...).
# Avoids slow/failed connections on networks with broken IPv6 (e.g. --network=host
# sharing the host's stack). Keeps IPv6 usable, just deprioritized.
RUN echo "precedence ::ffff:0:0/96  100" >> /etc/gai.conf

RUN apt-get update \
    # ffmpeg: audio/video processing
    # bubblewrap + socat: Claude Code Bash sandbox
    # libatk*, libcups2, libxcomposite1, libxdamage1: headless Chrome deps (e.g. Kaleido/Playwright export)
    # bc: CLI math helper for shell scripts
    # --no-install-recommends + apt list cleanup keep the image layer small
    && apt-get install -y --no-install-recommends ffmpeg bubblewrap socat \
        libatk1.0-0 libatk-bridge2.0-0 libcups2 libxcomposite1 libxdamage1 \
        bc \
    && rm -rf /var/lib/apt/lists/*

# Poetry >= 2 (pyproject uses the [project] table). Installed into the system Python,
# before VIRTUAL_ENV is set below, so that 'poetry install' can never uninstall poetry itself.
RUN pip install --no-cache-dir "poetry>=2,<3"

# Fixed virtualenv outside the workspace: the workspace is a bind mount and its ./.venv
# belongs to the host (native development without a container). A pre-created venv also
# avoids Poetry's hashed cache path, so PATH can be set statically here.
# Owned by uid/gid 1000 so the non-root 'vscode' user can install packages without sudo.
RUN python3 -m venv /opt/venv \
    && chown -R 1000:1000 /opt/venv

# Set as ENV (not remoteEnv) so every process sees it: terminals, tasks, lifecycle scripts
# and the Python extension. With VIRTUAL_ENV set and virtualenvs.create disabled, Poetry
# installs into /opt/venv instead of creating one of its own.
ENV VIRTUAL_ENV=/opt/venv \
    PATH=/opt/venv/bin:$PATH \
    POETRY_VIRTUALENVS_CREATE=false

# Pre-create volume mount points owned by vscode: Podman initializes empty named volumes
# with the target directory's owner, otherwise they default to root:root and are unwritable.
RUN cd /home/vscode && install -d -o vscode -g vscode \
    .cache .cache/pip .cache/pypoetry .cache/huggingface .cache/huggingface/hub \
    .cache/torch .cache/pre-commit .cache/ms-playwright \
    .npm .claude-container .gemini .config .config/antigravity

# Run as non-root user matching --userns=keep-id:uid=1000,gid=1000 in devcontainer.json
USER vscode
