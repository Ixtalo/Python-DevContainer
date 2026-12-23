"""Host-side preparation, run by initializeCommand before the container starts."""

import subprocess
import sys
from pathlib import Path

HOME = Path.home()
# Dedicated low-privilege SSH key permitted for forwarded agent sessions inside the container
PUBLIC_KEY = HOME / ".ssh" / "id_ed25519_vscode_agent.pub"


def run(*args: str) -> subprocess.CompletedProcess[str]:
    """Run a host command silently and capture stdout/stderr for inspection."""
    return subprocess.run(args, capture_output=True, text=True)


def check_ssh_agent() -> None:
    """Abort if the agent holds any key other than the AI agent key.

    VS Code forwards the host SSH agent into the container; checking fingerprints
    before startup prevents container processes from using personal host keys.
    """
    loaded = run("ssh-add", "-l")
    # Exit code 1 means the agent is reachable with zero keys loaded (safe)
    if loaded.returncode == 1:
        return
    # Fail closed if the agent is unreachable so startup does not skip verification
    if loaded.returncode != 0:
        sys.exit("ERROR: SSH agent not reachable")
    allowed = set()
    if PUBLIC_KEY.is_file():
        # Extract SHA256 fingerprint (2nd whitespace-delimited field of ssh-keygen -lf)
        allowed.add(run("ssh-keygen", "-lf", str(PUBLIC_KEY)).stdout.split()[1])
    # If PUBLIC_KEY is missing, 'allowed' stays empty so any loaded key aborts (fail closed)
    if any(line.split()[1] not in allowed for line in loaded.stdout.splitlines()):
        sys.exit("ERROR: SSH agent holds keys other than the AI agent key")


def prepare_mount_sources() -> None:
    """Ensure single-file bind-mount sources exist before container creation.

    Podman/Docker auto-creates a directory when a bind-mount source is missing,
    which would break single-file mounts like CLAUDE.md and GEMINI.md.
    """
    for name in (".claude/CLAUDE.md", ".gemini/GEMINI.md"):
        path = HOME / name
        path.parent.mkdir(parents=True, exist_ok=True)
        if not path.exists():
            path.touch()


if __name__ == "__main__":
    check_ssh_agent()
    prepare_mount_sources()
