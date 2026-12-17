#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Sources/DeletionCore" "$tmp/Tests/DeletionCoreTests"
cp "$here/Package.swift" "$tmp/"
cp "$here/../../SaveMoneyKid/AccountDeletionPresentation.swift" "$tmp/Sources/DeletionCore/"
cp "$here/AccountDeletionStatusTests.swift" "$tmp/Tests/DeletionCoreTests/"
"${SWIFT:-swift}" test --package-path "$tmp"
