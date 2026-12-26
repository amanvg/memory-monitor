import AppKit

func quitTarget(path: String, pids: Set<pid_t>) -> NSRunningApplication? {
    NSWorkspace.shared.runningApplications.first {
        pids.contains($0.processIdentifier) && !$0.isTerminated &&
        $0.activationPolicy == .regular && $0.bundleURL?.path == path
    }
}

@MainActor func confirmQuit(_ target: NSRunningApplication, name: String) {
    let alert = NSAlert()
    alert.messageText = "Quit \(name)?"
    alert.informativeText = "This will ask \(name) to quit normally. Active tasks may stop."
    alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
    alert.addButton(withTitle: "Quit").hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn, !target.isTerminated else { return }
    if !target.terminate() {
        let error = NSAlert()
        error.messageText = "Couldn’t request that \(name) quit."
        error.informativeText = "Try quitting from the app’s own menu."
        error.runModal()
    }
}
