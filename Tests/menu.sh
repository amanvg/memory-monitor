#!/bin/sh
set -eu
app="$HOME/Applications/Memory Monitor.app"
codesign --verify "$app"
test "$(plutil -extract LSUIElement raw "$app/Contents/Info.plist")" = true
swift -e 'import AppKit
let app = NSRunningApplication.runningApplications(withBundleIdentifier: "local.applens.monitor").first!
precondition(app.localizedName == "Memory Monitor")
precondition(app.activationPolicy == .accessory)
let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly,kCGNullWindowID) as! [[String:Any]]
let owned = windows.filter { $0["kCGWindowOwnerPID"] as? Int32 == app.processIdentifier }
for window in owned { print(window["kCGWindowNumber"]!, window["kCGWindowLayer"]!, window["kCGWindowBounds"]!) }
precondition(!owned.contains { ($0["kCGWindowLayer"] as? Int) == 0 })
if CommandLine.arguments.contains("closed") {
    guard owned.isEmpty else { print("Panel stayed open"); exit(1) }
}
if CommandLine.arguments.contains("panel") {
    precondition(owned.contains { ($0["kCGWindowLayer"] as? Int ?? 0) >= 20 })
}
print("Dock hidden; no main window")' "${1:-default}"
