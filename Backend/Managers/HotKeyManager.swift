import Foundation
import Carbon.HIToolbox
import os.log

// Notification for hotkey registration failures
extension Notification.Name {
    static let HotkeyRegistrationFailed = Notification.Name("HotKeyManager.RegistrationFailed")
}

final class HotKeyManager {
    static let shared = HotKeyManager()

    private var hotKeyRefNext: EventHotKeyRef?
    private var hotKeyRefPrev: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    // MARK: - Logging (Debug only, no file logging for security)
    #if DEBUG
    private func log(_ msg: String) {
        NSLog("[HotKeyManager] \(msg)")
    }
    #else
    private func log(_ msg: String) {
        // No-op in release builds
    }
    #endif

    func start() {
        stop()
        let s = Settings.shared
        let keyCode = s.hotkeyKeyCode
        let modsNext = s.hotkeyModsBase
        let modsPrev = s.hotkeyModsBase | UInt32(shiftKey)

        log("🎹 HotKeyManager.start() - keyCode: \(keyCode), modsNext: \(modsNext), modsPrev: \(modsPrev)")

        let hotKeyNext = EventHotKeyID(signature: OSType(UInt32(truncatingIfNeeded: 0x53445746)), id: 1)
        let hotKeyPrev = EventHotKeyID(signature: OSType(UInt32(truncatingIfNeeded: 0x53445746)), id: 2)
        var eventSpec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let target = GetEventDispatcherTarget()

        let selfRef = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(target, { (nextHandler, theEvent, userInfo) -> OSStatus in
            guard let userInfo = userInfo else { return CallNextEventHandler(nextHandler, theEvent) }
            let manager = Unmanaged<HotKeyManager>.fromOpaque(userInfo).takeUnretainedValue()

            var hkID = EventHotKeyID()
            GetEventParameter(theEvent, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            switch hkID.id {
            case 1:
                manager.log("🔥 Hotkey NEXT pressed!")
                DispatchQueue.main.async { AppCycler.shared.cycleToNext() }
                return noErr
            case 2:
                manager.log("🔥 Hotkey PREV pressed!")
                DispatchQueue.main.async { AppCycler.shared.cycleToPrevious() }
                return noErr
            default: break
            }
            return CallNextEventHandler(nextHandler, theEvent)
        }, 1, &eventSpec, selfRef, &eventHandler)

        if let hk = hotKeyRefNext { UnregisterEventHotKey(hk) }
        if let hk = hotKeyRefPrev { UnregisterEventHotKey(hk) }

        let resultNext = RegisterEventHotKey(keyCode, modsNext, hotKeyNext, target, 0, &hotKeyRefNext)
        let resultPrev = RegisterEventHotKey(keyCode, modsPrev, hotKeyPrev, target, 0, &hotKeyRefPrev)

        log("🎹 RegisterEventHotKey NEXT result: \(resultNext) (0 = success)")
        log("🎹 RegisterEventHotKey PREV result: \(resultPrev) (0 = success)")

        // Notify user if hotkey registration failed
        if resultNext != 0 || resultPrev != 0 {
            let failedKeys = [
                resultNext != 0 ? "Suivant" : nil,
                resultPrev != 0 ? "Précédent" : nil
            ].compactMap { $0 }

            let message = "Le raccourci clavier '\(s.formatShortcut(keyCode: keyCode, mods: modsNext))' est déjà utilisé par une autre application. Veuillez en choisir un autre."

            log("❌ Failed to register hotkey(s): \(failedKeys.joined(separator: ", "))")

            // Post notification to alert UI
            DispatchQueue.main.async {
                NotificationCenter.default.post(
                    name: .HotkeyRegistrationFailed,
                    object: nil,
                    userInfo: ["message": message, "errorCode": resultNext != 0 ? resultNext : resultPrev]
                )
            }
        }

        s.updateShortcutLabel()
    }

    func stop() {
        if let hk = hotKeyRefNext { UnregisterEventHotKey(hk) }
        if let hk = hotKeyRefPrev { UnregisterEventHotKey(hk) }
        hotKeyRefNext = nil
        hotKeyRefPrev = nil
        if let eh = eventHandler { RemoveEventHandler(eh) }
        eventHandler = nil
    }

    func rebuild() { start() }

    deinit { stop() }
}
