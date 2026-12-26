#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
work=$(mktemp -d "${TMPDIR:?}/memory-test.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
ditto -x -k dist/Memory-Monitor-Setup.zip "$work"
setup="$work/Memory Monitor Setup.app"
codesign --verify --strict "$setup"
swiftc Setup/Install.swift Tests/SetupTest.swift -o "$work/test"
"$work/test" "$setup"
