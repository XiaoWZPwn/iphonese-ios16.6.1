#!/bin/bash
# iPhone SE 1st gen iOS 16.6.1 (20G81) custom restore IPSW builder.
#
# Ported from upstream build-ipsw.sh (pwnerblu/iphonese-ios16) for 16.6.1, with:
#   - upstream PR #15 (aedfb4dd) audio/mic fixes: SE 15.8.8 VirtualAudio.plugin,
#     libAudioDSP SE voice-processor tunings (subcache .15), updated audioport
#     profile data
#   - 20G81 shared-cache layout: .15 libAudioDSP, .23 CameraUI and .37 PridePoster
#     (--ui-repair-16.6.1); .19 PosterBoard is opt-in (SE_PREVIEW_REPAIR=1,
#     --preview-repair-16.6.1, experimental)
#
# All scratch state and the output IPSW live inside
#   compatibility-16.6.1/workspace/
# (a "Journaled HFS+" sparsebundle shared with tools/flash.sh and the boot
# scripts; HFS+ is used because APFS sparsebundles fail to attach when the
# repo lives on an exFAT drive). The sparsebundle is created on first run.
#
# Environment variables:
#   SE_RESUME=1          keep existing work/tmp1..3 directories (default: wipe)
#   SE_FORCE=1           rebuild even when the output IPSW already exists
#   SE_PREVIEW_REPAIR=1  enable experimental PosterBoard switcher snapshot fix

set -euo pipefail

TOOLS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$TOOLS_DIR/.." && pwd)"
PATCHSRC="$REPO_ROOT/patchsrc"
WORK_ROOT="$REPO_ROOT/compatibility-16.6.1"
WORKSPACE="$WORK_ROOT/workspace"
IMAGE="$WORK_ROOT/SE1661Work.sparsebundle"

echo "iPhone SE 1st gen iOS 16.6.1 (20G81) IPSW Builder"
echo "=========================================="
echo ""

echo "Enter your sudo password when prompted"
sudo -v || exit 1

# The workspace sparsebundle keeps multi-GB scratch state outside the repo and
# is where flash.sh expects the finished IPSW.
if [[ ! -d "$IMAGE" ]]; then
    echo "Creating workspace sparsebundle: $IMAGE"
    mkdir -p "$WORK_ROOT"
    hdiutil create -size 64g -type SPARSEBUNDLE -fs "Journaled HFS+" \
        -volname "SE1661Work" "$IMAGE" >/dev/null
fi
mkdir -p "$WORKSPACE"
# shellcheck source=common.sh
source "$TOOLS_DIR/common.sh"   # mounts the sparsebundle; sets WORKSPACE/TMPDIR/DEVICE_DATA/LOG_DIR
cd "$WORKSPACE"

# Detach any DMGs this script attaches (also on failure), so an interrupted run
# never leaves stale mounts that block the next attempt.
detach_workspace_mounts() {
    local mp mount_table
    mount_table=$(/sbin/mount)
    for mp in rootfs15 rootfs16base rootfs16 rootfs16ipad cryptexOS cryptexApp; do
        if [[ "$mount_table" == *" on $WORKSPACE/$mp ("* ]]; then
            hdiutil detach -force "$WORKSPACE/$mp" >/dev/null 2>&1 \
                || sudo hdiutil detach -force "$WORKSPACE/$mp" >/dev/null 2>&1 \
                || true
        fi
    done
    return 0
}
trap detach_workspace_mounts EXIT
detach_workspace_mounts

# iOS 16.6.1 (20G81) configuration
SE_IPSW_NAME="iPhone_4.0_64bit_15.8.8_19H422_Restore.ipsw"
CUSTOM_IPSW="iPhone_4.0_64bit_16.6.1_20G81_Restore.ipsw"
IPAD_IPSW_NAME="iPad_64bit_TouchID_ASTC_16.6.1_20G81_Restore.ipsw"
IPHONE_IPSW_NAME="iPhone_4.7_P3_16.6.1_20G81_Restore.ipsw"
FS_NAME_IPHONE="096-57051-083.dmg"
CRYPTEX_NAME_IPHONE="096-56798-083.dmg"
FS_NAME_IPAD="096-56598-083.dmg"
CRYPTEX_OS_NAME_IPAD="096-57766-083.dmg"
CRYPTEX_APP_NAME_IPAD="096-57613-084.dmg"
RAMDISK_NAME="096-57758-083.dmg"
VERS="16.6.1"
BUILD="20G81"

