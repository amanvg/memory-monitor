#!/bin/sh
set -eu
app="$HOME/Applications/Memory Monitor.app"
codesign --verify "$app"
open "$app"
sleep 4
swift -e 'import AppKit
let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "local.applens.monitor").first!.processIdentifier
let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly,kCGNullWindowID) as! [[String:Any]]
let visible = windows.filter { $0["kCGWindowOwnerPID"] as? Int32 == pid && $0["kCGWindowLayer"] as? Int == 0 }
precondition(!visible.isEmpty)
print("Memory Monitor visible",visible.first!["kCGWindowBounds"]!)'
