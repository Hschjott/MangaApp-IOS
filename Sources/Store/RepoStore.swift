import Foundation
import Combine

@MainActor
final class RepoStore: ObservableObject {
    @Published var repositories: [SourceRepository] = []
    @Published var sources: [Source] = []
    @Published var lastSync: Date?
    @Published var isSyncing = false

    /// Curated built-in repos. Replace URLs with your real manifests.
    static let builtin: [SourceRepository] = [
        .init(name: "Official Community Repo", url: URL(string: "https://raw.githubusercontent.com/mangaapp/community-repo/main/manifest.json")!),
        .init(name: "Multilingual Repo", url: URL(string: "https://raw.githubusercontent.com/mangaapp/community-repo/main/multilingual.json")!)
    ]

    private let defaults = UserDefaults.standard
    private let api = APIClient.shared

    init() { load() }

    // MARK: Persistence
    private var repoKey: String { "repositories" }
    private var removedKey: String { "removedBuiltin" }

    func load() {
        if let data = defaults.data(forKey: repoKey),
           let saved = try? JSONDecoder().decode([SourceRepository].self, from: data) {
            repositories = saved
        } else {
            repositories = Self.builtin
            save()
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(repositories) {
            defaults.set(data, forKey: repoKey)
        }
    }

    // MARK: Repo CRUD
    func addRepository(url: URL, name: String? = nil) async {
        var repo = SourceRepository(name: name ?? url.host() ?? "Custom Repo", url: url)
        do {
            let manifest = try await api.fetchManifest(repo)
            repo.name = manifest.name
        } catch { /* keep URL-derived name; sources will retry on sync */ }
        repositories.append(repo)
        save()
        await sync(repository: repo)
    }

    func removeRepository(_ repo: SourceRepository) {
        repositories.removeAll { $0.id == repo.id }
        save()
        // drop sources that came from that repo
        Task { await syncAll() }
    }

    // MARK: Sync
    func syncAll() async {
        isSyncing = true
        defer { isSyncing = false }
        var collected: [Source] = []
        for repo in repositories where repo.enabled {
            collected += await sync(repository: repo)
        }
        sources = collected
        lastSync = Date()
    }

    @discardableResult
    private func sync(repository repo: SourceRepository) async -> [Source] {
        do {
            let manifest = try await api.fetchManifest(repo)
            if let idx = repositories.firstIndex(where: { $0.id == repo.id }) {
                repositories[idx].lastSynced = Date()
                save()
            }
            return manifest.sources
        } catch {
            return []
        }
    }

    /// Called by AutoUpdater on schedule.
    func scheduledSync() async {
        await syncAll()
        await LibraryStore.shared.refreshFavorites()
    }
}
