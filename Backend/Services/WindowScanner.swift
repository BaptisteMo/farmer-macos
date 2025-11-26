import Foundation
import AppKit
import CoreGraphics
import ApplicationServices

struct WindowInfo: Hashable {
    let ownerName: String
    let ownerPID: pid_t
    let windowName: String?
    let bounds: CGRect
    let layer: Int
    let alpha: Double
}

final class WindowScanner {

    // MARK: - Performance Caches

    private static var cachedScreenFrame: (frame: CGRect, timestamp: TimeInterval)?
    private static let screenCacheDuration: TimeInterval = 5.0 // 5 seconds

    private static var iconCache: [pid_t: String] = [:]
    private static var iconCacheTimestamp: [pid_t: TimeInterval] = [:]
    private static let iconCacheDuration: TimeInterval = 60.0 // 1 minute
    private static let iconCacheMaxSize = 100 // LRU cache size limit

    // Accessibility API caches (short TTL since window state changes frequently)
    private static var axVisibilityCache: [pid_t: Bool] = [:]
    private static var axVisibilityCacheTimestamp: [pid_t: TimeInterval] = [:]
    private static var axTitleCache: [pid_t: String?] = [:]
    private static var axTitleCacheTimestamp: [pid_t: TimeInterval] = [:]
    private static let axCacheDuration: TimeInterval = 2.0 // 2 seconds (short TTL for fresh data)

    /// Clean up expired icon cache entries and enforce LRU size limit to prevent memory bloat
    private static func cleanupIconCache() {
        let now = Date().timeIntervalSinceReferenceDate

        // 1. Remove expired entries (older than 2x duration)
        let expiredPIDs = iconCacheTimestamp.filter { now - $0.value > iconCacheDuration * 2 }.map { $0.key }
        for pid in expiredPIDs {
            iconCache.removeValue(forKey: pid)
            iconCacheTimestamp.removeValue(forKey: pid)
        }

        // 2. Enforce LRU size limit (keep only 100 most recent)
        if iconCache.count > iconCacheMaxSize {
            // Sort by timestamp (oldest first)
            let sorted = iconCacheTimestamp.sorted { $0.value < $1.value }
            let toRemove = sorted.prefix(iconCache.count - iconCacheMaxSize)

            for (pid, _) in toRemove {
                iconCache.removeValue(forKey: pid)
                iconCacheTimestamp.removeValue(forKey: pid)
            }
        }
    }

    /// Clean up expired Accessibility API cache entries
    private static func cleanupAXCaches() {
        let now = Date().timeIntervalSinceReferenceDate

        // Clean visibility cache
        let expiredVisibility = axVisibilityCacheTimestamp.filter { now - $0.value > axCacheDuration }.map { $0.key }
        for pid in expiredVisibility {
            axVisibilityCache.removeValue(forKey: pid)
            axVisibilityCacheTimestamp.removeValue(forKey: pid)
        }

        // Clean title cache
        let expiredTitle = axTitleCacheTimestamp.filter { now - $0.value > axCacheDuration }.map { $0.key }
        for pid in expiredTitle {
            axTitleCache.removeValue(forKey: pid)
            axTitleCacheTimestamp.removeValue(forKey: pid)
        }
    }

    // MARK: - Screen Frame Utilities

    private static func cgFrame(of screen: NSScreen) -> CGRect {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        if let num = screen.deviceDescription[key] as? NSNumber {
            let did = CGDirectDisplayID(num.uint32Value)
            return CGDisplayBounds(did)
        }
        return .infinite
    }

    private static func targetScreenFrame() -> CGRect {
        let now = Date().timeIntervalSinceReferenceDate

        // Use cached frame if still valid
        if let cached = cachedScreenFrame, now - cached.timestamp < screenCacheDuration {
            return cached.frame
        }

        // Calculate union of all screens to detect windows on all monitors
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return .infinite }

        var unionFrame = cgFrame(of: screens[0])
        for screen in screens.dropFirst() {
            unionFrame = unionFrame.union(cgFrame(of: screen))
        }

