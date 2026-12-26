import Foundation

struct Sample: Identifiable {
    let id, parent: Int32
    let path: String
    let ram: UInt64
    let cpu, energy: Double
    init(_ pid: Int32, _ parent: Int32, _ path: String, _ ram: UInt64, _ cpu: Double, _ energy: Double) {
        self.id = pid; self.parent = parent; self.path = path
        self.ram = ram; self.cpu = cpu; self.energy = energy
    }
}

struct Group: Identifiable {
    let id: String
    let parts: [Sample]
    let ram: UInt64
    let cpu, energy: Double
    var name: String { URL(fileURLWithPath: id).deletingPathExtension().lastPathComponent }
}

func grouped(_ samples: [Sample], apps: [Int32: String]) -> [Group] {
    let processes = Dictionary(uniqueKeysWithValues: samples.map { ($0.id, $0) })
    func owner(_ sample: Sample) -> String? {
        var current = sample
        for _ in 0..<32 {
            if let app = apps[current.id] { return app }
            let path = current.path
            if let end = path.range(of: ".app/", options: .caseInsensitive),
               !path.hasPrefix("/System/"), !path.hasPrefix("/Library/Apple/"), !path.hasPrefix("/usr/") {
                return String(path[..<end.upperBound].dropLast())
            }
            guard let parent = processes[current.parent] else { break }
            current = parent
        }
        return nil
    }
    return Dictionary(grouping: samples, by: owner).compactMap { path, parts in
        guard let path else { return nil }
        return Group(id: path, parts: parts.sorted { $0.ram > $1.ram },
                     ram: parts.reduce(0) { $0 + $1.ram }, cpu: parts.reduce(0) { $0 + $1.cpu },
                     energy: parts.reduce(0) { $0 + $1.energy })
    }.sorted { $0.ram > $1.ram }
}
