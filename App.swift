import SwiftUI

// Use the property wrapper with Command Line Tools lacking SwiftUIMacros.
private typealias LocalState<T> = SwiftUI.State<T>

@main struct MemoryMonitor: App {
    @NSApplicationDelegateAdaptor(Controller.self) private var controller
    var body: some Scene { Settings { EmptyView() } }
}

@MainActor private final class Controller: NSObject, NSApplicationDelegate, NSPopoverDelegate, ObservableObject {
    private let reader = Reader()
    private var item: NSStatusItem!
    private let panel = NSPopover()
    private var outsideClick: Any?
    private var window: NSWindow?
    private var polling: Task<Void, Never>?
    @Published var system = MemoryStats()
    @Published var rows = [Group]()
    @Published var paused = false { didSet { restart() } }
    @Published var ready = false
    var icons = [String: NSImage]()

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(togglePanel)
            button.imagePosition = .imageOnly
            button.image = pressureWave(nil)
            button.setAccessibilityLabel("Memory Monitor")
        }
        panel.delegate = self
        panel.behavior = .transient
        panel.contentViewController = NSHostingController(rootView: Monitor(model: self, compact: true))
        restart()
        if CommandLine.arguments.contains("--show-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.item.button?.performClick(nil) }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return false
    }

    @objc private func togglePanel() {
        guard let button = item.button else { return }
        if panel.isShown { panel.performClose(nil); return }
        NSApp.activate(ignoringOtherApps: true)
        panel.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func popoverWillShow(_ notification: Notification) {
        guard outsideClick == nil else { return }
        outsideClick = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            self?.panel.performClose(nil)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if let outsideClick { NSEvent.removeMonitor(outsideClick) }
        outsideClick = nil
    }

    func applicationDidResignActive(_ notification: Notification) {
        if panel.isShown { panel.performClose(nil) }
    }

    func showWindow() {
        panel.performClose(nil)
        if window == nil {
            let view = NSHostingController(rootView: Monitor(model: self, compact: false))
            let main = NSWindow(contentViewController: view)
            main.title = "Memory Monitor"
            main.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            main.isReleasedWhenClosed = false
            main.setContentSize(NSSize(width: 920, height: 680))
            main.center()
            main.setFrameAutosaveName("AppLensDashboard")
            window = main
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func requestQuit(_ target: NSRunningApplication, name: String) {
        panel.performClose(nil)
        NSApp.activate(ignoringOtherApps: true)
        confirmQuit(target, name: name)
    }

    private func restart() {
        polling?.cancel()
        guard !paused else { return }
        polling = Task { [self] in
            var baseline = true
            while !Task.isCancelled {
                var apps = [Int32: String]()
                for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
                    if let path = app.bundleURL?.path, !path.hasPrefix("/System/Library/") { apps[app.processIdentifier] = path }
                }
                let (snapshot, stats) = await reader.read(apps)
                guard !Task.isCancelled else { return }
                if !baseline {
                    for row in snapshot where icons[row.id] == nil { icons[row.id] = NSWorkspace.shared.icon(forFile: row.id) }
                    rows = snapshot
                    if system.pressure != stats.pressure {
                        item.button?.image = pressureWave(stats.pressure)
                    }
                    system = stats
                    ready = true
                }
                do { try await Task.sleep(for: .milliseconds(baseline ? 600 : 3000)) } catch { return }
                baseline = false
            }
        }
    }
}

private actor Reader {
    let sampler = Sampler()
    private let system = MemoryReader()
    func read(_ apps: [Int32: String]) -> ([Group], MemoryStats) { (sampler.scan(apps), system.sample()) }
}

private enum Metric: String, CaseIterable {
    case ram = "RAM", cpu = "CPU %", energy = "Energy"
    func value(_ row: Group) -> Double {
        switch self {
        case .ram: return Double(row.ram)
        case .cpu: return row.cpu
        case .energy: return row.energy
        }
    }
    var hint: String {
        switch self {
        case .ram: return "Sum of process memory footprints. Shared and compressed memory can affect totals."
        case .cpu: return "100% is one CPU core. Apps can use multiple cores."
        case .energy: return "Estimated CPU power averaged over the sample, from macOS energy counters. Excludes display and GPU."
        }
    }
}

private func memory(_ bytes: UInt64) -> String {
    let mb = Double(bytes) / 1048576
    return mb >= 1024 ? String(format: "%.2f GB", mb / 1024) : String(format: "%.1f MB", mb)
}

private struct Monitor: View {
    @ObservedObject var model: Controller
    let compact: Bool
    private var system: MemoryStats { model.system }
    private var rows: [Group] { model.rows }
    private var icons: [String: NSImage] { model.icons }
    private var paused: Bool { model.paused }
    private var ready: Bool { model.ready }
    @AppStorage("modelHost") private var hostPath = ""
    @LocalState private var expanded = Set<String>()
    @LocalState private var query = ""
    @LocalState private var sort = Metric.ram
    @LocalState private var descending = true
    private let total = ProcessInfo.processInfo.physicalMemory
    private var filtered: [Group] {
        rows.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }.sorted {
            let a = sort.value($0), b = sort.value($1)
            return a == b ? $0.id < $1.id : (descending ? a > b : a < b)
        }
    }

    private var pressure: (String, Color) {
        switch system.pressure {
        case 1: return ("Normal", .green)
        case 2: return ("Elevated", .yellow)
        case 4: return ("Critical", .red)
        default: return ("—", .secondary)
        }
    }

    private func gb(_ bytes: UInt64?) -> String {
        guard let bytes else { return "—" }
        return String(format: "%.2f", Double(bytes) / 1073741824)
    }

    private func meter(_ title: String, used: UInt64?, limit: UInt64?, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.callout.weight(.medium)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(gb(used)).font(.system(size: 21, weight: .semibold, design: .rounded))
                Text("/ \(gb(limit)) GB").font(.callout).foregroundStyle(.secondary)
            }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.78)
            GeometryReader { space in
                let fraction = min(1, Double(used ?? 0) / Double(max(1, limit ?? 1)))
                Capsule().fill(.quaternary).overlay(alignment: .leading) {
                    if used != nil && limit != nil {
                        Capsule().fill(color).frame(width: space.size.width * fraction)
                    }
                }
            }.frame(height: 5)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dashboard: some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 3) {
                Text("LLM headroom").font(.callout.weight(.medium)).foregroundStyle(.secondary)
                Text(system.headroom.map(memory) ?? "—")
                    .font(.system(size: 26, weight: .semibold, design: .rounded)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.75)
                Text("Estimated additional RAM").font(.caption).foregroundStyle(.secondary)
            }.frame(width: 146, alignment: .leading)
            .help("The smaller of free RAM and the remaining Metal budget. Excludes reclaimable caches. Shows zero under elevated or critical pressure. Allow space for context and runtime buffers.")
            meter("Unified memory", used: system.used, limit: total, color: .blue)
                .help("Estimated use: non-purgeable anonymous, wired and compressed physical memory. GPU memory shares this pool.")
            meter("GPU memory", used: system.gpu, limit: system.budget, color: .teal)
                .help("System-wide GPU memory in use, compared with Metal’s recommended working set. This is not a hard limit.")
            Divider().frame(height: 54)
            VStack(spacing: 11) {
                HStack(spacing: 5) {
                    Text("Pressure").foregroundStyle(.secondary)
                    Spacer(minLength: 2)
                    Circle().fill(pressure.1).frame(width: 7, height: 7)
                    Text(pressure.0).fontWeight(.medium)
                }
                HStack {
                    Text("Swap").foregroundStyle(.secondary)
                    Spacer(minLength: 2)
                    Text(system.swap.map(memory) ?? "—").monospacedDigit()
                }.help("Disk space currently used for swap, not the rate of swapping.")
            }.font(.callout).frame(width: 142)
        }.padding(.horizontal, 22).padding(.top, 18).padding(.bottom, 14)
    }

    private var breakdown: some View {
        let host = rows.first { $0.id == hostPath }
        let others = rows.filter { $0.id != hostPath }.reduce(0) { $0 + $1.ram }
        let hostName = hostPath.isEmpty ? "Select host" : URL(fileURLWithPath: hostPath).deletingPathExtension().lastPathComponent
        return HStack(spacing: 9) {
            Menu {
                ForEach(rows.sorted { $0.name < $1.name }) { app in
                    Button { hostPath = app.id } label: {
                        if app.id == hostPath { Label(app.name, systemImage: "checkmark") }
                        else { Text(app.name) }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "cpu").foregroundStyle(.teal)
                    Text(hostName).lineLimit(1).truncationMode(.middle)
                }
            }.menuStyle(.borderlessButton).menuIndicator(.visible)
                .frame(maxWidth: 135).fixedSize(horizontal: true, vertical: false)
                .help("Choose your local model app")
            Text(host.map { memory($0.ram) } ?? (ready && !hostPath.isEmpty ? "Not running" : "—")).fontWeight(.medium)
            Divider().frame(height: 14).padding(.horizontal, 3)
            Text(hostPath.isEmpty ? "All apps" : "Other apps").foregroundStyle(.secondary)
            Text(ready ? memory(others) : "—").fontWeight(.medium)
        }.font(.callout).monospacedDigit().lineLimit(1)
            .help("Whole app footprints, including helpers, not model weights alone. Other apps excludes the selected app and hidden system services.")
    }

    @ViewBuilder var body: some View {
        if compact { summary } else { fullWindow }
    }

    private var summary: some View {
        VStack(spacing: 0) {
            VStack(spacing: 13) {
                HStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 26, height: 26)
                    Text("Memory Monitor").font(.headline)
                    Spacer()
                    Circle().fill(pressure.1).frame(width: 7, height: 7)
                    Text(pressure.0 + " pressure").font(.callout)
                    Button { model.paused.toggle() } label: {
                        Image(systemName: paused ? "play.fill" : "pause.fill")
                    }.controlSize(.small).help(paused ? "Resume updates" : "Pause updates")
                }
                HStack(spacing: 17) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Headroom").font(.callout).foregroundStyle(.secondary)
                        Text(system.headroom.map(memory) ?? "—").font(.system(size: 21, weight: .semibold, design: .rounded))
                        Text("Estimated").font(.caption2).foregroundStyle(.secondary)
                    }.frame(width: 118, alignment: .leading)
                    meter("Unified memory", used: system.used, limit: total, color: .blue)
                    meter("GPU memory", used: system.gpu, limit: system.budget, color: .teal)
                }.monospacedDigit()
                HStack {
                    breakdown
                    Spacer(minLength: 4)
                    Text("Swap " + (system.swap.map(memory) ?? "—")).foregroundStyle(.secondary).font(.callout)
                }
            }.padding(16)
            Divider()
            HStack(spacing: 6) {
                Text("Application").frame(maxWidth: .infinity, alignment: .leading)
                ForEach(Metric.allCases, id: \.self) { metric in
                    Button {
                        descending = metric == sort ? !descending : true
                        sort = metric
                    } label: {
                        HStack(spacing: 3) {
                            if sort == metric { Image(systemName: descending ? "chevron.down" : "chevron.up") }
                            Text(metric.rawValue)
                        }.frame(width: metric == .cpu ? 61 : 79, alignment: .trailing)
                    }.buttonStyle(.plain).help(metric.hint)
                }
            }.font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.vertical, 8)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filtered) { row in
                        HStack(spacing: 6) {
                            if let icon = icons[row.id] { Image(nsImage: icon).resizable().frame(width: 24, height: 24) }
                            Text(row.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).help(row.id)
                            quitButton(row)
                            numbers(row.ram, row.cpu, row.energy)
                        }.padding(.horizontal, 16).frame(height: 37)
                        Divider().padding(.leading, 45)
                    }
                    if !ready { Text("Sampling apps…").padding() }
                }
            }.background(.quaternary.opacity(0.35))
            Divider()
            HStack {
                Button("Open Memory Monitor") { model.showWindow() }
                Spacer()
                Text(paused ? "Paused" : "\(rows.count) apps · Live").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Quit Memory Monitor") { NSApp.terminate(nil) }
            }.controlSize(.small).padding(.horizontal, 16).padding(.vertical, 12)
        }.frame(width: 482, height: min(578, (NSScreen.main?.visibleFrame.height ?? 700) - 36))
    }

    private var fullWindow: some View {
        VStack(spacing: 0) {
            dashboard
            HStack(spacing: 12) {
                breakdown
                Spacer()
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search apps", text: $query).textFieldStyle(.plain)
                    if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain) }
                }.padding(8).frame(width: 177).background(.quaternary, in: RoundedRectangle(cornerRadius: 9))
                Button { model.paused.toggle() } label: {
                    Image(systemName: paused ? "play.fill" : "pause.fill").frame(width: 18, height: 20)
                }.help(paused ? "Resume updates" : "Pause updates").disabled(!ready)
            }.padding(.horizontal, 22).padding(.bottom, 13)
            HStack(spacing: 8) {
                Text("Application").frame(maxWidth: .infinity, alignment: .leading)
                ForEach(Metric.allCases, id: \.self) { metric in
                    Button {
                        descending = metric == sort ? !descending : true
                        sort = metric
                    } label: {
                        HStack(spacing: 5) {
                            if sort == metric { Image(systemName: descending ? "chevron.down" : "chevron.up").font(.caption.bold()) }
                            Text(metric.rawValue)
                        }.frame(width: 105, alignment: .trailing).contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(sort == metric ? Color.accentColor : Color.secondary).help(metric.hint)
                }
            }.font(.callout.weight(.semibold)).padding(.horizontal, 22).padding(.vertical, 10).background(.quaternary.opacity(0.5))
            Divider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filtered) { row in
                        entry(row)
                        Divider().padding(.leading, 80)
                    }
                    if filtered.isEmpty { Text(ready ? "No matching apps" : "Sampling apps…").foregroundStyle(.secondary).padding(36) }
                }
            }.background(Color(nsColor: .textBackgroundColor))
            Divider()
            HStack {
                Circle().fill(paused ? Color.orange : Color.green).frame(width: 7, height: 7)
                Text(paused ? "Paused" : "Live · 3s")
                Text("·  \(rows.count) apps")
                Spacer()
                Text("GPU shares unified memory  ·  Energy: estimated CPU power")
            }.font(.caption).foregroundStyle(.secondary).padding(.horizontal, 20).padding(.vertical, 11)
        }.frame(minWidth: 700, minHeight: 380)

    }

    @ViewBuilder private func quitButton(_ row: Group) -> some View {
        if let target = quitTarget(path: row.id, pids: Set(row.parts.map(\.id))) {
            Button(role: .destructive) {
                model.requestQuit(target, name: row.name)
            } label: {
                Text("Quit").font(.callout.weight(.medium))
                    .foregroundStyle(Color.primary.opacity(0.88))
                    .frame(width: compact ? 44 : 56, height: 23)
                    .background(Color.red.opacity(0.19), in: RoundedRectangle(cornerRadius: 7))
            }.buttonStyle(.plain)
                .accessibilityLabel("Quit \(row.name)").help("Quit \(row.name)")
        } else {
            Color.clear.frame(width: compact ? 44 : 56, height: 1)
        }
    }

    private func entry(_ row: Group) -> some View {
        let open = expanded.contains(row.id)
        return VStack(spacing: 0) {
            HStack(spacing: 16) {
                Button {
                    if open { expanded.remove(row.id) } else { expanded.insert(row.id) }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: open ? "chevron.down" : "chevron.right").font(.caption.bold()).foregroundStyle(.secondary).frame(width: 10)
                        if let icon = icons[row.id] { Image(nsImage: icon).resizable().frame(width: 34, height: 34) }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(row.name).font(.system(size: 14, weight: .medium)).lineLimit(1)
                            Text(row.parts.count == 1 ? "1 process" : "\(row.parts.count) processes").font(.caption).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.padding(.vertical, 10).contentShape(Rectangle())
                }.buttonStyle(.plain).help(row.id)
                quitButton(row)
                numbers(row.ram, row.cpu, row.energy)
            }
            if open {
                ForEach(row.parts) { part in
                    HStack(spacing: 8) {
                        Text(URL(fileURLWithPath: part.path).lastPathComponent).lineLimit(1).truncationMode(.middle)
                        Text("#\(String(part.id))").foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        numbers(part.ram, part.cpu, part.energy)
                    }.font(.caption).padding(.leading, 18).padding(.vertical, 5).help(part.path)
                }
                Spacer().frame(height: 9)
            }
        }.padding(.horizontal, 22).background(open ? Color.accentColor.opacity(0.045) : Color.clear)
    }

    private func numbers(_ ram: UInt64, _ cpu: Double, _ power: Double) -> some View {
        HStack(spacing: compact ? 6 : 8) {
            Text(memory(ram)).fontWeight(.semibold).frame(width: compact ? 79 : 105, alignment: .trailing)
                .background(alignment: .leading) {
                    Capsule().fill(Color.accentColor.opacity(0.16)).frame(width: (compact ? 79 : 105) * min(1, Double(ram) / Double(total)), height: 22)
                }
            Text(String(format: "%.1f%%", cpu)).frame(width: compact ? 61 : 105, alignment: .trailing)
            Text(power >= 1000 ? String(format: "%.2f W", power / 1000) : String(format: "%.1f mW", power)).frame(width: compact ? 79 : 105, alignment: .trailing)
        }.font(compact ? .callout : nil).monospacedDigit().fixedSize()
    }
}