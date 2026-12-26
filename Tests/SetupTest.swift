import Foundation
@main struct SetupTest {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let source = URL(fileURLWithPath: CommandLine.arguments[1])
        let target = root.appendingPathComponent("Memory Monitor.app")
        try installArchive(source, at: target)
        precondition(fm.isExecutableFile(atPath: target.appendingPathComponent("Contents/MacOS/Memory Monitor").path))
        try installArchive(source, at: target)
        let conflict = root.appendingPathComponent("Other.app")
        try Data("keep".utf8).write(to: conflict)
        do { try installArchive(source, at: conflict); fatalError("Replaced unrelated file") } catch {}
        let data = try Data(contentsOf: conflict)
        precondition(data == Data("keep".utf8))
        do { try install(conflict, at: target); fatalError("Accepted bad payload") } catch {}
        try validate(target)
        print("Clean install, upgrade, conflict protection and bad payload checks passed")
    }
}
