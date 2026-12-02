#!/usr/bin/env bash
# Stops at the tag rather than publishing: the tag push fires
# `.github/workflows/release.yaml`, which authenticates to crates.io by OIDC, so no
# crates.io credential has to exist on a laptop.
set -euo pipefail

usage() {
    echo "Usage: $0 <patch|minor|major|<exact-version>>" >&2
    exit 1
}

[ $# -eq 1 ] || usage
LEVEL="$1"

cd "$(git rev-parse --show-toplevel)"

# Not behind a `command -v cargo-release` check: any installed version passes it, and
# the tag would then be cut by a different cargo-release than `release.yaml` pins.
echo "==> Ensuring cargo-release 1.1.7"
cargo install cargo-release --locked --version 1.1.7

BRANCH="$(git branch --show-current)"
if [ "$BRANCH" != "main" ]; then
    echo "error: release from 'main', not '$BRANCH'." >&2
    exit 1
fi

if [ -n "$(git status --porcelain)" ]; then
    echo "error: working tree isn't clean. Commit or stash first." >&2
    exit 1
fi

echo "==> Checking main is up to date with origin/main"
git fetch origin main --quiet
if [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]; then
    echo "error: local main has diverged from origin/main. Pull or push first." >&2
    exit 1
fi

echo "==> Running the fmt, clippy and test gates"
cargo fmt --all -- --check
cargo clippy --workspace --all-targets --all-features --locked -- -D warnings
cargo test --workspace --locked --all-features

echo
echo "==> cargo-release dry run for '$LEVEL' (nothing is touched yet):"
cargo release "$LEVEL"

echo
read -r -p "Proceed with the release plan above (bump, tag, push)? [y/N] " reply
case "$reply" in
    y|Y|yes|YES) ;;
    *)
        echo "Aborted. Nothing was changed."
        exit 1
        ;;
esac

cargo release "$LEVEL" --execute --no-confirm

echo
echo "==> Tag pushed. crates.io publishing runs from .github/workflows/release.yaml:"
echo "    https://github.com/RyutaroYako/qbrs/actions/workflows/release.yaml"
