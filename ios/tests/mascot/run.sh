#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Sources/MascotCore" "$tmp/Tests/MascotCoreTests"
cp "$here/Package.swift" "$tmp/"
cp "$here/../../SaveMoneyKid/PiggyMotion.swift" "$tmp/Sources/MascotCore/"
cp "$here/PiggyMotionTests.swift" "$tmp/Tests/MascotCoreTests/"
"${SWIFT:-swift}" test --package-path "$tmp"
