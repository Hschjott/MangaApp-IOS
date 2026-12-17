import Foundation
import Combine

@MainActor
final class LibraryStore: ObservableObject {
    static let shared = LibraryStore()

    struct Entry: Identifiable, Codable {
        var id: String { manga.id }
        var manga: Manga
        var status: LibraryStatus = .reading
        var favorite: Bool = true
        var lastReadChapter: String?
        var unreadCount: Int = 0
    }

    @Published var entries: [Entry] = []
    private let defaults = UserDefaults.standard
    private let key = "library"

    init() { load() }

    func load() {
        guard let data = defaults.data(forKey: key),
              let e = try? JSONDecoder().decode([Entry].self, from: data) else { return }
        entries = e
    }

    func save() {
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: key) }
    }

    func contains(_ manga: Manga) -> Bool { entries.contains { $0.manga.id == manga.id } }

    func add(_ manga: Manga) {
        guard !contains(manga) else { return }
        entries.append(Entry(manga: manga))
        save()
    }

    func remove(_ manga: Manga) {
        entries.removeAll { $0.manga.id == manga.id }
        save()
    }

    func setStatus(_ s: LibraryStatus, for manga: Manga) {
        guard let i = entries.firstIndex(where: { $0.manga.id == manga.id }) else { return }
        entries[i].status = s
        save()
    }

    func isFavorite(_ manga: Manga) -> Bool {
        entries.first { $0.manga.id == manga.id }?.favorite ?? false
    }

    func toggleFavorite(_ manga: Manga) {
        guard let i = entries.firstIndex(where: { $0.manga.id == manga.id }) else { return }
        entries[i].favorite.toggle()
        save()
    }

    var favorites: [Entry] { entries.filter(\.favorite) }

    /// Re-check chapter counts for favorited manga (used after auto sync).
    func refreshFavorites() async {
        let api = APIClient.shared
        let repoSources = RepoStore.shared.sources
        for i in entries.indices where entries[i].favorite {
            let manga = entries[i].manga
            guard let src = repoSources.first(where: { $0.id == manga.sourceID }) else { continue }
            if let chapters = try? await api.chapters(src, id: manga.id) {
                entries[i].unreadCount = max(chapters.count, 0)
            }
        }
        save()
    }
}