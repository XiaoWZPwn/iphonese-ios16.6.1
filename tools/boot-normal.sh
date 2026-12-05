#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
cd "$WORKSPACE/turdus-m3rula"
BLOCK="$DEVICE_DATA/4458893804744-iPhone8,4-current-pteblock2.bin"
[[ -f "$BLOCK" ]] || { printf 'Missing device PTE block.\n' >&2; exit 1; }
printf 'Tether booting the restored iPhone SE. Follow DFU instructions if prompted.\n'
sudo -v
set +e
sudo ./bin/turdusra1n -T -P "$BLOCK" -c "$DEVICE_DATA" 2>&1 | tee "$LOG_DIR/boot.log"
result=${PIPESTATUS[0]}
printf '\nBoot tool exit status: %s\n' "$result" | tee -a "$LOG_DIR/boot.log"
read -r -p 'Press Return to close.'
exit "$result"
