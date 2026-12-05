#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
SHCBLOCK="$DEVICE_DATA/4458893804744-iPhone8,4-current-shcblock2.bin"
[[ -f "$SHCBLOCK" ]] || { printf 'Missing shcblock2 from previous device preparation.\n' >&2; exit 1; }
cd "$WORKSPACE/turdus-m3rula"
printf 'Obtaining pteblock for A9 tethered downgrade. Follow DFU instructions if prompted.\n'
sudo -v
set +e
(
    sudo ./bin/turdusra1n -g -c "$DEVICE_DATA" -i "$DEVICE_DATA/image4/4458893804744-iPhone8,4-signed-SEP.img4" -C "$SHCBLOCK"
) 2>&1 | tee "$LOG_DIR/pteblock-get.log"
result=${PIPESTATUS[0]}
printf '\npteblock acquisition exit status: %s\n' "$result" | tee -a "$LOG_DIR/pteblock-get.log"
read -r -p 'Press Return to close.'
exit "$result"
