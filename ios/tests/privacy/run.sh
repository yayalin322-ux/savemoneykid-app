#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Sources/PrivacyCore" "$tmp/Tests/PrivacyCoreTests"
cp "$here/Package.swift" "$tmp/"
cp "$here/../../SaveMoneyKid/AppearanceMode.swift" "$here/../../SaveMoneyKid/AppLockState.swift" "$here/../../SaveMoneyKid/AppPasscodePolicy.swift" "$tmp/Sources/PrivacyCore/"
cp "$here/"*Tests.swift "$tmp/Tests/PrivacyCoreTests/"
"${SWIFT:-swift}" test --package-path "$tmp"