# Look for an IPSW in the workspace, the repo root, or tools/.
resolve_ipsw() {
    local name="$1" dir
    for dir in "$WORKSPACE" "$REPO_ROOT" "$TOOLS_DIR"; do
        if [[ -f "$dir/$name" ]]; then
            printf '%s\n' "$dir/$name"
            return 0
        fi
    done
    return 1
}

missing=""
SE_IPSW="$(resolve_ipsw "$SE_IPSW_NAME")" || missing+="  - $SE_IPSW_NAME (iPhone SE 15.8.8, base)\n"
IPAD_IPSW="$(resolve_ipsw "$IPAD_IPSW_NAME")" || missing+="  - $IPAD_IPSW_NAME (iPad 5 16.6.1, donor)\n"
IPHONE_IPSW="$(resolve_ipsw "$IPHONE_IPSW_NAME")" || missing+="  - $IPHONE_IPSW_NAME (iPhone 8 16.6.1, base rootfs)\n"
if [[ -n "$missing" ]]; then
    {
        echo "Error: missing required IPSW(s):"
        printf '%b' "$missing"
        echo "Place them in $WORKSPACE (or the repo root / tools directory) and re-run."
        echo "Download links are listed in README.md."
    } >&2
    exit 1
fi

if [[ -f "$CUSTOM_IPSW" && ${SE_FORCE:-0} != 1 ]]; then
    echo "Custom restore IPSW already exists: $CUSTOM_IPSW"
    echo "Set SE_FORCE=1 to rebuild."
    echo "Tether restore it with turdus merula: https://sep.lol"
    exit 0
fi

