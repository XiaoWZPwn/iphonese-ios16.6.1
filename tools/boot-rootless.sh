#!/bin/bash
# iPhone SE 1st gen (A9, n69uap): 有线引导 + palera1n rootless 越狱
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TURDUS_DIR="$SCRIPT_DIR/compatibility-16.6.1/workspace/turdus-m3rula"
TURDUS="$TURDUS_DIR/bin/turdusra1n"
PALERA1N="$SCRIPT_DIR/palera1n"
PTEBLOCK="$TURDUS_DIR/device-data/4458893804744-iPhone8,4-current-pteblock2.bin"

fail() {
    printf '\n错误：%s\n' "$*" >&2
    exit 1
}

case "${1:-}" in
    ""|--check) ;;
    *) fail "用法：$0 [--check]" ;;
esac
[[ $# -le 1 ]] || fail '参数过多。'

# 验证工具与引导资料
[[ -x "$TURDUS" ]] || fail "缺少引导工具：$TURDUS"
[[ -x "$PALERA1N" ]] || fail "缺少 palera1n：$PALERA1N"
[[ -s "$PTEBLOCK" ]] || fail "缺少本机 PTE 引导块：$PTEBLOCK"
[[ $(/usr/bin/stat -f %z "$PTEBLOCK") -eq 288 ]] || fail 'PTE block 大小异常，应为 288 字节。'

# 验证工具版本与功能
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

# 预先获取 sudo 权限，避免两阶段中间等待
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
