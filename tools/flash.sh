#!/bin/bash
# iOS 16.6.1 刷写脚本 - 自动生成设备专属启动脚本
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

generate_boot_scripts() {
    local ecid="$1" model="$2" pteblock="$3"
    local root_dir="$SCRIPT_DIR"
    local boot_simple="$root_dir/boot-${model}-${ecid}.command"
    local boot_rootless="$root_dir/boot-${model}-${ecid}-rootless-jailbreak.command"
    local boot_rootful="$root_dir/boot-${model}-${ecid}-rootful-jailbreak.command"
    
    echo "生成设备专属启动脚本..."
    
    # 生成普通启动脚本
    cat > "$boot_simple" <<'EOF'
#!/bin/bash
# iPhone SE 1st gen 有线启动脚本
# 自动生成于刷写流程
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TURDUS_DIR="$SCRIPT_DIR/compatibility-16.6.1/workspace/turdus-m3rula"
TURDUS="$TURDUS_DIR/bin/turdusra1n"
PTEBLOCK="PTEBLOCK_PLACEHOLDER"

[[ -x "$TURDUS" ]] || { echo "错误：缺少引导工具 $TURDUS" >&2; exit 1; }
[[ -s "$PTEBLOCK" ]] || { echo "错误：缺少 PTE 引导块 $PTEBLOCK" >&2; exit 1; }

echo "iPhone SE 有线启动"
echo "=================="
echo "请连接设备并按提示进入 DFU 模式"
echo ""

cd "$TURDUS_DIR"
exec sudo "$TURDUS" -T -P "$PTEBLOCK" -c "$TURDUS_DIR/device-data"
EOF
    
    # 生成 rootless 越狱启动脚本
    cat > "$boot_rootless" <<'EOF'
#!/bin/bash
# iPhone SE 1st gen 有线启动 + rootless 越狱脚本
# 自动生成于刷写流程
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TURDUS_DIR="$SCRIPT_DIR/compatibility-16.6.1/workspace/turdus-m3rula"
TURDUS="$TURDUS_DIR/bin/turdusra1n"
PALERA1N="$SCRIPT_DIR/palera1n"
PTEBLOCK="PTEBLOCK_PLACEHOLDER"

fail() {
    printf '\n错误：%s\n' "$*" >&2
    exit 1
}

case "${1:-}" in
    ""|--check) ;;
    *) fail "用法：$0 [--check]" ;;
esac
[[ $# -le 1 ]] || fail '参数过多。'

[[ -x "$TURDUS" ]] || fail "缺少引导工具：$TURDUS"
[[ -x "$PALERA1N" ]] || fail "缺少 palera1n：$PALERA1N"
[[ -s "$PTEBLOCK" ]] || fail "缺少 PTE 引导块：$PTEBLOCK"
[[ $(/usr/bin/stat -f %z "$PTEBLOCK") -eq 288 ]] || fail 'PTE block 大小异常，应为 288 字节。'

"$TURDUS" --version >/dev/null
"$PALERA1N" --version >/dev/null
TURDUS_HELP="$("$TURDUS" --help 2>&1)"
PALERA1N_HELP="$("$PALERA1N" --help 2>&1)"
[[ "$TURDUS_HELP" == *--sep-kpatch-only* ]] || fail 'turdusra1n 不支持 -x 接力模式。'
[[ "$PALERA1N_HELP" == *--rootless* ]] || fail 'palera1n 不支持 rootless 模式。'

if [[ "${1:-}" == --check ]]; then
    printf '\n依赖检查通过；未操作手机。\n'
    exit 0
fi

LOG_DIR="$SCRIPT_DIR/logs/rootless-jailbreak"
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/boot-$(date +%Y%m%d-%H%M%S)-$$.log"
exec > >(/usr/bin/tee -a "$LOG") 2>&1
trap 'result=$?; if [[ $result -ne 0 ]]; then printf "\n引导中断（退出码 %s）。日志：%s\n" "$result" "$LOG"; fi' EXIT

printf '\niPhone SE 第一代：有线引导 + palera1n rootless 越狱\n'
printf '================================================================\n'
printf '请连接对应的 iPhone SE，并按工具提示进入 DFU 模式。\n'
printf '日志：%s\n\n' "$LOG"

sudo -v

cd "$TURDUS_DIR"
printf '[1/2] 执行 SEP 利用和内核补丁，停留在 PongoOS...\n\n'
sudo "$TURDUS" -T -P "$PTEBLOCK" -x -c "$TURDUS_DIR/device-data"

printf '\n[2/2] 交由 palera1n 执行 rootless 越狱引导。请保持 USB 连接。\n\n'
cd "$SCRIPT_DIR"
sudo "$PALERA1N" -l

printf '\n================================================================\n'
printf '引导命令已结束，请检查手机是否正常开机并出现 palera1n Loader。\n'
printf '首次使用：开机后打开 palera1n Loader，按提示安装 Sileo。\n'
printf '日志：%s\n' "$LOG"
EOF

    # 生成 rootful 越狱启动脚本
    cat > "$boot_rootful" <<'EOF'
#!/bin/bash
# iPhone SE 1st gen 有线启动 + rootful 越狱脚本
# 自动生成于刷写流程
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TURDUS_DIR="$SCRIPT_DIR/compatibility-16.6.1/workspace/turdus-m3rula"
TURDUS="$TURDUS_DIR/bin/turdusra1n"
PALERA1N="$SCRIPT_DIR/palera1n"
PTEBLOCK="PTEBLOCK_PLACEHOLDER"

fail() {
    printf '\n错误：%s\n' "$*" >&2
    exit 1
}

case "${1:-}" in
    ""|--check) ;;
    *) fail "用法：$0 [--check]" ;;
