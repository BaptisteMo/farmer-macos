import Foundation
import Combine
import Carbon.HIToolbox

final class Settings: ObservableObject {
    static let shared = Settings()

    @Published var entries: [AppEntry] = []
    @Published var shortcutLabel: String = "⌃Tab (⇧ = précédent)"
    @Published var hotkeyKeyCode: UInt32 = UInt32(kVK_Tab)
    @Published var hotkeyModsBase: UInt32 = UInt32(controlKey)
    @Published var mouseButton1: Int? = nil
    @Published var mouseButton2: Int? = nil
    @Published var mouseShortcutLabel: String = "—"
    @Published var savedConfigs: [WindowConfig] = []
    @Published var activeConfigName: String? = nil

    private let entriesKey = "entries.v1"
    private let hotkeyKeyCodeKey = "hotkey.keyCode"
    private let hotkeyModsKey = "hotkey.modsBase"
    private let mouseBtn1Key = "mouse.btn1"
    private let mouseBtn2Key = "mouse.btn2"
    private let configsKey = "configs.v1"
    private let activeConfigKey = "configs.active"

    // MARK: - Logging (Debug only, no file logging for security)
    #if DEBUG
    private func debugLog(_ msg: String) {
        NSLog("[Settings] \(msg)")
    }
    #else
    private func debugLog(_ msg: String) {
        // No-op in release builds
    }
    #endif

    private init() { load() }

    func load() {
        debugLog("⏳ Settings.load() starting")
        debugLog("📦 Bundle ID: \(Bundle.main.bundleIdentifier ?? "nil")")
        debugLog("🔑 Looking for key: \(hotkeyKeyCodeKey)")
        debugLog("🎯 Initial hotkeyKeyCode value: \(hotkeyKeyCode)")

        // Force synchronize to ensure we have latest values
        UserDefaults.standard.synchronize()

        // Debug: Check all UserDefaults keys
        if let dict = UserDefaults.standard.dictionaryRepresentation() as NSDictionary? {
            debugLog("📚 UserDefaults contains \(dict.allKeys.count) keys")

            // Dump all hotkey-related keys
            for key in dict.allKeys {
                if let keyStr = key as? String, keyStr.contains("hotkey") || keyStr.contains("keyCode") {
                    debugLog("🔎 Found key: '\(keyStr)' = \(dict[key] ?? "nil")")
                }
            }

            if let val = dict[hotkeyKeyCodeKey] {
                debugLog("💾 Dictionary value for hotkey.keyCode: \(val) (type: \(type(of: val)))")
            } else {
                debugLog("❌ No value found in dictionary for hotkey.keyCode!")
            }
        }

        if let data = UserDefaults.standard.data(forKey: entriesKey) {
            do { entries = try JSONDecoder().decode([AppEntry].self, from: data) }
            catch { /* print("Decode error:", error) */ }
        }
        if let data = UserDefaults.standard.data(forKey: configsKey) {
            do { savedConfigs = try JSONDecoder().decode([WindowConfig].self, from: data) }
            catch { /* print("Decode configs error:", error) */ }
        }
        activeConfigName = UserDefaults.standard.string(forKey: activeConfigKey)

        let rawKeyCode = UserDefaults.standard.object(forKey: hotkeyKeyCodeKey)
        debugLog("🔍 Raw hotkey.keyCode value from object(): \(String(describing: rawKeyCode))")

        if let code = rawKeyCode as? UInt32 {
            debugLog("✅ Successfully cast to UInt32: \(code)")
            hotkeyKeyCode = code
            debugLog("💾 Set hotkeyKeyCode to: \(hotkeyKeyCode)")
        } else if let code = rawKeyCode as? Int {
            debugLog("✅ Successfully cast to Int: \(code), converting to UInt32")
            hotkeyKeyCode = UInt32(code)
            debugLog("💾 Set hotkeyKeyCode to: \(hotkeyKeyCode)")
        } else {
            debugLog("❌ Could not cast rawKeyCode, using default: \(hotkeyKeyCode)")
        }

        if let mods = UserDefaults.standard.object(forKey: hotkeyModsKey) as? UInt32 { hotkeyModsBase = mods }
        if let b1 = UserDefaults.standard.object(forKey: mouseBtn1Key) as? Int { mouseButton1 = b1 }
        if let b2 = UserDefaults.standard.object(forKey: mouseBtn2Key) as? Int { mouseButton2 = b2 }

        debugLog("🏁 Settings.load() complete - final hotkeyKeyCode: \(hotkeyKeyCode)")

        updateShortcutLabel()
        updateMouseShortcutLabel()
    }

    func save() {
        do {
            let data = try JSONEncoder().encode(entries)
            UserDefaults.standard.set(data, forKey: entriesKey)
        } catch { /* print("Encode error:", error) */ }
    }

    func saveConfigs() {
        do {
            let data = try JSONEncoder().encode(savedConfigs)
            UserDefaults.standard.set(data, forKey: configsKey)
        } catch { /* print("Encode configs error:", error) */ }
    }

    func setActiveConfig(_ name: String?) {
        activeConfigName = name
        if let n = name {
            UserDefaults.standard.set(n, forKey: activeConfigKey)
        } else {
            UserDefaults.standard.removeObject(forKey: activeConfigKey)
        }
    }

