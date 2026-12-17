#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Sources/SettingsCore" "$tmp/Tests/SettingsCoreTests"
cp "$here/Package.swift" "$tmp/"
cp "$here/../../SaveMoneyKid/SettingsArea.swift" "$tmp/Sources/SettingsCore/"
cp "$here/SettingsAreaTests.swift" "$tmp/Tests/SettingsCoreTests/"
"${SWIFT:-swift}" test --package-path "$tmp"
