#!/usr/bin/env python3
"""Copy SE-only donor files, preserving files supplied by the iOS 16 base.

Compare against the base image so retries also replace incomplete donor copies.
Abort on a copy failure instead of letting find hide the failing cp exit code.
"""
import os
from pathlib import Path
import subprocess

donor = Path("rootfs15")
base = Path("rootfs16base")
target = Path("rootfs16")
for directory, _, files in os.walk(donor):
    for name in files:
        source = Path(directory) / name
        if "n69" not in str(source).lower() or source.is_symlink():
            continue
        relative = source.relative_to(donor)
        original = base / relative
        if original.exists() or original.is_symlink():
            continue
        destination = target / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(["/bin/cp", "-av", str(source), str(destination)], check=True)
