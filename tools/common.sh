#!/bin/bash
# Shared paths for the local SE workspace. Sourcing this never touches USB.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
WORKSPACE="$SCRIPT_DIR/compatibility-16.6.1/workspace"
IMAGE="$SCRIPT_DIR/compatibility-16.6.1/SE1661Work.sparsebundle"
if ! /sbin/mount | /usr/bin/grep -Fq " on $WORKSPACE ("; then
    [[ -d "$IMAGE" ]] || { printf 'Missing workspace image: %s\n' "$IMAGE" >&2; exit 1; }
    hdiutil attach -nobrowse -mountpoint "$WORKSPACE" "$IMAGE"
fi
export TMPDIR="$WORKSPACE/scratch"
mkdir -p "$TMPDIR"
DEVICE_DATA="$WORKSPACE/turdus-m3rula/device-data"
LOG_DIR="$SCRIPT_DIR/logs/16.6.1/runs/$(date +%Y%m%d-%H%M%S)-$(basename "$0" .command)-$$"
mkdir -p "$LOG_DIR"
printf 'Logs: %s\n' "$LOG_DIR"
