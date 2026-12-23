#!/usr/bin/env bash
# Fail fast on errors, unset variables, or failed pipelines so broken setups surface immediately
set -euo pipefail

# Install dependencies when the repo uses Poetry (checked dynamically to keep the config project-independent)
if [[ -f pyproject.toml && -f poetry.lock ]]; then
    # Install third-party dependencies first as a required step (works for flat-script repos too)
    poetry install --no-root
    # Root package install is best-effort so non-packaged repos do not fail container creation
    poetry install --only-root || echo "WARNING: root package not installed (see above)."
fi

# Register git hooks automatically if the repo defines a pre-commit config
if [[ -f .pre-commit-config.yaml ]]; then
    pre-commit install
fi
