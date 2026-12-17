import Foundation

struct SourceRepository: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var url: URL
    var enabled: Bool = true
    var lastSynced: Date?
}

struct Source: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var language: String
    var baseURL: String
    var type: String = "generic"
    var endpoints: [String: String]
}

struct RepoManifest: Codable {
    var name: String
    var sources: [Source]
}

struct Manga: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var coverURL: URL?
    var author: String = ""
    var description: String = ""
    var status: String = ""
    var sourceID: String
}

struct Chapter: Identifiable, Codable, Hashable {
    var id: String
    var number: Double
    var title: String
    var date: Date = Date()
    var url: String
}

enum LibraryStatus: String, Codable, CaseIterable {
    case reading, planToRead, completed, onHold, dropped
}
