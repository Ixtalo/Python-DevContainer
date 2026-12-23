# Python DevContainer

Project-agnostic Python VS Code DevContainer designed as a Git submodule for rootless Podman and isolated AI coding agents (e.g., Claude Code, Antigravity/Gemini).

## Prerequisites (Host)

- VS Code setting: `"dev.containers.dockerPath": "podman"`
- Host SSH agent must hold **no keys** or only `~/.ssh/id_ed25519_vscode_agent.pub` (otherwise startup aborts).

## Architecture

```mermaid
flowchart LR
    subgraph Host["Host (Linux / Rootless Podman)"]
        INIT["initialize.py<br/>1. SSH key guard<br/>2. Touch mount files"]
        WS["Workspace Repo"]
        DC[".devcontainer/"]
        PROMPTS["~/.claude/CLAUDE.md<br/>~/.gemini/GEMINI.md"]
        HOSTNET["Host Network<br/>(e.g. Ollama :11434)"]
    end

    subgraph Container["DevContainer (vscode uid 1000, /opt/venv)"]
        RUNTIME["Python 3.13 + Poetry 2 + Node LTS<br/>no-new-privileges | unmask=/proc/* | shm=1g"]
        POST["post-create.sh<br/>poetry install + pre-commit"]
        CWS["/workspaces/&lt;repo&gt;"]
        CDC["/workspaces/&lt;repo&gt;/.devcontainer"]
        CPROMPTS["CLAUDE.md / GEMINI.md"]
    end

    subgraph Volumes["Podman Named Volumes"]
        VSHARED["Shared across projects:<br/>pip, pypoetry, npm, hf-hub, torch,<br/>antigravity-config, antigravity-xdg"]
        VPROJ["Per-project (devcontainerId):<br/>claude-container, ms-playwright, pre-commit"]
    end

    INIT -. "pre-start" .-> Container
    WS -- "bind (rw)" --> CWS
    DC -- "bind (ro)" --> CDC
    PROMPTS -- "bind (ro)" --> CPROMPTS
    HOSTNET <-- "--network=host" --> RUNTIME
    VSHARED <--> Container
    VPROJ <--> Container
    RUNTIME --> POST
```

## Lifecycle & Files

| File | Role |
|---|---|
| `initialize.py` | Runs on host before container start; verifies SSH agent keys and creates missing single-file bind-mount sources. |
| `Dockerfile` | Builds Python 3.13 image with `/opt/venv`, Poetry 2, system tools (`ffmpeg`, `bubblewrap`, Chromium libs), and owned mount points. |
| `devcontainer.json` | Defines rootless Podman args, read-only guards, named volumes, Node feature, and VS Code defaults. |
| `devcontainer-lock.json` | Pins exact devcontainer feature digest (`node:1`) for reproducible builds. |
| `post-create.sh` | Installs Poetry dependencies (root package best-effort) and registers `pre-commit` hooks. |

## Key Design Decisions

- **Host protection**: `.devcontainer/` and host prompt files (`CLAUDE.md`, `GEMINI.md`) are mounted read-only; caches live in named volumes instead of host bind mounts.
- **Isolated venv**: Container uses `/opt/venv` so host `./.venv` stays untouched and excluded from VS Code watchers/search.
- **Rootless UID mapping**: `--userns=keep-id:uid=1000,gid=1000` with `updateRemoteUserUID: false` preserves file ownership without `sudo` (`no-new-privileges`).
- **Agent sandbox**: `--security-opt=unmask=/proc/*` + `bubblewrap`/`socat` enables Claude Code's Bash sandbox while keeping `/sys` masked.
