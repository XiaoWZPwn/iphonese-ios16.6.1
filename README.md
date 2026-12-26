# iphonese-ios16.6.1
iOS 16.6.1, on a 4-inch iPhone!

And no, this is not for iPhone 5S.

This creates a custom iOS 16.6.1 restore IPSW for iPhone SE 1st generation for tether upgrading unofficially.

# Requirements

A Mac/Hackintosh on a modern macOS version (preferably, macOS 12 and up).

At least 30-40GB of free space.

`python3` (used by the audio driver port, the one shipped with macOS / Xcode Command Line Tools is fine).

Common sense.

**Note**: The `compatibility-16.6.1` working directory will be automatically created when you run the scripts.

# IPSWs needed

[iPhone SE 15.8.8 IPSW](https://updates.cdn-apple.com/2025FallFCS/fullrestores/122-77321/C113B49D-5014-4DEA-9C43-9AA3D772355B/iPhone_4.0_64bit_15.8.8_19H422_Restore.ipsw)

## iOS 16.6.1

[iPhone 8 16.6.1 IPSW](https://updates.cdn-apple.com/2024FallFCS/fullrestores/062-25401/5BD07275-EB3D-4E4B-8D8F-B7F7D1A4C5EA/iPhone_4.7_P3_16.6.1_20G81_Restore.ipsw)

[iPad 5 16.6.1 IPSW](https://updates.cdn-apple.com/2024FallFCS/fullrestores/062-25347/42D86C74-DC48-4D1B-8F6E-E0BEEB52C32E/iPad_64bit_TouchID_ASTC_16.6.1_20G81_Restore.ipsw)

Place these inside the downloaded repo.

# Usage

## Quick Start

Simply double-click `Start.command` and follow the menu:

1. Build custom IPSW
2. Flash device (generates boot scripts)
3. Boot device (normal)
4. Boot device (rootless jailbreak)
5. Boot device (rootful jailbreak)

## Manual Usage

Assuming all IPSWs are present:

```bash
# Build custom IPSW
./tools/build.sh

# Flash to device (WARNING: Erases all data!)
./tools/flash.sh

# After flashing, device-specific boot scripts will be generated:
# - boot-iPhone8,4-<ECID>.command         (normal boot)
# - boot-iPhone8,4-<ECID>-rootless.command (rootless jailbreak)
# - boot-iPhone8,4-<ECID>-rootful.command  (rootful jailbreak)
```

# Jailbreak Modes

## Rootless (Recommended)
- Tweaks installed in `/var/jb/`
- System partition stays read-only
- Safer and more stable
- Compatible with modern tweaks

## Rootful
- Tweaks installed in `/`
- System partition writable
- Higher privileges, higher risk
- Better compatibility with old tweaks

# What works

- Baseband (cellular functionality NOT fully tested)
- Camera (thanks to [awazustamin](https://github.com/awazustamin))
- Wallpaper (Pride wallpaper GPU fix)
- Jailbreaking (palera1n rootless/rootful)
- Flashlight
- Bluetooth
- Device audio (speaker)
- Wi-Fi
- Apple services (App Store, iCloud, FaceTime)
- SEP
- Touch ID

# What does not work

- Health App (missing runtime frameworks)
- Watch App (missing runtime frameworks)  
- Astronomy Wallpapers (extension fails to launch)

These cannot be fixed due to missing runtime bindings from the shared cache.

# After Flashing

After successfully flashing, the tool generates device-specific boot scripts. Use them every time you reboot:

```bash
# For normal boot (no jailbreak)
./boot-iPhone8,4-<your-ECID>.command

# For rootless jailbreak (recommended)
./boot-iPhone8,4-<your-ECID>-rootless.command

# For rootful jailbreak (advanced users)
./boot-iPhone8,4-<your-ECID>-rootful.command
```

**First time jailbreaking:** After boot, open palera1n Loader on device and install Sileo.

# Important Notes

- This is a **tethered** setup. You need a computer to boot after every reboot.
- **Backup your data** before flashing. The restore process erases everything.
- This is experimental. Do not use on your main device.
- Health, Watch, and Astronomy wallpapers will not work (technical limitation).

# Credits

- [pwnerblu](https://github.com/pwnerblu) - Original project creator
- [awazustamin](https://github.com/awazustamin) - Camera and wallpaper fixes
- [palera1n team](https://palera.in) - Jailbreak tool
- [turdus merula team](https://sep.lol) - Tethered boot tool

# Links

- Original project: https://github.com/pwnerblu/iphonese-ios16
- turdus merula: https://sep.lol
- palera1n: https://palera.in
- iOS firmware: https://ipsw.me
