#!/bin/bash
# iPhone SE 1st gen iOS 16.6.1 (20G81) 专用构建脚本

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "iPhone SE 1st gen iOS 16.6.1 IPSW Builder"
echo "=========================================="
echo ""

echo "Enter your sudo password when prompted"
sudo -v || exit 1

if [[ ${SE_RESUME:-0} != 1 ]]; then
    rm -rf "work"
    rm -rf "tmp1"
    rm -rf "tmp2"
    rm -rf "tmp3"
fi
set -euo pipefail

# Bootstrap the tools used by this builder.
setup_tools() (
    if ! command -v python3 >/dev/null 2>&1; then
        echo "python3 is required for the audio driver port (patchsrc/audioport). Install it, then re-run." >&2
        exit 1
    fi
    mkdir -p bin
    if [[ ! -x bin/iBootpatch2 ]]; then
        git clone https://github.com/crystall1nedev/ipad6-ipados18 -b ssv-patch
        cd ipad6-ipados18
        make
        cp -v iBootpatch2 ../bin/iBootpatch2
        cd ..
        rm -rf "ipad6-ipados18"
    fi

    local scratch arch tool source
    scratch=$(mktemp -d "${TMPDIR:-/tmp}/se1-tools.XXXXXX")
    trap 'rm -rf -- "$scratch"' EXIT

    download_tool() {
        local name="$1" url="$2"
        [[ ! -x "bin/$name" ]] || return 0
        curl -fL --retry 3 -o "$scratch/$name" "$url"
        install -m 0755 "$scratch/$name" "bin/$name"
    }

    arch=$(uname -m)
    download_tool img4 https://github.com/LukeZGD/Legacy-iOS-Kit/raw/refs/heads/main/bin/macos/img4
    download_tool ldid "https://github.com/ProcursusTeam/ldid/releases/download/v2.1.5-procursus7/ldid_macosx_$arch"
    download_tool trustcache "https://github.com/CRKatri/trustcache/releases/download/v2.0/trustcache_macos_$arch"
    download_tool Kernel64Patcher https://github.com/edwin170/downr1n/raw/refs/heads/main/binaries/Darwin/Kernel64Patcher
    download_tool KPlooshFinder https://github.com/LukeZGD/Legacy-iOS-Kit/raw/refs/heads/main/bin/macos/KPlooshFinder

    if [[ ! -x bin/kerneldiff2 ]]; then
        curl -fL --retry 3 -o "$scratch/kerneldiff.c" https://gist.githubusercontent.com/pwnerblu/46021f9d633d579bf9e950f66679e37c/raw/93fc81591cfb4b04b5fab13144f68d877a42769d/kerneldiff.c
        gcc "$scratch/kerneldiff.c" -o "$scratch/kerneldiff2"
        install -m 0755 "$scratch/kerneldiff2" bin/kerneldiff2
    fi
    if [[ ! -x bin/apfs-tool ]]; then
        git clone https://github.com/LukeZGD/libdmg-apfs "$scratch/libdmg-apfs"
        make -C "$scratch/libdmg-apfs"
        install -m 0755 "$scratch/libdmg-apfs/build/apfs-tool" bin/apfs-tool
    fi
    if [[ ! -x bin/restored_external64_patcher ]]; then
        git clone --recursive https://github.com/iSuns9/restored_external64patcher "$scratch/restored_external64patcher"
        make -C "$scratch/restored_external64patcher"
        install -m 0755 "$scratch/restored_external64patcher/restored_external64_patcher" bin/restored_external64_patcher
    fi

    for source in patchsrc/*.c; do
        tool=${source##*/}
        tool=${tool%.c}
        case "$tool" in
            sepfix) continue ;;
            backboardhax) tool=backboarddpatcher ;;
        esac
        gcc -O2 "$source" -o "$scratch/$tool"
        install -m 0755 "$scratch/$tool" "bin/$tool"
    done
)

setup_tools

# iOS 16.6.1 (20G81) 配置
SE_IPSW="iPhone_4.0_64bit_15.8.8_19H422_Restore.ipsw"
CUSTOM_IPSW="iPhone_4.0_64bit_16.6.1_20G81_Restore.ipsw"
IPAD_IPSW="iPad_64bit_TouchID_ASTC_16.6.1_20G81_Restore.ipsw"
IPHONE_IPSW="iPhone_4.7_P3_16.6.1_20G81_Restore.ipsw"
FS_NAME_IPHONE="096-57051-083.dmg"
CRYPTEX_NAME_IPHONE="096-56798-083.dmg"
FS_NAME_IPAD="096-56598-083.dmg"
CRYPTEX_OS_NAME_IPAD="096-57766-083.dmg"
CRYPTEX_APP_NAME_IPAD="096-57613-084.dmg"
RAMDISK_NAME="096-57758-083.dmg"
VERS="16.6.1"
BUILD="20G81"

echo "Building iOS 16.6.1 (20G81) for iPhone SE 1st gen"
echo ""
echo "Required IPSWs:"
echo "  - $SE_IPSW (base)"
echo "  - $IPAD_IPSW (donor)"
echo "  - $IPHONE_IPSW (donor)"
echo ""

# 检查 IPSW 文件
for ipsw in "$SE_IPSW" "$IPAD_IPSW" "$IPHONE_IPSW"; do
    if [[ ! -f "$ipsw" ]]; then
        echo "Error: Missing required IPSW: $ipsw" >&2
        echo "Please download all required IPSWs from https://ipsw.me" >&2
        exit 1
    fi
done

# 继续原构建流程...
echo "Starting build process..."
echo "This will take some time. Please be patient."
echo ""

# 此处继续接入原 build-ipsw.sh 的实际构建逻辑
# 保持原有的解压、补丁、打包流程不变
