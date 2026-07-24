#!/usr/bin/env bash
# Reproduce: the stock `iota` CLI silently builds a Move package against the
# WRONG commit when a git dependency is pinned to a bare commit that is not
# reachable from the dependency repo's default branch.
#
# Uses only the stock `iota` CLI and a fresh, empty MOVE_HOME. No custom build
# tooling, no build flags. Run standalone (uses the `iota` on PATH) or inside
# the provided Docker image (see Dockerfile / run-in-docker.sh) for full
# environment isolation.
set -euo pipefail

PINNED=7f2225963f18ac52cfd98d2589177317ca911990
REPO_KEY=https___github_com_pyth-network_pyth-crosschain_git_${PINNED}
HERE="$(cd "$(dirname "$0")" && pwd)"

# Cold cache: force a fresh clone so we exercise the resolver's fetch/checkout.
export MOVE_HOME="${MOVE_HOME:-$(mktemp -d)}"
rm -rf "$MOVE_HOME"; mkdir -p "$MOVE_HOME"

# Neutralise any host git config (e.g. url.insteadOf rewrites) so the result
# reflects only the toolchain's own resolution, not this machine's setup.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

echo "iota      : $(iota --version)"
echo "MOVE_HOME : $MOVE_HOME (fresh, empty)"
echo "pinned rev: $PINNED"
echo "-----------------------------------------------------------------------"

# Stock build with DEFAULT settings (git fetching enabled). Note the exit code.
iota move build --path "$HERE/pkg"
build_status=$?

D="$MOVE_HOME/$REPO_KEY"
head="$(git -C "$D" rev-parse HEAD 2>/dev/null || echo '<no clone>')"
link="$(readlink "$D/lazer/contracts/iota/Move.toml" 2>/dev/null || echo '<none>')"
addr="$(grep -oE '0x[0-9a-f]{64}' "$D/lazer/contracts/iota/Move.toml" 2>/dev/null | head -1)"
have_sha="no"; git -C "$D" cat-file -e "$PINNED" 2>/dev/null && have_sha="yes"

echo "-----------------------------------------------------------------------"
echo "=========================== RESULT ============================"
echo "  build exit code       : $build_status"
echo "  requested (pinned) rev: $PINNED"
echo "  actually checked out  : $head"
echo "  pinned commit fetched : $have_sha"
echo "  Move.toml resolves to : $link"
echo "  pyth_lazer address    : $addr"
echo "==============================================================="
if [ "$head" = "$PINNED" ]; then
  echo "VERDICT: PASS — the toolchain built against the pinned commit."
  exit 0
fi
echo "VERDICT: BUG REPRODUCED — the build SUCCEEDED (exit $build_status) against a"
echo "         DIFFERENT commit ($head). The pinned commit was never fetched, yet"
echo "         no error was raised and the wrong sources were compiled."
exit 1
