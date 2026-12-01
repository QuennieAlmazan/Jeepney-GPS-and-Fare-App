#!/usr/bin/env python3
"""Fail closed when a release APK does not contain its configured Geoapify key.

Only reports presence, never the key. Checks every compiled Dart architecture.
"""
import argparse
import json
from pathlib import Path
import sys
import zipfile


def verify(apk, defines):
    key = json.loads(defines.read_text(encoding="utf-8-sig")).get("GEOAPIFY_API_KEY", "")
    if not isinstance(key, str) or not key.strip() or key.startswith("YOUR_"):
        raise ValueError("Geoapify build configuration is missing or a placeholder.")
    with zipfile.ZipFile(apk) as archive:
        binaries = [name for name in archive.namelist() if name.endswith("/libapp.so")]
        if not binaries:
            raise ValueError("APK contains no release Dart binaries.")
        for binary in binaries:
            data = archive.read(binary)
            if not any(key.encode(encoding) in data for encoding in ("utf-8", "utf-16-le")):
                raise ValueError("APK is missing the configured Geoapify key. Rebuild with Dart defines.")
    print(f"Verified {apk.name}: Geoapify key included in {len(binaries)} architecture(s). Key not displayed.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--defines", type=Path, default=Path(__file__).resolve().parent.parent / ".dart_defines.json")
    args = parser.parse_args()
    try:
        verify(args.apk, args.defines)
    except (ValueError, OSError, zipfile.BadZipFile):
        print("APK verification failed: configured Geoapify key is missing, invalid, or not embedded. Do not upload this APK.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
