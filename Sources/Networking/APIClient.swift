import Foundation

/// Generic JSON-API client. Any repo source with type "generic" is fetched
/// through this adapter — repos only need to expose the endpoint templates.
final class APIClient {
    static let shared = APIClient()
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.httpAdditionalHeaders = ["User-Agent": "MangaApp/1.0"]
        session = URLSession(configuration: config)
    }

    private func fill(_ template: String, _ values: [String: String]) -> String {
        var out = template
        for (k, v) in values { out = out.replacingOccurrences(of: "{\(k)}", with: v.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? v) }
        return out
    }

    func fetch<T: Decodable>(_ type: T.Type, from url: URL) async throws -> T {
        let (data, resp) = try await session.data(from: url)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    func fetchManifest(_ repo: SourceRepository) async throws -> RepoManifest {
        try await fetch(RepoManifest.self, from: repo.url)
    }

    private func endpoint(_ source: Source, _ key: String, _ values: [String: String]) -> URL? {
        guard let t = source.endpoints[key] else { return nil }
        return URL(string: source.baseURL + fill(t, values))
    }

    func popular(_ source: Source, page: Int) async throws -> [Manga] {
        guard let url = endpoint(source, "popular", ["page": "\(page)"]) else { return [] }
        return try await fetch([Manga].self, from: url)
    }

    func search(_ source: Source, query: String, page: Int) async throws -> [Manga] {
        guard let url = endpoint(source, "search", ["query": query, "page": "\(page)"]) else { return [] }
        return try await fetch([Manga].self, from: url)
    }

    func details(_ source: Source, id: String) async throws -> Manga {
        guard let url = endpoint(source, "details", ["id": id]) else { throw URLError(.badURL) }
        return try await fetch(Manga.self, from: url)
    }

    func chapters(_ source: Source, id: String) async throws -> [Chapter] {
        guard let url = endpoint(source, "chapters", ["id": id]) else { return [] }
        return try await fetch([Chapter].self, from: url)
    }

    func pages(_ source: Source, id: String, chapter: String) async throws -> [URL] {
        guard let url = endpoint(source, "pages", ["id": id, "chapter": chapter]) else { return [] }
        let strings = try await fetch([String].self, from: url)
        return strings.compactMap(URL.init(string:))
    }
}