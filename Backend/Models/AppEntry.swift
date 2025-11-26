import Foundation

struct AppEntry: Identifiable, Equatable, Codable {
    let id: String // bundleIdentifier if available, fallback to ownerName+pid
    var name: String
    var bundleIdentifier: String?
    var pid: pid_t
    var isSelected: Bool
    var windowTitleHint: String?   // ex. titre de la fenêtre la plus frontale
    var ordinal: Int?
    var iconBase64: String?        // NEW: Base64-encoded PNG icon for WebView
}
