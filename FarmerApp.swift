import SwiftUI
import AppKit
import CoreGraphics
import ApplicationServices
import WebKit

private let RefreshNowNotification = Notification.Name("Switcher.RefreshNow")

// Notification extensions
extension Notification.Name {
    static let WebViewDidFinishLoad = Notification.Name("WebView.DidFinishLoad")
}

// MARK: - MenuBar Controller

final class MenuBarController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let bridge: WebViewBridge
    private var mainWindow: NSWindow?  // Keep reference to window

    init(bridge: WebViewBridge) {
        self.bridge = bridge
        super.init()
        configure()
    }

    private func configure() {
        if let button = statusItem.button {
            button.image = NSImage(named: "DofusIconMenuBar")
            button.image?.isTemplate = true
            button.image?.size = NSSize(width: 18, height: 18)
            button.toolTip = "Farmer - Dofus Switcher"
        }

        let menu = NSMenu()

        let showItem = NSMenuItem(title: "Afficher", action: #selector(showWindow), keyEquivalent: "")
        showItem.target = self
        menu.addItem(showItem)

        let refreshItem = NSMenuItem(title: "Rafraîchir la liste", action: #selector(refreshList), keyEquivalent: "r")
        refreshItem.keyEquivalentModifierMask = [.command]
        refreshItem.target = self
        menu.addItem(refreshItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quitter", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func refreshList() {
        NotificationCenter.default.post(name: RefreshNowNotification, object: nil)
    }

    @objc func showWindow() {
        // If window already exists, just bring it to front
        if let existingWindow = mainWindow, existingWindow.isVisible {
            NSApp.activate(ignoringOtherApps: true)
            existingWindow.makeKeyAndOrderFront(nil)
            return
        }

        // Close any dummy windows created by SwiftUI
        for window in NSApp.windows {
            if window.title.isEmpty || window.contentView is NSHostingView<EmptyView> {
                window.close()
            }
        }

        // Create view model for splash/webview transition
        let viewModel = SplashViewModel()

        // Create WebView
        let webContentView = WebContentView(bridge: bridge)

        // Create container with splash and webview
        let containerView = SplashContainerView(viewModel: viewModel, webView: webContentView)
        let hostingController = NSHostingController(rootView: containerView)

        let win = NSWindow(contentViewController: hostingController)
        win.title = "Farmer - Dofus Switcher"
        win.setContentSize(NSSize(width: 1200, height: 800))
        win.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        win.center()

        // Set delegate to handle window close
        win.delegate = self

        // Store reference
        mainWindow = win

        // Show window immediately with splash screen
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)

        // Transition to WebView when ready
        NotificationCenter.default.addObserver(
            forName: .WebViewDidFinishLoad,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // Wait 1 second before starting fade-out animation
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                // Animate transition from splash to WebView
                viewModel.transitionToWebView()

                // Send initial data after animation completes
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    self?.bridge.sendDataToJS()
                }
            }
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

// MARK: - NSWindowDelegate

extension MenuBarController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        // Clear reference when window is closed
        mainWindow = nil
    }
}

// MARK: - AppDelegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBar: MenuBarController?
    let bridge = WebViewBridge()  // internal (not private) for access in @main

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBar = MenuBarController(bridge: bridge)
        HotKeyManager.shared.start()
        MouseBindingManager.shared.start()

        // Preload window detection in background to warm up caches
        DispatchQueue.global(qos: .userInitiated).async {
            _ = WindowScanner.appsOnActiveSpace()
            // print("✅ Window detection caches preloaded at launch")
        }

        // Setup system event listeners for mouse binding rearm
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { _ in
            MouseBindingManager.shared.start()
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { _ in
            MouseBindingManager.shared.start()
        }

        // Refresh notification handler
        NotificationCenter.default.addObserver(
            forName: RefreshNowNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            let detected = WindowScanner.appsOnActiveSpace()
            let settings = Settings.shared

            // Use the centralized merge logic
            settings.entries = settings.mergeWithDetected(detected)
            settings.save()
            self?.bridge.sendDataToJS()
        }

        // Hotkey registration failure handler
        NotificationCenter.default.addObserver(
            forName: .HotkeyRegistrationFailed,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let message = notification.userInfo?["message"] as? String else { return }

            // Send error toast to UI
            let jsEscaped = message.replacingOccurrences(of: "'", with: "\\'")
            let js = "showToast('\(jsEscaped)', 'error', 6000);"

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self?.bridge.webView?.evaluateJavaScript(js)
            }
        }

        // Open window automatically at launch
        DispatchQueue.main.async { [weak self] in
            self?.menuBar?.showWindow()
        }
    }
}

// MARK: - Main App

@main
struct FarmerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Dummy WindowGroup - actual window managed by MenuBarController
        WindowGroup {
            EmptyView()
        }
        .defaultSize(width: 1, height: 1)
        .windowStyle(.hiddenTitleBar)
    }
}
