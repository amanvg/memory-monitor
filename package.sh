#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p dist
work=$(mktemp -d "$PWD/dist/build.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
setup="$work/Memory Monitor Setup.app"
resources="$setup/Contents/Resources"
mkdir -p "$setup/Contents/MacOS" "$resources"
sh build.sh "$work"
cp Setup/Info.plist "$setup/Contents/"
cp AppLens.icns "$resources/"
ditto -c -k --norsrc --keepParent "$work/Memory Monitor.app" "$resources/Monitor.zip"
swiftc -target arm64-apple-macosx14.0 -O Setup/*.swift -o "$setup/Contents/MacOS/Setup"
codesign --force --sign - "$setup"
codesign --verify --strict "$setup"
ditto -c -k --norsrc --keepParent "$setup" "$work/Memory-Monitor-Setup.zip"
mv "$work/Memory-Monitor-Setup.zip" dist/
(cd dist && shasum -a 256 Memory-Monitor-Setup.zip > SHA256SUMS.txt)
