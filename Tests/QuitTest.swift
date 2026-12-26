import AppKit

@main struct QuitTest {
    static func main() {
        let path = NSHomeDirectory() + "/Applications/Memory Monitor.app"
        let app = NSRunningApplication.runningApplications(withBundleIdentifier: "local.applens.monitor").first!
        precondition(app.bundleURL?.path == path)
        let pid = app.processIdentifier
        precondition(quitTarget(path: path, pids: []) == nil)
        precondition(quitTarget(path: path + ".other", pids: [pid]) == nil)
        precondition(app.activationPolicy == .accessory)
        precondition(quitTarget(path: path, pids: [pid]) == nil)
        for regular in NSWorkspace.shared.runningApplications where regular.activationPolicy == .regular {
            guard let url = regular.bundleURL else { continue }
            precondition(quitTarget(path: url.path, pids: [regular.processIdentifier]) == regular)
        }
        let target = app
        print("Target checks passed")
        if CommandLine.arguments.contains("--restart-monitor") {
            precondition(target.terminate())
            for _ in 0..<50 where !target.isTerminated { RunLoop.current.run(until: Date().addingTimeInterval(0.1)) }
            precondition(target.isTerminated)
            print("Verified graceful exit of Memory Monitor", pid)
        }
    }
}
