#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v xcrun >/dev/null; then
  echo "Diese Swift-Tests benötigen macOS und Xcode Command Line Tools." >&2
  exit 1
fi
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT
xcrun swiftc -swift-version 5 -parse-as-library Sources/Models.swift Sources/Storage.swift Tests/Main.swift -lsqlite3 -o "$TEST_DIR/CoreTests"
"$TEST_DIR/CoreTests"
xcrun swiftc -swift-version 5 -parse-as-library Sources/Models.swift Sources/TMDB.swift Tests/TMDBSearch.swift -o "$TEST_DIR/TMDBSearchTests"
"$TEST_DIR/TMDBSearchTests"
