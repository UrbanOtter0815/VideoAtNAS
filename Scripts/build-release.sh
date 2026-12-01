#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p Build
exec > >(tee Build/Build53-release.log) 2>&1
if ! command -v xcodebuild >/dev/null; then
  echo "Für den tvOS-Build ist ein Mac mit vollständigem Xcode erforderlich." >&2
  exit 1
fi
bash Scripts/check-dependencies.sh appletvos
bash Tests/run-tests.sh
xcodebuild -project VideoAtNAS.xcodeproj -scheme VideoAtNAS -configuration Release \
  -onlyUsePackageVersionsFromResolvedFile \
  -destination 'generic/platform=tvOS' -archivePath Build/VideoAtNAS-Build53.xcarchive \
  -allowProvisioningUpdates archive
printf '\nArchiv: Build/VideoAtNAS-Build53.xcarchive\nBuild-Protokoll: Build/Build53-release.log\nZum Installieren auf Apple TV in Xcode das Gerät auswählen und Run drücken.\n'
