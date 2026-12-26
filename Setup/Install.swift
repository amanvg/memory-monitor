import Foundation

struct SetupError: LocalizedError {
    let errorDescription: String?
    init(_ description: String) { errorDescription = description }
}

func installArchive(_ setup: URL, at target: URL) throws {
    let fm = FileManager.default
    let stage = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: stage, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: stage) }
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
    task.arguments = ["-x", "-k", setup.appendingPathComponent("Contents/Resources/Monitor.zip").path, stage.path]
    try task.run()
    task.waitUntilExit()
    guard task.terminationStatus == 0 else { throw SetupError("Could not unpack Memory Monitor.") }
    try install(stage.appendingPathComponent("Memory Monitor.app"), at: target)
}

func validate(_ url: URL) throws {
    let info = url.appendingPathComponent("Contents/Info.plist")
    let fields = try PropertyListSerialization.propertyList(from: Data(contentsOf: info), format: nil) as? [String: Any]
    guard try url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false,
          fields?["CFBundleIdentifier"] as? String == "local.applens.monitor",
          fields?["CFBundleExecutable"] as? String == "Memory Monitor",
          FileManager.default.isExecutableFile(atPath: url.appendingPathComponent("Contents/MacOS/Memory Monitor").path) else {
        throw SetupError("This folder is not a Memory Monitor installation. Nothing was replaced.")
    }
}

func install(_ source: URL, at target: URL) throws {
    let fm = FileManager.default
    try validate(source)
    let parent = target.deletingLastPathComponent()
    try fm.createDirectory(at: parent, withIntermediateDirectories: true)
    let staged = parent.appendingPathComponent(".memory-monitor-" + UUID().uuidString + ".app")
    try fm.copyItem(at: source, to: staged)
    defer { try? fm.removeItem(at: staged) }
    let verify = Process()
    verify.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
    verify.arguments = ["--verify", "--strict", staged.path]
    try verify.run()
    verify.waitUntilExit()
    guard verify.terminationStatus == 0 else { throw SetupError("App integrity check failed. Download a fresh copy of the installer.") }
    if fm.fileExists(atPath: target.path) {
        try validate(target)
        // Exchange on the same volume. The old app remains intact if the swap fails.
        guard renamex_np(staged.path, target.path, UInt32(RENAME_SWAP)) == 0 else {
            throw SetupError("Could not replace the previous version. Quit Memory Monitor and try again.")
        }
    } else {
        try fm.moveItem(at: staged, to: target)
    }
}
