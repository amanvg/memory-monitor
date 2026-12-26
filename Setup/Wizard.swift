import SwiftUI

private typealias LocalState<T> = SwiftUI.State<T>

@main struct Setup: App {
    var body: some Scene {
        Window("Memory Monitor Setup", id: "setup") { Wizard() }
            .windowResizability(.contentSize)
    }
}

private struct Wizard: View {
    @LocalState private var login = true
    @LocalState private var launch = true
    @LocalState private var busy = false
    @LocalState private var finished = false
    @LocalState private var notice = ""
    private let destination = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Applications/Memory Monitor.app")

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 78, height: 78)
                VStack(alignment: .leading, spacing: 6) {
                    Text(finished ? "Installation complete" : "Memory Monitor").font(.title.bold())
                    Text(finished ? "Your app is in ~/Applications." : "See memory pressure right in the menu bar.").foregroundStyle(.secondary)
                }
            }
            if finished {
                HStack(spacing: 18) {
                    ForEach([("Normal", Color.green), ("Elevated", .yellow), ("Critical", .red)], id: \.0) { item in
                        Label(item.0, systemImage: "waveform.path.ecg").foregroundStyle(item.1)
                    }
                }
                Text("Click the waveform to see apps and GPU memory. Choose Open Memory Monitor for the full dashboard.")
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Label("~/Applications/Memory Monitor.app", systemImage: "folder").fontWeight(.medium)
                    Text("Installs for your account only. Quit any existing copy before updating. Your preferences are kept.").foregroundStyle(.secondary)
                    Divider()
                    Toggle("Start at login", isOn: $login)
                    Text("Allow System Events if prompted. Leaving this off keeps existing login settings unchanged.").font(.callout).foregroundStyle(.secondary)
                    Toggle("Launch after installation", isOn: $launch)
                }.padding(16).background(.quaternary, in: RoundedRectangle(cornerRadius: 12)).disabled(busy)
            }
            if !notice.isEmpty { Text(notice).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true) }
            HStack {
                if busy { ProgressView().controlSize(.small); Text("Installing…") }
                Spacer()
                if !finished { Button("Cancel") { NSApp.terminate(nil) }.keyboardShortcut(.cancelAction) }
                Button(finished ? "Done" : "Install") {
                    if finished { NSApp.terminate(nil) } else { busy = true; Task { await runSetup() } }
                }.keyboardShortcut(.defaultAction)
            }.disabled(busy)
        }.padding(26).frame(width: 484).fixedSize(horizontal: false, vertical: true)
    }

    @MainActor private func runSetup() async {
        defer { busy = false }
        notice = ""
        guard NSRunningApplication.runningApplications(withBundleIdentifier: "local.applens.monitor").isEmpty else {
            notice = "Click the waveform in the menu bar, choose Quit Memory Monitor, then try Install again."
            return
        }
        let target = destination
        do {
            try await Task.detached { try installArchive(Bundle.main.bundleURL, at: target) }.value
        } catch {
            notice = error.localizedDescription
            return
        }
        if login && !addLoginItem() {
            notice = "Login setup wasn’t confirmed. Add Memory Monitor under System Settings → General → Login Items."
        }
        if launch {
            do { _ = try await NSWorkspace.shared.openApplication(at: target, configuration: .init()) }
            catch { notice += "\nOpen Memory Monitor from ~/Applications. \(error.localizedDescription)" }
        }
        finished = true
    }
}
