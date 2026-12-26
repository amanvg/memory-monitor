#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="${1:-$HOME/Applications}/Memory Monitor.app"
if [ -e "$app" ] && [ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" != local.applens.monitor ]; then exit 1; fi
swiftc -target arm64-apple-macosx14.0 -O Core.swift Sampler.swift Memory.swift Wave.swift Quit.swift App.swift -o AppLens
if [ ! -f AppLens.icns ] || [ Icon.swift -nt AppLens.icns ]; then
    swift Icon.swift
    iconutil -c icns AppLens.iconset
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp AppLens.icns "$app/Contents/Resources/"
cp Info.plist "$app/Contents/Info.plist"
mv AppLens "$app/Contents/MacOS/Memory Monitor"
codesign --force --sign - "$app"
