#!/usr/bin/env bash
#
# Build Ratatouille for the Raspberry Pi devices. Build only - nothing is copied to a
# device here; deploy-Ratatouille.sh does that.
#
# maarthome/Ratatouille.lv2, branch My_Additions, which adds a MOD GUI on top of upstream's
# native X11 UI. `make modapp` puts both in one bundle.
#
# Usage:
#   ./build-Ratatouille.sh            update the checkout and build, tuned for the Pi 5
#   ./build-Ratatouille.sh --pi4      tune for the Pi 4 instead
#   ./build-Ratatouille.sh -?         this help
#
# Options:
#   --pi5             tune for the Pi 5 (-mtune=cortex-a76). The default.
#   --pi4             tune for the Pi 4 (-mtune=cortex-a72)
#   --generic         no tuning at all
#   --no-update       skip the fetch, checkout and submodule update
#   --clean           make clean first
#   --with-clap       also build the CLAP (Ratatouille/Ratatouille.clap), which the
#                     Zynthian can use next to the LV2
#   -?, -h, --help    this help
#
# One build runs on every device. Upstream's makefile pins the architecture at
# -march=armv8-a on aarch64 whatever else is passed, so the tuning flags above only
# change instruction scheduling, never the baseline: a Pi 5 build still runs on the
# Pi 4. That is why there is one bundle here and not one per tuning, unlike the CMake
# repos. The tuning actually used is recorded in bin/.built-tuning, and switching
# tuning makes this script clean first, because there is only one output folder.
#
# The makefile sets .NOTPARALLEL and forces -j1, so a JOBS setting would do nothing.
#
# Result: bin/Ratatouille.lv2 - Ratatouille.so, Ratatouille_ui.so, Ratatouille.ttl,
# manifest.ttl, modgui.ttl and a modgui/ folder.

set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
ROOT="$PWD"

FORK=https://github.com/maarthome/Ratatouille.lv2
UPSTREAM=https://github.com/brummer10/Ratatouille.lv2
BRANCH=My_Additions

DO_UPDATE=1
DO_CLEAN=0
WITH_CLAP=0
TUNING=a76

usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
    case "$1" in
        --pi5)          TUNING=a76 ;;
        --pi4)          TUNING=a72 ;;
        --generic)      TUNING=generic ;;
        --no-update)    DO_UPDATE=0 ;;
        --clean)        DO_CLEAN=1 ;;
        --with-clap)    WITH_CLAP=1 ;;
        '-?'|-h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1 (see -?)" >&2; exit 1 ;;
    esac
    shift
done

log() { printf '\n==> %s\n' "$*"; }

case "$TUNING" in
    a76) TUNE_FLAGS="-mtune=cortex-a76" ;;
    a72) TUNE_FLAGS="-mtune=cortex-a72" ;;
    *)   TUNE_FLAGS="" ;;
esac

STAMP="$ROOT/bin/.built-tuning"
if [ -f "$STAMP" ] && [ "$(cat "$STAMP")" != "$TUNING" ]; then
    log "Previous build was tuned for $(cat "$STAMP"), now $TUNING - cleaning first"
    DO_CLEAN=1
fi

if [ "$DO_UPDATE" = "1" ]; then
    log "Pointing origin at the fork, keeping brummer10 as 'upstream'"
    git remote set-url origin "$FORK" 2>/dev/null || git remote add origin "$FORK"
    git remote get-url upstream >/dev/null 2>&1 || git remote add upstream "$UPSTREAM"

    log "Fetching"
    git fetch origin
    if [ -n "$(git status --porcelain)" ]; then
        echo "    uncommitted changes present - building them as they are, branch untouched"
    else
        git checkout "$BRANCH" 2>/dev/null || git checkout -b "$BRANCH" "origin/$BRANCH"
        git merge --ff-only "origin/$BRANCH" \
            || echo "    local branch has commits not on origin - left alone, nothing discarded"
    fi
    git submodule update --init --recursive --jobs 4
fi

if [ "$DO_CLEAN" = "1" ]; then
    # The root makefile's own clean target only removes the libxputty resource copies,
    # so the plugin's objects have to be cleaned in its own folder as well.
    log "make clean"
    make clean || true
    make -C Ratatouille clean || true
fi

if [ -n "$TUNE_FLAGS" ]; then
    log "Building (modapp = MOD GUI + native X11 UI in one bundle), tuned $TUNE_FLAGS"
else
    log "Building (modapp = MOD GUI + native X11 UI in one bundle), untuned"
fi
# Passed through the environment, not on the command line: the makefile appends its own
# flags with +=, which a command-line CXXFLAGS would discard.
CXXFLAGS="$TUNE_FLAGS" CFLAGS="$TUNE_FLAGS" make modapp

if [ "$WITH_CLAP" = "1" ]; then
    log "Building the CLAP"
    CXXFLAGS="$TUNE_FLAGS" CFLAGS="$TUNE_FLAGS" make clap
fi

[ -d "$ROOT/bin/Ratatouille.lv2" ] || { echo "No bundle at $ROOT/bin/Ratatouille.lv2" >&2; exit 1; }
printf '%s\n' "$TUNING" > "$STAMP"

log "Bundle contents"
ls -la "$ROOT/bin/Ratatouille.lv2"

log "Done"
echo "    bundle: $ROOT/bin/Ratatouille.lv2  (tuned: $TUNING, runs on every device)"
echo "    Nothing was copied to a device. Run ./deploy-Ratatouille.sh for that."
