import Foundation
import WebKit
import AppKit
import Carbon.HIToolbox

/// Bridge for communication between Swift backend and JavaScript frontend
final class WebViewBridge: NSObject, WKScriptMessageHandler {
    weak var webView: WKWebView?
    private let settings = Settings.shared

    // MARK: - JavaScript → Swift (Message Handler)

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let type = body["type"] as? String else {
            // NSLog("⚠️ [FARMER] Invalid message format: \(message.body)")
            return
        }

        // NSLog("📨 [FARMER] JS → Swift: \(type)")

        switch type {
        case "refresh":
            handleRefresh()

        case "toggle":
            guard let id = body["id"] as? String,
                  let value = body["value"] as? Bool else { return }
            handleToggle(id: id, value: value)

        case "move":
            guard let id = body["id"] as? String,
                  let dir = body["dir"] as? Int else { return }
            handleMove(id: id, direction: dir)

        case "focus":
            guard let id = body["id"] as? String else { return }
            handleFocus(id: id)

        case "setHotkey":
            guard let key = body["key"] as? Int,
                  let ctrl = body["ctrl"] as? Bool,
                  let alt = body["alt"] as? Bool,
                  let shift = body["shift"] as? Bool,
                  let win = body["win"] as? Bool else { return }
            handleSetHotkey(keyCode: UInt32(key), ctrl: ctrl, alt: alt, shift: shift, win: win)

        case "saveConfig":
            guard let name = body["name"] as? String else { return }
            handleSaveConfig(name: name)

        case "loadConfig":
            guard let name = body["name"] as? String else { return }
            handleLoadConfig(name: name)

        case "deleteConfig":
            guard let name = body["name"] as? String else {
                // NSLog("❌ [FARMER] deleteConfig: missing name parameter")
                return
            }
            // NSLog("🗑️ [FARMER] deleteConfig called with name: \(name)")
            handleDeleteConfig(name: name)

        case "setMouseButton":
            guard let action = body["action"] as? String,
                  let button = body["button"] as? Int else { return }
            handleSetMouseButton(action: action, button: button)

        case "reorder":
            guard let id = body["id"] as? String,
                  let fromIndex = body["fromIndex"] as? Int,
                  let toIndex = body["toIndex"] as? Int else { return }
            handleReorder(id: id, from: fromIndex, to: toIndex)

        case "openUrl":
            guard let urlString = body["url"] as? String,
                  let url = URL(string: urlString) else { return }
            NSWorkspace.shared.open(url)

        default:
            // print("⚠️ Unknown message type:", type)
            break
        }
    }

    // MARK: - Message Handlers

    private func handleRefresh() {
        let detected = WindowScanner.appsOnActiveSpace()

        // Use the centralized merge logic
        settings.entries = settings.mergeWithDetected(detected)
        settings.save()
        sendDataToJS()
    }

    private func handleToggle(id: String, value: Bool) {
        if let idx = settings.entries.firstIndex(where: { $0.id == id }) {
            settings.entries[idx].isSelected = value
            settings.save()
            sendDataToJS()
        }
    }

    private func handleMove(id: String, direction: Int) {
        guard let idx = settings.entries.firstIndex(where: { $0.id == id }) else { return }
        let newIdx = idx + direction
        guard newIdx >= 0 && newIdx < settings.entries.count else { return }

        settings.entries.swapAt(idx, newIdx)
        settings.save()
        sendDataToJS()
    }

    private func handleReorder(id: String, from oldIndex: Int, to newIndex: Int) {
        // Validate indices
        guard oldIndex >= 0 && oldIndex < settings.entries.count,
              newIndex >= 0 && newIndex < settings.entries.count,
              oldIndex != newIndex else { return }

        // NSLog("🔄 [FARMER] Reordering \(id) from \(oldIndex) to \(newIndex)")

        // Extract the element at oldIndex
        let element = settings.entries.remove(at: oldIndex)

        // Insert it at the new position
        settings.entries.insert(element, at: newIndex)

        // Save and update UI
        settings.save()
        sendDataToJS()
    }

    private func handleFocus(id: String) {
        guard let entry = settings.entries.first(where: { $0.id == id }) else { return }
        AppCycler.shared.focus(entry)
    }

    private func handleSetHotkey(keyCode: UInt32, ctrl: Bool, alt: Bool, shift: Bool, win: Bool) {
        // NSLog("[FARMER-DEBUG] handleSetHotkey called - keyCode: \(keyCode), ctrl: \(ctrl), alt: \(alt), shift: \(shift), win: \(win)")

        var mods: UInt32 = 0
        if ctrl { mods |= UInt32(controlKey) }
        if alt { mods |= UInt32(optionKey) }
        if win { mods |= UInt32(cmdKey) }
        // Note: shift is handled separately for prev hotkey

        settings.hotkeyKeyCode = keyCode
        settings.hotkeyModsBase = mods
        settings.saveHotkey()

        // NSLog("[FARMER-DEBUG] Saved hotkey - keyCode: \(keyCode), mods: \(mods)")

        HotKeyManager.shared.rebuild()
        sendDataToJS()
    }

    private func handleSaveConfig(name: String) {
        let names = settings.entries.map { $0.name }
        var configs = settings.savedConfigs
        if let i = configs.firstIndex(where: { $0.name == name }) {
            configs[i].appNames = names
        } else {
            configs.append(WindowConfig(name: name, appNames: names))
        }
        settings.savedConfigs = configs
        settings.saveConfigs()
        settings.setActiveConfig(name)
        sendDataToJS()
    }

    private func handleLoadConfig(name: String) {
        guard let cfg = settings.savedConfigs.first(where: { $0.name == name }) else { return }

        // Refresh to get current apps and merge with existing settings
        let detected = WindowScanner.appsOnActiveSpace()
        let merged = settings.mergeWithDetected(detected)

        // Apply config ordering
        var byName: [String: AppEntry] = [:]
        for e in merged { byName[e.name] = e }

        var usedIDs = Set<String>()
        var reordered: [AppEntry] = []

        for n in cfg.appNames {
            if let e = byName[n] {
                reordered.append(e)
                usedIDs.insert(e.id)
            }
        }
        for e in merged where !usedIDs.contains(e.id) {
            reordered.append(e)
        }

        settings.entries = reordered
        settings.save()
        settings.setActiveConfig(cfg.name)
        sendDataToJS()
    }

    private func handleDeleteConfig(name: String) {
        // NSLog("🗑️ [FARMER] handleDeleteConfig START - deleting: \(name)")
        // NSLog("🗑️ [FARMER] Before delete - configs count: \(settings.savedConfigs.count)")
        // NSLog("🗑️ [FARMER] Configs before: \(settings.savedConfigs.map { $0.name })")

        settings.savedConfigs.removeAll { $0.name == name }

        // NSLog("🗑️ [FARMER] After delete - configs count: \(settings.savedConfigs.count)")
        // NSLog("🗑️ [FARMER] Configs after: \(settings.savedConfigs.map { $0.name })")

        settings.saveConfigs()
        // NSLog("🗑️ [FARMER] Configs saved to UserDefaults")

        if settings.activeConfigName == name {
            // NSLog("🗑️ [FARMER] Clearing active config (was: \(name))")
            settings.setActiveConfig(nil)
        }

        // NSLog("🗑️ [FARMER] Sending updated data to JS")
        sendDataToJS()
        // NSLog("🗑️ [FARMER] handleDeleteConfig END")
    }

    private func handleSetMouseButton(action: String, button: Int) {
        if action == "next" {
            settings.mouseButton1 = button == 0 ? nil : button
        } else if action == "prev" {
            settings.mouseButton2 = button == 0 ? nil : button
        }
        settings.saveMouseBindings()
        sendDataToJS()
    }

    // MARK: - Swift → JavaScript (Send Data)

    func sendDataToJS() {
        let data = buildDataPayload()
        guard let jsonData = try? JSONSerialization.data(withJSONObject: data, options: []),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            // print("❌ Failed to serialize data")
            return
        }

        let js = "window.renderEntries(\(jsonString));"
        webView?.evaluateJavaScript(js) { _, error in
            // if let error = error {
            //     print("❌ JS execution error:", error)
            // } else {
            //     print("✅ Data sent to JS")
            // }
        }
    }

    private func buildDataPayload() -> [String: Any] {
        let entries = settings.entries.map { entry -> [String: Any] in
            var dict: [String: Any] = [
                "id": entry.id,
                "name": entry.name,
                "pid": entry.pid,
                "isSelected": entry.isSelected
            ]
            if let bundle = entry.bundleIdentifier { dict["bundleIdentifier"] = bundle }
            if let hint = entry.windowTitleHint { dict["windowTitleHint"] = hint }
            if let icon = entry.iconBase64 { dict["iconBase64"] = icon }
            return dict
        }

        let visibleCount = settings.entries.filter { $0.isSelected }.count
        let totalCount = settings.entries.count

        return [
            "entries": entries,
            "activeConfig": settings.activeConfigName as Any,
            "savedConfigs": settings.savedConfigs.map { $0.name },
            "stats": [
                "visible": visibleCount,
                "total": totalCount
            ],
            "hotkeyNext": settings.formatShortcut(keyCode: settings.hotkeyKeyCode, mods: settings.hotkeyModsBase),
            "hotkeyPrev": settings.formatShortcut(keyCode: settings.hotkeyKeyCode, mods: settings.hotkeyModsBase | UInt32(shiftKey)),
            "mouseNext": settings.mouseButtonName(settings.mouseButton1),
            "mousePrev": settings.mouseButtonName(settings.mouseButton2)
        ]
    }

    func sendStatus(_ message: String) {
        let js = "window.setStatus('\(message)');"
        webView?.evaluateJavaScript(js)
    }
}
