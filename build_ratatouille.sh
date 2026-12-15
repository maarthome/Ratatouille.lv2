#!/usr/bin/env bash
# Build Ratatouille.lv2 on the Pi 5 (trixie, aarch64).
# Run it from anywhere - it works in its own directory.
set -e

cd "$(dirname "$(readlink -f "$0")")"
echo "==> repo: $PWD"

FORK=https://github.com/maarthome/Ratatouille.lv2
UPSTREAM=https://github.com/brummer10/Ratatouille.lv2
BRANCH=My_Additions

git remote set-url origin "$FORK" 2>/dev/null || git remote add origin "$FORK"
git remote get-url upstream >/dev/null 2>&1 || git remote add upstream "$UPSTREAM"

echo "==> Fetching"
git fetch origin

if [ -n "$(git status --porcelain)" ]; then
    echo "!! uncommitted changes present - building them as they are, branch untouched"
else
    git checkout "$BRANCH" 2>/dev/null || git checkout -b "$BRANCH" "origin/$BRANCH"
    git merge --ff-only "origin/$BRANCH" \
        || echo "!! local branch has commits not on origin - left alone, nothing discarded"
fi

git submodule update --init --recursive --jobs 4

echo "==> Building LV2 (modapp = DSP + X11 UI + MOD GUI; lv2 target omits the MOD GUI)"
make modapp -j4

echo "==> Installing into ~/.lv2"
make install -j4

echo "==> Done"
ls -la bin/Ratatouille.lv2
