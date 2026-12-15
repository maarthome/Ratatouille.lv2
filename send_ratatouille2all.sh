#!/usr/bin/env bash
set -e
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for d in zynth pistomp pipedal; do "$REPO/send_ratatouille2$d.sh"; done
echo "==> Done"
