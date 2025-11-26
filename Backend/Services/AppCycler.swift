import Foundation
import AppKit
import Combine

final class AppCycler: ObservableObject {
    static let shared = AppCycler()

    @Published var currentIndex: Int = 0
    @Published var pointer: Int = -1

    private var cancellables = Set<AnyCancellable>()
    private let settings = Settings.shared

    init() {
        settings.$entries
            .sink { [weak self] _ in self?.clampIndex() }
            .store(in: &cancellables)
    }

    private func clampIndex() {
        currentIndex = min(max(currentIndex, 0), max(settings.entries.count - 1, 0))
    }

    private func selectedOnActiveSpace() -> [AppEntry] {
        let activePIDs = Set(WindowScanner.appsOnActiveSpace().map { $0.pid })
        let selfBundle = Bundle.main.bundleIdentifier
        return settings.entries.filter { $0.isSelected && activePIDs.contains($0.pid) && $0.bundleIdentifier != selfBundle }
    }

    func cycleToNext() {
        // print("🔄 cycleToNext() called")
        let list = selectedOnActiveSpace()
        // print("🔄 Selected apps on active space: \(list.count)")
        guard !list.isEmpty else {
            // print("⚠️ No apps to cycle!")
            NSSound.beep()
            return
        }
        pointer = (pointer + 1) % list.count
        let next = list[pointer]
        // print("🔄 Cycling to: \(next.name) (pid: \(next.pid))")
        activate(next)
        updateIndex(for: next)
    }

    func cycleToPrevious() {
        // print("🔄 cycleToPrevious() called")
        let list = selectedOnActiveSpace()
        // print("🔄 Selected apps on active space: \(list.count)")
        guard !list.isEmpty else {
            // print("⚠️ No apps to cycle!")
            NSSound.beep()
            return
        }
        pointer = (pointer - 1)
        if pointer < 0 { pointer = list.count - 1 }
        let prev = list[pointer]
        // print("🔄 Cycling to: \(prev.name) (pid: \(prev.pid))")
        activate(prev)
        updateIndex(for: prev)
    }

    private func updateIndex(for entry: AppEntry) {
        if let settingsIdx = settings.entries.firstIndex(where: { $0.id == entry.id }) {
            currentIndex = settingsIdx
        }
    }

    func activate(_ entry: AppEntry) {
        // print("✨ Attempting to activate: \(entry.name) (pid: \(entry.pid))")

        if let app = NSRunningApplication(processIdentifier: entry.pid) {
            // print("✨ Found running app, activating...")
            if #available(macOS 14, *) {
                app.activate()
            } else {
                app.activate(options: [.activateIgnoringOtherApps])
            }
            // print("✅ Activation successful!")
            return
        }

        // print("⚠️ App not running, attempting to launch...")
        if let bundleID = entry.bundleIdentifier,
           let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            config.hides = false
            config.promptsUserIfNeeded = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config) { app, error in
                // if let error = error {
                //     print("❌ Failed to launch app: \(error)")
                // } else {
                //     print("✅ App launched successfully")
                // }
            }
        } else {
            // print("❌ Could not find app URL for bundle: \(entry.bundleIdentifier ?? "nil")")
        }
    }

    func focus(_ entry: AppEntry) {
        activate(entry)
        updateIndex(for: entry)
    }
}
