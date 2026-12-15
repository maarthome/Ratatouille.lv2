#!/usr/bin/env bash
set -e
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUNDLE="$REPO/bin/Ratatouille.lv2"
[ -d "$BUNDLE" ] || { echo "Not built yet: $BUNDLE"; exit 1; }
echo "==> Zynthian   <= $BUNDLE"
scp -r "$BUNDLE" root@zynthian.local:/zynthian/zynthian-plugins/lv2/.
