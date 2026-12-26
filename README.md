# Memory Monitor

A native macOS menu bar monitor for Apple silicon. Find the apps using your memory without hunting down individual browser tabs, GPU helpers, or renderer processes. Built in Swift and SwiftUI, with no third-party runtime dependencies.

**[Download Memory Monitor Setup](https://github.com/amanvg/memory-monitor/releases/latest/download/Memory-Monitor-Setup.zip)** · [Releases and checksums](https://github.com/amanvg/memory-monitor/releases/latest)

## Install

Requires an Apple silicon Mac running macOS 14 or later. The release targets macOS 14 and was tested locally on macOS 27, not every hardware or OS combination.

1. Download and unzip `Memory-Monitor-Setup.zip`. Open **Memory Monitor Setup**. For upgrades, quit Memory Monitor from its waveform menu first.
2. Review **Start at login** and **Launch after installation**. Both default to on. Click **Install**. Setup places the app in `~/Applications` for your account only.
3. Allow System Events if you want Setup to add the login item. If you decline, you can add the app yourself in **System Settings → General → Login Items**. Leaving the checkbox off does not remove an existing entry.
4. Click the waveform in the menu bar. The app does not appear in the Dock. Choose **Open Memory Monitor** for search, process details and the full dashboard.

**Signing:** The app and installer are ad-hoc signed, not Developer ID signed or notarized. macOS may block either downloaded app. If you trust the release, use the app-specific **Open Anyway** option in **System Settings → Privacy & Security** if available, or build from source below. Never disable Gatekeeper globally. Compare `shasum -a 256 Memory-Monitor-Setup.zip` against `SHA256SUMS.txt` to check download integrity.

## What the readings mean

- **Green / yellow / red** show normal, elevated or critical macOS memory pressure. The waveform reflects the last sample when paused. Updates normally run every three seconds.
- **RAM** sums process footprints by app bundle and ancestry. Detached helpers can be missed. This is not a promise of how many bytes quitting will free. **Quit** requests a normal quit after confirmation, never a force quit.
- **CPU** uses 100% per core. **Energy** shows estimated CPU power from process energy counters, not whole-system power.
- **GPU memory** shares physical RAM. The budget is Metal’s recommended working set, not a hard limit. Driver statistics may not be available on all systems.
- **Headroom** is a conservative estimate for local inference: the smaller of free RAM and the remaining GPU budget, floored at zero and set to zero under elevated or critical pressure. Leave room for context and runtime buffers. Select your model host in the dropdown to separate its entire footprint from other listed apps.

## Privacy and removal

The monitor samples local process paths, IDs and usage counters. It does not upload readings or include analytics. Setup bundles the app and needs no network download. The optional login step uses System Events. To uninstall, quit from the menu bar, remove the login item, and move `~/Applications/Memory Monitor.app` to the Trash.

## Build and test

On Apple silicon with recent Apple Command Line Tools, from the repository root:

```sh
# Build the wizard and run isolated install and update tests
sh package.sh
sh Tests/package.sh
open dist
```

To build just the app, quit any running copy, run `sh build.sh` and then `open "$HOME/Applications/Memory Monitor.app"`. This direct build skips login setup. To test the sampler and status icon:

```sh
swiftc Core.swift Sampler.swift Tests/main.swift -o checks && ./checks
swiftc Memory.swift Tests/MemoryTest.swift -o memoryChecks && ./memoryChecks
swiftc Wave.swift Tests/WaveTest.swift -o waveChecks && ./waveChecks
```

The live tests expect Apple GPU counters and briefly exercise a CPU core. The installer tests extract the release archive and install into a disposable directory, without changing login settings.
