#!/usr/bin/env bash
#
# Install the built Ratatouille bundle on the devices. Deploy only - nothing is compiled
# here; build-Ratatouille.sh does that.
#
# Replaces send_ratatouille2all.sh and the three per-device send scripts, which sent to
# root@pipedal.local rather than pipedal@pipedal.local and could not skip a device that
# was switched off.
#
# Usage:
#   ./deploy-Ratatouille.sh              deploy to every device below
#   ./deploy-Ratatouille.sh --pistomp    one device only (flags can be combined)
#   ./deploy-Ratatouille.sh --dry-run    show what would be copied where, change nothing
#   ./deploy-Ratatouille.sh -?           this help
#
# Devices (no flag = all of them):
#   --pistomp     pi-Stomp          pistomp@pistomp.local
#   --zynthian    Zynthian          root@zynthian.local
#   --pipedal     PiPedal           pipedal@pipedal.local
#   --local       this dev Pi 5     no ssh
#
# One build serves all four: upstream's makefile pins -march=armv8-a on aarch64, so a
# Pi 5 build runs on the Pi 4 as well. There is no per-CPU choice to make here.
#
# Where things go:
#   pi-Stomp      plugin   /home/pistomp/.lv2/Ratatouille.lv2          (PISTOMP_LV2_DIR)
#   Zynthian      plugin   /zynthian/zynthian-plugins/lv2/Ratatouille.lv2  (ZYN_LV2_DIR)
#                 CLAP     /usr/local/lib/clap/Ratatouille.clap        (ZYN_CLAP_DIR)
#                          only when the CLAP was built (build --with-clap)
#   PiPedal       plugin   /usr/lib/lv2/Ratatouille.lv2                (PIPEDAL_LV2_DIR, sudo)
#   dev Pi 5      plugin   ~/.lv2/Ratatouille.lv2                      (LOCAL_LV2_DIR)
#
# Options:
#   --no-clap       don't copy the CLAP to the Zynthian even when it is built
#   --no-restart    don't restart the host's services after copying
#   --dry-run       list what would happen, copy nothing
#   -?, -h, --help  this help
#
# Environment:
#   PISTOMP=pistomp@pistomp.local    ssh target, this is the default
#   ZYNTHIAN=root@zynthian.local     ssh target, this is the default
#   PIPEDAL=pipedal@pipedal.local    ssh target, this is the default
#   SSH_TIMEOUT=8                    seconds to wait for a device before skipping it
#
# A device that cannot be reached is skipped; the others still get their copy. What was
# skipped is listed at the end and the exit code is 1.

set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
ROOT="$PWD"

BUNDLE="$ROOT/bin/Ratatouille.lv2"
CLAP="$ROOT/Ratatouille/Ratatouille.clap"

PISTOMP="${PISTOMP:-pistomp@pistomp.local}"
ZYNTHIAN="${ZYNTHIAN:-root@zynthian.local}"
PIPEDAL="${PIPEDAL:-pipedal@pipedal.local}"
SSH_TIMEOUT="${SSH_TIMEOUT:-8}"

PISTOMP_LV2_DIR="${PISTOMP_LV2_DIR:-/home/pistomp/.lv2}"
ZYN_LV2_DIR="${ZYN_LV2_DIR:-/zynthian/zynthian-plugins/lv2}"
ZYN_CLAP_DIR="${ZYN_CLAP_DIR:-/usr/local/lib/clap}"
PIPEDAL_LV2_DIR="${PIPEDAL_LV2_DIR:-/usr/lib/lv2}"
LOCAL_LV2_DIR="${LOCAL_LV2_DIR:-$HOME/.lv2}"

DO_CLAP=1
DO_RESTART=1
DRY_RUN=0
TARGETS=()
SKIPPED=()
DONE=()

usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
    case "$1" in
        --pistomp)      TARGETS+=(pistomp) ;;
        --zynthian)     TARGETS+=(zynthian) ;;
        --pipedal)      TARGETS+=(pipedal) ;;
        --local)        TARGETS+=(local) ;;
        --no-clap)      DO_CLAP=0 ;;
        --no-restart)   DO_RESTART=0 ;;
        --dry-run)      DRY_RUN=1 ;;
        '-?'|-h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1 (see -?)" >&2; exit 1 ;;
    esac
    shift
done

