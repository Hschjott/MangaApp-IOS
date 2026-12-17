import Foundation
import Combine

@MainActor
final class SearchStore: ObservableObject {
    static let shared = SearchStore()

    struct Filters {
        var sourceID: String? = nil        // nil = all sources
        var languages: Set<String> = []    // empty = all
        var status: String? = nil          // Ongoing / Completed / ...
        var genres: Set<String> = []       // client-side, empty = all
        var sort: Sort = .relevance
        enum Sort: String, CaseIterable {
            case relevance, titleAZ, newest
        }
    }

    @Published var query = ""
    @Published var filters = Filters()
    @Published var results: [Manga] = []
    @Published var isSearching = false
    @Published var recentSearches: [String] {
        didSet { UserDefaults.standard.set(recentSearches, forKey: "recentSearches") }
    }

    private var task: Task<Void, Never>?

    init() {
        recentSearches = UserDefaults.standard.stringArray(forKey: "recentSearches") ?? []
    }

    /// Debounced search across all (or filtered) sources.
    func search() {
        task?.cancel()
        let q = query.trimmingCharacters(in: .whitespaces)
        task = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)   // 350ms debounce
            guard !Task.isCancelled else { return }
            isSearching = true
            defer { isSearching = false }
            let sources = RepoStore.shared.sources.filter {
                filters.sourceID == nil || $0.id == filters.sourceID
            }
            var out: [Manga] = []
            for s in sources.prefix(6) {
                guard !Task.isCancelled else { return }
                let r = q.isEmpty
                    ? (try? await APIClient.shared.popular(s, page: 1)) ?? []
                    : (try? await APIClient.shared.search(s, query: q, page: 1)) ?? []
                out += r
            }
            results = apply(out)
            if !q.isEmpty, !recentSearches.contains(q) {
                recentSearches.insert(q, at: 0)
                recentSearches = Array(recentSearches.prefix(10))
            }
        }
    }

    /// Client-side filtering (status/genre fields come from manga details).
    func apply(_ list: [Manga]) -> [Manga] {
        var out = list
        if !filters.languages.isEmpty {
            out = out.filter { m in
                // language lives on the source; match via source lookup
                RepoStore.shared.sources.first { $0.id == m.sourceID }
                    .map { filters.languages.contains($0.language) } ?? false
            }
        }
        if let s = filters.status {
            out = out.filter { $0.status.localizedCaseInsensitiveContains(s) }
        }
        switch filters.sort {
        case .titleAZ: out.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .newest: break // API order is newest-first for generic sources
        case .relevance: break
        }
        return out
    }

    func clearRecents() { recentSearches = [] }
}
