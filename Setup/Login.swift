import AppKit

@MainActor func addLoginItem() -> Bool {
    let script = NSAppleScript(source: """
        set appPath to POSIX path of (path to home folder) & "Applications/Memory Monitor.app"
        tell application "System Events"
            if not (exists login item "Memory Monitor") then
                make login item at end with properties {path:appPath, hidden:false}
            end if
            return (path of login item "Memory Monitor") is appPath
        end tell
        """)
    var error: NSDictionary?
    let result = script?.executeAndReturnError(&error)
    return error == nil && result?.booleanValue == true
}
