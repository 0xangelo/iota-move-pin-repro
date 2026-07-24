# `iota move build` silently builds against the wrong commit for a bare-commit git dependency

## Summary

When a Move package pins a git dependency to an **exact commit** (`rev = "<40-hex>"`)
and that commit is **not reachable from the dependency repository's default branch**,
`iota move build` — with a cold `MOVE_HOME` — clones only the default branch, never
obtains the pinned commit, and then **silently compiles against the default branch's
sources**. The build **succeeds** (exit 0) despite using a different commit than the
one requested. The on-disk cache directory is even named after the requested rev, so
the wrong sources masquerade as the pinned commit on every subsequent build.

This is a correctness / reproducibility / supply-chain issue: an exact commit pin is
silently ignored, and the substitute sources can differ arbitrarily (here they carry a
different published package address).

## Environment

- `iota` CLI `v1.27.0-rc` (reproduces with the stock release binary; see `Dockerfile`).
- Default build settings — **no** `--skip-fetch-latest-git-deps`, no custom tooling.
  (The `--skip-fetch-latest-git-deps` path reproduces it too.)

## Reproduce

Fully isolated (clean OS + freshly downloaded stock CLI + empty cache):

```bash
./run-in-docker.sh
```

Or standalone against the `iota` on your `PATH`:

```bash
./reproduce.sh
```

The script forces a fresh, empty `MOVE_HOME` and neutralises host git config
(`GIT_CONFIG_GLOBAL`/`GIT_CONFIG_SYSTEM=/dev/null`) so the result reflects only the
toolchain's own resolution.

## Expected vs actual

The dependency is pinned to `7f2225963f18ac52cfd98d2589177317ca911990` (on branch
`matej/lazer-iota-testnet-deploy`, not on `main`):

| | requested | actual |
|---|---|---|
| commit checked out | `7f2225…` | `7c915eb…` (default branch `main`) |
| `lazer/contracts/iota/Move.toml` → | `Move.testnet.toml` | `Move.mainnet.toml` |
| `pyth_lazer` published address | `0x0737…36f2` | `0x8aa4…52e29` |
| build result | build, or **hard error** | **silent success** |

- **Expected:** the toolchain fetches and checks out the pinned commit; if it cannot
  obtain that exact commit, it fails with an error.
- **Actual:** the pinned commit is never fetched (`git cat-file -e <rev>` fails inside
  the cache dir), yet the build succeeds against the default-branch sources.

## Why it matters

- The build is not reproducible: the same `Move.toml` produces different bytecode
  depending on whether the exact commit happens to be present in `MOVE_HOME`.
- It is silent. A hard error ("could not obtain pinned rev `<sha>`") would have surfaced
  it immediately; instead the wrong package address is baked into the compiled modules.
- A warm cache populated out-of-band (e.g. `git fetch origin <sha> && git checkout`) hides
  the problem, so it only bites on cold-cache machines / CI.

## Note

This resolution logic lives in the upstream Move package system (vendored from
MystenLabs/sui's `move-package`), so the same defect may exist there.
