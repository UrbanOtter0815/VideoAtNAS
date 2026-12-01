#!/bin/bash
# Build only the SMB framework and its C dependency to isolate dependency errors.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p Build
exec > >(tee Build/Build20-smb.log) 2>&1
bash Scripts/check-dependencies.sh appletvsimulator
xcodebuild -project VideoAtNAS.xcodeproj -target AMSMB2 -configuration Debug \
  -sdk appletvsimulator CODE_SIGNING_ALLOWED=NO \
  SYMROOT="$PWD/Build/SMBProducts" OBJROOT="$PWD/Build/SMBIntermediates" build
