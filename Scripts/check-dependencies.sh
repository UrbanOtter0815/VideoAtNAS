#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for required in \
  Vendor/AMSMB2/AMSMB2/AMSMB2.swift \
  Vendor/AMSMB2/Dependencies/libsmb2/lib/init.c \
  Vendor/AMSMB2/Dependencies/libsmb2/include/module.modulemap \
  Vendor/AMSMB2/Dependencies/libsmb2/include/apple/config.h; do
  if [ ! -f "$required" ]; then
    echo "Unvollständiges Projekt: $required fehlt. Bitte das gesamte ZIP in einen neuen Ordner entpacken." >&2
    exit 1
  fi
done
for required in Vendor/KSPlayer/Package.swift Vendor/KSPlayer/Sources/KSPlayer/MEPlayer/KSMEPlayer.swift; do
  if [ ! -f "$required" ]; then
    echo "Unvollständiges Projekt: $required fehlt." >&2
    exit 1
  fi
done
echo "PASS: AMSMB2-/libsmb2- und KSPlayer-Quellen vorhanden."
echo "Beim ersten Xcode-Build wird FFmpegKit 6.1.3 über Swift Package Manager geladen (Internet erforderlich)."
if ! command -v xcrun >/dev/null; then
  echo "C-Modulprüfung nicht ausgeführt: benötigt macOS/Xcode und ein tvOS-SDK."
  exit 0
fi
/usr/bin/python3 Tests/test_framework_identifiers.py
CHECK_SDK="${1:-appletvos}"
CHECK_ROOT="$PWD/Vendor/AMSMB2/Dependencies/libsmb2"
CHECK_SDK_PATH="$(xcrun --sdk "$CHECK_SDK" --show-sdk-path)"
if [ "$CHECK_SDK" = "appletvsimulator" ]; then
  CHECK_ARCH="$(uname -m)"
  CHECK_TRIPLE="$CHECK_ARCH-apple-tvos17.0-simulator"
else
  CHECK_TRIPLE="arm64-apple-tvos17.0"
fi
CHECK_TEMP="$(mktemp -d)"
trap 'rm -rf "$CHECK_TEMP"' EXIT
xcrun --sdk "$CHECK_SDK" swiftc -swift-version 5 -typecheck \
  -target "$CHECK_TRIPLE" -sdk "$CHECK_SDK_PATH" \
  -module-cache-path "$CHECK_TEMP/ModuleCache" \
  -I "$CHECK_ROOT/include" \
  -Xcc "-fmodule-map-file=$CHECK_ROOT/include/module.modulemap" \
  -Xcc "-I$CHECK_ROOT/include" -Xcc "-I$CHECK_ROOT/include/apple" \
  -Xcc "-I$CHECK_ROOT/include/smb2" -Xcc "-I$CHECK_ROOT/lib" \
  Tests/SMB2ImportCheck.swift
echo "PASS: C-Modul SMB2 mit $CHECK_SDK kompiliert/importiert."
