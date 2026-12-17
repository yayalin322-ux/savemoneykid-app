#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Sources/MemberContract" "$tmp/Tests/MemberContractTests"
cp "$here/Package.swift" "$tmp/"
cp "$here/../../SaveMoneyKid/"{MemberAccountContract,MemberProfileDraft,MemberNativeWire,MemberDeviceClaims}.swift "$tmp/Sources/MemberContract/"
cp "$here/"*Tests.swift "$tmp/Tests/MemberContractTests/"
"${SWIFT:-swift}" test --package-path "$tmp"
