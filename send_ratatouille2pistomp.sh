#!/usr/bin/env bash
set -e
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUNDLE="$REPO/bin/Ratatouille.lv2"
[ -d "$BUNDLE" ] || { echo "Not built yet: $BUNDLE"; exit 1; }
echo "==> pi-Stomp   <= $BUNDLE"
scp -r "$BUNDLE" pistomp@pistomp.local:/home/pistomp/.lv2/.