[ ${#TARGETS[@]} -gt 0 ] || TARGETS=(pistomp zynthian pipedal local)

log()  { printf '\n==> %s\n' "$*"; }
run()  { if [ "$DRY_RUN" = "1" ]; then echo "    would run: $*"; else "$@"; fi; }
skip() { SKIPPED+=("$1: $2"); echo "    SKIPPED - $2"; }

if [ ! -d "$BUNDLE" ]; then
    echo "Not built yet: $BUNDLE" >&2
    echo "Run ./build-Ratatouille.sh first." >&2
    exit 1
fi
[ ! -f "$ROOT/bin/.built-tuning" ] || echo "==> Bundle tuned for: $(cat "$ROOT/bin/.built-tuning")"

reachable() {
    [ "$DRY_RUN" = "1" ] && return 0
    ssh -o BatchMode=yes -o ConnectTimeout="$SSH_TIMEOUT" -o StrictHostKeyChecking=accept-new \
        "$1" true 2>/dev/null
}

deploy_pistomp() {
    log "pi-Stomp ($PISTOMP)"
    echo "    plugin -> $PISTOMP_LV2_DIR/Ratatouille.lv2"
    run ssh "$PISTOMP" "mkdir -p '$PISTOMP_LV2_DIR'"
    run rsync -a --delete "$BUNDLE/" "$PISTOMP:$PISTOMP_LV2_DIR/Ratatouille.lv2/"
    if [ "$DO_RESTART" = "1" ]; then
        echo "    restarting mod-ui"
        run ssh -t "$PISTOMP" 'sudo systemctl restart mod-ui'
    fi
}

deploy_zynthian() {
    log "Zynthian ($ZYNTHIAN)"
    echo "    plugin -> $ZYN_LV2_DIR/Ratatouille.lv2"
    run ssh "$ZYNTHIAN" "mkdir -p '$ZYN_LV2_DIR'"
    run rsync -a --delete "$BUNDLE/" "$ZYNTHIAN:$ZYN_LV2_DIR/Ratatouille.lv2/"
    if [ "$DO_CLAP" = "1" ] && [ -e "$CLAP" ]; then
        echo "    CLAP -> $ZYN_CLAP_DIR/$(basename "$CLAP")"
        run ssh "$ZYNTHIAN" "mkdir -p '$ZYN_CLAP_DIR'"
        run rsync -a "$CLAP" "$ZYNTHIAN:$ZYN_CLAP_DIR/"
    fi
    if [ "$DO_RESTART" = "1" ]; then
        echo "    restarting Zynthian"
        run ssh "$ZYNTHIAN" 'systemctl restart zynthian'
    fi
}

deploy_pipedal() {
    log "PiPedal ($PIPEDAL)"
    echo "    plugin -> $PIPEDAL_LV2_DIR/Ratatouille.lv2 (written as root)"
    run ssh "$PIPEDAL" "sudo mkdir -p '$PIPEDAL_LV2_DIR'"
    run rsync -a --delete --rsync-path="sudo rsync" "$BUNDLE/" "$PIPEDAL:$PIPEDAL_LV2_DIR/Ratatouille.lv2/"
    if [ "$DO_RESTART" = "1" ]; then
        echo "    restarting pipedald so it rescans the plugins"
        run ssh -t "$PIPEDAL" 'sudo systemctl restart pipedald'
    fi
}

deploy_local() {
    log "this dev Pi 5 (no ssh)"
    echo "    plugin -> $LOCAL_LV2_DIR/Ratatouille.lv2"
    run mkdir -p "$LOCAL_LV2_DIR/Ratatouille.lv2"
    run rsync -a --delete "$BUNDLE/" "$LOCAL_LV2_DIR/Ratatouille.lv2/"
    echo "    note: a PiPedal or MOD host running here rescans only after its own restart"
}

for target in "${TARGETS[@]}"; do
    case "$target" in
        pistomp)  ssh_target="$PISTOMP" ;;
        zynthian) ssh_target="$ZYNTHIAN" ;;
        pipedal)  ssh_target="$PIPEDAL" ;;
        local)    ssh_target="" ;;
    esac
    if [ -n "$ssh_target" ] && ! reachable "$ssh_target"; then
        log "$target ($ssh_target)"
        skip "$target" "cannot reach $ssh_target (powered off, or no ssh key?)"
        continue
    fi
    case "$target" in
        pistomp)  deploy_pistomp ;;
        zynthian) deploy_zynthian ;;
        pipedal)  deploy_pipedal ;;
        local)    deploy_local ;;
    esac
    DONE+=("$target")
done

log "Summary"
[ ${#DONE[@]} -eq 0 ] || printf '    deployed: %s\n' "${DONE[*]}"
if [ ${#SKIPPED[@]} -gt 0 ]; then
    echo "    skipped:"
    printf '      %s\n' "${SKIPPED[@]}"
    exit 1
fi
echo "    nothing skipped"