# Bootstrap the tools used by this builder.
setup_tools() (
    if ! command -v python3 >/dev/null 2>&1; then
        echo "python3 is required for the audio driver port (patchsrc/audioport). Install it, then re-run." >&2
        exit 1
    fi
    mkdir -p bin
    # GitHub's HTTP/2 path occasionally drops connections; retry over HTTP/1.1.
    clone_repo() {
        local dest="$1"; shift
        rm -rf "$dest"
        if ! git clone "$@" "$dest"; then
            echo "git clone failed for $dest; retrying over HTTP/1.1..." >&2
            rm -rf "$dest"
            git -c http.version=HTTP/1.1 clone "$@" "$dest"
        fi
    }
    if [[ ! -x bin/iBootpatch2 ]]; then
        clone_repo ipad6-ipados18 -b ssv-patch https://github.com/crystall1nedev/ipad6-ipados18
        make -C ipad6-ipados18
        cp -v ipad6-ipados18/iBootpatch2 bin/iBootpatch2
        rm -rf ipad6-ipados18
    fi

    local scratch arch tool source
    scratch=$(mktemp -d "${TMPDIR:-/tmp}/se1-tools.XXXXXX")
    trap 'rm -rf -- "$scratch"' EXIT

    # GitHub's raw redirect (raw.githubusercontent.com) is blocked on some
    # networks; fall back to the contents API with a raw accept header.
    download_tool() {
        local name="$1" raw="$2" api="${3:-}"
        [[ ! -x "bin/$name" ]] || return 0
        rm -f "$scratch/$name"
        if ! curl -fL --retry 3 -o "$scratch/$name" "$raw"; then
            [[ -n "$api" ]] || return 1
            echo "Direct download failed for $name; retrying via GitHub API..." >&2
            curl -fL --retry 3 -H "Accept: application/vnd.github.raw" -o "$scratch/$name" "$api"
        fi
        install -m 0755 "$scratch/$name" "bin/$name"
    }

    arch=$(uname -m)
    download_tool img4 https://github.com/LukeZGD/Legacy-iOS-Kit/raw/refs/heads/main/bin/macos/img4 \
        "https://api.github.com/repos/LukeZGD/Legacy-iOS-Kit/contents/bin/macos/img4?ref=main"
    download_tool ldid "https://github.com/ProcursusTeam/ldid/releases/download/v2.1.5-procursus7/ldid_macosx_$arch"
    download_tool trustcache "https://github.com/CRKatri/trustcache/releases/download/v2.0/trustcache_macos_$arch"
    download_tool Kernel64Patcher https://github.com/edwin170/downr1n/raw/refs/heads/main/binaries/Darwin/Kernel64Patcher \
        "https://api.github.com/repos/edwin170/downr1n/contents/binaries/Darwin/Kernel64Patcher?ref=main"
    download_tool KPlooshFinder https://github.com/LukeZGD/Legacy-iOS-Kit/raw/refs/heads/main/bin/macos/KPlooshFinder \
        "https://api.github.com/repos/LukeZGD/Legacy-iOS-Kit/contents/bin/macos/KPlooshFinder?ref=main"

    if [[ ! -x bin/kerneldiff2 ]]; then
        curl -fL --retry 3 -o "$scratch/kerneldiff.c" https://gist.githubusercontent.com/pwnerblu/46021f9d633d579bf9e950f66679e37c/raw/93fc81591cfb4b04b5fab13144f68d877a42769d/kerneldiff.c
        gcc "$scratch/kerneldiff.c" -o "$scratch/kerneldiff2"
        install -m 0755 "$scratch/kerneldiff2" bin/kerneldiff2
    fi
    if [[ ! -x bin/apfs-tool ]]; then
        clone_repo "$scratch/libdmg-apfs" https://github.com/LukeZGD/libdmg-apfs
        make -C "$scratch/libdmg-apfs"
        install -m 0755 "$scratch/libdmg-apfs/build/apfs-tool" bin/apfs-tool
    fi
    if [[ ! -x bin/restored_external64_patcher ]]; then
        clone_repo "$scratch/restored_external64patcher" --recursive https://github.com/iSuns9/restored_external64patcher
        make -C "$scratch/restored_external64patcher"
        install -m 0755 "$scratch/restored_external64patcher/restored_external64_patcher" bin/restored_external64_patcher
    fi

    # Always rebuild the local patchers so patchsrc edits take effect.
    for source in "$PATCHSRC"/*.c; do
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

if [[ ${SE_RESUME:-0} != 1 ]]; then
    rm -rf work tmp1 tmp2 tmp3
    rm -f "$CUSTOM_IPSW"
fi

echo "Building iOS $VERS ($BUILD) for iPhone SE 1st gen"
echo "Workspace: $WORKSPACE"
echo ""

unzip -oq "$SE_IPSW" -d tmp1
unzip -oq "$IPHONE_IPSW" -d tmp2
rm -rf "tmp2/$CRYPTEX_NAME_IPHONE"
mkdir -p work
rm -f work/trustcache.raw
# Seed the trust cache from the stock iPhone 8 rootfs trust cache.
./bin/img4 -i "tmp2/Firmware/$FS_NAME_IPHONE.trustcache" -o work/trustcache.raw
# Always start from a pristine template image (4 MB download).
rm -f work/template.dmg
curl -fL --retry 3 -o work/template.dmg https://github.com/pwnerblu/extra-resources-ipad1/releases/download/1.0/template.dmg
hdiutil resize -size 12000m work/template.dmg
mkdir -p rootfs15 rootfs16base rootfs16
hdiutil attach -nobrowse -readonly "tmp1/098-68807-067.dmg" -mountpoint rootfs15
hdiutil attach -nobrowse -readonly "tmp2/$FS_NAME_IPHONE" -mountpoint rootfs16base
sudo hdiutil attach -nobrowse work/template.dmg -mountpoint rootfs16
sudo diskutil enableOwnership rootfs16
sudo mount -urw rootfs16
sudo rsync -a rootfs16base/ rootfs16/
hdiutil detach rootfs16base
# tmp2 is no longer needed (trust cache was extracted above); reclaim ~5 GB.
rm -rf "tmp2/$FS_NAME_IPHONE" tmp2
sudo find rootfs15 -ipath '*n69*' -type f -exec /bin/sh -c 'rel="${1#rootfs15/}"; mkdir -p "rootfs16/$(dirname "$rel")"; cp -an "$1" "rootfs16/$rel"' _ {} \;
sudo cp -av rootfs15/usr/share/firmware/wifi/* rootfs16/System/Library/DriverExtensions/com.apple.DriverKit-AppleBCMWLAN.dext/Firmware
# Audio: iOS 16's VirtualAudio dropped the SE's built-in routing database
# (the product-ID switch sends the SE to "Unknown product ID"), so every
# route is built with DSP chain 'none': no AGC on the mics, no speaker
# protection/limiter, and a generic -58..+12 dB volume curve. That is the
# low mic gain + overdriven speaker in upstream issue #6. Use the SE's own
# 15.8.8 plugin, which still has the SE routing database; all of its imports
# resolve against the iOS 16 shared cache. (Upstream PR #15.)
sudo rm -rf rootfs16/Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin
sudo cp -a rootfs15/Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin rootfs16/Library/Audio/Plug-Ins/HAL/
hdiutil detach rootfs15
rm -rf "tmp1/098-68807-067.dmg"

# Replace only the poster provider override; preserve the SE's other jetsam limits.
jetsam_dir="rootfs16/System/Library/LaunchDaemons"
poster_provider_key='Version4.Extension.Override.com\.apple\.posterkit\.provider'
poster_provider_limits=$(plutil -extract "$poster_provider_key" xml1 -expect dictionary -o - \
    "$jetsam_dir/com.apple.jetsamproperties.D20.plist")
for model in N69 N69u; do
    sudo plutil -replace "$poster_provider_key" -xml "$poster_provider_limits" \
        "$jetsam_dir/com.apple.jetsamproperties.$model.plist"
done

# Change the screen-class filter without renaming bundles or animation assets.
wallpaper_dir="rootfs16/Library/Wallpaper/Collections"
sudo plutil -replace logicalScreenClass -string '320w-568h@2x~iphone' \
    "$wallpaper_dir/iOS_16~iphone.wallpaperCollection/Wallpapers/7400.WWDC_2022-375w-667h@2x~iphone.wallpaper/Wallpaper.plist" \
    "$wallpaper_dir/Clownfish~iphone.wallpaperCollection/Wallpapers/7420.Clownfish-375w-667h@2x~iphone.wallpaper/Wallpaper.plist"

./bin/ldid -e rootfs16/System/Library/DriverExtensions/com.apple.DriverKit-AppleBCMWLAN.dext/com.apple.DriverKit-AppleBCMWLAN > work/ents.plist
./bin/wlanhax rootfs16/System/Library/DriverExtensions/com.apple.DriverKit-AppleBCMWLAN.dext/com.apple.DriverKit-AppleBCMWLAN work/dext.patch
./bin/ldid -Swork/ents.plist work/dext.patch
sudo cp -v work/dext.patch rootfs16/System/Library/DriverExtensions/com.apple.DriverKit-AppleBCMWLAN.dext/com.apple.DriverKit-AppleBCMWLAN
sudo chmod 755 rootfs16/System/Library/DriverExtensions/com.apple.DriverKit-AppleBCMWLAN.dext/com.apple.DriverKit-AppleBCMWLAN
sudo chown root:wheel rootfs16/System/Library/DriverExtensions/com.apple.DriverKit-AppleBCMWLAN.dext/com.apple.DriverKit-AppleBCMWLAN
# Fix emoji keyboard
sudo ln -sf /System/Library/Fonts/CoreAddition/AppleColorEmoji-160px.ttc rootfs16/System/Library/Fonts/Core/AppleColorEmoji.ttc
# Backboardd patches
./bin/backboarddpatcher rootfs16/usr/libexec/backboardd work/backboardd.patch
./bin/ldid -e rootfs16/usr/libexec/backboardd > work/ents.plist
./bin/ldid -Swork/ents.plist work/backboardd.patch
sudo cp -v work/backboardd.patch rootfs16/usr/libexec/backboardd
sudo chmod 755 rootfs16/usr/libexec/backboardd
sudo chown root:wheel rootfs16/usr/libexec/backboardd

unzip -oq "$IPAD_IPSW" -d tmp3
mkdir -p rootfs16ipad cryptexOS cryptexApp
hdiutil attach -nobrowse -readonly "tmp3/$FS_NAME_IPAD" -mountpoint rootfs16ipad
hdiutil attach -nobrowse -readonly "tmp3/$CRYPTEX_OS_NAME_IPAD" -mountpoint cryptexOS
hdiutil attach -nobrowse -readonly "tmp3/$CRYPTEX_APP_NAME_IPAD" -mountpoint cryptexApp
# Hm alright. Let's prep some kernel patching here.
# The 20G81 iPad 5 kernel is the same binary as 20G75 (same UUID and SHA-256),
# and audioport.py selects its profile by that UUID.
./bin/img4 -i tmp3/kernelcache.release.ipad6f -o work/kernel.raw
./bin/img4 -i tmp1/kernelcache.release.iphone8b -o work/kernel-SE.raw
./bin/pmuhax work/kernel.raw work/kernel.patch
./bin/kextport work/kernel.patch work/kernel-SE.raw work/kernel.patch2
python3 "$PATCHSRC/audioport.py" work/kernel.patch2 work/kernel-SE.raw work/kernel.patch2a
./bin/mthax work/kernel.patch2a work/kernel.patch3
./bin/Kernel64Patcher work/kernel.patch3 work/kernel.patch4 -e -h
# KPlooshFinder was the runtime AMFI bypass for the modified shared cache.
# We now resign the shared cache in dscpatch and register every modified /
# newly-added CDHash in work/trustcache.raw below, so AMFI boots intact.
# Keeping this call parked in case the trust-cache path needs a fallback.
#./bin/KPlooshFinder work/kernel.patch4 work/kernel.patch5
./bin/kerneldiff2 work/kernel.raw work/kernel.patch4 work/kernel.diff
#./bin/kerneldiff2 work/kernel.raw work/kernel.patch5 work/kernel.diff2
./bin/img4 -i tmp3/kernelcache.release.ipad6f -o tmp1/kernelcache.release.iphone8b -T krnl -P work/kernel.diff
#./bin/img4 -i tmp3/kernelcache.release.ipad6f -o tmp1/kernelcache.release.iphone8c -T krnl -P work/kernel.diff2
# Done with that. Can now prep Cryptex
sudo rm -rf rootfs16/System/Cryptexes/OS
sudo rm -rf rootfs16/System/Cryptexes/App
sudo mkdir -p rootfs16/System/Cryptexes/OS
sudo mkdir -p rootfs16/System/Cryptexes/App
sudo rsync -a cryptexOS/ rootfs16/System/Cryptexes/OS/
sudo rsync -a cryptexApp/ rootfs16/System/Cryptexes/App/
sudo mv -v rootfs16/System/Cryptexes/OS/System/Library/Caches/com.apple.dyld rootfs16/System/Library/Caches
hdiutil detach cryptexOS
hdiutil detach cryptexApp
# Now, copy the H6ISP and fix Graphics.
sudo cp -a rootfs16ipad/System/Library/PrivateFrameworks/H6ISPServices.framework rootfs16/System/Library/PrivateFrameworks
sudo cp -a rootfs16ipad/System/Library/Extensions/AGXMetalA9.bundle rootfs16/System/Library/Extensions

for model in N69 N69u; do
    camera_config="rootfs16/System/Library/PrivateFrameworks/CMCapture.framework/$model"
    camera_setup="$camera_config/CameraSetup.plist"
    vis_config=TuningParameters.Common.VideoStabilization

    sudo plutil -replace AVCaptureDevices.0.stillImageNoiseReductionAndFusionScheme \
        -integer 1 "$camera_config/AVCaptureSession.plist" || exit 1

    for key in TuningParameters.Common "$vis_config"; do
        if ! plutil -extract "$key" raw -expect dictionary -o /dev/null "$camera_setup" >/dev/null 2>&1; then
            sudo plutil -insert "$key" -dictionary "$camera_setup" || exit 1
        fi
    done
    sudo plutil -replace "$vis_config.Version" -integer 2 "$camera_setup" || exit 1
done

hdiutil detach rootfs16ipad
rm -rf "tmp3/$FS_NAME_IPAD" "tmp3/$CRYPTEX_OS_NAME_IPAD" "tmp3/$CRYPTEX_APP_NAME_IPAD"

# Patch DSC. Needed for multiple functionality fixes. -H writes the new
# ad-hoc CDHash of every CodeDirectory in the subcache so we can feed them
# straight into the trust cache below.
#
# Reviewed 16.6.1 (20G81) layout (iPad 5 CryptexOS):
#   .05 libTelephonyUtilDynamic + companion model getter (.13 reads it)
#   .09 PhotosFormats (+ .27.dylddata), TipsCore, NanoRegistry, AVFAudio, AVFCapture
#   .11 Sleep
#   .13 libBasebandCapabilities (RFS; reads .05 sibling)
#   .15 libAudioDSP (SE voice-processor tunings, upstream PR #15)
#   .23 CameraUI (--ui-repair-16.6.1)
#   .31 libAudioIssueDetector
#   .37 PridePoster (--ui-repair-16.6.1; reads .01 sibling)
#   .19 PosterBoard (--preview-repair-16.6.1, experimental, opt-in only)
DSC_SUBCACHES=(05 09 11 13 15 23 31 37)
if [[ ${SE_PREVIEW_REPAIR:-0} == 1 ]]; then
    echo "Note: SE_PREVIEW_REPAIR=1 -> enabling experimental PosterBoard (.19) switcher fix"
    DSC_SUBCACHES+=(19)
fi
DSC_CDHASH_ARGS=()
for DSC_SUBCACHE in "${DSC_SUBCACHES[@]}"; do
    dsc_flag=""
    case "$DSC_SUBCACHE" in
        23|37) dsc_flag="--ui-repair-16.6.1" ;;
        19) dsc_flag="--preview-repair-16.6.1" ;;
    esac
    if [[ -n "$dsc_flag" ]]; then
        ./bin/dscpatch "rootfs16/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64.$DSC_SUBCACHE" \
            "work/dyld$DSC_SUBCACHE" "$dsc_flag" -H "work/dyld$DSC_SUBCACHE.cdhash"
    else
        ./bin/dscpatch "rootfs16/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64.$DSC_SUBCACHE" \
            "work/dyld$DSC_SUBCACHE" -H "work/dyld$DSC_SUBCACHE.cdhash"
    fi
    sudo mv -v "work/dyld$DSC_SUBCACHE" \
        "rootfs16/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64.$DSC_SUBCACHE"
    DSC_CDHASH_ARGS+=(-H "work/dyld$DSC_SUBCACHE.cdhash")
done
sudo chown root:wheel rootfs16/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64*
sudo chmod 755 rootfs16/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64*

# ---- Trust cache: cover every modified / newly-added binary -----------------
# work/trustcache.raw was seeded from the stock iPhone 8 16.6.1 rootfs trust
# cache at the top of this script. Everything new on this rootfs — the
# flattened cryptex OS and App trees, iPad-sourced frameworks, N69-only files
# pulled from the SE 15.8.8 rootfs, the restored 15.8.8 VirtualAudio.plugin
# (upstream PR #15), the binaries we resigned (BCMWLAN dext, backboardd), and
# the just-patched dyld_shared_cache subcaches — gets its CDHash appended here
# so AMFI boots with the stock trust posture. This is what lets us retire the
# KPlooshFinder runtime patch above.
#
# Merge the iPad cryptex trust caches wholesale: each already carries the
# CDHashes for every Mach-O inside that cryptex tree, so we avoid rehashing
# thousands of untouched binaries.
if [[ -f "tmp3/Firmware/$CRYPTEX_OS_NAME_IPAD.trustcache" ]]; then
    ./bin/img4 -i "tmp3/Firmware/$CRYPTEX_OS_NAME_IPAD.trustcache" -o work/cryptexOS.trustcache
    ./bin/tcrawappend work/trustcache.raw -m work/cryptexOS.trustcache
else
    echo "warning: iPad OS cryptex trust cache missing; cryptex Mach-O hashes will not be merged" >&2
fi
if [[ -f "tmp3/Firmware/$CRYPTEX_APP_NAME_IPAD.trustcache" ]]; then
    ./bin/img4 -i "tmp3/Firmware/$CRYPTEX_APP_NAME_IPAD.trustcache" -o work/cryptexApp.trustcache
    ./bin/tcrawappend work/trustcache.raw -m work/cryptexApp.trustcache
else
    echo "warning: iPad App cryptex trust cache missing; cryptex Mach-O hashes will not be merged" >&2
fi

# Collect every other code object that must be trusted. The stock trustcache
# CLI only ingests Mach-O files, so we gather candidates first and filter by
# magic before handing anything over.
: > work/trust_candidates.list
sudo find rootfs16/System/Library/PrivateFrameworks/H6ISPServices.framework -type f >> work/trust_candidates.list
sudo find rootfs16/System/Library/Extensions/AGXMetalA9.bundle -type f >> work/trust_candidates.list
sudo find rootfs16 -ipath '*n69*' -type f >> work/trust_candidates.list
sudo find rootfs16/Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin -type f >> work/trust_candidates.list
echo rootfs16/System/Library/DriverExtensions/com.apple.DriverKit-AppleBCMWLAN.dext/com.apple.DriverKit-AppleBCMWLAN >> work/trust_candidates.list
echo rootfs16/usr/libexec/backboardd >> work/trust_candidates.list

: > work/trust_macho.list
sudo bash -c '
while IFS= read -r f; do
    [[ -f "$f" ]] || continue
    magic=$(head -c 4 "$f" 2>/dev/null | od -An -tx1 | tr -d " \n")
    case "$magic" in
        cffaedfe|cefaedfe|cafebabe|bebafeca) printf "%s\n" "$f" ;;
    esac
done < work/trust_candidates.list
' >> work/trust_macho.list
sort -u -o work/trust_macho.list work/trust_macho.list

# Chunked append — keep each invocation well under ARG_MAX on a worst-case
# N69/N69u sweep from the SE 15 rootfs.
if [[ -s work/trust_macho.list ]]; then
    xargs -n 50 sudo ./bin/trustcache append -f 1 work/trustcache.raw < work/trust_macho.list
fi

# dyld subcache CDHashes (produced above via dscpatch -H).
./bin/tcrawappend work/trustcache.raw -f 1 "${DSC_CDHASH_ARGS[@]}"

./bin/img4 -i work/trustcache.raw -o tmp1/Firmware/098-68807-067.dmg.trustcache -A -T trst
# All done with the iPad stuff.
sudo hdiutil detach rootfs16
hdiutil convert -format ULFO -o tmp1/098-68807-067.dmg work/template.dmg
rm -rf work/template.dmg
asr imagescan --source tmp1/098-68807-067.dmg
# Patch restore ramdisk and prep restores, copy iPad 5 SEPfw
cp -v tmp3/Firmware/all_flash/sep-firmware.j72t.RELEASE.im4p tmp1/Firmware/all_flash/sep-firmware.n69.RELEASE.im4p
cp -v tmp3/Firmware/all_flash/sep-firmware.j72s.RELEASE.im4p tmp1/Firmware/all_flash/sep-firmware.n69u.RELEASE.im4p
./bin/img4 -i "tmp3/$RAMDISK_NAME" -o work/ramdisk.raw
rm -rf tmp3
# bbupdate fix
./bin/apfs-tool work/ramdisk.raw extract usr/lib/libTelephonyUtilDynamic.dylib work/libTelephonyUtilDynamic.dylib
./bin/bbupdaterpatch work/libTelephonyUtilDynamic.dylib work/libTelephonyUtilDynamic.patch
./bin/ldid -S work/libTelephonyUtilDynamic.patch
./bin/apfs-tool work/ramdisk.raw rm usr/lib/libTelephonyUtilDynamic.dylib
./bin/apfs-tool work/ramdisk.raw add work/libTelephonyUtilDynamic.patch usr/lib/libTelephonyUtilDynamic.dylib
./bin/apfs-tool work/ramdisk.raw chmod 755 usr/lib/libTelephonyUtilDynamic.dylib
# restored_external
./bin/apfs-tool work/ramdisk.raw extract usr/local/bin/restored_external work/restored_external
./bin/restored_external64_patcher work/restored_external work/restored_patch
./bin/ldid -e work/restored_external > work/ents.plist
./bin/ldid -Swork/ents.plist work/restored_patch
./bin/apfs-tool work/ramdisk.raw rm usr/local/bin/restored_external
./bin/apfs-tool work/ramdisk.raw add work/restored_patch usr/local/bin/restored_external
./bin/apfs-tool work/ramdisk.raw chmod 755 usr/local/bin/restored_external
./bin/img4 -i work/ramdisk.raw -o tmp1/098-68700-067.dmg -A -T rdsk
# Finish up!
./bin/img4 -i tmp1/Firmware/all_flash/iBoot.n69.RELEASE.im4p -o work/iBoot.dec -k ad86b28172e561c8694035de80e93ba2d4fa9cc3dcb390afeaa991dcb4310103ddfe49b69d5edad2d3989585d73c74b2
./bin/img4 -i tmp1/Firmware/all_flash/iBoot.n69u.RELEASE.im4p -o work/iBoot-n69u.dec -k b35d235c6677fb5553c1eca51207a8be6b3930cddbf2296a488cae37e5f00bfefaed17eb241114d5fed913267ea12a29
./bin/iBootpatch2 -R -i work/iBoot.dec -o work/iBoot.patch
./bin/iBootpatch2 -R -i work/iBoot-n69u.dec -o work/iBoot-n69u.patch
./bin/img4 -i work/iBoot.patch -o tmp1/Firmware/all_flash/iBoot.n69.RELEASE.im4p -A -T ibot
./bin/img4 -i work/iBoot-n69u.patch -o tmp1/Firmware/all_flash/iBoot.n69u.RELEASE.im4p -A -T ibot
rm -rf work
sudo plutil -replace ProductBuildVersion -string "$BUILD" tmp1/BuildManifest.plist
sudo plutil -replace ProductVersion -string "$VERS" tmp1/BuildManifest.plist
#sudo plutil -replace BuildIdentities.0.Manifest.KernelCache.Info.Path -string kernelcache.release.iphone8c tmp1/BuildManifest.plist
#sudo plutil -replace BuildIdentities.1.Manifest.KernelCache.Info.Path -string kernelcache.release.iphone8c tmp1/BuildManifest.plist
(cd tmp1 && zip -0 -q -r "../$CUSTOM_IPSW" *)
rm -rf tmp1

python3 - "$CUSTOM_IPSW" <<'PY'
import plistlib
import sys
import zipfile
with zipfile.ZipFile(sys.argv[1]) as archive:
    manifest = plistlib.loads(archive.read("BuildManifest.plist"))
assert manifest["ProductVersion"] == "16.6.1", manifest["ProductVersion"]
assert manifest["ProductBuildVersion"] == "20G81", manifest["ProductBuildVersion"]
assert "iPhone8,4" in manifest["SupportedProductTypes"], manifest["SupportedProductTypes"]
print("Verified restore bundle: iPhone SE, iOS 16.6.1 (20G81)")
PY

echo ""
echo "Restore bundle created: $CUSTOM_IPSW"
echo "Next: flash it with ./tools/flash.sh (turdus merula: https://sep.lol)"
exit 0
