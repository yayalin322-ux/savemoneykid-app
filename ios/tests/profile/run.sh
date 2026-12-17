#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Sources/ProfileCore" "$tmp/Tests/ProfileCoreTests"
cp "$here/Package.swift" "$tmp/"
cp "$here/../../SaveMoneyKid/MemberProfileDraft.swift" "$tmp/Sources/ProfileCore/"
cp "$here/MemberProfileDraftTests.swift" "$tmp/Tests/ProfileCoreTests/"
"${SWIFT:-swift}" test --package-path "$tmp"