        cachedScreenFrame = (unionFrame, now)
        return unionFrame
    }

    // MARK: - CGWindow Detection

    private static func onscreenCGWindows() -> [WindowInfo] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let infoList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [] }
        var result: [WindowInfo] = []
        for info in infoList {
            guard let ownerName = info[kCGWindowOwnerName as String] as? String,
                  let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                  let boundsDict = info[kCGWindowBounds as String] as? [String: Any] else { continue }
            let windowName = info[kCGWindowName as String] as? String
            let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) ?? .zero
            let layer = info[kCGWindowLayer as String] as? Int ?? 0
            let alpha = info[kCGWindowAlpha as String] as? Double ?? 1.0
            guard layer == 0, alpha > 0.01, bounds.width >= 80, bounds.height >= 80 else { continue }
            result.append(WindowInfo(ownerName: ownerName, ownerPID: ownerPID, windowName: windowName, bounds: bounds, layer: layer, alpha: alpha))
        }
        return result
    }

    // MARK: - AX Helpers

    private static let AXRoleAttr: CFString = kAXRoleAttribute as CFString
    private static let AXChildrenAttr: CFString = kAXChildrenAttribute as CFString
    private static let AXTitleAttr: CFString = kAXTitleAttribute as CFString
    private static let AXValueAttr: CFString = kAXValueAttribute as CFString
    private static let AXVisibleAttr: CFString = "AXVisible" as CFString

    private static func axString(_ element: AXUIElement, _ attr: CFString) -> String? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr, &ref) == .success else { return nil }
        return ref as? String
    }

    private static func axBool(_ element: AXUIElement, _ attr: CFString) -> Bool? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr, &ref) == .success else { return nil }
        return ref as? Bool
    }

    private static func axChildren(_ element: AXUIElement) -> [AXUIElement] {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, AXChildrenAttr, &ref) == .success,
              let arr = ref as? [AXUIElement] else { return [] }
        return arr
    }

    private static func axFindDofusLikeText(in element: AXUIElement, depth: Int = 0, maxDepth: Int = 3) -> String? {
        if depth > maxDepth { return nil }
        if let t = axString(element, AXTitleAttr), !t.isEmpty { return t }
        if let v = axString(element, AXValueAttr), !v.isEmpty { return v }
        for child in axChildren(element) {
            if let s = axFindDofusLikeText(in: child, depth: depth + 1, maxDepth: maxDepth) {
                return s
            }
        }
        return nil
    }

    private static func bestWindowTitleForPID(_ pid: pid_t) -> String? {
        let now = Date().timeIntervalSinceReferenceDate

        // Check cache
        if let timestamp = axTitleCacheTimestamp[pid],
           now - timestamp < axCacheDuration {
            return axTitleCache[pid] ?? nil
        }

        // Cache miss - perform actual AX query
        let result = bestWindowTitleForPIDUncached(pid: pid)

        // Update cache
        axTitleCache[pid] = result
        axTitleCacheTimestamp[pid] = now

        return result
    }

    private static func bestWindowTitleForPIDUncached(pid: pid_t) -> String? {
        let appAX = AXUIElementCreateApplication(pid)
        var listRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appAX, kAXWindowsAttribute as CFString, &listRef) == .success,
           let wins = listRef as? [AXUIElement], !wins.isEmpty {
            for w in wins {
                let subrole = axString(w, kAXSubroleAttribute as CFString) ?? ""
                let minimized = axBool(w, kAXMinimizedAttribute as CFString) ?? false
                if subrole == kAXStandardWindowSubrole && !minimized {
                    if let t = axFindDofusLikeText(in: w) {
                        return t
                    }
                }
            }
        }

        // Fallback: titres CGWindow
        let opt: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        if let info = CGWindowListCopyWindowInfo(opt, kCGNullWindowID) as? [[String: Any]] {
            for w in info where (w[kCGWindowOwnerPID as String] as? pid_t) == pid {
                if let t = w[kCGWindowName as String] as? String, !t.isEmpty {
                    return t
                }
            }
        }
        return nil
    }

    private static func hasVisibleAXWindow(pid: pid_t) -> Bool {
        let now = Date().timeIntervalSinceReferenceDate

        // Check cache
        if let cached = axVisibilityCache[pid],
           let timestamp = axVisibilityCacheTimestamp[pid],
           now - timestamp < axCacheDuration {
            return cached
        }

        // Cache miss - perform actual AX query
        let result = hasVisibleAXWindowUncached(pid: pid)

        // Update cache
        axVisibilityCache[pid] = result
        axVisibilityCacheTimestamp[pid] = now

        return result
    }

    private static func hasVisibleAXWindowUncached(pid: pid_t) -> Bool {
        let AXMinimized: CFString = "AXMinimized" as CFString
        let AXWindows: CFString = "AXWindows" as CFString
        let AXSubrole: CFString = "AXSubrole" as CFString
        let AXStandardWindow: CFString = "AXStandardWindow" as CFString
        let AXSize: CFString = "AXSize" as CFString

        let appAX = AXUIElementCreateApplication(pid)
        var windowsRef: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(appAX, AXWindows, &windowsRef)
        guard err == .success, let array = windowsRef as? [AXUIElement] else { return true }

        for win in array {
            var minimizedRef: CFTypeRef?
            var visibleRef: CFTypeRef?
            var subroleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(win, AXMinimized, &minimizedRef)
            AXUIElementCopyAttributeValue(win, AXVisibleAttr, &visibleRef)
            AXUIElementCopyAttributeValue(win, AXSubrole, &subroleRef)
            let minimized = (minimizedRef as? Bool) ?? false
            let visible = (visibleRef as? Bool) ?? true
            let subrole = (subroleRef as? String) ?? ""
            if !minimized && visible && (subrole == (AXStandardWindow as String) || subrole.isEmpty) {
                var sizeRef: CFTypeRef?
                if AXUIElementCopyAttributeValue(win, AXSize, &sizeRef) == .success,
                   let cfVal = sizeRef,
                   CFGetTypeID(cfVal) == AXValueGetTypeID(),
                   AXValueGetType(cfVal as! AXValue) == .cgSize {
                    var cgSize = CGSize.zero
                    AXValueGetValue(cfVal as! AXValue, .cgSize, &cgSize)
                    if cgSize.width >= 80 && cgSize.height >= 80 { return true }
                } else {
                    return true
                }
            }
        }
        return false
    }

    private static func dofusCharacterName(from title: String) -> String? {
        for sep in [" – ", " - "] {
            if let r = title.range(of: sep) {
                let name = String(title[..<r.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                return name.isEmpty ? nil : name
            }
        }
        return nil
    }

    // MARK: - Icon Extraction to Base64

    /// Extract app icon and convert to Base64 PNG string (with cache)
    static func iconBase64(for pid: pid_t) -> String? {
        let now = Date().timeIntervalSinceReferenceDate

        // Check cache
        if let cachedIcon = iconCache[pid],
           let timestamp = iconCacheTimestamp[pid],
           now - timestamp < iconCacheDuration {
            return cachedIcon
        }

        guard let running = NSRunningApplication(processIdentifier: pid),
              let icon = running.icon else { return nil }

        // Convert NSImage to PNG data
        guard let tiff = icon.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            return nil
        }

        let base64String = pngData.base64EncodedString()

        // Update cache
        iconCache[pid] = base64String
        iconCacheTimestamp[pid] = now

        return base64String
    }

    // MARK: - Main Scanning Function

    static func appsOnActiveSpace() -> [AppEntry] {
        // Periodically clean up expired cache entries
        cleanupIconCache()
        cleanupAXCaches()

        let cgScreenFrame = targetScreenFrame()
        let windows = onscreenCGWindows().filter { $0.bounds.intersects(cgScreenFrame) }
        let byPID = Dictionary(grouping: windows, by: { $0.ownerPID })
        var uniqueApps: [AppEntry] = []

        for (pid, group) in byPID {
            guard hasVisibleAXWindow(pid: pid) else { continue }
            guard let running = NSRunningApplication(processIdentifier: pid),
                  running.activationPolicy == .regular else { continue }

            let bundleID = running.bundleIdentifier
            let ownerNameGuess = group.first?.ownerName ?? "App"
            var displayName = running.localizedName ?? ownerNameGuess

            let isDofus = (bundleID?.lowercased().contains("dofus") ?? false)
                       || displayName.lowercased().contains("dofus")
                       || ownerNameGuess.lowercased().contains("dofus")

            // OPTIMIZATION: Call bestWindowTitleForPID only ONCE and reuse the result
            let windowTitle = bestWindowTitleForPID(pid)

            if isDofus {
                // print("🔎 [Dofus] pid=\(pid) bundleID=\(bundleID ?? "nil") name=\(displayName) owner=\(ownerNameGuess)")
                if let t = windowTitle {
                    // print("   ⤷ AX/CG title candidate: \(t)")
                    if let char = dofusCharacterName(from: t) {
                        displayName = char
                        // print("   ⤷ ► Char = \(char)")
                    } else {
                        // print("   ⤷ (titre trouvé mais pas au bon format)")
                    }
                } else {
                    // print("   ⤷ Aucun titre lisible (AX→children→CG)")
                }
            }

            let base = bundleID ?? ownerNameGuess
            let uniqueID = "\(base)-\(pid)"
            let icon = iconBase64(for: pid)

            uniqueApps.append(AppEntry(
                id: uniqueID,
                name: displayName,
                bundleIdentifier: bundleID,
                pid: pid,
                isSelected: true,
                windowTitleHint: windowTitle,
                ordinal: nil,
                iconBase64: icon
            ))
        }

        uniqueApps.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return uniqueApps
    }
}
