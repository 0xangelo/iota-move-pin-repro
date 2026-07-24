#!/usr/bin/env bash
# Build the isolated image and run the reproduction. Exits non-zero when the bug
# reproduces (build succeeds against the wrong commit).
set -euo pipefail
cd "$(dirname "$0")"
docker build -t iota-move-pin-repro .
echo
echo "### Running reproduction in an isolated container ###"
docker run --rm iota-move-pin-repro