esac
[[ $# -le 1 ]] || fail '参数过多。'

[[ -x "$TURDUS" ]] || fail "缺少引导工具：$TURDUS"
[[ -x "$PALERA1N" ]] || fail "缺少 palera1n：$PALERA1N"
[[ -s "$PTEBLOCK" ]] || fail "缺少 PTE 引导块：$PTEBLOCK"
[[ $(/usr/bin/stat -f %z "$PTEBLOCK") -eq 288 ]] || fail 'PTE block 大小异常，应为 288 字节。'

"$TURDUS" --version >/dev/null
"$PALERA1N" --version >/dev/null
TURDUS_HELP="$("$TURDUS" --help 2>&1)"
[[ "$TURDUS_HELP" == *--sep-kpatch-only* ]] || fail 'turdusra1n 不支持 -x 接力模式。'

if [[ "${1:-}" == --check ]]; then
    printf '\n依赖检查通过；未操作手机。\n'
    exit 0
fi

LOG_DIR="$SCRIPT_DIR/logs/rootful-jailbreak"
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/boot-$(date +%Y%m%d-%H%M%S)-$$.log"
exec > >(/usr/bin/tee -a "$LOG") 2>&1
trap 'result=$?; if [[ $result -ne 0 ]]; then printf "\n引导中断（退出码 %s）。日志：%s\n" "$result" "$LOG"; fi' EXIT

printf '\niPhone SE 第一代：有线引导 + palera1n rootful 越狱\n'
printf '================================================================\n'
printf '请连接对应的 iPhone SE，并按工具提示进入 DFU 模式。\n'
printf '日志：%s\n\n' "$LOG"

sudo -v

cd "$TURDUS_DIR"
printf '[1/2] 执行 SEP 利用和内核补丁，停留在 PongoOS...\n\n'
sudo "$TURDUS" -T -P "$PTEBLOCK" -x -c "$TURDUS_DIR/device-data"

printf '\n[2/2] 交由 palera1n 执行 rootful 越狱引导。请保持 USB 连接。\n\n'
cd "$SCRIPT_DIR"
# rootful 模式：不加 -l 参数
sudo "$PALERA1N"

printf '\n================================================================\n'
printf '引导命令已结束，请检查手机是否正常开机并出现 palera1n Loader。\n'
printf '首次使用：开机后打开 palera1n Loader，按提示安装 Sileo。\n'
printf '\n注意：Rootful 模式会修改系统分区，插件安装在 /。\n'
printf '      相比 rootless 权限更高，但可能影响系统稳定性。\n'
printf '日志：%s\n' "$LOG"
EOF
    
    # 替换占位符
    sed -i '' "s|PTEBLOCK_PLACEHOLDER|$pteblock|g" "$boot_simple"
    sed -i '' "s|PTEBLOCK_PLACEHOLDER|$pteblock|g" "$boot_rootless"
    sed -i '' "s|PTEBLOCK_PLACEHOLDER|$pteblock|g" "$boot_rootful"
    
    chmod +x "$boot_simple"
    chmod +x "$boot_rootless"
    chmod +x "$boot_rootful"
    
    echo "✓ 已生成普通启动脚本: $(basename "$boot_simple")"
    echo "✓ 已生成 Rootless 越狱启动脚本: $(basename "$boot_rootless")"
    echo "✓ 已生成 Rootful 越狱启动脚本: $(basename "$boot_rootful")"
    echo ""
    echo "使用方式："
    echo "  普通启动:    ./$(basename "$boot_simple")"
    echo "  Rootless 越狱: ./$(basename "$boot_rootless")"
    echo "  Rootful 越狱:  ./$(basename "$boot_rootful")"
    echo ""
    echo "注意："
    echo "  - Rootless: 插件安装在 /var/jb，不修改系统分区，更安全"
    echo "  - Rootful:  插件安装在 /，可修改系统文件，权限更高但风险更大"
    echo ""
}

[[ $# -le 1 ]] || { printf 'Usage: %s [IPSW]\n' "$0" >&2; exit 2; }
IPSW="${1:-$WORKSPACE/iPhone_4.0_64bit_16.6.1_20G81_Restore.ipsw}"
SHCBLOCK="$DEVICE_DATA/block/4458893804744-iPhone8,4-16.6.1-restore-shcblock2.bin"
[[ -f "$IPSW" && -f "$SHCBLOCK" ]] || { printf 'Missing built IPSW or device SEP block.\n' >&2; exit 1; }

python3 - "$IPSW" <<'PY'
import plistlib
import sys
import zipfile
with zipfile.ZipFile(sys.argv[1]) as archive:
    manifest = plistlib.loads(archive.read("BuildManifest.plist"))
assert manifest["ProductVersion"] == "16.6.1"
assert manifest["ProductBuildVersion"] == "20G81"
assert "iPhone8,4" in manifest["SupportedProductTypes"]
print("Verified manifest: iPhone SE, iOS 16.6.1 (20G81)")
PY

cd "$WORKSPACE/turdus-m3rula"
printf 'Restoring iOS 16.6.1 to iPhone SE. This erases device data.\n'
printf 'IPSW: %s\n' "$IPSW"
printf 'Follow the tool instructions if DFU mode is requested.\n'
sudo -v
set +e
(
    sudo ./bin/turdusra1n -D &&
    sudo ./bin/turdus_merula -o --allow-unsupport -i 0x40e2ac804c8 \
        --variant 'Customer Erase Install (IPSW)' \
        --load-shcblock "$SHCBLOCK" -C "$DEVICE_DATA" \
        --logfile="$LOG_DIR/restore-detail.log" "$IPSW"
) 2>&1 | tee "$LOG_DIR/restore.log"
result=${PIPESTATUS[0]}
printf '\nRestore exit status: %s\n' "$result" | tee -a "$LOG_DIR/restore.log"

if [[ $result -eq 0 ]]; then
    echo ""
    echo "========================================"
    echo "恢复成功！正在生成设备专属启动脚本..."
    echo "========================================"
    echo ""
    
    # 获取设备信息
    ECID="40e2ac804c8"
    MODEL="iPhone8,4"
    
    # 获取 post-restore 的 SHC 和 PTE
    echo "获取恢复后的 SHC 块..."
    sudo ./bin/turdusra1n -g
    
    echo "获取 PTE 块..."
    SIGNED_SEP=$(ls -1 image4/*-signed-SEP.img4 | head -1)
    CURRENT_SHC=$(ls -1 "$DEVICE_DATA"/block/*-current-shcblock2.bin | head -1)
    sudo ./bin/turdusra1n -g -i "$SIGNED_SEP" -C "$CURRENT_SHC"
    
    # 找到生成的 PTE block
    PTEBLOCK=$(ls -1 "$DEVICE_DATA"/*-current-pteblock2.bin | head -1)
    
    if [[ -f "$PTEBLOCK" ]]; then
        generate_boot_scripts "$ECID" "$MODEL" "$PTEBLOCK"
        echo "========================================"
        echo "设备专属启动脚本已生成完毕！"
        echo "========================================"
    else
        echo "警告：未找到 PTE block，启动脚本生成失败。" >&2
    fi
fi

read -r -p 'Press Return to close.'
exit "$result"
