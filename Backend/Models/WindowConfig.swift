import Foundation

struct WindowConfig: Identifiable, Codable, Equatable {
    var id: String { name }
    var name: String
    var appNames: [String]   // ordre exact des noms visibles (entry.name)
}
