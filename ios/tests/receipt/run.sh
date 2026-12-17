#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Sources/ReceiptCore" "$tmp/Tests/ReceiptCoreTests"
cp "$here/Package.swift" "$tmp/"
cp "$here/../../SaveMoneyKid/ReceiptQR.swift" "$tmp/Sources/ReceiptCore/"
cp "$here/ReceiptQRTests.swift" "$here/mof-qr-examples.json" "$tmp/Tests/ReceiptCoreTests/"
"${SWIFT:-swift}" test --package-path "$tmp"
