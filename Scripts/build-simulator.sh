#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p Build
exec > >(tee Build/Build53-simulator.log) 2>&1
bash Scripts/check-dependencies.sh appletvsimulator
SIMULATOR_ARCH="$(uname -m)"
case "$SIMULATOR_ARCH" in
  arm64|x86_64) ;;
  *) echo "Unsupported simulator architecture: $SIMULATOR_ARCH" >&2; exit 1 ;;
esac
xcodebuild -project VideoAtNAS.xcodeproj -scheme VideoAtNAS -configuration Debug \
  -onlyUsePackageVersionsFromResolvedFile \
  -sdk appletvsimulator -destination 'generic/platform=tvOS Simulator' \
  -derivedDataPath Build/Simulator CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES ARCHS="$SIMULATOR_ARCH" build