    func saveHotkey() {
        UserDefaults.standard.set(hotkeyKeyCode, forKey: hotkeyKeyCodeKey)
        UserDefaults.standard.set(hotkeyModsBase, forKey: hotkeyModsKey)
        updateShortcutLabel()
    }

    func saveMouseBindings() {
        if let b1 = mouseButton1 { UserDefaults.standard.set(b1, forKey: mouseBtn1Key) }
        else { UserDefaults.standard.removeObject(forKey: mouseBtn1Key) }
        if let b2 = mouseButton2 { UserDefaults.standard.set(b2, forKey: mouseBtn2Key) }
        else { UserDefaults.standard.removeObject(forKey: mouseBtn2Key) }
        updateMouseShortcutLabel()
    }

    func updateShortcutLabel() {
        shortcutLabel = formatShortcut(keyCode: hotkeyKeyCode, mods: hotkeyModsBase) + " (⇧ = précédent)"
    }

    func formatShortcut(keyCode: UInt32, mods: UInt32) -> String {
        var parts: [String] = []
        if mods & UInt32(controlKey) != 0 { parts.append("⌃") }
        if mods & UInt32(optionKey)  != 0 { parts.append("⌥") }
        if mods & UInt32(shiftKey)   != 0 { parts.append("⇧") }
        if mods & UInt32(cmdKey)     != 0 { parts.append("⌘") }
        parts.append(keyName(from: keyCode))
        return parts.joined()
    }

    func updateMouseShortcutLabel() {
        switch (mouseButton1, mouseButton2) {
        case (nil, nil): mouseShortcutLabel = "—"
        case (let b1?, nil): mouseShortcutLabel = "\(mouseButtonName(b1)) → Suivant"
        case (nil, let b2?): mouseShortcutLabel = "\(mouseButtonName(b2)) → Précédent"
        case (let b1?, let b2?): mouseShortcutLabel = "\(mouseButtonName(b1)) → Suivant,  \(mouseButtonName(b2)) → Précédent"
        }
    }

    private func keyName(from keyCode: UInt32) -> String {
        switch Int(keyCode) {
        // Letters A-Z
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"

        // Numbers 0-9
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"

        // Special keys
        case kVK_Tab:       return "Tab"
        case kVK_Space:     return "Space"
        case kVK_Return:    return "Return"
        case kVK_Escape:    return "Esc"
        case kVK_Delete:    return "Delete"
        case kVK_ForwardDelete: return "⌦"

        // Arrows
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow:return "→"
        case kVK_UpArrow:   return "↑"
        case kVK_DownArrow: return "↓"

        // Function keys
        case kVK_F1:  return "F1"
        case kVK_F2:  return "F2"
        case kVK_F3:  return "F3"
        case kVK_F4:  return "F4"
        case kVK_F5:  return "F5"
        case kVK_F6:  return "F6"
        case kVK_F7:  return "F7"
        case kVK_F8:  return "F8"
        case kVK_F9:  return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        case kVK_F13: return "F13"
        case kVK_F14: return "F14"
        case kVK_F15: return "F15"
        case kVK_F16: return "F16"
        case kVK_F17: return "F17"
        case kVK_F18: return "F18"
        case kVK_F19: return "F19"
        case kVK_F20: return "F20"

        // Symbols
        case kVK_ANSI_Grave:        return "`"
        case kVK_ANSI_Minus:        return "-"
        case kVK_ANSI_Equal:        return "="
        case kVK_ANSI_LeftBracket:  return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Backslash:    return "\\"
        case kVK_ANSI_Semicolon:    return ";"
        case kVK_ANSI_Quote:        return "'"
        case kVK_ANSI_Comma:        return ","
        case kVK_ANSI_Period:       return "."
        case kVK_ANSI_Slash:        return "/"

        default: return "Key\(keyCode)"
        }
    }

    func mouseButtonName(_ btn: Int?) -> String {
        guard let b = btn else { return "—" }
        switch b {
        case 0: return "Clic gauche"
        case 1: return "Clic milieu"
        case 2: return "Clic droit"
        case 3: return "X1 (Back)"
        case 4: return "X2 (Forward)"
        default: return "Bouton \(b)"
        }
    }

    // MARK: - Merge Logic

    /// Merges detected apps with existing entries, preserving user settings (isSelected, order)
    /// - Parameter detected: Newly detected apps from WindowScanner
    /// - Returns: Merged array with updated app data but preserved user settings
    func mergeWithDetected(_ detected: [AppEntry]) -> [AppEntry] {
        // Create a map of existing entries by ID for quick lookup
        var map = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        var merged: [AppEntry] = []

        // Merge detected apps with existing entries
        for det in detected {
            if var existing = map[det.id] {
                // Update runtime data but preserve user settings (isSelected)
                existing.pid = det.pid
                existing.name = det.name
                existing.iconBase64 = det.iconBase64
                existing.windowTitleHint = det.windowTitleHint
                merged.append(existing)
                map.removeValue(forKey: det.id)
            } else {
                // New app, add it
                merged.append(det)
            }
        }

        // Note: Apps not detected (removed from map) are intentionally dropped
        return merged
    }
}
